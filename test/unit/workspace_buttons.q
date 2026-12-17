# unit/workspace_buttons.q - glo55's workspace_buttons_test.v (16 tests)
# ported: the toolbar workspace buttons' theme parsing, the legacy
# $workspaces conversion, states, and the automatic layout / hit testing.
# Themes written as text go to files under $UNIT_TMP; the shipped themes are
# read from $UNIT_ROOT/themes. No X needed.
# Each check is named after the V test it comes from. Prints "ok N checks".

var (rect, make-rect, contains): use ('./base')
var x: use ('./x11')
var th: use ('./theme')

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
var names-of: [els: list (*th/element).
  var out: list (string) ()
  els/each [e. out/push (e/name)]
  out
]

var tmp: x/libc/getenv ("UNIT_TMP")
var root: x/libc/getenv ("UNIT_ROOT")
var write-text: [path: string, text: string.
  var b: bytes (), i: 0
  while (i < text/length) [
    b ++ u8 (text/byte-at (i))
    i++
  ]
  /extern/write (path, b)
]
var files: 0
var parse-theme: [text: string.
  files++
  var path: "$(tmp)/buttons-$(files).toml"
  write-text (path, text)
  th/load-theme (path)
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

test ("layout_aligns_left_center_right")
var region: make-rect (100, 0, 200, 20)
var w: nums (*[30, 40, 30])
var left: th/layout-buttons (region, w, 5, "left", 0)
eq ("count", left/length, 3)
eq-rect ("left 0", left/0, make-rect (100, 0, 30, 20))
eq-rect ("left 1", left/1, make-rect (135, 0, 40, 20))
eq-rect ("left 2", left/2, make-rect (180, 0, 30, 20))
# total = 100 + 10 gaps = 110, so 90 spare
var right: th/layout-buttons (region, w, 5, "right", 0)
eq ("right x", right/0/x, 190)
eq ("right end", right/2/right (), 300)
var centre: th/layout-buttons (region, w, 5, "center", 0)
eq ("centre x", centre/0/x, 145)

test ("layout_negative_spacing_overlaps_up_to_half_the_narrowest")
region: make-rect (0, 0, 300, 20)
var r: th/layout-buttons (region, nums (*[40, 40, 40]), -10, "right", 0)
eq ("overlap", r/1/x, r/0/x + 30)
eq ("right end", r/2/right (), 300)
var capped: th/layout-buttons (region, nums (*[40, 20, 40]), -50, "left", 0)
eq ("overlap capped at 20 / 2", capped/1/x, 30)

test ("layout_follows_the_workspace_count")
var three: th/layout-buttons (region, nums (*[20, 20, 20]), 2, "right", 0)
var ten-w: list (number) ()
var i: 0
while (i < 10) [
  ten-w/push (20)
  i++
]
var ten: th/layout-buttons (region, ten-w, 2, "right", 0)
yes ("counts", three/length = 3 and ten/length = 10)
eq ("three end", three/2/right (), 300)
eq ("ten end", ten/9/right (), 300)
eq ("ten start", ten/0/x, 300 - (10 * 20 + 9 * 2))
eq ("none", th/layout-buttons (region, list (number) (), 2, "left", 0)/length, 0)

test ("layout_shrinks_buttons_that_do_not_fit")
region: make-rect (10, 0, 100, 20)
r: th/layout-buttons (region, nums (*[60, 60, 60]), 2, "left", 0)
eq ("count", r/length, 3)
eq ("start", r/0/x, 10)
# nothing sticks out of the region, and the buttons do not overlap
yes ("inside", r/2/right () <= 110)
yes ("no overlap", r/1/x >= r/0/right () and r/2/x >= r/1/right ())
# far too many for the width: still one pixel each at least, inside the region
var six: list (number) ()
i: 0
while (i < 6) [
  six/push (10)
  i++
]
var tiny: th/layout-buttons (make-rect (0, 0, 5, 20), six, 3, "left", 0)
eq ("count", tiny/length, 6)
tiny/each [b. yes ("at least one pixel", b/width >= 1)]

test ("layout_button_height_is_centred")
r: th/layout-buttons (make-rect (0, 2, 100, 20), nums (*[30]), 0, "left", 12)
eq ("height", r/0/height, 12)
eq ("centred", r/0/y, 2 + (20 - 12) / 2)
var full: th/layout-buttons (make-rect (0, 2, 100, 20), nums (*[30]), 0, "left", 0)
yes ("full height", full/0/y = 2 and full/0/height = 20)
# a button_height bigger than the region is capped to it
var big: th/layout-buttons (make-rect (0, 2, 100, 20), nums (*[30]), 0, "left", 50)
eq ("capped", big/0/height, 20)

test ("button_at_hit_testing")
var rects: th/layout-buttons (make-rect (0, 0, 200, 20), nums (*[30, 30]), 4, "left", 0)
eq ("first", th/button-at (rects, 0, 5), 0)
eq ("first end", th/button-at (rects, 29, 19), 0)
eq ("the gap", th/button-at (rects, 30, 5), -1)
eq ("second", th/button-at (rects, 34, 5), 1)
eq ("after", th/button-at (rects, 64, 5), -1)
eq ("below", th/button-at (rects, 10, 20), -1)
eq ("none", th/button-at (list (rect) (), 1, 1), -1)

test ("button_states_and_exclusive_hover_pressed")
eq-strs ("normal", th/button-states (false, false, false, false), strs (*["normal"]))
eq-strs ("occupied", th/button-states (false, true, false, false), strs (*["occupied", "normal"]))
eq-strs ("active", th/button-states (true, false, false, false), strs (*["active"]))
eq-strs ("active occupied hover", th/button-states (true, true, true, false), strs (*["active", "occupied", "hover"]))
# pressed wins over hover
eq-strs ("pressed wins", th/button-states (false, false, true, true), strs (*["pressed"]))

var buttons-theme: "
[vars]
fore = \"#aaaaaa\"

[[windows]]

[[toolbars]]
height = 22

[toolbars.focused]
fore = \"#ffffff\"

[toolbars.title]
type = \"text\"
content = \"\$title\"

[toolbars.workspace_buttons]
left = { edge = \"left\", offset = 100 }
right = { edge = \"right\", offset = -8 }
top = { edge = \"top\", offset = 2 }
bottom = { edge = \"bottom\", offset = -2 }
align = \"right\"
spacing = 3
padding = 9
min_width = 30
max_width = 120
button_height = 16

[toolbars.workspace_buttons.hover]
fore = \"#00ff00\"

[toolbars.workspace_buttons.active]
fore = \"#ff0000\"

[toolbars.workspace_buttons.00_face]
type = \"solid\"
fore = \"\$fore\"
when = \"active,hover\"

[toolbars.workspace_buttons.01_label]
type = \"text\"
content = \"\$workspace\"
font = \"mono\"
size = 11
unless = \"pressed\"
"

test ("parse_workspace_buttons_section")
var tt: parse-theme (buttons-theme)
eqs ("problem", th/problem, "")
var sec: tt/toolbars/0
yes ("has buttons", sec/has-buttons)
# the bar's own elements do not include the button template
eq-strs ("bar elements", names-of (sec/elements), strs (*["title"]))
var wb: sec/buttons
eq-strs ("button elements", names-of (wb/elements), strs (*["00_face", "01_label"]))
eqs ("align", wb/align, "right")
yes ("spacing 3 padding 9", wb/spacing = 3 and wb/padding = 9)
yes ("min 30 max 120 height 16", wb/min-width = 30 and wb/max-width = 120 and wb/button-height = 16)
yes ("region", wb/where/left/offset = 100 and wb/where/right/edge = 2 and wb/where/right/offset = -8)
var var-hover: "hover", var-active: "active"
eqs ("hover state", wb/states/$(var-hover)/get ("fore"), "#00ff00")
eqs ("active state", wb/states/$(var-active)/get ("fore"), "#ff0000")
# the region keys are positions, not elements or states
eq ("elements", wb/elements/length, 2)

test ("button_vars_layer_over_the_toolbar_vars")
tt: parse-theme (buttons-theme)
wb: tt/toolbars/0/buttons
var base: vars-of (*["fore", "#aaaaaa", "time", "12:00"])
var rt: vars-of (*["workspace", "web", "number", "2"])
var n: wb/resolve-vars (base, strs (*["normal"]), rt)
yes ("normal", n/get ("fore") = "#aaaaaa" and n/get ("workspace") = "web" and n/get ("time") = "12:00")
eqs ("active", wb/resolve-vars (base, strs (*["active"]), rt)/get ("fore"), "#ff0000")
eqs ("hover", wb/resolve-vars (base, strs (*["hover"]), rt)/get ("fore"), "#00ff00")
# hover is applied after active, so it wins when both are on
eqs ("hover over active", wb/resolve-vars (base, strs (*["active", "hover"]), rt)/get ("fore"), "#00ff00")
# the bar's variables are not modified
eqs ("base unchanged", base/get ("fore"), "#aaaaaa")

test ("button_width_uses_padding_min_and_max")
tt: parse-theme (buttons-theme)
wb: tt/toolbars/0/buttons
eq ("10 + 18 = 28 -> min 30", wb/button-width (10), 30)
eq ("20 + 18", wb/button-width (20), 38)
eq ("max", wb/button-width (500), 120)

test ("label_element_depends_on_the_state")
tt: parse-theme (buttons-theme)
wb: tt/toolbars/0/buttons
var li: wb/label-index (strs (*["normal"]))
yes ("has label", li >= 0)
eqs ("label", wb/elements/$(li)/name, "01_label")
eq ("no label when pressed", wb/label-index (strs (*["pressed"])), -1)

test ("when_and_unless_take_comma_lists")
tt: parse-theme (buttons-theme)
var both: tt/toolbars/0/buttons/elements/0
eq-strs ("when list", both/when, strs (*["active", "hover"]))
yes ("both on", both/active-in (strs (*["active", "hover", "occupied"])))
yes ("only active", not both/active-in (strs (*["active"])))
yes ("only hover", not both/active-in (strs (*["hover"])))
var any: parse-theme ("[[windows]]\n[windows.a]\ntype = \"solid\"\nunless = \"active, pressed\"\n")/windows/0/elements/0
eq-strs ("unless list", any/unless, strs (*["active", "pressed"]))
yes ("hover", any/active-in (strs (*["hover"])))
yes ("active", not any/active-in (strs (*["active"])))
yes ("pressed hover", not any/active-in (strs (*["pressed", "hover"])))
yes ("no states", any/active-in (no-states ()))

var list-has: [xs: list (string), s: string.
  var hit: false
  xs/each [v. if (v = s) [hit: true]]
  hit
]

# theme_get_fonts: the fonts the text elements name (what open-theme-fonts
# in glo55.q opens), workspace buttons included.
var theme-fonts: [t: *th/theme.
  var out: list (string) ()
  var add-in: [s: *th/section.
    var sv: s/resolve-vars (t/vars, no-states (), th/new-vars ())
    s/elements/each [e.
      if (e/kind = 4) [
        var ptn: th/font-pattern (th/substitute (e/font, sv), e/size)
        if (not list-has (out, ptn)) [out/push (ptn)]
      ]
    ]
    if (s/has-buttons) [
      s/buttons/elements/each [e.
        if (e/kind = 4) [
          var ptn: th/font-pattern (th/substitute (e/font, sv), e/size)
          if (not list-has (out, ptn)) [out/push (ptn)]
        ]
      ]
    ]
  ]
  t/windows/each [s. add-in (s)]
  t/toolbars/each [s. add-in (s)]
  out
]

test ("theme_fonts_include_button_fonts")
tt: parse-theme (buttons-theme)
yes ("mono:pixelsize=11", list-has (theme-fonts (tt), "mono:pixelsize=11"))

var legacy-theme: "
[[windows]]

[[toolbars]]
height = 24

[toolbars.logo]
type = \"solid\"
fore = \"#ff0000\"

[toolbars.workspaces]
type = \"text\"
content = \"\$workspaces\"
fore = \"#abcdef\"
font = \"monospace\"
size = 13
left = { edge = \"left\", offset = 34 }
right = { edge = \"left\", offset = 420 }

[toolbars.title]
type = \"text\"
content = \"\$title\"
"

test ("old_workspaces_text_becomes_a_clickable_row")
tt: parse-theme (legacy-theme)
eqs ("problem", th/problem, "")
sec: tt/toolbars/0
yes ("has buttons", sec/has-buttons)
# the $workspaces element is gone from the bar, the rest is untouched
eq-strs ("bar elements", names-of (sec/elements), strs (*["logo", "title"]))
wb: sec/buttons
yes ("region from the text element", wb/where/left/offset = 34 and wb/where/right/offset = 420)
eq ("two labels", wb/elements/length, 2)
# plain names, with the current workspace in brackets, same colour and font
var li: wb/label-index (strs (*["normal"]))
var ci: wb/label-index (strs (*["active"]))
yes ("labels found", li >= 0 and ci >= 0)
var idle: wb/elements/$(li), cur: wb/elements/$(ci)
yes ("contents", idle/content = "\$workspace" and cur/content = "[\$workspace]")
yes ("colour", idle/fore = "#abcdef" and cur/fore = "#abcdef")
yes ("font", idle/size = 13 and cur/font = "monospace")
eq ("padding", wb/padding, 0)
# a theme without any workspace text keeps having no buttons
var plain: parse-theme ("[[windows]]
[[toolbars]]
height = 20
")
yes ("no buttons", not plain/toolbars/0/has-buttons)

test ("bad_align_is_an_error")
parse-theme ("[[windows]]
[[toolbars]]
[toolbars.workspace_buttons]
align = \"middle\"
")
checks++
if (th/problem = "") [fail ("align middle should be refused")]
else if (not contains (th/problem, "align")) [fail ("refused with $(th/problem), want align")]

test ("shipped_themes_parse_with_buttons")
var shipped: list (string) ()
shipped/push ("themes/default/theme.toml")
shipped/push ("themes/bluesteel/theme.toml")
shipped/each [rel.
  var t: th/load-theme ("$(root)/$(rel)")
  if (th/problem != "") [fail ("cannot load $(rel): $(th/problem)")]
  sec: t/toolbars/0
  yes ("$(rel): has buttons", sec/has-buttons)
  yes ("$(rel): at least 2 button elements", sec/buttons/elements/length >= 2)
]

if (failures > 0) [/extern/fail ("$(failures) of $(checks) checks failed")]
/extern/puts ("ok $(checks) checks")
x/libc/exit (0)
