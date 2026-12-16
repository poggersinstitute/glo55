# Cassette Deck

![Cassette Deck: brushed-aluminium tape-deck windows with rosewood cheeks and transport keys, on whitewashed brick.](../../docs/screenshots/cassette-deck.png)

Every window is a tape deck, after the r/unixporn "early 2000s XFCE" rice
(2026) whose windows are silver hi-fi decks on a white brick wall. Nothing
was copied from it; the art is drawn by `make-art.py`.

## Windows

A 26px brushed-aluminium head (`#e2e3e3` → `#c2c5c7` with baked horizontal
streaks) with the title in Share Tech Mono, engraved with a 1px white drop.
On the right are three transport keys, each a steel key cap under its symbol
printed on the faceplate: rewind (collapse), fast-forward (fullscreen) and
stop (close, rightmost). They lighten on hover and sink 1px when pressed.

Each side is a rosewood cheek with a chrome rail inside it, and a recessed
black line runs round the client. The 24px aluminium foot carries a headphone
jack, a record LED (lit red on the focused window), a tape counter that
shows the time, and two knobs. Unfocused decks are duller aluminium with
desaturated wood, grey symbols and a dark LED. A rolled-up window is just the
head (26px). Frames are square and unshaped, as on real hardware.

## Toolbar

A 24px aluminium rail: black numbered keys for the workspaces (the current
one sunk with a red LED and red number, occupied ones with a green dot), the
focused title engraved in the middle, the date, and a green-on-black LCD
clock on the right.

## Palette

`#e2e3e3` `#cccdcd` `#bcbfc1` `#a4a6a8` (aluminium) · `#5a2a29` `#2e1413`
(rosewood) · `#141210` (recess) · `#ff5a44` (LED) · `#3dbb6a` (LCD) ·
`#2a2c2e` (ink)

## Compromises

The inspiration floats small decks on an empty wall; here they tile, so the
wall mostly shows round the edges, and the side cheeks cost 14px each side.
The rice's decks are mock-ups with dead controls; here the keys are the real
collapse / fullscreen / close buttons and the counter is a live clock, but
the jack and knobs are decoration. No compositor, so no drop shadows.

## Font

**Share Tech Mono** by Carrois Type Design (Ralph du Carrois), SIL Open Font
License 1.1 (`fonts/OFL.txt`).

## Art

`python3 make-art.py` (Pillow) redraws `art/`: frames, keys, the foot
hardware, the toolbar keys and LCD, and the 1920x1200 brick wallpaper
(`art/desktop.jpg`, shown with `cover` and `linear` filtering).

## Running

```
./glo55 -c test/config-cassette-deck.toml
# after make install: put theme = "cassette-deck/theme.toml" in your config.toml
```
