# Moss

![Moss: rounded Everforest panels with a sage outline, dot buttons and a toolbar of pills.](../../docs/screenshots/moss.png)

Soft Everforest-toned chrome, after the popular 2026 r/unixporn Everforest
rices ("evergreen" desktops in the Everforest palette with rounded panels and
pill bars). Nothing was copied; the art is drawn by `make-art.py`.

## Windows

Rounded 10px corners (cut with the 1-bit X SHAPE extension, so they are
crisp), a 26px title bar in `#343f44`, a thin `#475258` rule under it and a
4px `#2d353b` body round the client. The focused window carries a 2px sage
`#a7c080` outline and `#d3c6aa` title text; unfocused windows get a 1px
`#475258` ring and grey `#859289` text.

The buttons are 12px dots: collapse (yellow `#dbbc7f`), fullscreen (green
`#a7c080`) and close (red `#e67e80`, rightmost). On hover each shows its
glyph, and it darkens when pressed. Unfocused windows show grey dots. A
rolled-up window is a 28px rounded pill.

## Toolbar

A 34px `#232a2e` strip of anti-aliased pills: the clock (green) and date on
the left; the workspaces (the current one a green pill with dark text,
occupied ones with a green dot); and the focused title on the right. All
text is JetBrains Mono Bold.

## Palette (Everforest dark)

`#232a2e` `#2d353b` `#343f44` `#3d484d` `#475258` (backgrounds) ·
`#d3c6aa` fg · `#859289` grey · `#a7c080` green · `#83c092` aqua ·
`#7fbbb3` blue · `#dbbc7f` yellow · `#e67e80` red

## Compromises

No compositor, so there are no soft shadows, gaps showing blur, or
anti-aliased window corners; the corners are hard 1-bit cuts. The bar is one
full-width strip with pills on it, not floating pills over the wallpaper,
because toolbars are opaque windows.

## Font

**JetBrains Mono** (Bold) by JetBrains, SIL Open Font License 1.1
(`fonts/OFL.txt`).

## Art

`python3 make-art.py` (Pillow) redraws `art/`: frames, dots, pills and the
1920x1200 misty pine-forest wallpaper (`art/desktop.jpg`, shown with
`cover` and `linear` filtering).

## Running

```
./glo55 -c test/config-moss.toml
# after make install: put theme = "moss/theme.toml" in your config.toml
```
