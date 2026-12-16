# Crenelate Nocturne

![Crenelate Nocturne: the ornate Crenelate frames by moonlight, violet and midnight-blue iron with red glass, over a moonlit castle seen from a nave.](../../docs/screenshots/crenelate-nocturne.png)

Crenelate Nocturne was first sent as "Bareblood Nocturne", before its
base theme was renamed Crenelate.

Crenelate by moonlight. It has the same ornate, shaped gothic pixel-art
frames, title plate, gem buttons and shaped toolbar as `themes/crenelate/`,
with more depth: shadows that fall to violet and midnight blue, cool
moonlight on the iron, and the blood reds kept as the warm accent.

The lighting and colour were studied from the DS Castlevania games
(*Dawn of Sorrow*, *Portrait of Ruin*, *Order of Ecclesia*): their layered
parallax backgrounds, cool blue-violet ambient shadow against warm reds,
long shade ramps, rim light, moonlit windows and fog in the distance.
**Nothing was copied from them**: no sprites, tiles or backgrounds. Every
pixel here is drawn by `make-art.py`.

## How it is built

`theme.toml` is a few lines. It does `extends = "../crenelate/theme.toml"`,
so every window and toolbar element is Crenelate's, and it overrides only
colour variables (the title, clock, date and workspace labels and the text
shadow). Image paths resolve against this theme's own directory, so the
same element tables pick up this theme's `art/`. The font is Crenelate's
Pirata One, through `font_files = ["../crenelate/fonts/..."]`. Both themes
install side by side.

`make-art.py` imports Crenelate's sprite geometry from
`../crenelate/make-art.py`, so every gable, spire, boss, gem and pendant is
the same shape. It renders that geometry with its own renderer:

* **Cool rim light:** every top/left iron edge gets moonlight (`#9ab4e8` on
  lit iron, `#6f8fd0` on dark), then a second lit step behind it.
* **Deeper shading:** bottom/right edges drop two steps, then one more step
  further in.
* **Night-blue glass:** recesses (the lancet heads, the plates, the
  workspace windows) are glazed in night-blue glass instead of black, with
  a two-step shadow under each lip.
* **Glow:** the red glass and gems bleed a dithered warm glow onto the iron
  and glass round them. Unfocused windows have no glow.
* **Outline:** the 1px outline is blue-black `#07050f`.

## Palette

* iron: `#0d0a1c` `#1a1430` `#2a2350` `#3d3470` `#5a5282` `#7f7ba3`
  `#a9b0d2` `#dfe6fa`
* moonlight rim: `#6f8fd0` `#9ab4e8`
* night glass: `#05040c` `#0c0d24` `#151c42` `#22305e` `#33467a`
* blood (unchanged): `#2a070e` `#5a1019` `#8b1a2a` `#c41e3a` `#f0607a`
* glow: `#7a2348` on iron, `#4a0f2a` on glass
* unfocused: the same ramps dimmed and desaturated, iron `#08070f` …
  `#7c7a98`, with no glow
* text:
  * titles `#dfe6fa` (unfocused `#6f6a8c`)
  * clock `#eef2ff`, date `#9ab4e8`
  * workspaces `#6f6a9a` / `#b9c4ea` / `#ffffff`

## Wallpaper

`art/desktop.png` is drawn at 640x400 and shown 3x (1920x1200) with
`cover` and nearest-neighbour filtering. Its layers, back to front:

1. a banded, dithered night sky with stars
2. a pale moon with a dithered halo, crossed by cloud bars
3. a distant castle in blue, its keep silhouetted on the moon, with a few
   red windows
4. a fog band
5. a nearer violet castle, rim-lit on the side facing the moon
6. more fog
7. the nave you look out of: coursed, bevelled violet masonry, three
   pointed openings with moulded arches, columns, red lancets in the side
   walls, candles with a dithered glow on the sill, and a checkered floor

## Compromises

* There is no compositor, so the "glow" round the glass is ordered
  dithering, not light, and edges stay hard 1-bit SHAPE cuts. The
  wallpaper's parallax is a still picture, with no scrolling.
* With several tiled windows open, most of the wallpaper (the moon
  included) is behind them. It shows between windows and under the
  toolbar's pendants.
* The shapes are Crenelate's own. Only the light and colour change.

## Font

**Pirata One** by Rodrigo Fuenzalida and Nicolas Massi, SIL Open Font
License 1.1. It is bundled with Crenelate (`../crenelate/fonts/OFL.txt`).

## Running

```
./glo55 -c test/config-crenelate-nocturne.toml
# after make install: put theme = "crenelate-nocturne/theme.toml" in your config.toml
```
