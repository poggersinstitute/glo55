# Sekai Pop

![Sekai Pop: rounded pastel windows with plum outlines and sticker chips, and the bottom bar of chips.](../../docs/screenshots/sekai-pop.png)

Pastel sticker chrome, after the 2026 r/unixporn anime "sekai" rices (pink
and ice-blue widget cards with thick dark outlines, pixel hearts, clovers and
sparkles round an anime wallpaper). No character art or widget art was
used; everything is drawn by `make-art.py`, and the wallpaper is plain
geometry.

## Windows

Rounded 12px corners (cut with the 1-bit X SHAPE extension) and a 3px plum
`#4a3a5c` outline round a white card. A 27px pink `#fbd3e5` title band
carries a pixel-art heart and the title in plum Fredoka SemiBold, with a
plum rule under it. Unfocused windows turn ice blue: an `#e5ecf0` band, a
`#9cb5c8` outline, grey text and a grey heart.

The buttons are 18px round sticker chips with a shine: collapse (mint
`#a8e6cf`), fullscreen (sky `#adcfdd`) and close (pink `#f5a3c7`,
rightmost). They lighten on hover and turn plum with a white glyph when
pressed. A rolled-up window is a 32px rounded pink pill.

## Toolbar

A 36px bar along the **bottom**, pastel pink under a plum top edge. It
holds a pixel heart, the workspace chips (white, the current one pink,
occupied ones with a mint dot), the focused title in a white chip and the
clock and date in a plum bubble.

## Palette

`#4a3a5c` plum · `#f5a3c7` `#fbd3e5` pink · `#a8e6cf` mint · `#adcfdd`
`#9cb5c8` `#68949e` sky / slate · `#e5ecf0` ice · `#ffffff`

## Compromises

The inspiration is mostly floating widgets (weather, calendar, to-do) over
an anime illustration. Glo55 decorates windows and bars and does not draw
widgets, so the look lives in the frames and the bar. The wallpaper is an
original pattern, not character art. No compositor, so corners are hard and
there are no drop shadows.

## Font

**Fredoka** (SemiBold) by Milena Brandão and the Fredoka Project Authors,
SIL Open Font License 1.1 (`fonts/OFL.txt`).

## Art

`python3 make-art.py` (Pillow) redraws `art/`: frames, hearts, chips, the
bar and the 1920x1200 pastel wallpaper (`art/desktop.jpg`, shown with
`cover` and `linear` filtering).

## Running

```
./glo55 -c test/config-sekai-pop.toml
# after make install: put theme = "sekai-pop/theme.toml" in your config.toml
```
