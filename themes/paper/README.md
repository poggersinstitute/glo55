# Paper

![Paper: an ink title bar on the focused window, paper bars elsewhere, numeral workspaces.](../../docs/screenshots/paper.png)

Monochrome e-ink typography, after the 2026 r/unixporn e-ink "writing
machine" rices (black-on-paper desktops with serif type and almost no
chrome). Nothing was copied; this theme is almost all type.

## Windows

No images at all: the frame is solid elements and text. A 2px border and a
22px title bar. On the focused window the bar is an ink block (`#1a1a1a`)
with the title in paper-coloured IBM Plex Serif Italic. On unfocused windows
the bar is paper (`#f4f1ea`) with a grey `#6b6b6b` title, a `#cfc9bc` rule
and a `#a8a294` border.

The buttons are glyphs in IBM Plex Mono: − (collapse), ↗ (fullscreen) and
× (close, rightmost). On hover each one inverts into a small paper or ink
block, and it turns grey when pressed. A rolled-up window is just the bar
(24px).

## Toolbar

A 24px strip of paper with an ink rule underneath. The workspaces are
numerals: grey when empty, ink when occupied (with an ink underline), and an
inverted ink block for the current one. The focused title is in italics in
the middle, with the italic date and the monospace time on the right.

## Palette

`#f4f1ea` paper · `#1a1a1a` ink · `#6b6b6b` grey · `#a8a294` `#cfc9bc`
`#e2ddd1` (rules, hover) · `#d9a7a0` (the wallpaper's margin rule)

## Compromises

Real e-ink rices often hide the bar entirely or use a custom panel; this
keeps a full toolbar and a title bar because Glo55 is a tiling WM with
mouse buttons. The paper grain is only in the wallpaper: the toolbar and
frames are flat paper colour, because a tiled texture would stretch with
`slice`.

## Fonts

**IBM Plex Serif** (Italic) and **IBM Plex Mono** (Regular) by Mike Abbink
and Bold Monday for IBM, SIL Open Font License 1.1 (`fonts/OFL.txt`, the
same licence text for both).

## Art

`python3 make-art.py` (Pillow) redraws `art/desktop.jpg`: a 1920x1200 sheet
of paper with fibre grain, faint ruled lines, a margin rule and a colophon
set in the bundled Plex fonts (shown with `cover` and `linear` filtering).

## Running

```
./glo55 -c test/config-paper.toml
# after make install: put theme = "paper/theme.toml" in your config.toml
```
