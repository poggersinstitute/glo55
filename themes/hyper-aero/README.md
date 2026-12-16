# Hyper Aero

![Hyper Aero: glossy sky-blue title bars with orb buttons and the glass toolbar.](../../docs/screenshots/hyper-aero.png)

Glossy Y2K / Frutiger Aero chrome, after the r/unixporn post
"[Hyprland] My first rice: a mix between Y2K and Frutiger Aero" (u/Jp20061,
Oct 2026, ~2.2k upvotes): sky-blue glass, white capsules, bubbles and grass.
Nothing was copied from it; every pixel here is drawn by `make-art.py`.

## Windows

A 30px glass title bar with rounded top corners (9px, cut with the 1-bit X
SHAPE extension, so the edge is crisp rather than anti-aliased), a sheen line
under it and a 5px aqua body around the client with a thin dark-blue line.
The gloss is a hard split gradient (`#f7fbff` → `#cfe6f8` | `#8fc3ec` →
`#5da4dc`); unfocused windows go silver (`#fbfcfd` → `#b9c4cf`) with slate
text. Title text is white Nunito ExtraBold with a 1px `#1f4f9a` drop.

Buttons are 18px glossy orbs: collapse (blue), fullscreen (green), close
(red, rightmost). They brighten on hover and darken when pressed; unfocused
windows show grey orbs. A rolled-up window is a 30px rounded glass pill.

## Toolbar

A 34px pale glass strip across the top: the clock and date in a glossy blue
capsule on the left, the workspaces as white capsules (the current one blue,
an occupied one with a green bead and blue label), and the focused window's
title in a glass capsule on the right.

## Palette

`#1d58b0` `#2761b6` `#5da4dc` `#8fc3ec` `#cfe6f8` `#f7fbff` (glass) ·
`#b9c4cf` `#8a96a3` `#4a5560` (idle) · `#2fae5e` `#e0453a` (orbs) ·
`#5cc04a` (grass)

## Compromises

No compositor: no blur, no real translucency and no soft shadows. The glass
is opaque gradient art, rounded corners are hard-edged, and the toolbar is an
opaque window, so its capsules sit on a painted glass strip rather than on
the wallpaper.

## Font

**Nunito** (ExtraBold, Bold) by Vernon Adams, Cyreal and Jacques Le Bailly,
SIL Open Font License 1.1 (`fonts/OFL.txt`).

## Art

`python3 make-art.py` (Pillow) redraws `art/`: the frames, orbs, capsules
and the 1920x1200 wallpaper (`art/desktop.jpg`, shown with `cover` and
`linear` filtering).

## Running

```
./glo55 -c test/config-hyper-aero.toml
# after make install: put theme = "hyper-aero/theme.toml" in your config.toml
```
