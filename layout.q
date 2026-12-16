# layout.q - where windows and toolbars go. Nothing here talks to X: the
# window manager (glo55.q) asks these for rectangles and moves the windows.
#
#   window   - glo55's record of one managed X window
#   spec     - a window's place on one workspace
#   tiling   - the master/stack layout
#   workspace, monitor
#   toolbar placement: rows of bars at the top or bottom of a monitor

var (rect, insets, make-rect, uniform-insets, max-of, min-of, clamp, abs-of, join): use ('./base')

window: type [
  id: u64 (0)
  title: ""
  frame: u64 (0)
  visible: false
  floating: false
  # "rolled up": only its title bar stays, at the bottom of the stack
  collapsed: false
  # covers its whole monitor: no frame, no toolbar over it
  fullscreen: false
  # when it was last rolled up (for "restore the last one")
  collapsed-at: 0
  # UnmapNotify events that our own reparenting causes
  ignore-unmaps: 0
  was-floating: false
  saved-rect: rect ()
]

# A window's place on one workspace: its client rect, or for a rolled-up
# window, its bar (the frame).
spec: type [
  info: *window ()
  r: rect ()
]

# The point of 'r' nearest its centre that none of 'covers' hides: the centre
# when nothing is in the way, else the best of a 16x16 grid. found is false
# when 'r' is hidden everywhere.
open-spot: type [found: false, x: 0, y: 0]
covered-at: [covers: list (rect), x: number, y: number.
  var hit: false
  covers/each [c. if (c/contains (x, y)) [hit: true]]
  hit
]
open-point: [r: rect, covers: list (rect).
  var cx: r/center-x (), cy: r/center-y ()
  if (not covered-at (covers, cx, cy)) [return open-spot (found: true, x: cx, y: cy)]
  var best: open-spot (), bd: 0, i: 0
  while (i < 16) [
    var j: 0
    while (j < 16) [
      var x: r/x + r/width * (2 * i + 1) / 32
      var y: r/y + r/height * (2 * j + 1) / 32
      if (not covered-at (covers, x, y)) [
        var d: (x - cx) * (x - cx) + (y - cy) * (y - cy)
        if (not best/found or d < bd) [
          best: open-spot (found: true, x: x, y: y)
          bd: d
        ]
      ]
      j++
    ]
    i++
  ]
  best
]

#
# The master/stack layout
#

tiling: type [
  master-ratio: 0.55
  gap: 4
  border: 2
  # per-side frame insets; all zero means 'border' all round
  sides: insets ()
  # the frame height of a rolled-up window
  collapsed-height: 20

  frame-insets: [. if (sides/is-zero ()) [uniform-insets (border)] else [sides]]
  bar-height: [. max-of (1, collapsed-height)]

  # An outer cell (frame included) less the frame: the client rect.
  cell-to-client: [c: rect.
    var ins: frame-insets ()
    make-rect (c/x + ins/left, c/y + ins/top,
      max-of (1, c/width - ins/left - ins/right), max-of (1, c/height - ins/top - ins/bottom))
  ]

  # The outer cells for n tiled windows and then k rolled-up bars. n >= 2:
  # the master on the left, the stack (and the bars under it) on the right;
  # n = 1: the window fills the width with the bars below; n = 0: the bars
  # sit at the bottom of the work area.
  outer-cells: [n: number, k: number, wa: rect.
    var cells: list (rect) ()
    if (n <= 0 and k <= 0) [return cells]
    var g: gap, bh: bar-height ()
    var full-h: wa/height - 2 * g
    var col-x: wa/x + g, col-w: max-of (1, wa/width - 2 * g), stack-n: n
    if (n >= 2) [
      var avail-w: wa/width - 3 * g
      var master-w: number (f32 (avail-w) * f32 (master-ratio))
      master-w: clamp (master-w, 1, max-of (1, avail-w - 1))
      var stack-w: max-of (1, avail-w - master-w)
      cells/push (make-rect (wa/x + g, wa/y + g, master-w, max-of (1, full-h)))
      col-x: wa/x + 2 * g + master-w
      col-w: stack-w
      stack-n: n - 1
    ]
    var items: stack-n + k
    var y: wa/y + g
    var avail-h: wa/height - (items + 1) * g - k * bh
    var i: 0
    while (i < stack-n) [
      var h: avail-h / stack-n + (if (i < avail-h % stack-n) [1] else [0])
      h: max-of (1, h)
      cells/push (make-rect (col-x, y, col-w, h))
      y: y + h + g
      i++
    ]
    if (k > 0 and stack-n = 0) [y: wa/y + wa/height - g - k * bh - (k - 1) * g]
    i: 0
    while (i < k) [
      cells/push (make-rect (col-x, y, col-w, bh))
      y: y + bh + g
      i++
    ]
    cells
  ]

  # Moves each spec to its place (tiled windows get client rects, bars
  # their frame rect; floating windows stay put) and lists the indices of
  # those that moved.
  arrange: [specs: list (*spec), wa: rect.
    var tiled: list (number) (), bars: list (number) (), i: 0
    while (i < specs/length) [
      var w: specs/$i/info
      if (not w/floating) [
        if (w/collapsed) [bars/push (i)] else [tiled/push (i)]
      ]
      i++
    ]
    var cells: outer-cells (tiled/length, bars/length, wa)
    var moved: list (number) ()
    i: 0
    while (i < tiled/length) [
      var idx: tiled/$i
      var target: cell-to-client (cells/$i)
      if (not target/same (specs/$(idx)/r)) [
        specs/$(idx)/r: target
        moved/push (idx)
      ]
      i++
    ]
    i: 0
    while (i < bars/length) [
      var idx: bars/$i
      var target: cells/$(tiled/length + i)
      if (not target/same (specs/$(idx)/r)) [
        specs/$(idx)/r: target
        moved/push (idx)
      ]
      i++
    ]
    moved
  ]
]

#
# Workspaces
#

has-id: [ids: list (u64), c: u64.
  var hit: false
  ids/each [i. if (i = c) [hit: true]]
  hit
]
without-id: [ids: list (u64), c: u64.
  var out: list (u64) ()
  ids/each [i. if (i != c) [out/push (i)]]
  out
]

# One monitor's workspace: its windows in layout order (0 is the master),
# the focused one and the focus history (most recent first).
workspace: type [
  title: ""
  windows: list (*spec) ()
  focused: u64 (0)
  history: list (u64) ()

  index-of: [c: u64.
    var at: -1, i: 0
    while (at < 0 and i < windows/length) [
      if (windows/$i/info/id = c) [at: i]
      i++
    ]
    at
  ]
  has: [c: u64. index-of (c) >= 0]

  focus: [c: u64.
    focused: c
    if (c != u64 (0)) [
      var h: list (u64) ()
      h/push (c)
      history/each [i. if (i != c) [h/push (i)]]
      history: h
    ]
  ]

  # A tiled window goes in as the master, a floating one at the end; it
  # takes the focus.
  add: [w: *window, r: rect.
    if (has (w/id)) [return nil]
    var s: *spec (info: w, r: r)
    if (w/floating) [windows/push (s)] else [
      var out: list (*spec) ()
      out/push (s)
      windows/each [o. out/push (o)]
      windows: out
    ]
    focus (w/id)
  ]

  # Puts a window at a given slot (clamped) and leaves the focus alone: a
  # restart gives every window its old slot back.
  add-at: [w: *window, r: rect, idx: number.
    if (has (w/id)) [return nil]
    var at: clamp (idx, 0, windows/length), out: list (*spec) (), i: 0
    while (i < windows/length) [
      if (i = at) [out/push (*spec (info: w, r: r))]
      out/push (windows/$i)
      i++
    ]
    if (at >= windows/length) [out/push (*spec (info: w, r: r))]
    windows: out
    if (focused = u64 (0)) [focus (w/id)]
  ]

  # Who gets the focus when the window at 'idx' goes or rolls up: the one
  # now in its slot, else the one before, preferring unrolled windows.
  fallback-focus: [idx: number.
    var i: idx
    while (i < windows/length) [
      if (not windows/$i/info/collapsed) [return windows/$i/info/id]
      i++
    ]
    i: idx - 1
    while (i >= 0) [
      if (not windows/$i/info/collapsed) [return windows/$i/info/id]
      i: i - 1
    ]
    if (windows/length = 0) [return u64 (0)]
    windows/$(clamp (idx, 0, windows/length - 1))/info/id
  ]

  # Takes a window out. If it had the focus, the focus goes back to the
  # one that had it before (skipping rolled-up ones), else to a neighbour.
  remove: [c: u64.
    var idx: index-of (c)
    if (idx < 0) [return nil]
    var out: list (*spec) (), i: 0
    while (i < windows/length) [
      if (i != idx) [out/push (windows/$i)]
      i++
    ]
    windows: out
    history: without-id (history, c)
    if (focused != c) [return nil]
    var next: u64 (0), found: false
    history/each [id.
      if (not found) [
        var at: index-of (id)
        if (at >= 0) [
          if (not windows/$(at)/info/collapsed) [
            next: id
            found: true
          ]
        ]
      ]
    ]
    if (found) [focus (next)] else [focus (fallback-focus (idx))]
  ]

  # The geometric neighbour of the focused window towards 'dir' (up, down,
  # left, right): it must overlap us across the axis; the nearest along it
  # wins, ties to the nearest centre across it. With same-kind only windows
  # rolled up as we are (or not) count. -1 if none.
  neighbour-index: [dir: string, same-kind: flag.
    var cur-idx: index-of (focused)
    if (cur-idx < 0) [return -1]
    var cur: windows/$(cur-idx)/r
    var cur-rolled: windows/$(cur-idx)/info/collapsed
    var ccx: cur/center-x (), ccy: cur/center-y ()
    var best: -1, best-axis: 0, best-cross: 0, i: 0
    var sideways: dir = "left" or dir = "right"
    while (i < windows/length) [
      var s: windows/$i
      if (i != cur-idx and not (same-kind and s/info/collapsed != cur-rolled)) [
        var r: s/r
        var cx: r/center-x (), cy: r/center-y ()
        var axis: if (dir = "left") [ccx - cx] else if (dir = "right") [cx - ccx]
          else if (dir = "up") [ccy - cy] else [cy - ccy]
        var cross: if (sideways) [abs-of (ccy - cy)] else [abs-of (ccx - cx)]
        var overlaps: if (sideways) [r/y < cur/bottom () and cur/y < r/bottom ()]
          else [r/x < cur/right () and cur/x < r/right ()]
        if (axis > 0 and overlaps) [
          if (best < 0 or axis < best-axis or (axis = best-axis and cross < best-cross)) [
            best: i
            best-axis: axis
            best-cross: cross
          ]
        ]
      ]
      i++
    ]
    best
  ]
  focus-direction: [dir: string.
    var i: neighbour-index (dir, false)
    if (i < 0) [u64 (0)] else [windows/$i/info/id]
  ]

  # Swaps the focused window's slot with its neighbour towards 'dir' (an
  # unrolled window only with unrolled ones, a bar only with bars). Floating
  # windows don't move this way. True if anything changed.
  move-direction: [dir: string.
    var cur-idx: index-of (focused)
    if (cur-idx < 0) [return false]
    if (windows/$(cur-idx)/info/floating) [return false]
    var other: neighbour-index (dir, true)
    if (other < 0) [return false]
    if (windows/$(other)/info/floating) [return false]
    var a: windows/$(cur-idx), b: windows/$(other)
    windows/$(cur-idx): b
    windows/$(other): a
    true
  ]

  # The most recently rolled-up window, or 0.
  last-collapsed: [.
    var best: u64 (0), seq: 0
    windows/each [s.
      if (s/info/collapsed and s/info/collapsed-at >= seq) [
        best: s/info/id
        seq: s/info/collapsed-at
      ]
    ]
    best
  ]

  ids: [.
    var out: list (u64) ()
    windows/each [s. out/push (s/info/id)]
    out
  ]
]

#
# Toolbars
#

toolbar: type [
  # the X window it is drawn into
  win: u64 (0)
  # where the whole bar sits
  r: rect ()
  # its entry in the theme's toolbars
  theme-index: 0
  # what it showed last time (to skip a repaint that changes nothing)
  last-drawn: ""
  # where each workspace button was last drawn (bar coordinates)
  buttons: list (rect) ()
  hover: -1
  pressed: -1
  # auto-hide: tucked away to its thin strip, the pointer on it, and when a
  # bar shown by a workspace switch goes away again (ms, 0 = never)
  hidden: false
  pointer-inside: false
  hide-at: i64 (0)
  # the last shape cut into it ("" = none)
  shape-key: ""
]

# Where the bar's X window is: the whole bar, or while hidden, the strip of
# 'hidden-height' at its monitor edge.
toolbar-window-rect: [r: rect, hidden-height: number, position: string, hidden: flag.
  if (not hidden or hidden-height >= r/height) [return r]
  var y: if (position = "bottom") [r/y + r/height - hidden-height] else [r/y]
  make-rect (r/x, y, r/width, hidden-height)
]

# A bar of 'height' in 'geo': 'width' 0 is the full width, else that wide
# and aligned left, center or right.
toolbar-bar-rect: [geo: rect, height: number, width: number, align: string.
  var h: min-of (height, geo/height)
  var w: width
  if (w = 0 or w > geo/width) [w: geo/width]
  var x: geo/x
  if (w < geo/width) [
    if (align = "center") [x: x + (geo/width - w) / 2]
    else if (align = "right") [x: x + geo/width - w]
  ]
  make-rect (x, geo/y, w, h)
]

# The margin a bar really gets on a monitor this wide: none when it would
# leave no bar.
toolbar-margin: [geo: rect, margin: number.
  if (2 * margin >= geo/width) [0] else [margin]
]

# The strip a bar may span: the monitor, less the bar's margin on each side.
toolbar-side-area: [geo: rect, margin: number.
  var m: toolbar-margin (geo, margin)
  make-rect (geo/x + m, geo/y, geo/width - 2 * m, geo/height)
]

# Rows of bars: each goes into the first free stretch of its row wide
# enough for it, and a new row starts when none is. 'reserved' is the
# total height of the rows.
#
# A bar with a margin m takes a box m wider on each side and m taller on
# its screen edge side, and sits inside it: m off the edge and m in from the
# box's sides. A full-width bar so floats m in from both sides of the
# monitor; a narrower one keeps its width and its align places the box. An
# auto-hide bar keeps to the edge (its hidden strip must stay where the
# pointer finds it) and only takes the side insets.
bar-rows: type [rects: list (rect) (), reserved: 0]
layout-toolbars: [geo: rect, heights: list (number), aligns: list (string), widths: list (number),
    margins: list (number), auto-hides: list (flag).
  var out: bar-rows ()
  var gaps: list (rect) ()
  gaps/push (make-rect (geo/x, 0, geo/width, 0))
  var row-y: 0, row-h: 0, reserved: 0, i: 0
  while (i < heights/length) [
    var m: toolbar-margin (geo, margins/$i)
    var edge: if (auto-hides/$i) [0] else [m]
    var width: widths/$i
    if (width = 0 or width > geo/width - 2 * m) [width: geo/width - 2 * m]
    var box-width: width + 2 * m
    var at: -1, j: 0
    while (at < 0 and j < gaps/length) [
      if (gaps/$j/width >= box-width) [at: j]
      j++
    ]
    if (at < 0) [
      reserved: reserved + row-h
      row-y: row-y + row-h
      row-h: 0
      gaps: list (rect) ()
      gaps/push (make-rect (geo/x, 0, geo/width, 0))
      at: 0
    ]
    var gap: gaps/$(at)
    var slot: make-rect (gap/x, geo/y + row-y, gap/width, geo/height - row-y)
    var r: toolbar-bar-rect (slot, heights/$i + edge, box-width, aligns/$i)
    var inner-h: if (r/height > edge) [r/height - edge] else [0]
    out/rects/push (make-rect (r/x + m, r/y + edge, width, inner-h))
    var left-w: r/x - gap/x
    var right-x: r/x + r/width
    var right-w: gap/x + gap/width - right-x
    var next: list (rect) (), g: 0
    while (g < gaps/length) [
      if (g = at) [
        if (left-w > 0) [next/push (make-rect (gap/x, 0, left-w, 0))]
        if (right-w > 0) [next/push (make-rect (right-x, 0, right-w, 0))]
      ] else [next/push (gaps/$g)]
      g++
    ]
    gaps: next
    if (r/height > row-h) [row-h: r/height]
    i++
  ]
  out/reserved: reserved + row-h
  out
]

# What a monitor's bars need to know of their theme entries.
bar-spec: type [height: 24, align: "left", position: "top", auto-hide: false, hidden-height: 4, margin: 0]

# A monitor's bars: top ones in rows down from the top edge, bottom ones in
# rows up from the bottom (the first row lowest). An auto-hide bar reserves
# only its hidden strip. The rects (in order) and the work area left.
placed-bars: type [rects: list (rect) (), work: rect ()]
place-toolbars: [geo: rect, bars: list (*bar-spec), widths: list (number).
  var out: placed-bars ()
  var i: 0
  while (i < bars/length) [
    out/rects/push (rect ())
    i++
  ]
  var top: 0, bottom: 0
  *["top", "bottom"]/each [edge.
    var idx: list (number) (), hs: list (number) (), als: list (string) (), ws: list (number) ()
    var ms: list (number) (), ahs: list (flag) ()
    i: 0
    while (i < bars/length) [
      var b: bars/$i
      if (b/position = edge) [
        idx/push (i)
        hs/push (if (b/auto-hide and b/hidden-height < b/height) [b/hidden-height] else [b/height])
        als/push (b/align)
        ws/push (widths/$i)
        ms/push (b/margin)
        ahs/push (b/auto-hide)
      ]
      i++
    ]
    if (idx/length > 0) [
      var laid: layout-toolbars (geo, hs, als, ws, ms, ahs)
      if (edge = "top") [top: laid/reserved] else [bottom: laid/reserved]
      var j: 0
      while (j < idx/length) [
        var k: idx/$j, r: laid/rects/$j
        var full: min-of (bars/$k/height, geo/height)
        if (edge = "bottom") [
          out/rects/$k: make-rect (r/x, geo/y + geo/height - (r/y - geo/y) - full, r/width, full)
        ] else [
          out/rects/$k: make-rect (r/x, r/y, r/width, full)
        ]
        j++
      ]
    ]
  ]
  if (top + bottom > geo/height) [bottom: geo/height - top]
  out/work: make-rect (geo/x, geo/y + top, geo/width, geo/height - top - bottom)
  out
]

# A new width for a placed bar, about its own anchor; y and height stay,
# so a repaint never reflows the rows.
toolbar-resize-rect: [geo: rect, cur: rect, width: number, align: string.
  var w: width
  if (w = 0 or w > geo/width) [w: geo/width]
  var x: cur/x
  if (align = "center") [x: x + (cur/width - w) / 2]
  else if (align = "right") [x: x + cur/width - w]
  if (x < geo/x) [x: geo/x]
  make-rect (x, cur/y, w, cur/height)
]

# A theme's [margins] (left, top, right, bottom) off a work area; a pair
# that leaves no room on its axis is dropped.
apply-margins: [work: rect, m: list (number).
  if (m/length != 4) [return work]
  var r: work
  if (m/0 + m/2 < work/width) [r: make-rect (r/x + m/0, r/y, r/width - m/0 - m/2, r/height)]
  if (m/1 + m/3 < work/height) [r: make-rect (r/x, r/y + m/1, r/width, r/height - m/1 - m/3)]
  r
]

#
# Monitors
#

monitor: type [
  geometry: rect ()
  # what's left for tiling once its toolbars are docked
  work-area: rect ()
  workspaces: list (*workspace) ()
  active: 0
  toolbars: list (*toolbar) ()

  current: [. workspaces/$(active)]
  next-workspace: [. (active + 1) % workspaces/length]
  prev-workspace: [. (active + workspaces/length - 1) % workspaces/length]
  active-title: [. workspaces/$(active)/title]

  # Every name, the active one in brackets ("main  [web]  code").
  workspace-list: [.
    var parts: list (string) (), i: 0
    while (i < workspaces/length) [
      var t: workspaces/$i/title
      parts/push (if (i = active) ["[" + t + "]"] else [t])
      i++
    ]
    join (parts, "  ")
  ]

  has-window: [c: u64.
    var hit: false
    workspaces/each [ws. if (ws/has (c)) [hit: true]]
    hit
  ]

  remove-window: [c: u64. workspaces/each [ws. ws/remove (c)]]
]

# What a workspace switch hides and shows.
switch-plan: type [ok: false, hide: list (u64) (), show: list (u64) ()]

# Makes workspace 'idx' the shown one on 'm'; windows on both stay put.
switch-to: [m: *monitor, idx: number.
  var plan: *switch-plan ()
  if (idx < 0 or idx >= m/workspaces/length) [return plan]
  plan/ok: true
  if (idx = m/active) [return plan]
  var old-ids: m/workspaces/$(m/active)/ids (), new-ids: m/workspaces/$(idx)/ids ()
  old-ids/each [id. if (not has-id (new-ids, id)) [plan/hide/push (id)]]
  new-ids/each [id. if (not has-id (old-ids, id)) [plan/show/push (id)]]
  m/active: idx
  plan
]

# Moves window 'c' from the active workspace of 'm' to workspace 'target'.
warp-to: [m: *monitor, c: u64, target: number.
  var plan: *switch-plan ()
  if (target < 0 or target >= m/workspaces/length or target = m/active) [return plan]
  var ws: m/workspaces/$(m/active)
  var idx: ws/index-of (c)
  if (idx < 0) [return plan]
  var s: ws/windows/$(idx)
  var w: s/info, r: s/r
  ws/remove (c)
  m/workspaces/$(target)/add (w, r)
  plan/ok: true
  plan/hide/push (c)
  plan
]

# (Make these here, not in the program that uses this file: a type's
# defaults are read where it is made, and they name things of this file.)
new-window: [id: u64. *window (id: id)]
new-spec: [w: *window, r: rect. *spec (info: w, r: r)]
new-specs: [. list (*spec) ()]
new-workspace: [title: string. *workspace (title: title)]
new-monitor: [geo: rect. *monitor (geometry: geo, work-area: geo)]
new-toolbar: [. *toolbar ()]
new-bar-specs: [. list (*bar-spec) ()]
new-bar-spec: [h: number, align: string, position: string, auto-hide: flag, hidden-height: number, margin: number.
  *bar-spec (height: h, align: align, position: position, auto-hide: auto-hide, hidden-height: hidden-height, margin: margin)
]
new-tiling: [ratio: decimal, gap: number, border: number, sides: insets, collapsed-height: number.
  *tiling (master-ratio: ratio, gap: gap, border: border, sides: sides, collapsed-height: collapsed-height)
]
arrange-specs: [t: *tiling, specs: list (*spec), wa: rect. t/arrange (specs, wa)]

# A new workspace list for a monitor (a reload), matched by position:
# renamed, new ones added, and when it shrinks the dropped workspaces'
# windows go to the last one kept. True if the count changed.
set-titles: [m: *monitor, titles: list (string).
  if (titles/length = 0) [return false]
  var before: m/workspaces/length, i: 0
  while (i < titles/length) [
    if (i < m/workspaces/length) [m/workspaces/$i/title: titles/$i]
    else [m/workspaces/push (*workspace (title: titles/$i))]
    i++
  ]
  if (m/workspaces/length > titles/length) [
    var last: titles/length - 1
    var keep: m/workspaces/$(last)
    i: titles/length
    while (i < m/workspaces/length) [
      var gone: m/workspaces/$i
      gone/windows/each [s. if (not keep/has (s/info/id)) [keep/windows/push (s)]]
      if (keep/focused = u64 (0)) [keep/focused: gone/focused]
      gone/history/each [id. if (not has-id (keep/history, id)) [keep/history/push (id)]]
      i++
    ]
    var kept: list (*workspace) ()
    i: 0
    while (i < titles/length) [
      kept/push (m/workspaces/$i)
      i++
    ]
    m/workspaces: kept
    if (m/active > last) [m/active: last]
  ]
  m/workspaces/length != before
]
