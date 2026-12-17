# glo55.q - the window manager: it builds monitors, workspaces and toolbars
# from config.toml and the theme, then routes X events. A port of glo55
# (https://github.com/poggersinstitute/glo55) from V to Qaldron.
#
#   glo55 [-c config.toml]
#
# Config lookup (first hit wins): -c PATH, $GLO55_CONFIG, ./config.toml,
# ~/.config/glo55/config.toml. GLO55_DEBUG=1 logs more.

var (rect, insets, make-rect, uniform-insets, max-of, min-of, clamp, join, split, trim,
  starts-with, ends-with, contains, to-whole, index-of, slice, in-list, join-path, dir-of, sanitize-title, latin1-to-utf8, parse-cpu-line): use ('./base')
var x: use ('./x11')
var p: use ('./paint')
var th: use ('./theme')
var l: use ('./layout')
var cf: use ('./config')


var debugging: x/libc/getenv ("GLO55_DEBUG") != ""
var info: [s: string. /extern/warn ("glo55: " + s)]
var debug: [s: string. if (debugging) [/extern/warn ("glo55: debug: " + s)]]
var hex: [c: u64.
  var digits: "0123456789abcdef", out: bytes (), n: number (c), started: false, shift: 28
  while (shift >= 0) [
    var d: (n >> shift) & 15
    if (d != 0 or started or shift = 0) [
      out ++ digits/byte-at (d)
      started: true
    ]
    shift: shift - 4
  ]
  "0x" + out/text ()
]

#
# State
#

var cfg: cf/new-config ()
var config-path: ""
var orig-tz: x/libc/getenv ("TZ")
var thm: th/load-theme ("")
var monitors: list (*l/monitor) ()
var layouts: list (*l/tiling) ()
var windows: list (*l/window) ()
var none-window: l/new-window (u64 (0))
var active-monitor: 0
var focused-client: u64 (0)
var running: true
var collapse-seq: 0
var bound-codes: list (number) ()
var bound-mods: list (number) ()
var bound-actions: list (*cf/binding) ()
# frames and toolbars that carry a shape, and its fingerprint
# (a table in a type, so that forget-shape can put a rebuilt one in its place)
var shape-table: type [entries: table (string, string) ()]
var shaped: shape-table ()
# the last logged layout of each bar's workspace buttons
var buttons-desc: table (string, string) ()
var frame-hover-win: u64 (0)
var frame-hover-action: ""
var frame-pressed-win: u64 (0)
var frame-pressed-action: ""
var cpu-percent: 0
var cpu-prev-total: i64 (0)
var cpu-prev-idle: i64 (0)
var cpu-last-sec: i64 (0)

var key-of: [w: u64. "$(number (w))"]
var fallback-titles: [. *["1", "2", "3", "4", "5"]]
var clock: [. cf/clock-text (cfg)]
var date: [. cf/date-text (cfg)]

#
# Lookup
#

var find-window: [c: u64.
  var found: none-window
  if (c != u64 (0)) [windows/each [w. if (w/id = c) [found: w]]]
  found
]
# by client or by frame
var find-by-any: [c: u64.
  var found: none-window
  if (c != u64 (0)) [windows/each [w. if (w/id = c or w/frame = c) [found: w]]]
  found
]
var monitor-of: [c: u64.
  var at: -1, i: 0
  while (at < 0 and i < monitors/length) [
    if (monitors/$i/has-window (c)) [at: i]
    i++
  ]
  at
]
var monitor-at: [px: number, py: number.
  var at: -1, i: 0
  while (at < 0 and i < monitors/length) [
    if (monitors/$i/geometry/contains (px, py)) [at: i]
    i++
  ]
  at
]
var window-theme: [m: number. thm/windows/$(th/pick-section (thm/windows, m))]
var monitor-titles: [i: number.
  if (i < cfg/monitors/length) [cfg/monitors/$i/names] else [fallback-titles ()]
]
var spec-rect: [m: number, c: u64.
  var r: rect (), found: false
  monitors/$(m)/workspaces/each [ws.
    var i: ws/index-of (c)
    if (i >= 0 and not found) [
      r: ws/windows/$i/r
      found: true
    ]
  ]
  r
]
var set-spec-rect: [m: number, c: u64, r: rect.
  monitors/$(m)/workspaces/each [ws.
    var i: ws/index-of (c)
    if (i >= 0) [ws/windows/$i/r: r]
  ]
]
var frame-rect: [r: rect, ins: insets.
  make-rect (r/x - ins/left, r/y - ins/top, r/width + ins/left + ins/right, r/height + ins/top + ins/bottom)
]
var insets-of: [w: *l/window, m: number.
  if (w/fullscreen) [insets ()] else [window-theme (m)/frame-insets ()]
]
# The frame's size (origin 0, 0): the bar of a rolled-up window, else the
# client and its insets.
var frame-bounds: [w: *l/window, m: number.
  var r: spec-rect (m, w/id)
  if (w/collapsed) [return make-rect (0, 0, r/width, r/height)]
  var ins: insets-of (w, m)
  make-rect (0, 0, r/width + ins/left + ins/right, r/height + ins/top + ins/bottom)
]
var frame-screen-rect: [w: *l/window.
  var m: monitor-of (w/id)
  if (m < 0) [return rect ()]
  var r: spec-rect (m, w/id)
  if (w/collapsed) [r] else [frame-rect (r, insets-of (w, m))]
]
var focused-title: [m: number.
  var ws: monitors/$(m)/current ()
  var i: ws/index-of (ws/focused)
  if (i >= 0) [ws/windows/$i/info/title] else [""]
]
# A bar by its X window: monitor * 64 + bar, or -1.
var toolbar-loc: [w: u64.
  var at: -1, i: 0
  while (i < monitors/length) [
    var j: 0
    while (j < monitors/$i/toolbars/length) [
      if (monitors/$i/toolbars/$j/win = w and w != u64 (0)) [at: i * 64 + j]
      j++
    ]
    i++
  ]
  at
]
var bar-of: [loc: number. monitors/$(loc / 64)/toolbars/$(loc % 64)]
var bar-theme: [tb: *l/toolbar. thm/toolbars/$(tb/theme-index)]
var bar-label: [m: number, b: number. if (b = 0) ["monitor $(m) toolbar"] else ["monitor $(m) toolbar $(b)"]]

var get-title: [w: u64.
  var clean: [s: string. sanitize-title (s)]
  var utf8: x/atom ("UTF8_STRING")
  var net: x/read-raw-property (w, x/atom ("_NET_WM_NAME"))
  if (net/kind = utf8) [return sanitize-title (net/data)]
  if (net/kind = x/xa-string) [return latin1-to-utf8 (net/data)]
  var old: x/read-raw-property (w, x/xa-wm-name)
  if (old/kind = utf8) [return sanitize-title (old/data)]
  if (old/kind = x/xa-string) [return latin1-to-utf8 (old/data)]
  if (old/kind != u64 (0)) [
    var s: x/compound-to-utf8 (w, x/xa-wm-name, clean)
    if (s != "") [return s]
    info ("warning: window $(hex (w)): cannot convert WM_NAME of type $(number (old/kind)) (locale not set up for it?)")
  ]
  ""
]

#
# Shapes
#

var cut-shape: [w: u64, mask: *p/shape-mask.
  var bits: mask/pack ()
  var k: p/shape-key (bits, mask/w, mask/h)
  if (shaped/entries/has (key-of (w))) [if (shaped/entries/$(key-of (w)) = k) [return nil]]
  x/set-shape (w, mask/w, mask/h, bits)
  shaped/entries/$(key-of (w)): k
]
# Forgets a window's shape (it's gone): tables keep their keys, so the
# table is rebuilt without it.
var forget-shape: [w: u64.
  var k: key-of (w)
  if (not shaped/entries/has (k)) [return nil]
  var kept: shape-table ()
  shaped/entries/each [key, v. if (key != k) [kept/entries/$(key): v]]
  shaped: kept
]
var unshape: [w: u64.
  if (shaped/entries/has (key-of (w)) and shaped/entries/$(key-of (w)) != "") [
    x/clear-shape (w)
    shaped/entries/$(key-of (w)): ""
  ]
]

#
# Frames
#

var active-states-for: [c: u64.
  var st: list (string) ()
  if (c != u64 (0) and c = focused-client) [st/push ("focused")]
  if (find-window (c)/collapsed) [st/push ("collapsed")]
  st
]
var element-states: [w: *l/window, e: *th/element, base: list (string).
  var st: list (string) ()
  base/each [s. st/push (s)]
  if (e/action != "" and w/id = frame-hover-win and e/action = frame-hover-action) [st/push ("hover")]
  if (e/action != "" and w/id = frame-pressed-win and e/action = frame-pressed-action) [
    st/push ("pressed")
    st/push ("clicked")
  ]
  st
]
var frame-vars: [w: *l/window, m: number, states: list (string).
  var rt: th/new-vars ()
  rt/put ("title", w/title)
  rt/put ("workspace", monitors/$(m)/active-title ())
  rt/put ("time", clock ())
  rt/put ("date", date ())
  window-theme (m)/resolve-vars (thm/vars, states, rt)
]

var draw-frame: [w: *l/window.
  var m: monitor-of (w/id)
  if (m < 0 or w/frame = u64 (0)) [return nil]
  var r: spec-rect (m, w/id)
  var sec: window-theme (m)
  var ins: insets-of (w, m)
  var fb: frame-bounds (w, m)
  if (fb/width <= 0 or fb/height <= 0) [return nil]
  if (w/fullscreen) [
    unshape (w/frame)
    return nil
  ]
  var states: active-states-for (w/id)
  var vars: frame-vars (w, m, states)
  var cv: p/scratch-canvas (fb/width, fb/height)
  cv/clear (0)
  sec/elements/each [e.
    if (e/active-in (element-states (w, e, states))) [e/render (cv, fb, vars)]
  ]
  if (sec/shaped) [
    var mask: p/new-shape-mask (fb/width, fb/height)
    sec/elements/each [e.
      if (e/active-in (element-states (w, e, states))) [e/mark-shape (fb, vars, mask)]
    ]
    if (not w/collapsed) [mask/mark-rect (make-rect (ins/left, ins/top, r/width, r/height))]
    cut-shape (w/frame, mask)
  ]
  p/present (cv, w/frame)
]
var redraw-frame: [c: u64.
  var w: find-window (c)
  if (w/id != u64 (0) and w/visible) [draw-frame (w)]
]

#
# Toolbars
#

var uses-cpu: [sec: *th/section.
  var hit: false
  sec/elements/each [e. if (contains (e/fill, "\$cpu") or contains (e/content, "\$cpu")) [hit: true]]
  if (sec/has-buttons) [
    sec/buttons/elements/each [e. if (contains (e/fill, "\$cpu") or contains (e/content, "\$cpu")) [hit: true]]
  ]
  hit
]

var button-width-for: [wb: *th/workspace-buttons, title: string, n: number, st: list (string), base: *th/var-set.
  var rt: th/new-vars ()
  rt/put ("workspace", title)
  rt/put ("number", "$(n)")
  var bv: wb/resolve-vars (base, st, rt)
  var tw: 0
  var li: wb/label-index (st)
  if (li >= 0) [
    var lbl: wb/elements/$(li)
    var f: p/font-for (th/font-pattern (th/substitute (lbl/font, bv), lbl/size))
    tw: f/width (th/apply-transform (th/substitute (lbl/content, bv), lbl/transform))
  ]
  wb/button-width (tw)
]

# How wide an auto_width bar wants to be: as far right as its content reaches.
var wanted-width: [sec: *th/section, titles: list (string).
  if (not sec/auto-width) [return if (sec/width > 0) [sec/width] else [0]]
  var dummy: make-rect (0, 0, 4096, sec/height)
  var end: 0
  sec/elements/each [e.
    if (e/where/right/edge != 2) [
      var r: e/where/resolve (dummy)
      if (r/right () > end) [end: r/right ()]
    ]
  ]
  if (sec/has-buttons) [
    var wb: sec/buttons
    var region: wb/where/resolve (dummy)
    var total: 0, i: 0
    # (measured with the bar's own variables, as it's drawn: with none, a
    # font of "$font" is looked up by that name and the width is a guess)
    var base: sec/resolve-vars (thm/vars, list (string) (), th/new-vars ())
    while (i < titles/length) [
      total: total + button-width-for (wb, titles/$i, i + 1, th/button-states (false, false, false, false), base)
      if (i < titles/length - 1) [total: total + wb/spacing]
      i++
    ]
    var pad: 4
    if (wb/where/right/edge = 2) [pad: max-of (0, 0 - wb/where/right/offset)]
    if (region/x + total + pad > end) [end: region/x + total + pad]
  ]
  max-of (16, max-of (end, sec/width))
]

var bar-window-rect: [tb: *l/toolbar.
  var sec: bar-theme (tb)
  l/toolbar-window-rect (tb/r, sec/hidden-height, sec/position, tb/hidden)
]

var place-toolbar: [m: number, b: number.
  var mon: monitors/$(m)
  var tb: mon/toolbars/$(b)
  var sec: bar-theme (tb)
  var titles: list (string) ()
  mon/workspaces/each [ws. titles/push (ws/title)]
  var nr: l/toolbar-resize-rect (l/toolbar-side-area (mon/geometry, sec/margin), tb/r, wanted-width (sec, titles), sec/align)
  if (nr/same (tb/r)) [return nil]
  tb/r: nr
  debug ("$(bar-label (m, b)) rect: $(nr/x):$(nr/y):$(nr/width):$(nr/height)")
  var wr: bar-window-rect (tb)
  x/move-resize (tb/win, wr/x, wr/y, wr/width, wr/height)
]

var toolbar-signature: [m: number, b: number.
  var mon: monitors/$(m)
  var parts: list (string) ()
  mon/workspaces/each [ws. parts/push (ws/title + ":" + (if (ws/windows/length > 0) ["true"] else ["false"]))]
  var tb: mon/toolbars/$(b)
  var cpu: if (uses-cpu (bar-theme (tb))) ["$(cpu-percent)"] else [""]
  var act: if (m = active-monitor) ["true"] else ["false"]
  var hid: if (tb/hidden) ["true"] else ["false"]
  act + "|$(mon/active)|" + join (parts, ",") + "|" + focused-title (m) + "|" + clock () + "|" + date () +
    "|" + cpu + "|$(tb/hover)|$(tb/pressed)|" + hid
]

var button-states-of: [m: number, b: number, i: number, layout-only: flag.
  var mon: monitors/$(m)
  var tb: mon/toolbars/$(b)
  var hover: not layout-only and tb/hover = i
  var pressed: hover and tb/pressed = i
  th/button-states (i = mon/active, mon/workspaces/$i/windows/length > 0, hover, pressed)
]

var draw-workspace-buttons: [m: number, b: number, wb: *th/workspace-buttons, cv: p/canvas, bounds: rect, bar-vars: *th/var-set.
  var mon: monitors/$(m)
  var n: mon/workspaces/length
  var region: wb/where/resolve (bounds)
  var widths: list (number) (), i: 0
  while (i < n) [
    widths/push (button-width-for (wb, mon/workspaces/$i/title, i + 1, button-states-of (m, b, i, true), bar-vars))
    i++
  ]
  var rects: th/layout-buttons (region, widths, wb/spacing, wb/align, wb/button-height)
  var tb: mon/toolbars/$(b)
  var parts: list (string) ()
  rects/each [r. parts/push ("$(r/x):$(r/y):$(r/width):$(r/height)")]
  var desc: join (parts, ",")
  var k: key-of (tb/win)
  if (not buttons-desc/has (k) or buttons-desc/$(k) != desc) [
    buttons-desc/$(k): desc
    debug ("$(bar-label (m, b)) workspace buttons: $(desc)")
  ]
  tb/buttons: rects
  i: 0
  while (i < rects/length) [
    var st: button-states-of (m, b, i, false)
    var rt: th/new-vars ()
    rt/put ("workspace", mon/workspaces/$i/title)
    rt/put ("number", "$(i + 1)")
    var bv: wb/resolve-vars (bar-vars, st, rt)
    var r: rects/$i
    wb/elements/each [e. if (e/active-in (st)) [e/render-in (cv, bounds, r, bv)]]
    i++
  ]
]

var draw-one-toolbar: [m: number, b: number, force: flag.
  var tb: monitors/$(m)/toolbars/$(b)
  var sig: toolbar-signature (m, b)
  if (not force and tb/last-drawn = sig) [return nil]
  tb/last-drawn: sig
  debug ("$(bar-label (m, b)) repaint")
  place-toolbar (m, b)
  var sec: bar-theme (tb)
  var wr: bar-window-rect (tb)
  if (wr/width <= 0 or wr/height <= 0) [return nil]
  var states: list (string) ()
  if (m = active-monitor) [states/push ("focused")]
  if (tb/hidden) [states/push ("hidden")]
  var rt: th/new-vars ()
  rt/put ("title", focused-title (m))
  rt/put ("workspace", monitors/$(m)/active-title ())
  rt/put ("workspaces", monitors/$(m)/workspace-list ())
  rt/put ("time", clock ())
  rt/put ("date", date ())
  rt/put ("cpu", "$(cpu-percent)")
  var vars: sec/resolve-vars (thm/vars, states, rt)
  var bounds: make-rect (0, 0, wr/width, wr/height)
  var cv: p/scratch-canvas (wr/width, wr/height)
  cv/clear (0)
  sec/elements/each [e. if (e/active-in (states)) [e/render (cv, bounds, vars)]]
  if (sec/has-buttons and not tb/hidden) [
    draw-workspace-buttons (m, b, sec/buttons, cv, bounds, vars)
  ] else [
    tb/buttons: list (rect) ()
  ]
  if (sec/shaped) [
    var mask: p/new-shape-mask (wr/width, wr/height)
    sec/elements/each [e. if (e/active-in (states)) [e/mark-shape (bounds, vars, mask)]]
    tb/buttons/each [r. mask/mark-rect (r)]
    cut-shape (tb/win, mask)
  ] else [
    unshape (tb/win)
  ]
  p/present (cv, tb/win)
  x/flush ()
]
var draw-toolbar: [m: number, force: flag.
  var b: 0
  while (b < monitors/$(m)/toolbars/length) [
    draw-one-toolbar (m, b, force)
    b++
  ]
]
var draw-all-toolbars: [force: flag.
  var i: 0
  while (i < monitors/length) [
    draw-toolbar (i, force)
    i++
  ]
]

# Matches a monitor's bars to the theme: picks its toolbar entries, lays
# them out in rows and creates, moves or destroys their windows.
var sync-toolbars: [m: number.
  var mon: monitors/$(m)
  var titles: monitor-titles (m)
  var indices: th/pick-toolbar-sections (thm/toolbars, m)
  var specs: l/new-bar-specs (), widths: list (number) ()
  indices/each [ti.
    var sec: thm/toolbars/$(ti)
    widths/push (wanted-width (sec, titles))
    specs/push (l/new-bar-spec (sec/height, sec/align, sec/position, sec/auto-hide, sec/hidden-height, sec/margin))
  ]
  var placed: l/place-toolbars (mon/geometry, specs, widths)
  var b: 0
  while (b < indices/length) [
    if (b >= mon/toolbars/length) [mon/toolbars/push (l/new-toolbar ())]
    var tb: mon/toolbars/$(b)
    tb/theme-index: indices/$(b)
    tb/r: placed/rects/$(b)
    tb/hover: -1
    tb/pressed: -1
    tb/buttons: list (rect) ()
    tb/last-drawn: ""
    tb/hidden: thm/toolbars/$(indices/$(b))/auto-hide
    tb/pointer-inside: false
    tb/hide-at: i64 (0)
    var wr: bar-window-rect (tb)
    if (tb/win = u64 (0)) [
      tb/win: x/create-bar (wr/x, wr/y, wr/width, wr/height)
      x/map-window (tb/win)
    ] else [
      x/move-resize (tb/win, wr/x, wr/y, wr/width, wr/height)
    ]
    debug ("$(bar-label (m, b)) rect: $(tb/r/x):$(tb/r/y):$(tb/r/width):$(tb/r/height)")
    b++
  ]
  if (mon/toolbars/length > indices/length) [
    var kept: list (*l/toolbar) ()
    b: 0
    mon/toolbars/each [tb.
      if (b < indices/length) [kept/push (tb)] else [
        forget-shape (tb/win)
        x/destroy-window (tb/win)
      ]
      b++
    ]
    mon/toolbars: kept
  ]
  mon/work-area: l/apply-margins (placed/work, thm/margins)
]

# Auto-hide: tucks a bar to its strip at the monitor edge, or shows it.
var set-toolbar-hidden: [loc: number, hidden: flag.
  var tb: bar-of (loc)
  if (tb/hidden = hidden) [return nil]
  tb/hidden: hidden
  if (hidden) [tb/hide-at: i64 (0)]
  var wr: bar-window-rect (tb)
  debug ("$(bar-label (loc / 64, loc % 64)) " + (if (hidden) ["hidden"] else ["shown"]) + ": $(wr/x):$(wr/y):$(wr/width):$(wr/height)")
  x/move-resize (tb/win, wr/x, wr/y, wr/width, wr/height)
  if (not hidden) [x/raise-window (tb/win)]
  draw-one-toolbar (loc / 64, loc % 64, true)
]
# A workspace switch shows a monitor's auto-hide bars for their reveal_ms.
var reveal-toolbars: [m: number.
  var b: 0
  while (b < monitors/$(m)/toolbars/length) [
    var tb: monitors/$(m)/toolbars/$(b)
    var sec: bar-theme (tb)
    if (sec/auto-hide and sec/reveal-ms > 0) [
      set-toolbar-hidden (m * 64 + b, false)
      if (not tb/pointer-inside) [tb/hide-at: x/now-ms () + i64 (sec/reveal-ms)]
    ]
    b++
  ]
]
# Hides the bars whose time is up; how long until the next one is (ms).
var hide-due-toolbars: [limit: number.
  var now: x/now-ms ()
  var wait: i64 (limit), m: 0
  while (m < monitors/length) [
    var b: 0
    while (b < monitors/$(m)/toolbars/length) [
      var tb: monitors/$(m)/toolbars/$(b)
      if (tb/hide-at != i64 (0) and not tb/hidden) [
        if (tb/pointer-inside) [tb/hide-at: i64 (0)]
        else if (now >= tb/hide-at) [set-toolbar-hidden (m * 64 + b, true)]
        else if (tb/hide-at - now < wait) [wait: tb/hide-at - now]
      ]
      b++
    ]
    m++
  ]
  number (wait)
]

#
# Layout and focus
#

var place-window: [w: *l/window, r: rect.
  var m: monitor-of (w/id)
  if (m < 0) [return nil]
  var ins: insets-of (w, m)
  if (w/collapsed) [
    x/move-resize (w/frame, r/x, r/y, r/width, r/height)
    x/move-window (w/id, ins/left, r/height)
    return nil
  ]
  var fr: frame-rect (r, ins)
  x/move-resize (w/frame, fr/x, fr/y, fr/width, fr/height)
  x/move-resize (w/id, ins/left, ins/top, r/width, r/height)
]

var apply-layout: [m: number.
  var mon: monitors/$(m)
  var ws: mon/current ()
  var moved: l/arrange-specs (layouts/$(m), ws/windows, mon/work-area)
  moved/each [i. place-window (ws/windows/$i/info, ws/windows/$i/r)]
  moved/each [i. if (ws/windows/$i/info/visible) [draw-frame (ws/windows/$i/info)]]
]

# The visible fullscreen window on c's monitor (0 if none).
var fullscreen-window: [c: u64.
  var m: monitor-of (c)
  if (m < 0) [return u64 (0)]
  var found: u64 (0)
  monitors/$(m)/current ()/windows/each [s.
    if (s/info/fullscreen and s/info/visible and found = u64 (0)) [found: s/info/id]
  ]
  found
]
var is-covered: [w: *l/window. not w/floating and fullscreen-window (w/id) != u64 (0)]
var focused-is-fullscreen: [. find-window (focused-client)/fullscreen]

# Floating windows stay above the tiled ones: a floating window is raised,
# a tiled one goes just under the lowest floating frame.
var restack: [w: *l/window.
  if (w/floating) [
    x/raise-window (w/frame)
    return nil
  ]
  var done: false
  x/existing-windows ()/each [o.
    if (not done) [
      var other: find-by-any (o)
      if (other/id != u64 (0) and other/frame = o and other/floating) [
        x/stack-below (w/frame, o)
        done: true
      ]
    ]
  ]
]

var focus-window: [c: u64.
  var old: focused-client
  var m: active-monitor
  if (c != u64 (0)) [
    var w: find-window (c)
    if (w/id = u64 (0) or not w/visible) [return nil]
    m: monitor-of (c)
    if (m < 0) [return nil]
    active-monitor: m
    monitors/$(m)/current ()/focus (c)
    x/set-input-focus (c)
  ] else [
    x/set-input-focus (x/root-id ())
    if (m < monitors/length) [monitors/$(m)/current ()/focus (u64 (0))]
  ]
  focused-client: c
  if (old != c) [
    redraw-frame (old)
    redraw-frame (c)
    draw-all-toolbars (false)
  ]
]

var set-monitor-as-active: [m: number.
  if (m = active-monitor or m < 0 or m >= monitors/length) [return nil]
  var old: active-monitor
  active-monitor: m
  focus-window (monitors/$(m)/current ()/focused)
  draw-toolbar (old, true)
  draw-toolbar (m, true)
]

# Puts the pointer on the focused window (where no floating window covers
# it), or the middle of the work area.
var warp-pointer-to-focus: [m: number.
  var mon: monitors/$(m)
  var ws: mon/current ()
  var i: ws/index-of (ws/focused)
  if (i < 0) [
    x/warp-pointer (mon/work-area/center-x (), mon/work-area/center-y ())
    return nil
  ]
  var w: ws/windows/$i/info
  var covers: list (rect) ()
  if (w/floating) [restack (w)] else [
    ws/windows/each [s. if (s/info/floating) [covers/push (frame-screen-rect (s/info))]]
  ]
  var spot: l/open-point (ws/windows/$i/r, covers)
  if (spot/found) [x/warp-pointer (spot/x, spot/y)]
]

var settle-pointer: [.
  x/drop-enter-events ()
  x/watch-pointer (true)
]

var on-window-hover: [c: u64.
  var w: find-by-any (c)
  if (w/id = u64 (0) or not w/visible or w/id = focused-client or is-covered (w)) [return nil]
  focus-window (w/id)
]

var on-pointer-moved: [.
  var ps: x/query-pointer ()
  if (ps/button-down) [return nil]
  x/watch-pointer (false)
  on-window-hover (ps/child)
]

var publish-desktop: [c: u64.
  var done: false
  monitors/each [mon.
    var i: 0
    while (i < mon/workspaces/length) [
      if (not done and mon/workspaces/$i/has (c)) [
        var v: list (i64) ()
        v/push (i64 (i))
        x/set-cardinals (c, x/atom ("_NET_WM_DESKTOP"), v)
        done: true
      ]
      i++
    ]
  ]
]

#
# Workspaces, rolling up, fullscreen
#

var switch-workspace-ex: [m: number, idx: number, warp: flag.
  var mon: monitors/$(m)
  var plan: l/switch-to (mon, idx)
  if (not plan/ok) [
    info ("monitor $(m) has no workspace $(idx + 1)")
    return nil
  ]
  plan/hide/each [id.
    var w: find-window (id)
    if (w/id != u64 (0)) [
      w/visible: false
      x/unmap-window (w/frame)
    ]
  ]
  apply-layout (m)
  mon/current ()/windows/each [s. place-window (s/info, s/r)]
  plan/show/each [id.
    var w: find-window (id)
    if (w/id != u64 (0)) [
      w/visible: true
      x/map-window (w/frame)
      draw-frame (w)
    ]
  ]
  info ("monitor $(m): workspace \"" + mon/active-title () + "\"")
  var ws: mon/current ()
  var focus-id: ws/focused
  if (focus-id = u64 (0)) [focus-id: ws/fallback-focus (0)]
  focused-client: u64 (0)
  focus-window (focus-id)
  if (warp) [warp-pointer-to-focus (m)]
  reveal-toolbars (m)
  draw-toolbar (m, true)
]
var switch-workspace: [m: number, idx: number. switch-workspace-ex (m, idx, true)]

var warp-focused: [m: number, idx: number.
  var c: focused-client
  if (c = u64 (0)) [return nil]
  var mon: monitors/$(m)
  if (not mon/current ()/has (c)) [return nil]
  var plan: l/warp-to (mon, c, idx)
  if (not plan/ok) [return nil]
  plan/hide/each [id.
    var w: find-window (id)
    if (w/id != u64 (0)) [
      w/visible: false
      x/unmap-window (w/frame)
    ]
  ]
  info ("window $(hex (c)) warped to workspace \"" + mon/workspaces/$(idx)/title + "\"")
  publish-desktop (c)
  apply-layout (m)
  focused-client: u64 (0)
  focus-window (mon/current ()/focused)
  warp-pointer-to-focus (m)
  draw-toolbar (m, true)
]

var collapse-window: [m: number, c: u64.
  var mon: monitors/$(m)
  var w: find-window (c)
  if (w/id = u64 (0) or not mon/current ()/has (c) or w/collapsed) [return nil]
  if (w/floating) [
    info ("window $(hex (c)) is floating (a dialog): not rolled up")
    return nil
  ]
  collapse-seq++
  w/collapsed-at: collapse-seq
  w/collapsed: true
  var ws: mon/current ()
  var idx: ws/index-of (c)
  info ("rolled up window $(hex (c)) (slot $(idx))")
  apply-layout (m)
  place-window (w, spec-rect (m, c))
  draw-frame (w)
  if (focused-client = c) [
    ws/focus (ws/fallback-focus (idx))
    focused-client: u64 (0)
    focus-window (ws/focused)
    warp-pointer-to-focus (m)
  ]
  draw-toolbar (m, true)
]

var restore-window: [m: number, c: u64.
  var w: find-window (c)
  if (w/id = u64 (0) or not w/collapsed) [return nil]
  w/collapsed: false
  apply-layout (m)
  place-window (w, spec-rect (m, c))
  draw-frame (w)
  info ("unrolled window $(hex (c))")
  focused-client: u64 (0)
  focus-window (c)
  warp-pointer-to-focus (m)
  draw-toolbar (m, true)
]

var toggle-collapse: [c: u64.
  var w: find-window (c)
  var m: monitor-of (c)
  if (w/id = u64 (0) or m < 0) [return nil]
  if (w/collapsed) [restore-window (m, c)] else [collapse-window (m, c)]
]

var restore-last: [m: number.
  var ws: monitors/$(m)/current ()
  var f: find-window (ws/focused)
  if (f/id != u64 (0) and f/collapsed) [
    restore-window (m, f/id)
    return nil
  ]
  var c: ws/last-collapsed ()
  if (c != u64 (0)) [restore-window (m, c)]
]

var set-fullscreen: [c: u64, on: flag.
  var w: find-window (c)
  var m: monitor-of (c)
  if (w/id = u64 (0) or m < 0 or w/fullscreen = on) [return nil]
  var geo: monitors/$(m)/geometry
  if (on) [
    if (w/collapsed) [w/collapsed: false]
    w/was-floating: w/floating
    w/saved-rect: spec-rect (m, c)
    w/fullscreen: true
    w/floating: true
    set-spec-rect (m, c, geo)
  ] else [
    w/fullscreen: false
    w/floating: w/was-floating
    if (w/was-floating) [set-spec-rect (m, c, w/saved-rect)]
  ]
  var state: list (u64) ()
  if (on) [state/push (x/atom ("_NET_WM_STATE_FULLSCREEN"))]
  x/set-atoms (c, x/atom ("_NET_WM_STATE"), state)
  info ("window $(hex (c)) " + (if (on) ["is now fullscreen"] else ["left fullscreen"]))
  apply-layout (m)
  place-window (w, spec-rect (m, c))
  draw-frame (w)
  if (w/visible) [
    restack (w)
    focused-client: u64 (0)
    focus-window (c)
    var r: spec-rect (m, c)
    x/send-configure-notify (c, r/x, r/y, r/width, r/height, 0)
  ]
  draw-toolbar (m, true)
]
var toggle-fullscreen: [c: u64.
  var w: find-window (c)
  if (w/id != u64 (0)) [set-fullscreen (c, not w/fullscreen)]
]

#
# Managing windows
#

var on-window-open-ex: [c: u64, r0: rect, ignore-unmaps: number, pmon: number, pws: number, pidx: number, pcollapsed: flag.
  if (find-window (c)/id != u64 (0) or monitors/length = 0) [return nil]
  var adopted: pmon >= 0
  var m: if (adopted and pmon < monitors/length) [pmon] else [active-monitor]
  var mon: monitors/$(m)
  var ws-idx: if (adopted and pws >= 0) [clamp (pws, 0, mon/workspaces/length - 1)] else [mon/active]
  var w: l/new-window (c)
  w/title: get-title (c)
  w/ignore-unmaps: ignore-unmaps
  if (x/is-transient (c)) [w/floating: true]
  var ins: window-theme (m)/frame-insets ()
  var initial: r0
  if (w/floating and r0/x = 0 and r0/y = 0) [
    var wa: mon/work-area
    initial: make-rect (wa/center-x () - r0/width / 2, wa/center-y () - r0/height / 2, r0/width, r0/height)
  ]
  var fr: frame-rect (initial, ins)
  w/frame: x/create-frame (fr/x, fr/y, fr/width, fr/height)
  x/select-input (c, x/property-change-mask | x/enter-window-mask)
  x/add-to-save-set (c)
  x/set-border-width (c, 0)
  x/reparent (c, w/frame, ins/left, ins/top)
  x/move-resize (c, ins/left, ins/top, initial/width, initial/height)
  var on-active: ws-idx = mon/active
  var ws: mon/workspaces/$(ws-idx)
  var prev-focus: ws/focused
  w/visible: on-active
  if (pcollapsed and not w/floating) [
    collapse-seq++
    w/collapsed-at: collapse-seq
    w/collapsed: true
  ]
  windows/push (w)
  restack (w)
  if (pidx >= 0) [ws/add-at (w, initial, pidx)] else [ws/add (w, initial)]
  if (on-active) [
    apply-layout (m)
    place-window (w, spec-rect (m, c))
  ]
  x/map-window (c)
  if (on-active) [x/map-window (w/frame)]
  info ("managing window $(hex (c)) \"" + w/title + "\" on monitor $(m) workspace \"" + ws/title + "\"")
  publish-desktop (c)
  if (x/has-atom-in (c, x/atom ("_NET_WM_STATE"), x/atom ("_NET_WM_STATE_FULLSCREEN"))) [set-fullscreen (c, true)]
  if (on-active and not adopted) [
    focus-window (if (is-covered (w)) [prev-focus] else [c])
  ]
  draw-toolbar (m, true)
]
var on-window-open: [c: u64, r: rect. on-window-open-ex (c, r, 0, -1, -1, -1, false)]

var on-window-close: [c: u64, destroyed: flag.
  var w: find-window (c)
  if (w/id = u64 (0)) [return nil]
  var m: monitor-of (c)
  if (not destroyed and m >= 0) [
    var r: spec-rect (m, c)
    x/reparent (c, x/root-id (), r/x, r/y)
  ]
  if (frame-hover-win = c) [
    frame-hover-win: u64 (0)
    frame-hover-action: ""
  ]
  if (frame-pressed-win = c) [
    frame-pressed-win: u64 (0)
    frame-pressed-action: ""
  ]
  x/destroy-window (w/frame)
  forget-shape (w/frame)
  var was-focused: focused-client = c
  monitors/each [mon. mon/remove-window (c)]
  var kept: list (*l/window) ()
  windows/each [o. if (o/id != c) [kept/push (o)]]
  windows: kept
  info ("window $(hex (c)) gone (" + (if (destroyed) ["destroyed"] else ["withdrawn"]) + ")")
  if (m >= 0) [
    apply-layout (m)
    if (was-focused or focused-client = u64 (0)) [
      focused-client: u64 (0)
      focus-window (monitors/$(m)/current ()/focused)
    ]
    draw-toolbar (m, true)
  ]
]

# Windows already up when glo55 starts (or restarts: then each knows its
# monitor, workspace and slot from _GLO55_WORKSPACE).
var adopt-existing-windows: [.
  var ids: list (u64) (), rs: list (rect) (), unmaps: list (number) ()
  var pm: list (number) (), pw: list (number) (), pi: list (number) (), pc: list (number) ()
  var ws-atom: x/atom ("_GLO55_WORKSPACE")
  x/existing-windows ()/each [w.
    var a: x/get-attributes (w)
    if (a/ok and not a/override-redirect) [
      var saved: x/get-longs (w, ws-atom)
      var has-place: saved/ok and saved/items/length >= 4
      if (a/viewable or has-place) [
        x/delete-property (w, ws-atom)
        # (insertion sort by saved slot, so add-at rebuilds each order)
        var slot: if (has-place) [number (saved/items/2)] else [-1]
        var at: ids/length
        while (at > 0 and pi/$(at - 1) > slot) [at: at - 1]
        var insert-n: [xs: list (number), v: number.
          xs/push (v)
          var j: xs/length - 1
          while (j > at) [
            xs/$(j): xs/$(j - 1)
            j: j - 1
          ]
          xs/$(at): v
        ]
        ids/push (w)
        rs/push (make-rect (a/x, a/y, a/width, a/height))
        var j: ids/length - 1
        while (j > at) [
          ids/$(j): ids/$(j - 1)
          rs/$(j): rs/$(j - 1)
          j: j - 1
        ]
        ids/$(at): w
        rs/$(at): make-rect (a/x, a/y, a/width, a/height)
        insert-n (unmaps, if (a/viewable) [1] else [0])
        insert-n (pm, if (has-place) [number (saved/items/0)] else [-1])
        insert-n (pw, if (has-place) [number (saved/items/1)] else [-1])
        insert-n (pi, slot)
        insert-n (pc, if (has-place and saved/items/3 != i64 (0)) [1] else [0])
      ]
    ]
  ]
  var i: 0
  while (i < ids/length) [
    on-window-open-ex (ids/$i, rs/$i, unmaps/$i, pm/$i, pw/$i, pi/$i, pc/$i = 1)
    i++
  ]
  var sess-atom: x/atom ("_GLO55_SESSION")
  var sess: x/get-longs (x/root-id (), sess-atom)
  if (sess/ok) [
    x/delete-property (x/root-id (), sess-atom)
    if (sess/items/length >= 2) [
      var am: number (sess/items/0)
      if (am >= 0 and am < monitors/length) [active-monitor: am]
      var k: 0
      while (k < monitors/length) [
        if (k + 2 < sess/items/length) [
          var want: number (sess/items/$(k + 2))
          if (want >= 0 and want < monitors/$(k)/workspaces/length and want != monitors/$(k)/active) [
            switch-workspace-ex (k, want, false)
          ]
        ]
        k++
      ]
      focused-client: u64 (0)
      var target: u64 (sess/items/1)
      if (find-window (target)/id = u64 (0)) [target: monitors/$(active-monitor)/current ()/focused]
      focus-window (target)
    ]
  ] else if (ids/length > 0) [
    focused-client: u64 (0)
    focus-window (monitors/$(active-monitor)/current ()/focused)
  ]
]

#
# Title-bar buttons
#

var frame-action-at: [w: *l/window, px: number, py: number.
  var m: monitor-of (w/id)
  if (m < 0) [return ""]
  var sec: window-theme (m)
  var bounds: frame-bounds (w, m)
  var base: active-states-for (w/id)
  var vars: frame-vars (w, m, base)
  var i: sec/elements/length, found: ""
  while (i > 0 and found = "") [
    i: i - 1
    var e: sec/elements/$i
    if (e/action != "" and e/active-in (element-states (w, e, base))) [
      var r: e/where/resolve (bounds)
      if (r/contains (px, py)) [
        var hit: true
        if (e/kind = 2 or e/kind = 3) [
          var img: p/load-image (th/substitute (e/path, vars))
          if (img/w > 0) [
            var sx: p/source-axis (px - r/x, r/width, img/w, e/scale, e/cut/0, e/cut/2)
            var sy: p/source-axis (py - r/y, r/height, img/h, e/scale, e/cut/1, e/cut/3)
            hit: sx >= 0 and sy >= 0 and img/alpha (sy * img/w + sx) >= p/shape-alpha-threshold
          ]
        ]
        if (hit) [found: e/action]
      ]
    ]
  ]
  found
]

var set-frame-hover: [id: u64, act: string.
  if (act = "") [
    if (frame-hover-win = u64 (0)) [return nil]
    var old: frame-hover-win
    frame-hover-win: u64 (0)
    frame-hover-action: ""
    redraw-frame (old)
    return nil
  ]
  if (frame-hover-win = id and frame-hover-action = act) [return nil]
  var old: frame-hover-win
  frame-hover-win: id
  frame-hover-action: act
  if (old != u64 (0) and old != id) [redraw-frame (old)]
  redraw-frame (id)
]
var set-frame-pressed: [id: u64, act: string.
  frame-pressed-win: id
  frame-pressed-action: act
  set-frame-hover (id, act)
  redraw-frame (id)
]
var clear-frame-pressed: [.
  var old: frame-pressed-win
  frame-pressed-win: u64 (0)
  frame-pressed-action: ""
  if (old != u64 (0)) [redraw-frame (old)]
]
var on-frame-pointer: [fw: u64, px: number, py: number.
  var w: find-by-any (fw)
  if (w/id = u64 (0) or w/frame != fw or not w/visible) [return nil]
  set-frame-hover (w/id, frame-action-at (w, px, py))
]
var on-frame-leave: [fw: u64.
  var w: find-by-any (fw)
  if (w/id != u64 (0) and w/frame = fw) [set-frame-hover (w/id, "")]
]
var run-frame-action: [id: u64, act: string.
  if (act = "close") [x/close-window (id)]
  else if (act = "collapse") [toggle-collapse (id)]
  else if (act = "fullscreen") [toggle-fullscreen (id)]
  else [debug ("frame action \"$(act)\" is not implemented")]
]

#
# Toolbar pointer
#

var set-toolbar-hover: [loc: number, i: number.
  var tb: bar-of (loc)
  if (tb/hover != i) [debug ("$(bar-label (loc / 64, loc % 64)) hover: button $(i)")]
  tb/hover: i
]
var on-toolbar-pointer: [w: u64, px: number, py: number.
  var loc: toolbar-loc (w)
  if (loc < 0) [return nil]
  set-toolbar-hover (loc, th/button-at (bar-of (loc)/buttons, px, py))
  draw-one-toolbar (loc / 64, loc % 64, false)
]
var on-toolbar-leave: [w: u64, hide: flag.
  var loc: toolbar-loc (w)
  if (loc < 0) [return nil]
  set-toolbar-hover (loc, -1)
  var tb: bar-of (loc)
  if (hide and bar-theme (tb)/auto-hide) [
    tb/pointer-inside: false
    set-toolbar-hidden (loc, true)
  ]
  draw-one-toolbar (loc / 64, loc % 64, false)
]
var on-toolbar-enter: [w: u64.
  var loc: toolbar-loc (w)
  if (loc < 0) [return nil]
  var tb: bar-of (loc)
  if (not bar-theme (tb)/auto-hide) [return nil]
  tb/pointer-inside: true
  tb/hide-at: i64 (0)
  set-toolbar-hidden (loc, false)
]
var on-toolbar-press: [loc: number, px: number, py: number.
  var tb: bar-of (loc)
  var i: th/button-at (tb/buttons, px, py)
  set-toolbar-hover (loc, i)
  tb/pressed: i
  debug ("$(bar-label (loc / 64, loc % 64)) press: button $(i)")
  draw-one-toolbar (loc / 64, loc % 64, false)
]

#
# Keys and actions
#

var bind-keys: [.
  bound-codes: list (number) ()
  bound-mods: list (number) ()
  bound-actions: list (*cf/binding) ()
  x/ungrab-all-keys ()
  cf/add-default-bindings (cfg)
  cfg/bindings/each [b.
    var code: x/keycode-of (b/key)
    if (code = 0) [info ("keybinding \"$(b/source)\": unknown key \"$(b/key)\", ignored")] else [
      bound-codes/push (code)
      bound-mods/push (b/mods)
      bound-actions/push (b)
      x/grab-key (code, b/mods)
    ]
  ]
  info ("grabbed $(bound-codes/length) keybindings")
]

var on-path: [prog: string.
  if (contains (prog, "/")) [return x/libc/access (prog, 1) = 0]
  var found: false
  split (x/libc/getenv ("PATH"), ":")/each [d.
    if (not found and d != "") [if (x/libc/access (d + "/" + prog, 1) = 0) [found: true]]
  ]
  found
]
var spawn: [cmd: string.
  var command: cmd
  var sp: index-of (cmd, " ")
  var prog: if (sp < 0) [cmd] else [slice (cmd, 0, sp)]
  if (not on-path (prog)) [
    if (prog = "kitty" and on-path ("xterm")) [
      info ("kitty is not on PATH: falling back to xterm")
      command: "xterm"
    ] else [
      info ("cannot run \"$(cmd)\": $(prog) not found on PATH")
      return nil
    ]
  ]
  info ("exec: $(command)")
  x/libc/system (command + " >/dev/null 2>&1 &")
]

#
# Desktop background
#

var draw-desktop-background: [.
  if (thm/background = "") [return nil]
  # (decoded for this drawing only: the cache would keep a picture the size
  # of the screen that nothing draws again until the next reload)
  var img: p/decode-image (p/image-path (thm/background))
  if (img/w <= 0) [return nil]
  var w: x/width (), h: x/height ()
  var cv: p/new-canvas (w, h)
  cv/clear (0)
  var none-cut: list (number) ()
  *[0, 0, 0, 0]/each [n. none-cut/push (n)]
  var mode: if (thm/background-scale = "stretch") [2] else if (thm/background-scale = "none") [0] else [1]
  if (thm/background-scale = "frame" and thm/background-slice/length = 4) [
    monitors/each [mon.
      var g: mon/geometry
      var framed: p/frame-background (img, g/width, g/height, thm/background-slice)
      p/draw-image (cv, g, framed, 0, none-cut)
    ]
  ] else [
    var area: make-rect (0, 0, w, h)
    var pic: img
    if (thm/background-scale = "cover") [
      area: p/cover-rect (w, h, img/w, img/h)
      mode: 2
    ]
    if (thm/background-filter = "linear" and mode = 2) [
      pic: p/scale-bilinear (img, area/width, area/height)
      mode: 0
    ]
    p/draw-image (cv, area, pic, mode, none-cut)
  ]
  var pm: x/create-pixmap (w, h)
  p/present (cv, pm)
  x/set-root-background-pixmap (pm)
  x/free-pixmap (pm)
]
var set-desktop-color: [.
  var desk: if (thm/vars/has ("desktop_color")) [thm/vars/get ("desktop_color")] else ["#1b1f2a"]
  var pc: p/parse-color (desk)
  if (pc/ok) [x/set-root-background (p/pixel-of (pc/c))]
]

#
# CPU meter ($cpu)
#

var stat-buf: memory/allocate (512)
var sample-cpu: [.
  var now: x/now-ms () / i64 (1000)
  if (now = cpu-last-sec) [return nil]
  cpu-last-sec: now
  var fd: x/libc/open-file ("/proc/stat", 0)
  if (fd < 0) [return nil]
  var n: number (x/libc/read-into (fd, u64 (stat-buf), u64 (511)))
  x/libc/close-file (fd)
  if (n <= 0) [return nil]
  var line: bytes (), i: 0
  while (i < n and memory/byte (stat-buf + i) != u8 (10)) [
    line ++ memory/byte (stat-buf + i)
    i++
  ]
  var times: parse-cpu-line (line/text ())
  if (not times/ok) [return nil]
  var total: times/total, idle: times/idle
  if (cpu-prev-total > i64 (0) and total > cpu-prev-total) [
    var dt: total - cpu-prev-total, di: idle - cpu-prev-idle
    cpu-percent: clamp (number ((dt - di) * i64 (100) / dt), 0, 100)
  ]
  cpu-prev-total: total
  cpu-prev-idle: idle
]

#
# Building, reloading, restarting
#

var make-layout: [i: number.
  var sec: window-theme (i)
  l/new-tiling (cfg/master-ratio, sec/window-gap, sec/border-width,
    if (sec/has-insets) [sec/frame-sides] else [insets ()], sec/rolled-height ())
]

var load-theme-fonts: [.
  p/set-image-dir (thm/dir)
  thm/font-files/each [f.
    var full: if (starts-with (f, "/")) [f] else [join-path (thm/dir, f)]
    if (not p/add-app-font (full)) [info ("cannot register theme font $(full)")]
  ]
]

# Opens every font the theme's text elements name (in each section's
# default state), so a missing font is reported at start, not on first use.
var open-theme-fonts: [.
  var open-in: [sec: *th/section.
    var vars: sec/resolve-vars (thm/vars, list (string) (), th/new-vars ())
    sec/elements/each [e. if (e/kind = 4) [p/font-for (th/font-pattern (th/substitute (e/font, vars), e/size))]]
    if (sec/has-buttons) [
      sec/buttons/elements/each [e. if (e/kind = 4) [p/font-for (th/font-pattern (th/substitute (e/font, vars), e/size))]]
    ]
  ]
  thm/windows/each [s. open-in (s)]
  thm/toolbars/each [s. open-in (s)]
]

# A new monitor at the end of the list, with its workspaces and toolbars.
var add-monitor: [g: x/monitor-geometry.
  var i: monitors/length
  layouts/push (make-layout (i))
  var mon: l/new-monitor (make-rect (g/x, g/y, g/width, g/height))
  monitor-titles (i)/each [t. mon/workspaces/push (l/new-workspace (t))]
  monitors/push (mon)
  sync-toolbars (i)
  var hs: list (string) ()
  mon/toolbars/each [tb. hs/push ("$(bar-theme (tb)/height)")]
  info ("monitor $(i): $(g/width)x$(g/height)+$(g/x)+$(g/y), $(mon/workspaces/length) workspaces, $(mon/toolbars/length) toolbar(s), [" + join (hs, ", ") + "]px")
]

var build: [.
  var geos: x/query-monitors ()
  info ("found $(geos/length) monitor(s)")
  if (cfg/monitors/length < geos/length) [
    info ("config.toml defines $(cfg/monitors/length) [[monitors]] but $(geos/length) are connected: extra monitors get workspaces 1..5")
  ]
  geos/each [g. add-monitor (g)]
  if (x/watch-screen-changes ()) [debug ("watching RandR screen changes")]
  bind-keys ()
  set-desktop-color ()
  draw-desktop-background ()
  x/init-cursor ()
  var ps: x/query-pointer ()
  active-monitor: max-of (0, monitor-at (ps/x, ps/y))
  x/publish-supported ()
  adopt-existing-windows ()
  settle-pointer ()
  info ("toolbar clock reads " + clock () + " (timezone \"" + x/libc/getenv ("TZ") + "\")")
  draw-all-toolbars (true)
]

var sync-visibility: [m: number.
  var mon: monitors/$(m)
  var shown: mon/current ()/ids ()
  windows/each [w.
    if (mon/has-window (w/id)) [
      var want: l/has-id (shown, w/id)
      if (want and not w/visible) [
        w/visible: true
        x/map-window (w/frame)
      ] else if (not want and w/visible) [
        w/visible: false
        x/unmap-window (w/frame)
      ]
    ]
  ]
]

var apply-settings: [.
  p/clear-images ()
  load-theme-fonts ()
  open-theme-fonts ()
  var i: 0
  while (i < monitors/length) [
    layouts/$i: make-layout (i)
    if (l/set-titles (monitors/$i, monitor-titles (i))) [info ("monitor $(i): now $(monitors/$i/workspaces/length) workspaces")]
    sync-toolbars (i)
    i++
  ]
  bind-keys ()
  set-desktop-color ()
  draw-desktop-background ()
  i: 0
  while (i < monitors/length) [
    sync-visibility (i)
    apply-layout (i)
    monitors/$i/current ()/windows/each [s.
      place-window (s/info, s/r)
      draw-frame (s/info)
    ]
    windows/each [w. if (monitors/$i/has-window (w/id)) [publish-desktop (w/id)]]
    i++
  ]
  if (focused-client != u64 (0) and not find-window (focused-client)/visible) [focused-client: u64 (0)]
  if (focused-client = u64 (0) and monitors/length > 0) [focus-window (monitors/$(active-monitor)/current ()/focused)]
  draw-all-toolbars (true)
  x/flush ()
]

# RandR said the screen changed (a monitor plugged in, unplugged or
# resized): monitors are found again. Kept monitors take their new
# geometry; new ones get workspaces and toolbars as at start; the windows of
# a monitor that's gone move to the current workspace of the last one left,
# and its toolbars go. Then everything is laid out again as on a reload.
var screen-dirty: false
var update-monitors: [.
  var geos: x/query-monitors ()
  var same: geos/length = monitors/length, i: 0
  while (same and i < geos/length) [
    var g: geos/$i, r: monitors/$i/geometry
    same: g/x = r/x and g/y = r/y and g/width = r/width and g/height = r/height
    i++
  ]
  if (same) [return nil]
  info ("screen changed: found $(geos/length) monitor(s)")
  if (monitors/length > geos/length) [
    var to: monitors/$(geos/length - 1)
    var kept: list (*l/monitor) (), kept-layouts: list (*l/tiling) ()
    i: 0
    while (i < monitors/length) [
      var mon: monitors/$i
      if (i < geos/length) [
        kept/push (mon)
        kept-layouts/push (layouts/$i)
      ] else [
        mon/workspaces/each [ws. ws/windows/each [s. to/current ()/add (s/info, s/r)]]
        mon/toolbars/each [tb.
          forget-shape (tb/win)
          x/destroy-window (tb/win)
        ]
        info ("monitor $(i): gone; its windows moved to monitor $(geos/length - 1)")
      ]
      i++
    ]
    monitors: kept
    layouts: kept-layouts
    if (active-monitor >= monitors/length) [active-monitor: monitors/length - 1]
  ]
  i: 0
  while (i < geos/length) [
    var g: geos/$i
    if (i < monitors/length) [
      var r: monitors/$i/geometry
      if (g/x != r/x or g/y != r/y or g/width != r/width or g/height != r/height) [
        monitors/$i/geometry: make-rect (g/x, g/y, g/width, g/height)
        info ("monitor $(i): now $(g/width)x$(g/height)+$(g/x)+$(g/y)")
      ]
    ] else [
      add-monitor (g)
    ]
    i++
  ]
  apply-settings ()
  settle-pointer ()
]

# Re-reads config.toml and the theme and applies them in place; if either
# fails to load, the running configuration stays.
var reload: [.
  if (config-path = "") [return nil]
  var c: cf/load-config (config-path)
  if (cf/problem != "") [
    info ("reload: $(cf/problem): keeping the current configuration")
    return nil
  ]
  var tp: cf/theme-path-for (config-path, c/theme-path)
  var t: th/load-theme (tp)
  if (th/problem != "") [
    info ("reload: $(th/problem): keeping the current configuration")
    return nil
  ]
  cfg: c
  thm: t
  cf/apply-timezone (if (cfg/timezone = "") [orig-tz] else [cfg/timezone])
  apply-settings ()
  info ("reloaded $(config-path) and $(tp) (clock now reads " + clock () + ")")
]

# Re-executes glo55 with the same arguments; the windows go back to the
# root, each marked with its monitor, workspace and slot, so the new run
# puts them back.
var restart: [.
  # (the new process would refuse a config or theme that doesn't load and
  # exit, leaving every window unmanaged: so it isn't started)
  if (config-path != "") [
    var c: cf/load-config (config-path)
    if (cf/problem != "") [
      info ("restart: $(cf/problem): not restarting")
      return nil
    ]
    var t: th/load-theme (cf/theme-path-for (config-path, c/theme-path))
    if (th/problem != "") [
      info ("restart: $(th/problem): not restarting")
      return nil
    ]
  ]
  var shown: list (string) (), k: 1
  while (k < /extern/argc ()) [
    shown/push (/extern/argv (k))
    k++
  ]
  info ("restarting: re-executing " + /extern/argv (0) + " [" + join (shown, ", ") + "]")
  var sess: list (i64) ()
  sess/push (i64 (active-monitor))
  sess/push (i64 (focused-client))
  monitors/each [mon. sess/push (i64 (mon/active))]
  x/set-cardinals (x/root-id (), x/atom ("_GLO55_SESSION"), sess)
  var mi: 0
  while (mi < monitors/length) [
    var mon: monitors/$(mi)
    var wi: 0
    while (wi < mon/workspaces/length) [
      var si: 0
      while (si < mon/workspaces/$(wi)/windows/length) [
        var s: mon/workspaces/$(wi)/windows/$(si)
        var w: s/info
        var v: list (i64) ()
        v/push (i64 (mi))
        v/push (i64 (wi))
        v/push (i64 (si))
        v/push (if (w/collapsed) [i64 (1)] else [i64 (0)])
        x/set-cardinals (w/id, x/atom ("_GLO55_WORKSPACE"), v)
        var d: list (i64) ()
        d/push (i64 (wi))
        x/set-cardinals (w/id, x/atom ("_NET_WM_DESKTOP"), d)
        if (not w/visible) [x/unmap-window (w/id)]
        # (the client's own position, as glo55 does: the next process adopts
        # it as the client's rect and frames it around that)
        var r: spec-rect (mi, w/id)
        x/reparent (w/id, x/root-id (), r/x, r/y)
        si++
      ]
      wi++
    ]
    mi++
  ]
  windows/each [w. x/destroy-window (w/frame)]
  monitors/each [mon. mon/toolbars/each [tb. x/destroy-window (tb/win)]]
  x/release-root ()
  x/flush ()
  # argv for execvp: C strings and a NULL-ended array, in raw memory
  var n: /extern/argc ()
  var argv: memory/allocate ((n + 1) * 8)
  var i: 0
  while (i < n) [
    var a: /extern/argv (i)
    var s: memory/allocate (a/length + 1), j: 0
    while (j < a/length) [
      memory/byte (s + j): u8 (a/byte-at (j))
      j++
    ]
    memory/byte (s + a/length): u8 (0)
    x/poke-u64 (argv + i * 8, u64 (s))
    i++
  ]
  x/poke-u64 (argv + n * 8, u64 (0))
  # (after an upgrade /proc/self/exe is the old, deleted binary: the new one
  # at the same path is run instead)
  var exe: x/executable (), deleted: " (deleted)", target: "/proc/self/exe"
  if (ends-with (exe, deleted)) [
    var fresh: slice (exe, 0, exe/length - deleted/length)
    if (x/libc/access (fresh, 1) = 0) [
      info ("restart: the running binary was replaced; running the new $(fresh)")
      target: fresh
    ]
  ]
  x/libc/execvp (target, u64 (argv))
  info ("restart: exec failed")
  x/libc/exit (1)
]

var run-action: [b: *cf/binding.
  if (monitors/length = 0) [return nil]
  var m: active-monitor
  var k: b/kind
  if (k = "workspace") [switch-workspace (m, b/n)]
  else if (k = "warp") [warp-focused (m, b/n)]
  else if (k = "focus") [
    if (focused-is-fullscreen ()) [return nil]
    var target: monitors/$(m)/current ()/focus-direction (b/dir)
    if (target != u64 (0)) [
      if (is-covered (find-window (target))) [return nil]
      focus-window (target)
      warp-pointer-to-focus (m)
    ]
  ]
  else if (k = "move") [
    if (focused-is-fullscreen ()) [return nil]
    if (monitors/$(m)/current ()/move-direction (b/dir)) [
      apply-layout (m)
      warp-pointer-to-focus (m)
    ]
  ]
  else if (k = "exec") [spawn (b/cmd)]
  else if (k = "close") [if (focused-client != u64 (0)) [x/close-window (focused-client)]]
  else if (k = "collapse") [toggle-collapse (focused-client)]
  else if (k = "restore") [restore-last (m)]
  else if (k = "quit") [
    info ("quit requested")
    running: false
  ]
  else if (k = "workspace-next") [switch-workspace (m, monitors/$(m)/next-workspace ())]
  else if (k = "workspace-prev") [switch-workspace (m, monitors/$(m)/prev-workspace ())]
  else if (k = "reload") [reload ()]
  else if (k = "restart") [restart ()]
  else if (k = "fullscreen") [toggle-fullscreen (focused-client)]
]

#
# Events
#

var on-key-press: [.
  var code: x/ev-int (84), mods: x/clean-mods (x/ev-int (80))
  var i: 0, hit: -1
  while (hit < 0 and i < bound-codes/length) [
    if (bound-codes/$i = code and bound-mods/$i = mods) [hit: i]
    i++
  ]
  if (hit >= 0) [run-action (bound-actions/$(hit))]
]

var on-button-press: [.
  var w: x/ev-window (), ex: x/ev-int (64), ey: x/ev-int (68)
  var m: monitor-at (x/ev-int (72), x/ev-int (76))
  if (m >= 0) [set-monitor-as-active (m)]
  if (x/ev-int (84) != 1) [return nil]
  var loc: toolbar-loc (w)
  if (loc >= 0) [
    on-toolbar-press (loc, ex, ey)
    return nil
  ]
  var win: find-by-any (w)
  if (win/id = u64 (0) or win/frame != w or not win/visible) [return nil]
  if (win/floating) [restack (win)]
  var act: frame-action-at (win, ex, ey)
  if (act = "") [return nil]
  focus-window (win/id)
  set-frame-pressed (win/id, act)
]

var on-button-release: [.
  var w: x/ev-window (), ex: x/ev-int (64), ey: x/ev-int (68)
  if (x/ev-int (84) != 1) [
    clear-frame-pressed ()
    return nil
  ]
  var loc: toolbar-loc (w)
  if (loc >= 0) [
    var m: loc / 64
    var tb: bar-of (loc)
    var pressed: tb/pressed
    var i: th/button-at (tb/buttons, ex, ey)
    tb/pressed: -1
    set-toolbar-hover (loc, i)
    debug ("$(bar-label (m, loc % 64)) release: button $(i) (pressed $(pressed))")
    if (pressed >= 0 and i = pressed and i != monitors/$(m)/active) [switch-workspace-ex (m, i, false)]
    draw-one-toolbar (m, loc % 64, false)
    return nil
  ]
  if (frame-pressed-win = u64 (0)) [return nil]
  var win: find-window (frame-pressed-win)
  if (win/id = u64 (0)) [
    clear-frame-pressed ()
    return nil
  ]
  var fr: frame-screen-rect (win)
  var act: frame-action-at (win, x/ev-int (72) - fr/x, x/ev-int (76) - fr/y)
  var armed: frame-pressed-action
  var id: win/id
  clear-frame-pressed ()
  if (act = armed and act != "") [run-frame-action (id, act)]
]

var handle-map-request: [.
  var w: x/ev-u64 (40)
  if (find-window (w)/id != u64 (0)) [return nil]
  var a: x/get-attributes (w)
  if (not a/ok) [return nil]
  if (a/override-redirect) [
    x/map-window (w)
    return nil
  ]
  on-window-open (w, make-rect (a/x, a/y, a/width, a/height))
]

var handle-configure-request: [.
  var c: x/ev-u64 (40)
  var ex: x/ev-int (48), ey: x/ev-int (52), ew: x/ev-int (56), eh: x/ev-int (60)
  var mask: x/ev-int (88)
  var w: find-window (c)
  if (w/id = u64 (0)) [
    x/configure-passthrough (c, ex, ey, ew, eh, x/ev-int (64), x/ev-u64 (72), x/ev-int (80), mask)
    return nil
  ]
  var m: max-of (0, monitor-of (c))
  var r: spec-rect (m, c)
  if (w/floating and not w/fullscreen) [
    r: make-rect (if ((mask & 1) != 0) [ex] else [r/x], if ((mask & 2) != 0) [ey] else [r/y],
      if ((mask & 4) != 0) [ew] else [r/width], if ((mask & 8) != 0) [eh] else [r/height])
    set-spec-rect (m, c, r)
    place-window (w, r)
    draw-frame (w)
    settle-pointer ()
  ]
  x/send-configure-notify (c, r/x, r/y, r/width, r/height, 0)
]

var handle-unmap: [.
  var c: x/ev-u64 (40)
  var w: find-window (c)
  if (w/id = u64 (0)) [return nil]
  if (w/ignore-unmaps > 0) [
    w/ignore-unmaps: w/ignore-unmaps - 1
    return nil
  ]
  on-window-close (c, false)
]

var handle-property: [.
  var c: x/ev-window (), a: x/ev-u64 (40)
  if (a != x/atom ("_NET_WM_NAME") and a != x/xa-wm-name) [return nil]
  var w: find-window (c)
  if (w/id = u64 (0)) [return nil]
  var title: get-title (c)
  if (title = w/title) [return nil]
  w/title: title
  debug ("window $(hex (c)) retitled \"$(title)\"")
  draw-frame (w)
  var m: monitor-of (c)
  if (m >= 0) [draw-toolbar (m, false)]
]

var handle-client-message: [.
  if (x/ev-u64 (40) != x/atom ("_NET_WM_STATE") or x/ev-int (48) != 32) [return nil]
  var fs: x/atom ("_NET_WM_STATE_FULLSCREEN")
  if (x/ev-u64 (64) != fs and x/ev-u64 (72) != fs) [return nil]
  var w: find-window (x/ev-window ())
  if (w/id = u64 (0)) [return nil]
  var how: x/ev-int (56)
  if (how = 0) [set-fullscreen (w/id, false)]
  else if (how = 1) [set-fullscreen (w/id, true)]
  else if (how = 2) [toggle-fullscreen (w/id)]
]

var handle-expose: [w: u64.
  var win: find-by-any (w)
  if (win/id != u64 (0)) [
    if (win/frame = w) [draw-frame (win)]
    return nil
  ]
  var loc: toolbar-loc (w)
  if (loc >= 0) [draw-one-toolbar (loc / 64, loc % 64, true)]
]

var handle-event: [kind: number.
  if (kind = x/map-request) [
    handle-map-request ()
    settle-pointer ()
  ] else if (kind = x/configure-request) [
    handle-configure-request ()
  ] else if (kind = x/destroy-notify) [
    on-window-close (x/ev-u64 (40), true)
    settle-pointer ()
  ] else if (kind = x/unmap-notify) [
    handle-unmap ()
    settle-pointer ()
  ] else if (kind = x/key-press) [
    on-key-press ()
    settle-pointer ()
  ] else if (kind = x/button-press) [
    on-button-press ()
  ] else if (kind = x/button-release) [
    on-button-release ()
    settle-pointer ()
  ] else if (kind = x/motion-notify) [
    var w: x/ev-window (), ex: x/ev-int (64), ey: x/ev-int (68)
    on-toolbar-pointer (w, ex, ey)
    on-frame-pointer (w, ex, ey)
    var m: monitor-at (x/ev-int (72), x/ev-int (76))
    if (m >= 0) [set-monitor-as-active (m)]
  ] else if (kind = x/leave-notify) [
    var w: x/ev-window ()
    on-toolbar-leave (w, x/ev-int (80) = 0)
    on-frame-leave (w)
  ] else if (kind = x/enter-notify) [
    var w: x/ev-window (), mode: x/ev-int (80), detail: x/ev-int (84)
    if (mode = 0) [on-toolbar-enter (w)]
    on-toolbar-pointer (w, x/ev-int (64), x/ev-int (68))
    on-frame-pointer (w, x/ev-int (64), x/ev-int (68))
    if (mode = 0 and detail != 2) [
      var m: monitor-at (x/ev-int (72), x/ev-int (76))
      if (m >= 0 and find-by-any (w)/id = u64 (0)) [set-monitor-as-active (m)]
      on-window-hover (w)
    ] else if (mode = 2) [
      x/watch-pointer (true)
    ]
  ] else if (x/is-pointer-moved ()) [
    on-pointer-moved ()
  ] else if (x/note-screen-change ()) [
    # (a change comes as several events: monitors are found again once
    # they've all been read, in run)
    screen-dirty: true
  ] else if (kind = x/expose) [
    if (x/ev-int (56) = 0) [handle-expose (x/ev-window ())]
  ] else if (kind = x/property-notify) [
    handle-property ()
  ] else if (kind = x/client-message) [
    handle-client-message ()
    settle-pointer ()
  ] else if (kind = x/mapping-notify) [
    # (the keyboard layout or modifiers changed, e.g. setxkbmap: the keys
    # are grabbed again by their new codes; request 2 is the pointer's map)
    x/refresh-mapping ()
    if (x/ev-int (40) != 2) [
      info ("keyboard mapping changed: grabbing the keybindings again")
      bind-keys ()
    ]
  ]
]

var run: [.
  info ("entering event loop")
  while (running) [
    var waited: x/wait-for-events (hide-due-toolbars (1000))
    while (running and x/pending () > 0) [handle-event (x/next-event ())]
    if (screen-dirty) [
      screen-dirty: false
      update-monitors ()
    ]
    var next: hide-due-toolbars (1000)
    sample-cpu ()
    draw-all-toolbars (false)
    x/flush ()
  ]
]

#
# Start
#

var args: list (string) (), ai: 1
while (ai < /extern/argc ()) [
  var a: /extern/argv (ai)
  if (a = "-h" or a = "--help") [
    /extern/puts ("usage: glo55 [-c config.toml]")
    /extern/puts ("")
    /extern/puts ("Config lookup (first hit wins): -c PATH, \$GLO55_CONFIG, ./config.toml,")
    /extern/puts ("~/.config/glo55/config.toml, then the installed default (share/glo55/config.toml).")
    /extern/puts ("Set GLO55_DEBUG=1 for verbose logging.")
    x/libc/exit (0)
  ]
  args/push (a)
  ai++
]
x/init-locale ()
p/set-debug (debugging)
if (not x/x-open ()) [
  info ("cannot open the display (is DISPLAY set?)")
  x/libc/exit (1)
]
var pixel-problem: x/pixel-format-problem ()
if (pixel-problem != "") [
  info (pixel-problem)
  x/libc/exit (1)
]
if (not x/become-window-manager ()) [x/libc/exit (1)]
# (resolved, as the original does, so the log names the real file)
config-path: x/real-path (cf/find-config (args))
cfg: cf/load-config (config-path)
if (cf/problem != "") [
  info ("config: $(cf/problem)")
  x/libc/exit (1)
]
info ("loaded config $(config-path)")
if (cfg/timezone != "") [cf/apply-timezone (cfg/timezone)]
var theme-path: cf/theme-path-for (config-path, cfg/theme-path)
thm: th/load-theme (theme-path)
if (th/problem != "") [
  info ("theme: $(th/problem)")
  x/libc/exit (1)
]
# (as Xft: Xft.dpi when it's set, else the screen's own; and the other Xft
# resources as defaults under fontconfig's rules)
var xft: x/read-xft-settings ()
p/set-dpi (if (xft/dpi > 0.0) [xft/dpi] else [x/dpi ()])
p/set-xft (xft/antialias, xft/hinting, xft/hintstyle, xft/autohint)
if (xft/dpi > 0.0) [info ("using Xft.dpi $(xft/dpi)")]
load-theme-fonts ()
open-theme-fonts ()
info ("loaded theme $(theme-path) ($(thm/windows/length) window, $(thm/toolbars/length) toolbar styles)")
build ()
run ()
info ("bye")
# (exits here, so the runtime doesn't print main's result after the log)
x/libc/exit (0)
