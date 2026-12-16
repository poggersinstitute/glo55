# Red Velvet

![Red Velvet: iron title plates with pointed finials and an arch crest, gem buttons and the iron lintel toolbar.](../../docs/screenshots/red-velvet.png)

Red Velvet was first sent as "Bareblood" and renamed when that name moved
to a more ornate theme; this is the plainer, smoother gothic sibling of
Crenelate and the chunky Bareblood.

Gothic ironwork, after a popular 2026 r/unixporn gothic rice (a cathedral
iron frame studded with red gems around the screen). That rice is built
from detailed illustrated art; **none of it was copied or traced here**.
Every ornament in this theme is original and drawn procedurally by
`make-art.py`: plain geometry (pointed arches, finials, studs, faceted
gems, a tracery lattice and a rose window).

## Windows

A 28px iron title plate (`#5a3b41` → `#140b0d`) with a brass rule and a
blood-red underline, a pointed iron finial rising from each corner, a brass
stud at each end and a two-centred pointed-arch crest with a ruby, centred
over the title. The whole top edge (finials and crest included) is cut with
the 1-bit X SHAPE extension, so the silhouette is crisp. A 7px iron border
with a thin crimson line runs round the client. Unfocused windows lose their
colour: grey iron, a grey crest gem and dim `#8a8280` text.

Buttons are 16px faceted cabochons in brass collets: collapse (amethyst),
fullscreen (silver), close (ruby, rightmost). They brighten (brighter collet
too) on hover and darken when pressed. A rolled-up window is just the plate
with its finials and crest (34px).

## Toolbar

A 36px iron lintel with a brass rule and blood-red trim: the clock and date
on a chamfered iron plate (left), the workspaces as chamfered iron plates
(the current one ruby, occupied ones with a bone label and a tiny ruby
lozenge) and the focused title on a plate (right). All text is bone
`#eadfc8` Cinzel.

## Palette

`#050304` `#140b0d` `#221518` `#3a2529` `#5a3b41` (iron) · `#7a0f1c`
`#9a1424` `#b51a2e` (blood) · `#a88a5c` `#c9a96e` (brass) · `#eadfc8`
`#d8ccb4` `#8c7f6c` (bone) · `#6a2c8a` amethyst · `#a9adb8` silver

## Compromises

The inspiration is a hand-illustrated frame round the whole screen (skulls,
roses, a carved face); a tiling WM decorates each window instead, and the
ornament here is deliberately simple original geometry rather than
illustration. It is darker and redder than the grey-silver original, and
there is no compositor: no soft shadows or glow, only baked gradients.

## Font

**Cinzel** (Bold) by Natanael Gama, SIL Open Font License 1.1
(`fonts/OFL.txt`). Cinzel has capitals only, so titles render as small caps.

## Art

`python3 make-art.py` (Pillow) redraws `art/`: the frames, crests, gems,
plates and the 1920x1200 tracery wallpaper (`art/desktop.jpg`, shown with
`cover` and `linear` filtering).

## Running

```
./glo55 -c test/config-red-velvet.toml
# after make install: put theme = "red-velvet/theme.toml" in your config.toml
```
