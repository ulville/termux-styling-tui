#!/usr/bin/env bash

CACHE_DIR="$HOME/.cache/tst"
TERMUX_DIR="$HOME/.termux"
BACKUP_DIR="$CACHE_DIR/backups"

GITHUB_API_URL="https://api.github.com/repos"
ASSETS_URL="$GITHUB_API_URL/termux/termux-styling/contents/app/src/main/assets"
COLORS_URL="$ASSETS_URL/colors"
FONTS_URL="$ASSETS_URL/fonts"

declare -A jsons

pull_dir_content() {
    local url
    case $1 in
        colors) url="$COLORS_URL" ;;
        fonts) url="$FONTS_URL" ;;
        *) echo "Unknown asset '$1'" >&2; exit 1 ;;
    esac

    curl -s -H "Accept: application/vnd.github+json" "$url"
}

jq_get_name_downurl_combo() {
    local category=$1
    local ftype

    case $category in
        colors) ftype="properties" ;;
        fonts) ftype="ttf" ;;
        *) echo "Unknown asset category '$category'" >&2; exit 1 ;;
    esac

    local json_var=${jsons[$category]}

    local jq_filt_files='.[] | select(.type=="file")'
    local jq_filt_ftype="select(.name | endswith(\"$ftype\"))"
    # local jq_get_name='.name'
    local jq_out_format='"\(.name) \(.download_url)"'

    jq -r "$jq_filt_files | $jq_filt_ftype | $jq_out_format" <<< "$json_var"
}

jq_get_download_url() {
    local name=$1
    local category=$2
    local json_var=${jsons[$category]}

    jq -r ".[] | select(.name==\"$name\") | .download_url" <<< "$json_var"
}

capitalize() {
    local str="$1"
    local out=""
    local char
    local last_whitespace=1
    local i len=${#str}

    for (( i = 0; i < len; i++ )); do
        char="${str:i:1}"

        if [[ "$char" =~ [[:alpha:]] ]]; then
            if (( last_whitespace )); then
                out+="${char^}"
            else
                out+="$char"
            fi
            last_whitespace=0
        else
            out+="$char"
            if [[ "$char" =~ [[:space:]] ]]; then
                last_whitespace=1
            else
                last_whitespace=0
            fi
        fi
    done

    printf '%s\n' "$out"
}


disp_name_to_down_url() {
    # Parse json and return a associative array with the format:
    # ["Display Name"]="download_url"
    local category=$1
    local fname bname sname dname durl
    while read -r fname durl; do
        bname=${fname%.*}
        sname=${bname//-/ }
        dname=$(capitalize "$sname")
        # download_urls["$dname"]="$(jq_get_download_url "$fname" "$category")"
        download_urls["$dname"]="$durl"
    done < <(jq_get_name_downurl_combo "$category")
}

prepare_cache() {
    local colfile="$CACHE_DIR/ls.colors.json"
    local fonfile="$CACHE_DIR/ls.fonts.json"
    mkdir -p "$CACHE_DIR"
    mkdir -p "$BACKUP_DIR"

    if [[ ! -f "$colfile" ]] || [[ "$(find "$colfile" -mtime +7)" ]]; then
        # modification time is older then 7 days. pull new data
        colors_json="$(pull_dir_content colors)"
        # save to cache file
        printf '%s' "$colors_json" > "$colfile"
    else # modification time is newer then 7 days. use cached file
        colors_json="$(cat "$colfile")"
    fi

    if [[ ! -f "$fonfile" ]] || [[ "$(find "$fonfile" -mtime +7)" ]]; then
        # modification time is older then 7 days. pull new data
        fonts_json="$(pull_dir_content fonts)"
        # save to cache file
        printf '%s' "$fonts_json" > "$fonfile"
    else # modification time is newer then 7 days. use cached file
        fonts_json="$(cat "$fonfile")"
    fi

    jsons[colors]="$colors_json"
    jsons[fonts]="$fonts_json"
}

install_asset() {
    local url="$1"
    local filename="${url##*/}"
    local filepath="$CACHE_DIR/$filename"
    local dest_filename dest_filepath

    if [[ ! -f "$filepath" ]] || [[ "$(find "$filepath" -mtime +7)" ]]; then
        # modification time is older then 7 days. pull new file
        echo "Downloading [$url]"
        curl -O --output-dir "$CACHE_DIR" "$url"
    fi

    if [[ "${filename##*.}" == "properties" ]]; then
        dest_filename="colors.properties"
    else
        dest_filename="font.ttf"
    fi

    dest_filepath="$TERMUX_DIR/$dest_filename"

    if [[ -f $dest_filepath ]]; then
        mv "$dest_filepath" "$BACKUP_DIR/$(date +%Y%m%d%H%M%S)_$dest_filename"
    fi

    cp "$filepath" "$dest_filepath"
}

main() {
    local category selected
    declare -A download_urls
    local -a categories=(Colors Fonts)
    local -a sources=(Termux-Styling Custom-Local Gogh)

    prepare_cache

    category="$(printf '%s\n' "${categories[@]}" | fzf --height 6 --border)" ||
        exit $?
    category="${category,}" # lower case

    # TODO: add more sources. Local dir, Gogh repo (yaml->prop conv.), etc...
    if [[ "$category" == "fonts" ]]; then
        unset 'sources[-1]'
    fi
    asset_source="$(printf '%s\n' "${sources[@]}" | fzf --height 7 --border)" ||
        exit $?

    case "$asset_source" in
        Termux-Styling)
            disp_name_to_down_url "$category"
            ;;
        Custom-Local)
            get_custom_assets "$category"
            ;;
        Gogh)
            convert_gogh_theme
            ;;
    esac

    selected="$(printf '%s\n' "${!download_urls[@]}" | fzf --border)" ||
        exit $?

    install_asset "${download_urls["$selected"]}"

    termux-reload-settings
}

main "$@"
