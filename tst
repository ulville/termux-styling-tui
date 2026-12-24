#!/usr/bin/env bash

CACHE_DIR="$HOME/.cache/tst"
TERMUX_DIR="$HOME/.termux"
BACKUP_DIR="$CACHE_DIR/backups"

GITHUB_API_URL="https://api.github.com/repos"
ASSETS_URL="$GITHUB_API_URL/termux/termux-styling/contents/app/src/main/assets"
COLORS_URL="$ASSETS_URL/colors"
FONTS_URL="$ASSETS_URL/fonts"
GOGH_THEMES_URL="$GITHUB_API_URL/Gogh-Co/Gogh/contents/themes"
NERD_FONTS_URL="$GITHUB_API_URL/ryanoasis/nerd-fonts/releases/latest"

DATA_DIR="$HOME/.local/share/tst"
CUSTOM_ASSETS_DIR="$DATA_DIR/custom"
FONTS_DIR="$CUSTOM_ASSETS_DIR/fonts"
COLORS_DIR="$CUSTOM_ASSETS_DIR/colors"

declare -A jsons

pull_dir_content() {
    local url
    case $1 in
        colors) url="$COLORS_URL" ;;
        fonts)  url="$FONTS_URL" ;;
        gogh)   url="$GOGH_THEMES_URL" ;;
        nerd)   url="$NERD_FONTS_URL" ;;
        *)      echo "Unknown asset '$1'" >&2; exit 1 ;;
    esac

    curl -s -H "Accept: application/vnd.github+json" "$url"
}

get_nerd_fonts() {
    local json_var=${jsons[nerd]}

    local jq_filt_type='.assets[] | select(.content_type=="application/x-xz")'
    local jq_out_format='[.name, .browser_download_url] | @tsv'

    jq -r "$jq_filt_type | $jq_out_format" <<< "$json_var"
}

jq_get_name_downurl_combo() {
    local category=$1
    local src=$2
    local ftype json_var

    if [[ "$src" == "nerd" ]]; then
        get_nerd_fonts
        return
    fi

    case "$category" in
        colors)
            case "$src" in
                ts) ftype="properties" ;;
                gogh) ftype="yml" ;;
                *) echo "Unknown asset source '$src'" >&2; exit 1 ;;
            esac
            ;;
        fonts) ftype="ttf" ;;
        *) echo "Unknown asset category '$category'" >&2; exit 1 ;;
    esac


    case "$src" in
        ts) json_var=${jsons[$category]} ;;
        gogh) json_var=${jsons[gogh]} ;;
    esac


    local jq_filt_files='.[] | select(.type=="file")'
    local jq_filt_ftype="select(.name | endswith(\"$ftype\"))"
    # local jq_out_format='"\(.name) \(.download_url)"'
    local jq_out_format='[.name, .download_url] | @tsv'

    jq -r "$jq_filt_files | $jq_filt_ftype | $jq_out_format" <<< "$json_var"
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

get_disp_name() {
    local fname=$1
    local bname sname

    bname=${fname%.*}
    sname=${bname//-/ }
    capitalize "$sname"
}


disp_name_to_down_url() {
    # Parse json and return a associative array with the format:
    # ["Display Name"]="download_url"
    local category=$1
    local src=$2
    local fname dname durl
    while IFS=$'\t' read -r fname durl; do
        case "$src" in
            ts)   dname=$(get_disp_name "$fname") ;;
            gogh) dname=${fname%.*} ;;
            nerd) dname=${fname%.tar.xz} ;;
        esac

        download_urls["$dname"]="$durl"
    done < <(jq_get_name_downurl_combo "$category" "$src")
}

get_custom_assets() {
    local category=$1
    local directory ftype fname dname

    mkdir -p "$FONTS_DIR"
    mkdir -p "$COLORS_DIR"

    case $category in
        colors) directory="$COLORS_DIR"; ftype="properties" ;;
        fonts)  directory="$FONTS_DIR";  ftype="ttf" ;;
        *) echo "Unknown asset category '$category'" >&2; exit 1 ;;
    esac

    cd "$directory" || return 1

    for fname in *."$ftype"; do
        if [[ "$fname" == "*.$ftype" ]]; then
            break
        fi
        dname=$(get_disp_name "$fname")
        download_urls["$dname"]="$directory/$fname"
    done
}

yaml2prop() {
    local line f l c v
    local fields=(background foreground cursor)
    while read -r line; do
        if [[ "$line" == color* ]]; then
            l="${line//color_0/color_}"
            c="${l%%:*}";   c="${c#*_}";  c=$((c - 1))
            v="${line:11:7}" #; v="${v//\'/}"
            echo "color$c=$v"
            continue
        fi

        for f in "${fields[@]}"; do
            if [[ "$line" == "$f"* ]]; then
                v="${line#*:}"
                v="${v:2:7}"
                echo "$f=$v"
                break
            fi
        done
    done
}

make_cache() {
    src_name=$1
    local cache_file="$CACHE_DIR/ls.${src_name}.json"
    local json

    if [[ ! -f "$cache_file" ]] || [[ "$(find "$cache_file" -mtime +7)" ]]; then
        # modification time is older then 7 days. pull new data
        json="$(pull_dir_content "$src_name")"
        # save to cache file
        printf '%s' "$json" > "$cache_file"
    else # modification time is newer then 7 days. use cached file
        json="$(cat "$cache_file")"
    fi

    jsons[$src_name]="$json"
}

prepare_cache() {
    mkdir -p "$CACHE_DIR"
    mkdir -p "$BACKUP_DIR"
    local -a src_names=(colors fonts gogh nerd)
    local src_name
    for src_name in "${src_names[@]}"; do
        make_cache "$src_name"
    done
}

install_asset() {
    local url="$1"
    local asset_source="$2"

    local filename filepath dest_filename dest_filepath

    case "$asset_source" in
        "Termux:Styling")
            filename="${url##*/}"
            filepath="$CACHE_DIR/$filename"
            if [[ ! -f "$filepath" ]] || [[ "$(find "$filepath" -mtime +7)" ]]
            then
                # modification time is older then 7 days. pull new file
                echo "Downloading [$url]"
                curl -L -O --output-dir "$CACHE_DIR" "$url"
            fi
            ;;
        "Custom Local")
            filename="${url##*/}"
            filepath="$url"
            ;;
        "Gogh")
            filename="${url##*/}"
            filename="${filename//%20/_}"
            filename="${filename//.yml/.gogh.properties}"
            filepath="$CACHE_DIR/$filename"
            if [[ ! -f "$filepath" ]] || [[ "$(find "$filepath" -mtime +7)" ]]
            then
                # modification time is older then 7 days. pull new file
                echo "Converting [$url]"

                echo "# Auto-converted from: $url" > "$filepath"
                curl -L "$url" | yaml2prop >> "$filepath"
            fi
            # echo "filename=$filename filepath=$filepath" >&2
            # exit 1
            ;;
        "Nerd Fonts")
            filename="${url##*/}"
            filepath="$CACHE_DIR/$filename"
            if [[ ! -f "$filepath" ]] || [[ "$(find "$filepath" -mtime +7)" ]]
            then
                # modification time is older then 7 days. pull new file
                echo "Downloading [$url]"
                curl -L -O --output-dir "$CACHE_DIR" "$url"
            fi

            local nf
            nf="$(
                tar -tf "$filepath" | grep -iE '\.(ttf|otf)$' | fzf --border
                )" || exit $?
            echo "Extracting [$nf]"
            tar -xvf "$filepath" -C "$CACHE_DIR" "$nf"
            filepath="$CACHE_DIR/$nf"
            ;;
    esac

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
    local -a sources=()

    prepare_cache

    category="$(printf '%s\n' "${categories[@]}" | fzf --height 6 --border)" ||
        exit $?
    category="${category,}" # lower case

    # TODO: add more sources. Local dir, Gogh repo (yaml->prop conv.), etc...
    case "$category" in
        colors) sources=("Termux:Styling" "Custom Local" "Gogh") ;;
        fonts)  sources=("Termux:Styling" "Custom Local" "Nerd Fonts") ;;
        *) echo "Unknown asset category '$category'" >&2; exit 1 ;;
    esac

    asset_source="$(printf '%s\n' "${sources[@]}" | fzf --height 7 --border)" ||
        exit $?

    case "$asset_source" in
        "Termux:Styling") disp_name_to_down_url "$category" "ts" ;;
        "Custom Local") get_custom_assets "$category" ;;
        "Gogh") disp_name_to_down_url "$category" "gogh" ;;
        "Nerd Fonts") disp_name_to_down_url "$category" "nerd" ;;
    esac

    if [[ ${#download_urls[@]} -eq 0 ]]; then
        echo "No $category were found for selected source" >&2
        exit 1
    fi

    selected="$(printf '%s\n' "${!download_urls[@]}" | fzf --border)" ||
        exit $?

    install_asset "${download_urls["$selected"]}" "$asset_source"

    termux-reload-settings
}

main "$@"
