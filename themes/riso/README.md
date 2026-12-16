# Riso

![Riso: hand-inked retro windows with beige title bars, square inked buttons and an offset print shadow, under an illustrated carmine toolbar with yellow lettering, on a lavender grid.](../../docs/screenshots/riso.png)

Lofi, hand-inked retro windows: classic Win9x / Mac-style windows drawn as
if for a cel-shaded, risograph-printed illustration. Every window has a
thick navy ink outline that wobbles a little, the way a hand-inked line
does, a flat warm-beige frame and title bar, cel shading laid in halftone
dots, a fine print grain, and a solid offset print shadow down the right
and along the bottom. The title bar is just the title: a small app icon
(two overlapping rings in an inked rounded square), the title in a chunky
rounded face, and three square inked buttons at the right with their own
little print shadow: collapse (`_`), fullscreen (a box) and close (a
brick-red `X`, rightmost). The whole square of each button takes the
click; hover turns its face mint, pressed drops it onto its shadow.
Unfocused windows are a paler print with softer ink.

The frames are SHAPED: the rounded corners and the offset start of the
shadow (top right, bottom left) are cut away, so the wallpaper shows
through there.

The toolbar is illustrated the same way: a red band with halftone shading
and a light dash, a wobbly ink rule and the same print shadow under it,
the mark (the app icon on an inked tile), workspace chips (dark red with
yellow lettering, the current one mustard with ink, a mint dot on occupied
ones), the focused window's title in yellow, and the clock and date in
yellow on an inked plate with a mint sparkle. The wallpaper is a lavender
grid with grain and a scatter of inked doodles (sparkles, rings, plus
signs); it tiles, so it fits any screen.

## The toolbar's red

Carmine by default. For the earthier ocher red, change one line in
`theme.toml`:

    toolbar       = "ocher"      # or "carmine"

Both sets of art are installed (`art/carmine/`, `art/ocher/`).

## Terminal colours

The look is made for pale content panes. The screenshots use xterm with
`-bg '#d6efe4' -fg '#1f2142' -cr '#b4473e'` (mint paper, navy ink, a brick
cursor); any light scheme suits it.

## After, not from

The look is after a lofi, hand-illustrated picture of overlapping retro
windows (shared as a reference): its thick ink outlines, flat pastel fills,
beige title bars with square buttons, offset shadows, grain and its
palette of lavender, mint, beige, navy, brick and mustard. **Nothing was
traced or copied from it**: no pixels, no characters or people, no icons.
Every piece here is an original procedural drawing made by `make-art.py`
(numpy + Pillow): run `python3 make-art.py` in this directory to redraw
`art/`. The menu row of the reference windows (File / Edit / View) is left
out on purpose; the title bar is only the title.

## Font

[Sniglet](https://github.com/google/fonts/tree/main/ofl/sniglet)
ExtraBold by Haley Fiege, Brenda Gallo and Pablo Impallari, under the SIL
Open Font License 1.1 (`fonts/OFL.txt`); bundled through `font_files`.
