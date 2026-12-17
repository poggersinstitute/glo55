# toolbar_margin_layout.q - checks floating toolbars (margin on [[toolbars]])
# without X: where place-toolbars puts the bars and the work area, and how
# the theme reads margin. The same cases as the V version's unit tests.
#
#   test/toolbar_margin_layout.sh builds and runs it; it prints "ok" or what
#   went wrong, and exits 1 on a failure.

var (rect, make-rect, contains): use ('./base')
var x: use ('./x11')
var l: use ('./layout')
var th: use ('./theme')

var failures: 0
var check: [what: string, got: rect, want: rect.
  if (not got/same (want)) [
    /extern/warn ("FAIL $(what): got $(got/text ()), want $(want/text ())")
    failures++
  ]
]
var check-number: [what: string, got: number, want: number.
  if (got != want) [
    /extern/warn ("FAIL $(what): got $(got), want $(want)")
    failures++
  ]
]

var geo: make-rect (0, 0, 1000, 800)
var bar: [h: number, align: string, position: string, auto-hide: flag, hidden: number, margin: number.
  l/new-bar-spec (h, align, position, auto-hide, hidden, margin)
]
var one: [b: *l/bar-spec, w: number, g: rect.
  var bars: l/new-bar-specs (), ws: list (number) ()
  bars/push (b)
  ws/push (w)
  l/place-toolbars (g, bars, ws)
]

# Off the edge and both sides; the work area starts under the bar.
var top: bar (36, "left", "top", false, 4, 10)
var p: one (top, 0, geo)
check ("top bar", p/rects/0, make-rect (10, 10, 980, 36))
check ("top work", p/work, make-rect (0, 46, 1000, 754))
p: one (bar (30, "left", "bottom", false, 4, 8), 0, geo)
check ("bottom bar", p/rects/0, make-rect (8, 762, 984, 30))
check ("bottom work", p/work, make-rect (0, 0, 1000, 762))
# On a moved monitor the insets are relative to it.
p: one (top, 0, make-rect (100, 50, 1000, 800))
check ("moved bar", p/rects/0, make-rect (110, 60, 980, 36))
check ("moved work", p/work, make-rect (100, 96, 1000, 754))

# Narrower bars keep their width; the margin is on the edge side and on the
# aligned side, and a centred bar stays centred.
var left: bar (20, "left", "top", false, 4, 6)
var right: bar (30, "right", "top", false, 4, 6)
p: one (left, 300, geo)
check ("left 300", p/rects/0, make-rect (6, 6, 300, 20))
p: one (right, 300, geo)
var rr: p/rects/0
check ("right 300", rr, make-rect (694, 6, 300, 30))
p: one (bar (20, "center", "top", false, 4, 6), 300, geo)
check ("center 300", p/rects/0, make-rect (350, 6, 300, 20))
# Two bars in one row: each keeps its own margin, the row reserves the
# taller box.
var two: l/new-bar-specs (), ws: list (number) ()
two/push (left)
two/push (right)
ws/push (300)
ws/push (300)
p: l/place-toolbars (geo, two, ws)
check ("row left", p/rects/0, make-rect (6, 6, 300, 20))
check ("row right", p/rects/1, make-rect (694, 6, 300, 30))
check ("row work", p/work, make-rect (0, 36, 1000, 764))
# A bar too wide for its margins is clamped inside them.
p: one (left, 5000, geo)
check ("too wide", p/rects/0, make-rect (6, 6, 988, 20))
# More than half the monitor: ignored.
p: one (bar (20, "left", "top", false, 4, 600), 0, geo)
check ("huge margin", p/rects/0, make-rect (0, 0, 1000, 20))
check ("side area", l/toolbar-side-area (geo, 6), make-rect (6, 0, 988, 800))
check ("resize in side area", l/toolbar-resize-rect (l/toolbar-side-area (geo, 6), rr, 5000, "right"),
  make-rect (6, 6, 988, 30))

# An auto-hide bar keeps to the edge (its strip stays where the pointer
# finds it), so only the sides move in.
p: one (bar (30, "left", "top", true, 4, 10), 0, geo)
check ("auto-hide bar", p/rects/0, make-rect (10, 0, 980, 30))
check ("auto-hide work", p/work, make-rect (0, 4, 1000, 796))
check ("auto-hide strip", l/toolbar-window-rect (p/rects/0, 4, "top", true), make-rect (10, 0, 980, 4))

# Margin 0 changes nothing.
var flush: l/new-bar-specs ()
flush/push (bar (24, "left", "top", false, 4, 0))
flush/push (bar (20, "left", "bottom", false, 4, 0))
var zero: list (number) ()
zero/push (0)
zero/push (0)
p: l/place-toolbars (geo, flush, zero)
check ("flush top", p/rects/0, make-rect (0, 0, 1000, 24))
check ("flush bottom", p/rects/1, make-rect (0, 780, 1000, 20))
check ("flush work", p/work, make-rect (0, 24, 1000, 756))

# The theme: "gap" is the default window entry's window_gap, a number is
# that many pixels, flush unless asked for; -3 and "wide" are refused.
var dir: x/libc/getenv ("MARGIN_THEMES")
var margin-of: [name: string.
  var t: th/load-theme ("$(dir)/$(name).toml")
  if (th/problem != "") [
    /extern/warn ("FAIL $(name): $(th/problem)")
    failures++
    return -1
  ]
  t/toolbars/0/margin
]
check-number ("margin \"gap\"", margin-of ("gap"), 12)
check-number ("margin 7", margin-of ("seven"), 7)
check-number ("no margin", margin-of ("none"), 0)
var refused: [name: string, want: string.
  th/load-theme ("$(dir)/$(name).toml")
  if (th/problem = "") [
    /extern/warn ("FAIL $(name): should be refused")
    failures++
  ] else if (not contains (th/problem, want)) [
    /extern/warn ("FAIL $(name): refused with \"$(th/problem)\", want \"$(want)\"")
    failures++
  ]
]
refused ("neg", "toolbar margin must not be negative (got -3)")
refused ("wide", "toolbar margin must be a number of pixels or \"gap\" (got \"wide\")")

if (failures > 0) [/extern/fail ("$(failures) failed")]
/extern/puts ("ok")
# (exit here, so the stub does not print the program's result after "ok")
x/libc/exit (0)
