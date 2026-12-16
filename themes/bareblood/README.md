# Bareblood

![Bareblood: chunky gunmetal frames with a bat wing, quatrefoil bosses, rubies and chrome orb buttons, inside the painted thorn-and-rose screen border, with the tracery top bar and the crest.](../../docs/screenshots/bareblood.png)

Chunky, over-the-top gothic chrome. Very heavy window frames of sculpted
dark silver: a twisted rope roll round the outside, a recessed plate with a
braid of two thorn vines crossing at blood-red rubies and iron bosses, a
bead moulding round the client, a bat wing and a cast quatrefoil boss with
a big ruby at the top corners, thorn vines and smaller bosses at the bottom
ones, a ruby heart in a crown of thorns hanging from the bottom edge, and
three big chrome orbs on a chrome pipe at the top right: collapse (`−`),
fullscreen (`Π`) and close (`†`, rightmost). The title sits in a dark,
recessed well in the top band. Unfocused windows are cold, dim iron with
dark garnets.

The frames are SHAPED: the crowns of thorns over every ruby, the orbs, the
bat wing's claws, the bosses' thorn spikes and the pendant break the
window's outline, and the wallpaper shows between them.

The desktop keeps the screen's own border in view: a thorny iron frame
painted round the wallpaper (rope rolls, a dark plate, braided thorn vines,
roses and ruby bosses, great corner bosses with clusters of roses), with
`[margins]` keeping 64 px clear at the sides and a bottom bar that is only
the crest, so a generous piece of every edge always shows. The top bar is
a shaped iron band: a tracery arcade of pointed lancets between rope rails
with a finial hanging under every column, quatrefoil end caps, a rose
medallion with spread bat wings at the centre, chrome orb workspace
buttons (the active one a glowing ruby, a ruby dot under occupied ones) and
the clock with the date on an iron plate at the right.

## After, not from

The look is after the "BAREBLOOD" gothic rice posted to r/unixporn by
u/_viewport_ (2026): its scale, chunkiness, palette and composition (thick
dark-silver filigree frames, chrome orbs top right, a thorny iron screen
border with roses and red gems, a clock top right). **Nothing was traced or
copied from it**: no pixels, no characters, no faces. Every piece here is
an original procedural drawing, and the crest is our own design (a winged
ruby heart in a crown of thorns, under a cross).

The ornate pixel-art theme first sent under this name is now Crenelate.

## How the art is made

`make-art.py` (with `render.py`; needs numpy and Pillow) draws every piece
as coverage masks at 3x - bands, braids, spirals, thorns, bat wings built
from bones and scalloped membrane panels, quatrefoils, gems, rose petals -
each on its own relief layer, and renders them as metal:

- the layers stack into one height field (distance-field profiles: tubes,
  domes, bevelled plates; a twisted-strand field for the ropes);
- normals light it with a key light from the top left and two fills
  (Lambert), a Blinn-Phong highlight per light and a horizon-banded
  environment reflection, which is what makes it read as polished metal;
- the height field casts shadows (ray-marched towards the key light), a
  cavity term darkens the crevices, and the foot of every layer that sits
  on another gets a dark inner outline;
- gems are deep red glass with a glow on the side away from the light and
  a sharp highlight; chrome has a stronger, sharper reflection;
- the result is box-filtered to 1x and outlined in near-black; overlays
  carry a baked soft shadow that only shows over other frame art (it is
  under the shape threshold, so it never shows over the wallpaper).

Run `python3 make-art.py` here to rebuild `art/` (about 30 s).

## Layout

| piece | size | how it is used |
| --- | --- | --- |
| `side-left` / `side-right` / `bottom` | 44 x 96 / 96 x 44 | tiled along the full side |
| `top` | 96 x 90 | tiled along the top |
| `well` | 200 x 38 | the title well, `slice` (ends kept) |
| `corner-tl` / `corner-tr` | 150 x 150 / 230 x 150 | overlays (the pipe is in `corner-tr`) |
| `corner-bl` / `corner-br` | 110 x 110 | overlays |
| `pendant` | 76 x 54 | the heart, centred on the bottom edge |
| `btn-*` | 36 x 36 | orbs; `-hover` / `-pressed` art is shared |

Insets are 44 / 90 / 44 / 44, of which the outer 10 px (24 px at the top)
is transparent margin for the ornament to break into; `window_gap = 6`.
The top bar is 64 px (52 px of band, 12 px of hanging finials), the crest
bar 96 px.

`art/desktop.png` is a 736 x 736 9-slice, `background_scale = "frame"` with
`background_slice = [240, 240, 240, 240]`: the 240 px corners are copied
1:1 and the 256 px middle repeats along every side and over the centre, so
the border fits any screen without stretching. The middle repeats at
whatever phase the screen size gives, so the centre has no large pattern
(only grain and a red glow that depends on the distance from the edge),
and an iron clamp sits on each corner's inner end to take the joint.

## Notes

- Both bars are pinned to monitor 0 (`monitor = 0`), which is what puts
  two bars on one monitor; other monitors fall back to the top bar alone,
  without the crest bar (the margins still apply).
- Workspace orbs show the workspace's number (`$number`); the names are
  still used everywhere else.
- The clock reads like the rice's: `time_format = "h:mm"`,
  `date_format = "D/M/YY"` in `test/config-bareblood.toml`.

## Licences

- Art, `make-art.py`, `render.py`, `theme.toml`: part of Glo55, same
  licence as the rest of the project.
- `fonts/UnifrakturCook-Bold.ttf`: UnifrakturCook by j. 'mach' wust and
  Peter Wiegel, SIL Open Font License 1.1 (`fonts/OFL.txt`), from
  google/fonts.

## Try it

```
./glo55 -c test/config-bareblood.toml
# after make install: put theme = "bareblood/theme.toml" in your config.toml
```
