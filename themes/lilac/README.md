# Lilac

![Lilac: crisp Windows 3.1 / 95 style windows in a dusty lilac-grey, with a dark plum double-line frame, an icon box, a bold title and bevelled square buttons with a dusty-rose close, under a bevelled carmine toolbar with mustard lettering, on a lavender-violet grid.](../../docs/screenshots/lilac.png)

Crisp Windows 3.1 / 95 style windows in a muted, dusty lilac-grey with a
soft print grain. Every window has the classic double-line frame: a dark
plum outline, a raised lilac-grey frame band (light along its top and left
edges, a mid tone along the bottom and right), and a thin dark inner line
round the title row and the client. The edges are straight and the
corners square.

The title row is the frame's own colour (no gradient), with a faint inset
bevel and a dark rule under it. At its left is a square icon box, sunk in
with its own bevel and closed by a dark line, holding a document glyph: a
lilac rounded sheet with two slate-teal discs on opposite corners. The
title follows in dark plum, in a plain bold grotesque. At the right are
three square buttons with a dark outline and a raised bevel: collapse (a
thick bar near the top), fullscreen (a little window with a thick top
edge) and close (dusty rose with a thin dark X, rightmost). The whole
square of each button takes the click; hover lightens it and pressed
inverts its bevel. Unfocused windows are a little greyer and lighter.

The toolbar speaks the same bevel language: a carmine bar with a light
top edge, a dark bevel and a plum rule along its foot, the document mark
in a raised lilac box, raised workspace buttons (the current one pressed
in, a small bar under occupied ones), the focused title, and the clock and
date in a sunken box, all lettered in mustard yellow. The wallpaper is a
lavender-violet with a greyish-lavender square grid (44 px cells, 2 px
lines) and a soft grain; it tiles, so it fits any screen.

## The toolbar's red

Carmine by default. For ocher, change one line in `theme.toml`:

    toolbar       = "ocher"      # or "carmine"

Both sets of art are installed (`art/carmine/`, `art/ocher/`).

## Terminal colours

The content panes of the look are a muted mint. The screenshots use xterm
with `-bg '#92a8a9' -fg '#1c0f1a'` (mint, dark plum text).

## After, not from

The look follows a lofi illustrated picture of retro windows (shared as a
reference): its Win 3.1 / 95 window bars and their colours, sampled and
rebuilt here. **Nothing was traced or copied from it**: no pixels, no
characters or people. Every piece is an original drawing made by
`make-art.py` (numpy + Pillow): run `python3 make-art.py` in this
directory to redraw `art/`. The menu row of the reference windows
(File / Edit / View) is left out on purpose; the title bar is only the
title.

## Font

[Arimo](https://github.com/googlefonts/arimo) Bold, by the Arimo Project
Authors, under the SIL Open Font License 1.1 (`fonts/OFL.txt`). The file
is the Bold (wght 700) instance of the variable font from Google Fonts,
made with fontTools' instancer; bundled through `font_files`.
