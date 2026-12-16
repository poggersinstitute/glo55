# Marigold

![Marigold: flat mint, khaki and marigold browser-tab chrome on a flat geometric landscape.](../../docs/screenshots/marigold.png)

Flat browser chrome. The colours are sampled pixel by pixel from the flat
mint / khaki / marigold Chrome-style browser in the 2026 r/unixporn
"cassette futurism" KDE rice. Flat fills only: no gradients, no bevels and
no shadows anywhere, the wallpaper included.

## Windows

Each window looks like a browser's tab strip:

- a 3px marigold `#f3b562` border all round;
- a 27px mint `#8cbeb2` strip;
- the title (Roboto Medium, `#3e3a30`) in a khaki `#cab982` tab with
  rounded top corners and a teal favicon dot;
- a 4px marigold band under the strip, meeting the tab.

Unfocused windows drop the tab, so the title sits on the strip in
`#72807e`, as an inactive tab's label would. Their border and band turn a
muted `#d9bf93`.

The buttons are flat grey (`#6f7978`) KDE-style icons: chevron down
(collapse), chevron up (fullscreen) and × (close, rightmost). On hover
each sits on a flat pale disc (rose for close), and it turns solid with a
white icon when pressed. A rolled-up window is just the strip and band
(34px).

## Toolbar

A 30px mint tab strip with a 3px marigold band. The workspaces are tabs
(the current one khaki, occupied ones with a marigold dot, hover a lighter
mint), the focused title sits in plum `#44383e` in the middle, and the date
and time sit in a cream `#f0e8bd` address-bar pill on the right, in the
browser's bookmark-text colour `#655152`.

## Palette (sampled)

`#8cbeb2` tab strip · `#cab982` active tab · `#f3b562` toolbar · `#daa358`
seam · `#f0e8bd` `#e2dbb4` address field · `#72807e` inactive tab text ·
`#6f7978` window controls · `#655152` bookmark text · `#ba7f78` panel rose
· `#3f9b9b` teal · `#44383e` plum

## Compromises

A browser's tab strip has many tabs; a window has one title, so the khaki
tab is a fixed 240px and only the focused window shows it. The rice's
browser is a single app's chrome; here it becomes every window's frame.
The idle icons sit on discs of the exact strip colour so the whole button
is clickable (Glo55 hit-tests image buttons on their opaque pixels).

## Font

**Roboto** (Medium, Regular) by Christian Robertson for Google, SIL Open
Font License 1.1 (`fonts/OFL.txt`).

## Art

`python3 make-art.py` (Pillow) redraws `art/`: the tabs, icons, pill and
the 1920x1200 flat landscape (`art/desktop.png`, shown with `cover` and
`linear` filtering).

## Running

```
./glo55 -c test/config-marigold.toml
# after make install: put theme = "marigold/theme.toml" in your config.toml
```
