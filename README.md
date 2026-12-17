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

For now `tst` uses the same fonts and colorschemes as the Termux:Styling
application. Selecting an asset will download it and replace
`~/.termux/colors.properties` or `~/.termux/font.ttf` file. Already downloaded
files stay in `~/.cache/tst/` and will not be downloaded again until they are
considered out-of-date (7 days). Your old colors.properties/font.ttf file will
be backed up in `~/.cache/tst/backups/`.

## Plans

- [ ] Add local directory as a source for custom colorschemes and fonts.
- [ ] Add themes in [Gogh](https://github.com/Gogh-Co/Gogh/tree/master/themes)
  as a color source. It uses yaml but should not be so difficult to convert to
  Termux's .properties format on the fly.
- [ ] Add Nerd-Fonts as a font source.
