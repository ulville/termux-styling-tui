# Termux Styling TUI (tst)

**`tst`** is a tui (terminal user interface) adaptation of
[Termux:Styling](https://github.com/termux/termux-styling) app, written in Bash.
It utilizes `fzf` for UI.

It lets you customize the terminal font and color theme of Termux in Termux
without needing a plugin.

## Installation

There is no installation. tzt is a single file bash script. Just put it
somewhere in your PATH. A common place is `$PREFIX/bin/` or if you've added it
to your PATH `~/.local/bin/`.

If you want easy updates you can clone the repo to somewhere and create a
symlink to the tst in your path. That way you can just pull new changes with
`git pull` to update.

```sh
cd ~/git-repos
git clone https://github.com/ulville/termux-styling-tui.git
ln -s ~/git-repos/termux-styling-tui/tst $PREFIX/bin/tst
```

## How To Use

Just run `tst`. It will show menus to select what to customize (font/colors) and
show a list of assets from a selected source. Select the asset you want to set.

`tst` uses 4 asset sources.

1. **Termux:Styling** uses the same fonts and colorschemes as the Termux:Styling
  application.
2. **Custom Local** uses a local directory. Put your custom assets in
  `~/.local/share/tst/custom/fonts/` or `~/.local/share/tst/custom/colors/`.
3. **Gogh (colorscheme-only)** uses
  [Gogh](https://github.com/Gogh-Co/Gogh/tree/master/themes) themes. It will
  convert yaml files to termux .properties files.
4. **Nerd Fonts (font-only)** uses Nerd Fonts. After you select the font, you
  will be prompted to select the font variant.

Selecting a remote asset will download it, convert/extract and replace
`~/.termux/colors.properties` or `~/.termux/font.ttf` file. Already downloaded
files stay in `~/.cache/tst/` and will not be downloaded again until they are
considered out-of-date (7 days). Your old colors.properties/font.ttf file will
be backed up in `~/.cache/tst/backups/`.
