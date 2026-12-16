# Lilac

![Lilac: crisp Windows 3.1 / 95 style windows in a dusty lilac-grey, with a dark plum double-line frame, a floating document sheet, a bold title and bevelled square buttons with a dusty-rose close, under a bevelled carmine toolbar with mustard lettering, on a mint-green grid.](../../docs/screenshots/lilac.png)

Crisp Windows 3.1 / 95 style windows in a muted, dusty lilac-grey with a
soft print grain. Every window has the classic double-line frame: a dark
plum outline, a raised lilac-grey frame band (light along its top and left
edges, a mid tone along the bottom and right), and a thin dark inner line
round the title row and the client. The edges are straight and the
corners square.

The title row is the frame's own colour (no gradient), with a faint inset
bevel and a dark rule under it. At its left, free of the frame (a gap of
frame colour between them), floats the document mark: a plain portrait
sheet (2:3) with a dark outline and a thin drop shadow down and to the
right, its top breaking a few pixels over the row's top line. Along the
foot of the row runs a staggered double rule: line A from the sheet, just
above its foot, and line B under it, a little lower than the sheet and
starting a few pixels right of it; both stop just before the buttons and
follow any window width. The title follows in dark plum, in a plain bold
grotesque. At the right are three square buttons with a dark outline and a
raised bevel; their glyphs fill the button to within a few pixels of the
bevel: collapse (a bar across the top), fullscreen (a window outline with
a thick top edge) and close (dusty rose with a dark X corner to corner,
rightmost). The whole
square of each button takes the click; hover lightens it and pressed
inverts its bevel. Unfocused windows are a little greyer and lighter.

The toolbar speaks the same bevel language: a raised carmine panel that
floats one window gap off the top and in from both sides (`margin =
"gap"`), so it is spaced exactly like the windows, outlined in plum on all
four sides with closed, bevelled ends, a light bevel under its top edge and
a dark one over its foot. On it sit the same floating document sheet,
raised workspace buttons (the current one pressed
in, a small bar under occupied ones), the focused title, and the clock and
date in a sunken box, all lettered in mustard yellow. The wallpaper is the
mint sea-green of the reference's panes (#92a8a9) with a pale grey-green
square grid (#b4bfc1; 44 px cells, 2 px lines) and a soft grain; it tiles, so it fits any screen.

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
