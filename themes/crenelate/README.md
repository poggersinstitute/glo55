# Crenelate

![Crenelate: shaped gothic pixel-art frames with spires, a rose-window crest and gem buttons, and the shaped iron toolbar.](../../docs/screenshots/crenelate.png)

Crenelate was first sent as "Bareblood"; that name now belongs to the
chunky gunmetal Bareblood theme.

Ornate gothic pixel art, after the "BAREBLOOD" rice on r/unixporn (2026):
a grey-silver iron cathedral frame with spires, tracery and blood-red gems,
drawn like a Castlevania castle. That rice is hand-illustrated; **none of
its art was copied or traced here**. Every sprite in this theme is original
and drawn by `make-art.py`. (The smoother theme first sent under this name
is now `themes/red-velvet/`.)

## How it is drawn

The sprites are built at a low native resolution as grids of
(material, tone) cells: iron, a dark recess, blood-red glass and a forced
outline. A small renderer then does what a sprite artist does by hand:

* a 1px `#0e0a0c` outline round every silhouette,
* a rim light on top/left edges and a shade on bottom/right ones,
* a lip over every recess and a shadow cast into it,
* ordered 4x4 (Bayer) dithering, kept to the glass and the wallpaper's
  gradients. The iron uses whole tones only, so it never turns to noise.

Everything is then scaled up 2x with nearest neighbour (the wallpaper 3x),
so every native pixel is a crisp block. Right-hand pieces mirror the
geometry, not the pixels, so the light stays top-left.

## Windows

The whole window is framed, with four corner pieces and four tiled edges
(a 9-slice laid out by hand, because the edges repeat ornament instead of
stretching it):

* **Top (60px):** a parapet of crocketed gables, each pierced with a
  lozenge round a ruby, with a slender pinnacle at every seam. It sits on a
  moulded beam whose frieze is a blind arcade of lancets glazed with red
  glass.
* **Top corners:** a tall crocketed spire over each corner pillar, with a
  slit of red glass, and a square boss holding a ruby rose.
* **Crest:** a steep gable with a rose window, a finial cross and a
  pinnacle at each foot, centred over the title.
* **Sides (16px):** round iron shafts set with red lancets, banded with
  rings, with crocket leaves on the outer edge.
* **Bottom (24px):** a beam of quatrefoil ruby bosses, with a pendant gablet
  and a blood drop under every bay. Each bottom corner is a plinth with an
  inverted, ruby-tipped pinnacle.

`shaped = true` cuts the window with the 1-bit X SHAPE mask, so the spires,
finials, pendants and the pierced tracery break the outline and the
wallpaper shows between them.

**Title plate:** an iron plate with ogee-pointed ends and a ruby at each
end. Its plain middle stretches; the title is bone `#c9c6d0` Pirata One.

**Buttons:** 22px iron rings with four studs round a faceted gem:
* collapse is a garnet with a `v`,
* fullscreen is silver with a `+`,
* close is a ruby with an `x` (rightmost).

They lift a tone on hover and drop one when pressed.

**Unfocused windows** keep the same ironwork, gone cold: darker, flatter
iron and wine-grey gems.

**A rolled-up window** keeps its parapet, spires, crest, plate and buttons
(60px).

## Toolbar

A 52px iron beam, itself shaped (`shaped = true` on `[[toolbars]]`, see
the top-level README). It has:

* an arcade frieze of red lancets,
* a pierced pendant gablet with a blood drop hanging from every bay, free
  over the wallpaper,
* a bossed end cap with a long pendant spire at each end,
* the clock and date on an ogee plate (left) and the focused title on
  another (right).

The workspaces are pointed-arch windows with a pierced trefoil:
* dark glass when idle,
* lighter on hover,
* dithered blood-red stained glass for the current one.

An occupied workspace gets a small ruby.

## Palette

The brief's colours carry the design: `#2e2126` `#3e3640` `#5b525f`
`#a6a6ab` `#c9c6d0` (iron) and `#8b1a2a` `#c41e3a` (blood).

They are extended into full ramps:
* iron: `#141014` … `#7f7885` … `#eeedf3`
* blood: `#2a070e` `#5a1019` … `#f0607a`
* outline: `#0e0a0c`

## Wallpaper

`art/desktop.png` is a cathedral nave at night, drawn at 640x400 and shown
3x (1920x1200) with `cover` and the default `nearest` filter. It has:
* a rose window of red glass with foiled tracery,
* tall lead-lined lancets between iron columns,
* a candle row and a checkered floor,
* a dithered vignette.

## Compromises

* The inspiration frames the whole screen with one illustration (vines,
  roses, a carved face). A tiling WM decorates each window instead, so
  this is a repeating, tileable architecture of parapets, pillars and
  bosses. There are no figurative pieces (skulls, faces, roses), which
  would not tile.
* The look is pixel art at 2x rather than painted detail.
* Gaps between pendants show the wallpaper through the SHAPE mask, but
  edges are hard 1-bit: no compositor, so no soft shadow or glow.
* The shaped toolbar needs the engine's `shaped = true` on `[[toolbars]]`
  (added with this theme). An engine without it draws the same toolbar as a
  solid rectangle.

## Font

**Pirata One** by Rodrigo Fuenzalida and Nicolas Massi, SIL Open Font
License 1.1 (`fonts/OFL.txt`).

## Art

`python3 make-art.py` (Pillow) redraws `art/`: the frame pieces (focused
and unfocused), the crest, plate, gems with hover and pressed art, the
toolbar band, caps, plate and workspace windows, and the wallpaper.

## Running

```
./glo55 -c test/config-crenelate.toml
# after make install: put theme = "crenelate/theme.toml" in your config.toml
```
