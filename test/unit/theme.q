# unit/theme.q - glo55's theme_test.v (31 tests) ported: theme parsing,
# variable replacement, state overrides, element positioning and extends.
# Themes written as text go to files under $UNIT_TMP; the bundled themes are
# read from $UNIT_ROOT/themes. No X needed.
# Each check is named after the V test it comes from. Prints "ok N checks".

var (rect, make-rect, insets, contains, join-path, in-list, split): use ('./base')
var x: use ('./x11')
var th: use ('./theme')
var p: use ('./paint')
var l: use ('./layout')

var checks: 0, failures: 0
var test-name: ""
var test: [name: string. test-name: name]
var fail: [msg: string.
  /extern/warn ("FAIL $(test-name): $(msg)")
  failures++
]
var eq: [what: string, got: number, want: number.
  checks++
  if (got != want) [fail ("$(what): got $(got), want $(want)")]
]
var eqf: [what: string, got: decimal, want: decimal.
  checks++
  if (got != want) [fail ("$(what): got $(got), want $(want)")]
]
var eqs: [what: string, got: string, want: string.
  checks++
  if (got != want) [fail ("$(what): got \"$(got)\", want \"$(want)\"")]
]
var yes: [what: string, ok: flag.
  checks++
  if (not ok) [fail (what)]
]
var eq-rect: [what: string, got: rect, want: rect.
  checks++
  if (not got/same (want)) [fail ("$(what): got $(got/text ()), want $(want/text ())")]
]
var eq-ints: [what: string, got: list (number), want: list (number).
  checks++
  var ok: got/length = want/length, i: 0
  while (ok and i < got/length) [
    if (got/$i != want/$i) [ok: false]
    i++
  ]
  if (not ok) [
    var g: list (string) (), w: list (string) ()
    got/each [n. g/push ("$(n)")]
    want/each [n. w/push ("$(n)")]
    fail ("$(what): got [$(g/join (", "))], want [$(w/join (", "))]")
  ]
]
var eq-strs: [what: string, got: list (string), want: list (string).
  checks++
  var ok: got/length = want/length, i: 0
  while (ok and i < got/length) [
    if (got/$i != want/$i) [ok: false]
    i++
  ]
  if (not ok) [fail ("$(what): got [$(got/join (", "))], want [$(want/join (", "))]")]
]
var nums: [ns: list (number).
  var out: list (number) ()
  ns/each [n. out/push (n)]
  out
]
var strs: [ss: list (string).
  var out: list (string) ()
  ss/each [n. out/push (n)]
  out
]

var tmp: x/libc/getenv ("UNIT_TMP")
var root: x/libc/getenv ("UNIT_ROOT")
var exists: [path: string. x/libc/access (path, 0) = 0]
var write-text: [path: string, text: string.
  var b: bytes (), i: 0
  while (i < text/length) [
    b ++ u8 (text/byte-at (i))
    i++
  ]
  /extern/write (path, b)
]
var files: 0
# parse_theme_into: a theme written to a file of its own, then loaded.
var parse-theme: [text: string.
  files++
  var path: "$(tmp)/theme-$(files).toml"
  write-text (path, text)
  th/load-theme (path)
]
# A theme that must be refused.
var refused: [what: string, text: string, want: string.
  parse-theme (text)
  checks++
  if (th/problem = "") [fail ("$(what): parsed but should not have")]
  else if (want != "" and not contains (th/problem, want)) [fail ("$(what): refused with \"$(th/problem)\", want \"$(want)\"")]
]
var empty-section: [. parse-theme ("[[windows]]\n")/windows/0]
var section-for: [mon: number, h: number.
  var s: empty-section ()
  s/monitor: mon
  s/height: h
  s
]
var loaded: [path: string.
  var t: th/load-theme (path)
  if (th/problem != "") [fail ("cannot load $(path): $(th/problem)")]
  t
]

var vars-of: [pairs: list (string).
  var v: th/new-vars (), i: 0
  while (i < pairs/length) [
    v/put (pairs/$i, pairs/$(i + 1))
    i: i + 2
  ]
  v
]
var no-states: [. list (string) ()]

test ("substitute_replaces_known_vars")
var vars: vars-of (*["primary_color", "#112233", "primary", "WRONG", "x", "1"])
eqs ("primary_color", th/substitute ("\$primary_color", vars), "#112233")
eqs ("in text", th/substitute ("a \$x b", vars), "a 1 b")
eqs ("twice", th/substitute ("\$x\$x", vars), "11")

test ("substitute_is_greedy_and_leaves_unknowns")
vars: vars-of (*["primary", "P"])
# longest identifier wins: $primary_color is unknown, so left as-is
eqs ("greedy", th/substitute ("\$primary_color", vars), "\$primary_color")
eqs ("bang", th/substitute ("\$primary!", vars), "P!")
eqs ("unknown", th/substitute ("\$unknown \$title", vars), "\$unknown \$title")
eqs ("none", th/substitute ("no vars", vars), "no vars")
eqs ("lone dollar", th/substitute ("cost: \$", vars), "cost: \$")

test ("resolve_vars_state_overrides_priority_and_runtime")
var sec: parse-theme ("[[windows]]\n")/windows/0
var var-focused: "focused", var-hover: "hover"
sec/states/$(var-focused): vars-of (*["primary_color", "#ffd700"])
sec/states/$(var-hover): vars-of (*["primary_color", "#add8e6"])
var globals: vars-of (*["primary_color", "#87ceeb", "text_color", "#ffffff"])
var plain: sec/resolve-vars (globals, no-states (), th/new-vars ())
eqs ("plain", plain/get ("primary_color"), "#87ceeb")
var foc: sec/resolve-vars (globals, strs (*["focused"]), th/new-vars ())
eqs ("focused", foc/get ("primary_color"), "#ffd700")
eqs ("inherited from [vars]", foc/get ("text_color"), "#ffffff")
# when several states are active the later one in focused<hover<clicked<collapsed wins
var both: sec/resolve-vars (globals, strs (*["hover", "focused"]), th/new-vars ())
eqs ("hover over focused", both/get ("primary_color"), "#add8e6")
# runtime variables always win and are merged in
var rt: sec/resolve-vars (globals, no-states (), vars-of (*["title", "hello"]))
eqs ("runtime", rt/get ("title"), "hello")

test ("vars_can_reference_other_vars")
sec: parse-theme ("[[windows]]\n")/windows/0
globals: vars-of (*["base", "#102030", "bar", "\$base"])
var v: sec/resolve-vars (globals, no-states (), th/new-vars ())
eqs ("bar", v/get ("bar"), "#102030")

var er: [edge: number, offset: number, ratio: decimal. th/edge-ref (edge: edge, offset: offset, ratio: ratio)]
var mk-area: [left: th/edge-ref, top: th/edge-ref, right: th/edge-ref, bottom: th/edge-ref.
  th/area (left: left, top: top, right: right, bottom: bottom)
]
var edge-l: 0, edge-t: 1, edge-r: 2, edge-b: 3

test ("theme_area_resolution")
var bx: make-rect (0, 0, 200, 100)
# full-area background
var full: mk-area (er (edge-l, 0, 0.0), er (edge-t, 0, 0.0), er (edge-r, 0, 0.0), er (edge-b, 0, 0.0))
eq-rect ("full", full/resolve (bx), make-rect (0, 0, 200, 100))
# 2px strip along the top (spec's border_top: bottom = top edge + 2)
var top: mk-area (er (edge-l, 0, 0.0), er (edge-t, 0, 0.0), er (edge-r, 0, 0.0), er (edge-t, 2, 0.0))
eq-rect ("top strip", top/resolve (bx), make-rect (0, 0, 200, 2))
# negative offsets move inwards from right/bottom (spec's clock: right -100 .. -10)
var clock: mk-area (er (edge-r, -100, 0.0), er (edge-t, 4, 0.0), er (edge-r, -10, 0.0), er (edge-b, -4, 0.0))
eq-rect ("clock", clock/resolve (bx), make-rect (100, 4, 90, 92))
# inverted rectangles collapse to zero size instead of wrapping around
var bad: mk-area (er (edge-l, 50, 0.0), er (edge-t, 0, 0.0), er (edge-l, 10, 0.0), er (edge-b, 0, 0.0))
eq ("inverted", bad/resolve (bx)/width, 0)

var sample-theme: "
[vars]
primary_color = \"#87ceeb\"
text_color = \"#ffffff\"

[[windows]]
border_width = 3
window_gap = 6

[windows.focused]
primary_color = \"#ffd700\"

[windows.hover]
primary_color = \"#add8e6\"

[windows.background]
type = \"solid\"
left = { edge = \"left\", offset = 0 }
top = { edge = \"top\", offset = 0 }
right = { edge = \"right\", offset = 0 }
bottom = { edge = \"bottom\", offset = 0 }
fore = \"\$primary_color\"
back = \"#000000\"

[windows.border_top]
type = \"gradient\"
bottom = { edge = \"top\", offset = 2 }
fore = \"\$primary_color\"
back = \"#4682b4\"
direction = 90

[[toolbars]]
height = 30

[toolbars.title]
type = \"text\"
content = \"\$title\"
font = \"monospace\"
size = 11
fore = \"\$text_color\"
align = \"center\"

[[toolbars]]
monitor = 3
height = 20
"

test ("load_theme")
var tt: parse-theme (sample-theme)
eqs ("problem", th/problem, "")
eqs ("primary_color", tt/vars/get ("primary_color"), "#87ceeb")
eq ("windows", tt/windows/length, 1)
var w: tt/windows/0
yes ("border 3, gap 6", w/border-width = 3 and w/window-gap = 6)
eq ("elements", w/elements/length, 2)
# element order follows the file (background is drawn first)
eqs ("element 0", w/elements/0/name, "background")
eqs ("element 0 fore", w/elements/0/fore, "\$primary_color")
eqs ("element 1", w/elements/1/name, "border_top")
yes ("gradient 90", w/elements/1/kind = 1 and w/elements/1/direction = 90)
# state tables are NOT elements
eqs ("focused state", w/states/$(var-focused)/get ("primary_color"), "#ffd700")
eqs ("hover state", w/states/$(var-hover)/get ("primary_color"), "#add8e6")
# toolbars
eq ("toolbars", tt/toolbars/length, 2)
eq ("toolbar height", tt/toolbars/0/height, 30)
eq ("title is text", tt/toolbars/0/elements/0/kind, 4)
eqs ("title align", tt/toolbars/0/elements/0/align, "center")
eq ("toolbar monitor", tt/toolbars/1/monitor, 3)

# theme_get_fonts: the fonts the text elements name, in each section's
# default state (what open-theme-fonts in glo55.q opens).
var theme-fonts: [t: *th/theme.
  var out: list (string) ()
  var add-in: [s: *th/section.
    var sv: s/resolve-vars (t/vars, no-states (), th/new-vars ())
    s/elements/each [e.
      if (e/kind = 4) [
        var ptn: th/font-pattern (th/substitute (e/font, sv), e/size)
        if (not in-list (out, ptn)) [out/push (ptn)]
      ]
    ]
    if (s/has-buttons) [
      s/buttons/elements/each [e.
        if (e/kind = 4) [
          var ptn: th/font-pattern (th/substitute (e/font, sv), e/size)
          if (not in-list (out, ptn)) [out/push (ptn)]
        ]
      ]
    ]
  ]
  t/windows/each [s. add-in (s)]
  t/toolbars/each [s. add-in (s)]
  out
]

test ("theme_fonts_are_collected")
tt: parse-theme (sample-theme)
eq-strs ("fonts", theme-fonts (tt), strs (*["monospace:pixelsize=11"]))

test ("theme_validation")
refused ("a theme without [[windows]] must be rejected", "[vars]\na = \"b\"", "")
refused ("unknown element type must be rejected", "[[windows]]\n[windows.x]\ntype = \"bogus\"", "")
refused ("element without type must be rejected", "[[windows]]\n[windows.x]\nleft = { edge = \"left\" }", "")

test ("pick_section_by_monitor")
var a: empty-section ()
var b: empty-section ()
var c: empty-section ()
b/monitor: -1
c/monitor: 5
var secs: list (*th/section) ()
secs/push (a)
secs/push (b)
secs/push (c)
eq ("monitor 0", th/pick-section (secs, 0), 0)
eq ("by position", th/pick-section (secs, 1), 1)
eq ("entry 2 is pinned to monitor 5, so default", th/pick-section (secs, 2), 0)
eq ("explicit monitor wins", th/pick-section (secs, 5), 2)
eq ("unknown monitor -> first entry", th/pick-section (secs, 9), 0)

test ("pick_toolbar_sections_stacks_explicit_monitor_entries")
var default: empty-section ()
var second: empty-section ()
var first-top: section-for (0, 30)
var second-top: section-for (0, 20)
var other: section-for (1, 12)
secs: list (*th/section) ()
secs/push (default)
secs/push (second)
secs/push (first-top)
secs/push (second-top)
secs/push (other)
eq-ints ("monitor 0", th/pick-toolbar-sections (secs, 0), nums (*[2, 3]))
eq-ints ("monitor 1", th/pick-toolbar-sections (secs, 1), nums (*[4]))
eq-ints ("monitor 2", th/pick-toolbar-sections (secs, 2), nums (*[0]))

test ("font_pattern")
eqs ("empty", th/font-pattern ("", 12), "monospace:pixelsize=12")
eqs ("no size", th/font-pattern ("DejaVu Sans", 0), "DejaVu Sans")

test ("theme_area_ratio_is_a_fraction_of_the_extent")
# "from 16px to the centre line" then "centre+1 .. centre+85"
var title: mk-area (er (edge-l, 16, 0.0), er (edge-t, 0, 0.0), er (edge-l, 0, 0.5), er (edge-t, 20, 0.0))
eq-rect ("title", title/resolve (bx), make-rect (16, 0, 84, 20))
var trim: mk-area (er (edge-l, 1, 0.5), er (edge-t, 0, 0.0), er (edge-l, 85, 0.5), er (edge-t, 20, 0.0))
eq-rect ("trim", trim/resolve (bx), make-rect (101, 0, 84, 20))
# vertical ratio uses the height; a ratio on a right edge is relative to that edge
var mid: mk-area (er (edge-l, 0, 0.0), er (edge-t, 0, 0.25), er (edge-r, 0, -0.25), er (edge-b, 0, 0.0))
eq-rect ("mid", mid/resolve (bx), make-rect (0, 25, 150, 75))

var insets-theme: "
background = \"bg.jpg\"
background_scale = \"stretch\"
font_files = [\"a.ttf\", \"b.ttf\"]

[[windows]]
border_width = 3
[windows.insets]
left = 10
right = 11
top = 20
bottom = 12

[windows.bar]
type = \"image\"
path = \"x.png\"
scale = \"slice\"
slice = [1, 2, 3, 4]
left = { edge = \"left\", ratio = 0.5, offset = 2 }
action = \"close\"
shadow = \"#000000\"

[[windows]]
border_width = 5
"

var eq-insets: [what: string, got: insets, l: number, t: number, r: number, b: number.
  checks++
  if (not (got/left = l and got/top = t and got/right = r and got/bottom = b)) [
    fail ("$(what): got $(got/left) $(got/top) $(got/right) $(got/bottom), want $(l) $(t) $(r) $(b)")
  ]
]

test ("theme_insets_scale_ratio_and_assets_parse")
tt: parse-theme (insets-theme)
eqs ("problem", th/problem, "")
eqs ("background", tt/background, "bg.jpg")
eqs ("background_scale", tt/background-scale, "stretch")
eq-strs ("font_files", tt/font-files, strs (*["a.ttf", "b.ttf"]))
w: tt/windows/0
eq-insets ("insets", w/frame-insets (), 10, 20, 11, 12)
# no insets table: border_width on every side
eq-insets ("border width", tt/windows/1/frame-insets (), 5, 5, 5, 5)
var e: w/elements/0
eq ("scale slice", e/scale, 3)
eq-ints ("slice", e/cut, nums (*[1, 2, 3, 4]))
eqf ("left ratio", e/where/left/ratio, 0.5)
eq ("left offset", e/where/left/offset, 2)
eqs ("action", e/action, "close")
eqs ("shadow", e/shadow, "#000000")

test ("element_scale_defaults_and_errors")
tt: parse-theme ("[[windows]]\n[windows.a]\ntype = \"pattern\"\npath = \"p.png\"\n[windows.b]\ntype = \"image\"\npath = \"p.png\"\n")
eqs ("problem", th/problem, "")
eq ("pattern tiles", tt/windows/0/elements/0/scale, 1)
eq ("image unscaled", tt/windows/0/elements/1/scale, 0)
refused ("slice without slice", "[[windows]]\n[windows.a]\ntype = \"image\"\nscale = \"slice\"\n", "")
refused ("unknown scale", "[[windows]]\n[windows.a]\ntype = \"image\"\nscale = \"wobble\"\n", "")

test ("rolled_height_comes_from_the_title_bar_or_the_setting")
# no insets, no setting: the default
eq ("default", empty-section ()/rolled-height (), 20)
# a themed title bar (top inset) is the rolled height
var t: empty-section ()
t/frame-sides: insets (left: 4, top: 18, right: 4, bottom: 4)
t/has-insets: true
eq ("title bar", t/rolled-height (), 18)
# an explicit collapsed_height wins
t/collapsed-height: 24
eq ("explicit", t/rolled-height (), 24)
# insets with no top (a plain border) don't count as a title bar
var u: empty-section ()
u/frame-sides: insets (left: 0, top: 0, right: 0, bottom: 0)
u/has-insets: true
eq ("plain border", u/rolled-height (), 20)

test ("collapsed_height_and_when_unless_parse")
tt: parse-theme ("[[windows]]\ncollapsed_height = 22\n[windows.a]\ntype = \"solid\"\nwhen = \"collapsed\"\n[windows.b]\ntype = \"solid\"\nunless = \"collapsed\"\n[windows.c]\ntype = \"solid\"\n")
eqs ("problem", th/problem, "")
sec: tt/windows/0
eq ("collapsed_height", sec/collapsed-height, 22)
eq ("rolled height", sec/rolled-height (), 22)
var ea: sec/elements/0, eb: sec/elements/1, ec: sec/elements/2
var rolled: strs (*["collapsed"]), plain-st: strs (*["focused"])
eq-strs ("a when", ea/when, rolled)
eq ("a unless", ea/unless/length, 0)
eq-strs ("b unless", eb/unless, rolled)
yes ("a when rolled", ea/active-in (rolled))
yes ("a not when focused", not ea/active-in (plain-st))
yes ("a not with no states", not ea/active-in (no-states ()))
yes ("b not when rolled", not eb/active-in (rolled))
yes ("b when focused", eb/active-in (plain-st))
yes ("b with no states", eb/active-in (no-states ()))
yes ("c when rolled", ec/active-in (rolled))
yes ("c with no states", ec/active-in (no-states ()))

test ("text_transform")
eqs ("upper", th/apply-transform ("Your Corporate Training", "upper"), "YOUR CORPORATE TRAINING")
eqs ("lower", th/apply-transform ("ABC", "lower"), "abc")
eqs ("none", th/apply-transform ("Abc", ""), "Abc")
eqs ("unknown", th/apply-transform ("Abc", "shout"), "Abc")
eqs ("track", th/apply-transform ("Window Title", "track"), "W I N D O W T I T L E")

var extends-base: "
background = \"art/desktop.png\"
background_scale = \"cover\"
font_files = [\"../fonts/f.ttf\"]

[vars]
ink = \"#111111\"
cream = \"#eeeeee\"
title = \"\$ink\"

[[windows]]
window_gap = 6
shaped = true

[windows.insets]
left = 5
top = 36
right = 5
bottom = 5

[windows.00_title]
type = \"text\"
content = \"\$title\"
fore = \"\$cream\"
outline = \"\$ink\"
shaped = true
"

test ("text_outline_and_shaped_parse")
tt: parse-theme (extends-base)
eqs ("problem", th/problem, "")
e: tt/windows/0/elements/0
eqs ("outline", e/outline, "\$ink")
yes ("shaped", e/shaped)
eqs ("default filter", tt/background-filter, "nearest")
tt: parse-theme ("background_filter = \"linear\"\n" + extends-base)
eqs ("linear filter", tt/background-filter, "linear")

test ("theme_extends_merges_vars_and_inherits_the_layout")
var dir: "$(tmp)/extends"
x/libc/system ("mkdir -p '$(dir)/pal'")
write-text ("$(dir)/layout.toml", extends-base)
write-text ("$(dir)/pal/theme.toml",
  "extends = \"../layout.toml\"\nbackground_scale = \"stretch\"\n[vars]\ncream = \"#abcdef\"\nextra = \"x\"\n")
tt: loaded ("$(dir)/pal/theme.toml")
# paths stay relative to the extending theme's directory
eqs ("dir", tt/dir, "$(dir)/pal")
# top-level keys of the extender win; the rest comes from the base
eqs ("scale", tt/background-scale, "stretch")
eqs ("background", tt/background, "art/desktop.png")
eq-strs ("font_files", tt/font-files, strs (*["../fonts/f.ttf"]))
# [vars] is merged key by key
eqs ("ink", tt/vars/get ("ink"), "#111111")
eqs ("cream", tt/vars/get ("cream"), "#abcdef")
eqs ("extra", tt/vars/get ("extra"), "x")
eq-insets ("insets", tt/windows/0/frame-insets (), 5, 36, 5, 5)
yes ("shaped", tt/windows/0/shaped)

test ("theme_extends_loop_and_missing_base_are_errors")
dir: "$(tmp)/extends-loop"
x/libc/system ("mkdir -p '$(dir)'")
write-text ("$(dir)/a.toml", "extends = \"b.toml\"\n")
write-text ("$(dir)/b.toml", "extends = \"a.toml\"\n")
th/load-theme ("$(dir)/a.toml")
checks++
if (th/problem = "") [fail ("a loop should be refused")]
else if (not contains (th/problem, "too deeply")) [fail ("loop refused with \"$(th/problem)\"")]
write-text ("$(dir)/c.toml", "extends = \"nope.toml\"\n")
th/load-theme ("$(dir)/c.toml")
checks++
if (th/problem = "") [fail ("a missing base should be refused")]
else if (not contains (th/problem, "cannot read")) [fail ("missing base refused with \"$(th/problem)\"")]

# Every Fresh Breath palette extends the shared layout and every image it
# names exists in the palette's art/ (both the focused and the unfocused set).
test ("fresh_breath_palettes_load_and_their_art_exists")
var fb: "$(root)/themes/fresh-breath"
strs (*["sedona", "painted-desert", "chillwave", "office-print"])/each [pal.
  tt: loaded ("$(fb)/$(pal)/theme.toml")
  yes ("$(pal): one window and one toolbar theme", tt/windows/length = 1 and tt/toolbars/length = 1)
  w: tt/windows/0
  yes ("$(pal): shaped", w/shaped)
  eq-insets ("$(pal): insets", w/frame-insets (), 9, 38, 5, 5)
  eq ("$(pal): collapsed_height", w/collapsed-height, 39)
  yes ("$(pal): no background image, tile/nearest defaults", tt/background = "" and tt/background-scale = "tile" and tt/background-filter = "nearest")
  yes ("$(pal): background exists", exists (join-path (tt/dir, tt/background)))
  tt/font-files/each [ff. yes ("$(pal): font $(ff) exists", exists (join-path (tt/dir, ff)))]
  var paths: list (string) ()
  strs (*["focused", ""])/each [state.
    var states: if (state = "") [no-states ()] else [strs (*[state])]
    var vv: w/resolve-vars (tt/vars, states, th/new-vars ())
    w/elements/each [el. if (el/kind = 2) [paths/push (th/substitute (el/path, vv))]]
  ]
  var tb: tt/toolbars/0
  tb/elements/each [el. if (el/kind = 2 or el/kind = 3) [paths/push (el/path)]]
  yes ("$(pal): has workspace buttons", tb/has-buttons)
  tb/buttons/elements/each [el. if (el/kind = 2) [paths/push (el/path)]]
  paths/each [pp. yes ("$(pal): missing $(pp)", exists (join-path (tt/dir, pp)))]
  yes ("$(pal): focused title art", in-list (paths, "art/focused/title.png"))
  yes ("$(pal): unfocused title art", in-list (paths, "art/unfocused/title.png"))
  yes ("$(pal): close hover art", in-list (paths, "art/btn-close-hover.png"))
  yes ("$(pal): workspace art", in-list (paths, "art/ws-active.png"))
]

test ("toolbar_align_and_auto_width_and_fill")
tt: parse-theme ("[[windows]]\n[[toolbars]]\nheight = 30\nwidth = 200\nalign = \"center\"\nauto_width = true\n[toolbars.meter]\ntype = \"solid\"\nfill = \"\$cpu\"\nfore = \"#00c000\"\n")
eqs ("problem", th/problem, "")
sec: tt/toolbars/0
yes ("settings", sec/height = 30 and sec/width = 200 and sec/align = "center" and sec/auto-width)
eqs ("fill", sec/elements/0/fill, "\$cpu")
# apply_fill lives inside element rendering here: draw the meter on a canvas
# and see how far the fill reaches.
var meter: [fill: string, cpu: string, at: rect, bounds: rect.
  var el: sec/elements/0
  el/fill: fill
  el/where: mk-area (er (edge-l, at/x, 0.0), er (edge-t, at/y, 0.0), er (edge-l, at/x + at/width, 0.0), er (edge-t, at/y + at/height, 0.0))
  var cv: p/new-canvas (bounds/width, bounds/height)
  cv/clear (0)
  el/render (cv, bounds, vars-of (*["cpu", cpu]))
  # the painted pixels' bounding box
  var x0: -1, y0: -1, x1: -1, y1: -1, yy: 0
  while (yy < cv/h) [
    var xx: 0
    while (xx < cv/w) [
      if (cv/get (xx, yy) != 0) [
        if (x0 < 0 or xx < x0) [x0: xx]
        if (y0 < 0 or yy < y0) [y0: yy]
        if (xx > x1) [x1: xx]
        if (yy > y1) [y1: yy]
      ]
      xx++
    ]
    yy++
  ]
  if (x0 < 0) [make-rect (0, 0, 0, 0)] else [make-rect (x0, y0, x1 - x0 + 1, y1 - y0 + 1)]
]
eq-rect ("fill 40", meter ("40", "", make-rect (10, 0, 100, 8), make-rect (0, 0, 120, 8)), make-rect (10, 0, 40, 8))
eq-rect ("fill cpu 25", meter ("\$cpu", "25", make-rect (0, 0, 80, 8), make-rect (0, 0, 80, 8)), make-rect (0, 0, 20, 8))

test ("geo55_theme_loads_and_its_art_exists")
tt: loaded ("$(root)/themes/geo55/theme.toml")
# one window theme, two floating bands pinned to monitor 0 (left and right)
yes ("one window theme, two toolbars", tt/windows/length = 1 and tt/toolbars/length = 2)
w: tt/windows/0
eq-insets ("insets", w/frame-insets (), 3, 29, 4, 4)
eq ("collapsed_height", w/collapsed-height, 28)
yes ("not shaped", not w/shaped)
yes ("left band", tt/toolbars/0/height = 30 and tt/toolbars/0/align = "left")
yes ("right band, auto width", tt/toolbars/1/align = "right" and tt/toolbars/1/auto-width)
tt/font-files/each [ff. yes ("font $(ff) exists", exists (join-path (tt/dir, ff)))]
# the window frame art switches with focus: both variants exist
var dark: th/substitute (w/elements/0/path, w/resolve-vars (tt/vars, no-states (), th/new-vars ()))
var lit: th/substitute (w/elements/0/path, w/resolve-vars (tt/vars, strs (*["focused"]), th/new-vars ()))
eqs ("dark", dark, "art/dk-frame.png")
eqs ("lit", lit, "art/frame.png")
# every image and pattern element (workspace buttons included), with its
# variables resolved, points at a file that exists
var sections: list (*th/section) ()
tt/windows/each [s. sections/push (s)]
tt/toolbars/each [s. sections/push (s)]
sections/each [s.
  var sv: s/resolve-vars (tt/vars, no-states (), th/new-vars ())
  var paths: list (string) ()
  s/elements/each [el. if (el/kind = 2 or el/kind = 3) [paths/push (th/substitute (el/path, sv))]]
  if (s/has-buttons) [
    s/buttons/elements/each [el. if (el/kind = 2 or el/kind = 3) [paths/push (th/substitute (el/path, sv))]]
  ]
  paths/each [pp. yes ("missing $(pp)", exists (join-path (tt/dir, pp)))]
]

test ("theme_parse_rejects_unknown_values")
refused ("should not parse", "[[windows]]
" + '[[toolbars]]
[toolbars.a]
type = "solid"
when = "focsued"
', "")
refused ("should not parse", "[[windows]]
" + '[[toolbars]]
[toolbars.a]
type = "solid"
unless = "collapsed,activ"
', "")
refused ("should not parse", "[[windows]]
" + '[[toolbars]]
[toolbars.a]
type = "image"
action = "minimise"
', "")
refused ("should not parse", "[[windows]]
" + '[[toolbars]]
[toolbars.a]
type = "text"
align = "middel"
', "")
refused ("should not parse", "[[windows]]
" + '[[toolbars]]
[toolbars.a]
type = "text"
transform = "shout"
', "")
refused ("should not parse", 'background_scale = "zoom"
[[windows]]
', "")
refused ("should not parse", 'background_filter = "smooth"
[[windows]]
', "")

# every theme bundled in the tree loads (this also exercises the parse-time
# validation: any unknown key or value in a shipped theme fails or warns
# here rather than at a user's desktop).
test ("bundled_themes_load")
var listing: "$(tmp)/themes.txt"
x/libc/system ("cd '$(root)' && ls -d themes/*/theme.toml themes/*/*/theme.toml 2>/dev/null > '$(listing)'")
var paths: list (string) ()
var listed: /extern/read (listing)
split (listed, "
")/each [line. if (line != "") [paths/push (line)]]
eq ("the bundled set", paths/length, 22)
paths/each [path.
  tt: loaded ("$(root)/$(path)")
  yes ("$(path): a window theme", tt/windows/length >= 1)
  yes ("$(path): a toolbar theme", tt/toolbars/length >= 1)
]

test ("toolbar_position_and_auto_hide_settings")
tt: parse-theme ('[[windows]]
[[toolbars]]
position = "bottom"
auto_hide = true
hidden_height = 7
reveal_ms = 800
[toolbars.line]
type = "solid"
when = "hidden"
')
eqs ("problem", th/problem, "")
sec: tt/toolbars/0
eqs ("position", sec/position, "bottom")
yes ("auto_hide", sec/auto-hide)
eq ("hidden_height", sec/hidden-height, 7)
eq ("reveal_ms", sec/reveal-ms, 800)
yes ("line when hidden", sec/elements/0/active-in (strs (*["hidden"])))
yes ("line not when focused", not sec/elements/0/active-in (strs (*["focused"])))
eqs ("default position", empty-section ()/position, "top")
yes ("auto_hide off by default", not empty-section ()/auto-hide)
refused ('position = "left" should be refused', '[[windows]]
[[toolbars]]
position = "left"
', "")

test ("toolbars_can_be_shaped")
tt: parse-theme ('[[windows]]
[[toolbars]]
height = 52
shaped = true
[toolbars.beam]
type = "solid"
fore = "#000000"
[[toolbars]]
')
eqs ("problem", th/problem, "")
yes ("shaped", tt/toolbars/0/shaped)
eq ("height", tt/toolbars/0/height, 52)
yes ("shaped is off unless asked for", not tt/toolbars/1/shaped)

test ("margins_default_to_zero_and_parse")
tt: parse-theme ('[[windows]]
[[toolbars]]
')
eq-ints ("default", tt/margins, nums (*[0, 0, 0, 0]))
tt: parse-theme ('[margins]
left = 40
right = 30
bottom = 20
[[windows]]
[[toolbars]]
')
eq-ints ("parsed", tt/margins, nums (*[40, 0, 30, 20]))
refused ("a negative margin should be refused", '[margins]
top = -1
[[windows]]
[[toolbars]]
', "must not be negative")

test ("apply_margins_shrinks_the_work_area")
var work: make-rect (0, 30, 1024, 738)
eq-rect ("margins", l/apply-margins (work, nums (*[40, 10, 30, 20])), make-rect (40, 40, 954, 708))
eq-rect ("zero", l/apply-margins (work, nums (*[0, 0, 0, 0])), work)
eq-rect ("none", l/apply-margins (work, list (number) ()), work)
# margins too big for an axis are dropped on that axis only
eq-rect ("too big", l/apply-margins (work, nums (*[600, 10, 600, 20])), make-rect (0, 40, 1024, 708))

test ("frame_background_needs_a_slice")
tt: parse-theme ('background = "b.png"
background_scale = "frame"
background_slice = [10, 20, 30, 40]
[[windows]]
[[toolbars]]
')
eqs ("problem", th/problem, "")
eqs ("scale", tt/background-scale, "frame")
eq-ints ("slice", tt/background-slice, nums (*[10, 20, 30, 40]))
refused ("frame without background_slice should be refused", 'background_scale = "frame"
[[windows]]
[[toolbars]]
', "")
refused ("a short background_slice should be refused", 'background_slice = [1, 2]
[[windows]]
[[toolbars]]
', "")

test ("toolbar_margin_parses_pixels_and_gap")
tt: parse-theme ('[[windows]]
window_gap = 12
[[toolbars]]
margin = "gap"
[[toolbars]]
margin = 7
[[toolbars]]
')
eqs ("problem", th/problem, "")
eq ('"gap" is the default window entry window_gap', tt/toolbars/0/margin, 12)
eq ("margin 7", tt/toolbars/1/margin, 7)
eq ("flush unless asked for", tt/toolbars/2/margin, 0)
refused ("a negative toolbar margin should be refused", '[[windows]]
[[toolbars]]
margin = -3
', "")
refused ('margin = "wide" should be refused', '[[windows]]
[[toolbars]]
margin = "wide"
', "")

if (failures > 0) [/extern/fail ("$(failures) of $(checks) checks failed")]
/extern/puts ("ok $(checks) checks")
x/libc/exit (0)
