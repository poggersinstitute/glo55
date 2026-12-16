# theme.q - theme.toml: sections, elements, variables, workspace buttons.
#
# A theme has [vars] (global variables), [[windows]] and [[toolbars]]
# entries. Each entry holds scalar settings (border_width, window_gap,
# height, monitor ...), state override tables (focused, hover, clicked,
# pressed, collapsed, hidden: reserved names that override variables while
# that state is on) and any number of named element tables. Strings may hold
# $variables, resolved per state before drawing.

var (toml, toml-parse, toml-error): use ('./toml')
var (rect, make-rect, insets, uniform-insets, max-of, min-of, contains, index-of, split,
  trim, in-list, upper, lower, runes, rune-text, join-path, dir-of, to-whole, slice): use ('./base')
var p: use ('./paint')
var x: use ('./x11')

var problem: ""
# The first error met while loading (later ones would only follow from it).
fail: [msg: string. if (problem = "") [problem: msg]]
warn: [msg: string. /extern/warn ("glo55: warning: " + msg)]

state-names: [. *["focused", "hover", "clicked", "pressed", "collapsed", "hidden"]]
button-state-names: [. *["normal", "occupied", "urgent", "active", "hover", "pressed"]]
is-state-name: [s: string. in-list (state-names (), s) or in-list (button-state-names (), s)]

# Variables: name -> value, in the order they were set. (A table in a type,
# as tables can't yet be handed on from one block to the next.)
var-set: type [
  t: table (string, string) ()
  has: [k: string. t/has (k)]
  get: [k: string. if (t/has (k)) [t/$(k)] else [""]]
  put: [k: string, v: string. t/$(k): v]
  count: [. t/length]
  # The names, in order.
  names: [.
    var out: list (string) ()
    t/each [k, v. out/push (k)]
    out
  ]
  copy: [.
    var out: *var-set ()
    t/each [k, v. out/t/$(k): v]
    out
  ]
  # Sets each of o's variables here.
  merge: [o: *var-set. o/t/each [k, v. t/$(k): v]]
]
new-vars: [. *var-set ()]

is-ident-char: [c: number.
  (c >= 97 and c <= 122) or (c >= 65 and c <= 90) or (c >= 48 and c <= 57) or c = 95
]

# Replaces $name with its value; names match greedily over [A-Za-z0-9_],
# unknown ones are left as written (for a later pass).
substitute: [s: string, vars: *var-set.
  if (not contains (s, "$")) [return s]
  var out: "", i: 0, n: s/length, start: 0
  while (i < n) [
    if (s/byte-at (i) = 36) [
      var j: i + 1
      while (j < n and is-ident-char (s/byte-at (j))) [j++]
      var name: slice (s, i + 1, j)
      if (name/length > 0 and vars/has (name)) [
        out: out + slice (s, start, i) + vars/get (name)
        i: j
        start: j
      ] else [
        i++
      ]
    ] else [
      i++
    ]
  ]
  out + slice (s, start, n)
]

# Lets variables refer to each other, a few levels deep.
settle-vars: [out: *var-set.
  var keys: out/names ()
  var pass: 0, changed: true
  while (changed and pass < 3) [
    changed: false
    var i: 0
    while (i < keys/length) [
      var k: keys/$i
      var v: out/get (k)
      var nv: substitute (v, out)
      if (nv != v) [
        out/put (k, nv)
        changed: true
      ]
      i++
    ]
    pass++
  ]
]

font-pattern: [name: string, size: number.
  var n: if (name = "") ["monospace"] else [name]
  if (size > 0) ["$(n):pixelsize=$(size)"] else [n]
]

#
# Positions
#

edge-left: 0
edge-top: 1
edge-right: 2
edge-bottom: 3

# One coordinate: 'offset' pixels (and 'ratio' of the extent) from an edge.
edge-ref: type [edge: 0, offset: 0, ratio: 0.0]

edge-base: [e: edge-ref, w: number, h: number.
  var extent: if (e/edge = 0 or e/edge = 2) [w] else [h]
  var base: if (e/edge = 2) [w] else if (e/edge = 3) [h] else [0]
  base + number (e/ratio * decimal (extent)) + e/offset
]

# Where an element goes in the area it decorates.
area: type [
  left: edge-ref (edge: 0)
  top: edge-ref (edge: 1)
  right: edge-ref (edge: 2)
  bottom: edge-ref (edge: 3)

  # The rectangle in a drawable of b's size (origin 0,0); inverted or empty
  # rectangles have no size.
  resolve: [b: rect.
    var l: edge-base (left, b/width, b/height), t: edge-base (top, b/width, b/height)
    var r: edge-base (right, b/width, b/height), bt: edge-base (bottom, b/width, b/height)
    make-rect (l, t, if (r > l) [r - l] else [0], if (bt > t) [bt - t] else [0])
  ]
]
whole-area: [. area ()]

edge-from-toml: [name: string, key: string, v: *toml, def: edge-ref.
  if (v/missing ()) [return def]
  var e: v/get ("edge")
  if (e/missing ()) [
    fail ("element \"$(name)\" $(key): position needs an edge")
    return def
  ]
  var s: e/text ()
  var edge: if (s = "left") [0] else if (s = "top") [1] else if (s = "right") [2] else if (s = "bottom") [3] else [-1]
  if (edge < 0) [
    fail ("element \"$(name)\" $(key): unknown edge \"$(s)\"")
    return def
  ]
  var off: v/get ("offset"), ratio: v/get ("ratio")
  edge-ref (edge: edge, offset: if (off/missing ()) [0] else [off/whole ()],
    ratio: if (ratio/missing ()) [0.0] else [ratio/decimal-value ()])
]

area-from-toml: [name: string, t: *toml.
  area (left: edge-from-toml (name, "left", t/get ("left"), edge-ref (edge: 0)),
    top: edge-from-toml (name, "top", t/get ("top"), edge-ref (edge: 1)),
    right: edge-from-toml (name, "right", t/get ("right"), edge-ref (edge: 2)),
    bottom: edge-from-toml (name, "bottom", t/get ("bottom"), edge-ref (edge: 3)))
]

#
# Elements
#

kind-solid: 0
kind-gradient: 1
kind-image: 2
kind-pattern: 3
kind-text: 4

element-keys: [. *["type", "left", "top", "right", "bottom", "fore", "back", "direction", "path",
  "content", "font", "size", "align", "action", "scale", "slice", "shadow", "transform", "outline",
  "shaped", "letter_spacing", "fill", "when", "unless"]]

# A comma-separated list of states (each checked).
parse-states: [prop: string, s: string, element: string.
  var out: list (string) ()
  split (s, ",")/each [part.
    var t: trim (part)
    if (t != "") [
      if (not is-state-name (t)) [fail ("element \"$(element)\" $(prop): unknown state \"$(t)\"")]
      out/push (t)
    ]
  ]
  out
]

# Text in capitals with a hair space between letters (a word space stays).
track-text: [s: string.
  var out: "", first: true
  runes (upper (s))/each [r.
    if (r = 32) [
      out: out + " "
      first: true
    ] else [
      if (not first) [out: out + rune-text (0x200A)]
      out: out + rune-text (r)
      first: false
    ]
  ]
  out
]
apply-transform: [text: string, t: string.
  if (t = "upper") [upper (text)] else if (t = "lower") [lower (text)] else if (t = "track") [track-text (text)] else [text]
]

# A colour, or 'fallback' when not set (or, with a warning, not a colour).
color-or: [s: string, fallback: string, element: string.
  if (trim (s) = "") [return p/parse-color (fallback)/c]
  var c: p/parse-color (s)
  if (c/ok) [return c/c]
  /extern/warn ("glo55: element \"$(element)\": bad colour \"$(s)\"")
  p/parse-color (fallback)/c
]

element: type [
  name: ""
  kind: 0
  where: area ()
  fore: ""
  back: ""
  direction: 0
  path: ""
  content: ""
  font: ""
  size: 0
  align: ""
  action: ""
  scale: 0
  cut: *[0, 0, 0, 0]
  shadow: ""
  transform: ""
  outline: ""
  shaped: false
  letter-spacing: 0
  fill: ""
  when: list (string) ()
  unless: list (string) ()

  # Drawn given these active states: all of 'when' on, none of 'unless'.
  active-in: [states: list (string).
    var ok: true
    when/each [s. if (not in-list (states, s)) [ok: false]]
    unless/each [s. if (in-list (states, s)) [ok: false]]
    ok
  ]

  # Draws onto a canvas of bounds' size.
  render: [cv: p/canvas, bounds: rect, vars: *var-set.
    render-rect (cv, bounds, where/resolve (bounds), vars)
  ]
  # Draws into a part of the canvas (a workspace button): its edges are
  # relative to that part.
  render-in: [cv: p/canvas, bounds: rect, part: rect, vars: *var-set.
    var local: where/resolve (make-rect (0, 0, part/width, part/height))
    render-rect (cv, bounds, make-rect (part/x + local/x, part/y + local/y, local/width, local/height), vars)
  ]
  render-rect: [cv: p/canvas, bounds: rect, at: rect, vars: *var-set.
    var r: at
    if (fill != "") [
      var pc: to-whole (substitute (fill, vars))
      if (pc < 0) [pc: 0] else if (pc > 100) [pc: 100]
      r: make-rect (at/x, at/y, at/width * pc / 100, at/height)
    ]
    if (r/width <= 0 or r/height <= 0) [return nil]
    var fc: color-or (substitute (fore, vars), if (kind = 4) ["#ffffff"] else ["#00000000"], name)
    var bc: color-or (substitute (back, vars), "#00000000", name)
    if (kind = 0) [
      cv/fill-rect (r, fc)
    ] else if (kind = 1) [
      cv/fill-gradient (r, fc, bc, direction)
    ] else if (kind = 4) [
      cv/fill-rect (r, bc)
      var f: p/font-for (font-pattern (substitute (font, vars), size))
      var text: apply-transform (substitute (content, vars), transform)
      if (shadow != "") [
        var sh: color-or (substitute (shadow, vars), "#000000", name)
        p/draw-text (cv, make-rect (r/x + 1, r/y + 1, r/width, r/height), f, text, sh, align, letter-spacing)
      ]
      if (outline != "") [
        var ol: color-or (substitute (outline, vars), "#000000", name)
        p/draw-text-outline (cv, r, f, text, ol, align, letter-spacing)
      ]
      p/draw-text (cv, r, f, text, fc, align, letter-spacing)
    ] else [
      var img: p/load-image (substitute (path, vars))
      p/draw-image (cv, r, img, scale, cut)
    ]
  ]

  # Adds what the element paints to a shape mask: solid and gradient where
  # their colour shows, images where they aren't transparent, text only if
  # 'shaped' (its glyphs and outline).
  mark-shape: [bounds: rect, vars: *var-set, mask: *p/shape-mask.
    var r: where/resolve (bounds)
    if (r/width <= 0 or r/height <= 0) [return nil]
    if (kind = 0 or kind = 1) [
      if (color-or (substitute (fore, vars), "#00000000", name)/a != 0) [mask/mark-rect (r)]
    ] else if (kind = 2 or kind = 3) [
      mask/mark-image (r, p/load-image (substitute (path, vars)), scale, cut)
    ] else if (shaped) [
      var f: p/font-for (font-pattern (substitute (font, vars), size))
      mask/mark-text (r, f, apply-transform (substitute (content, vars), transform), align, outline != "", letter-spacing)
    ]
  ]
]

element-from-toml: [name: string, t: *toml.
  var e: *element (name: name)
  var ty: t/get ("type")
  if (ty/missing ()) [
    fail ("element \"$(name)\" has no type")
    return e
  ]
  var ts: ty/text ()
  e/kind: if (ts = "solid") [0] else if (ts = "gradient") [1] else if (ts = "image") [2]
    else if (ts = "pattern") [3] else if (ts = "text") [4] else [-1]
  if (e/kind < 0) [
    fail ("element \"$(name)\": unknown type \"$(ts)\"")
    e/kind: 0
    return e
  ]
  e/where: area-from-toml (name, t)
  var str: [key: string. var v: t/get (key)
    if (v/missing ()) [""] else [v/text ()]]
  var num: [key: string. var v: t/get (key)
    if (v/missing ()) [0] else [v/whole ()]]
  e/scale: if (e/kind = 3) [1] else [0]
  var sv: t/get ("scale")
  if (not sv/missing ()) [
    var sc: sv/text ()
    e/scale: if (sc = "none") [0] else if (sc = "tile") [1] else if (sc = "stretch") [2] else if (sc = "slice") [3] else [-1]
    if (e/scale < 0) [
      fail ("element \"$(name)\": unknown scale \"$(sc)\" (none, tile, stretch, slice)")
      e/scale: 0
    ]
  ]
  var sl: t/get ("slice")
  if (not sl/missing ()) [
    if (sl/length () != 4) [
      fail ("element \"$(name)\": slice needs 4 numbers [left, top, right, bottom]")
    ] else [
      e/cut: *[sl/items/0/whole (), sl/items/1/whole (), sl/items/2/whole (), sl/items/3/whole ()]
    ]
  ] else if (e/scale = 3) [
    fail ("element \"$(name)\": scale = \"slice\" needs slice = [left, top, right, bottom]")
  ]
  var known: element-keys ()
  t/keys/each [k. if (not in-list (known, k)) [warn ("element \"$(name)\": unknown property \"$(k)\" ignored")]]
  e/action: str ("action")
  if (e/action != "" and e/action != "close" and e/action != "collapse" and e/action != "fullscreen") [
    fail ("element \"$(name)\": unknown action \"$(e/action)\" (close, collapse, fullscreen)")
  ]
  e/align: str ("align")
  if (e/align != "" and e/align != "left" and e/align != "center" and e/align != "right") [
    fail ("element \"$(name)\": align must be left, center or right (got \"$(e/align)\")")
  ]
  e/transform: str ("transform")
  if (e/transform != "" and e/transform != "upper" and e/transform != "lower" and e/transform != "track") [
    fail ("element \"$(name)\": transform must be upper, lower or track (got \"$(e/transform)\")")
  ]
  e/when: parse-states ("when", str ("when"), name)
  e/unless: parse-states ("unless", str ("unless"), name)
  e/fore: str ("fore")
  e/back: str ("back")
  e/direction: num ("direction")
  e/path: str ("path")
  e/content: str ("content")
  e/font: str ("font")
  e/size: num ("size")
  e/shadow: str ("shadow")
  e/outline: str ("outline")
  e/shaped: t/get ("shaped")/truth ()
  e/letter-spacing: num ("letter_spacing")
  e/fill: str ("fill")
  e
]

#
# Workspace buttons
#

# The active states of a button (hover and pressed exclude each other).
button-states: [active: flag, occupied: flag, hover: flag, pressed: flag.
  var st: list (string) ()
  if (active) [st/push ("active")]
  if (occupied) [st/push ("occupied")]
  if (pressed) [st/push ("pressed")] else if (hover) [st/push ("hover")]
  if (st/length = 0 or (st/length = 1 and occupied)) [st/push ("normal")]
  st
]

# A toolbar's workspace region and the template stamped out per workspace.
workspace-buttons: type [
  where: area ()
  align: "left"
  spacing: 2
  padding: 6
  min-width: 0
  max-width: 0
  button-height: 0
  elements: list (*element) ()
  states: table (string, *var-set) ()

  resolve-vars: [base: *var-set, on: list (string), runtime: *var-set.
    var out: base/copy ()
    button-state-names ()/each [st.
      if (in-list (on, st) and states/has (st)) [out/merge (states/$(st))]
    ]
    settle-vars (out)
    out/merge (runtime)
    out
  ]
  # The first text element drawn in these states (it measures the button).
  label-index: [on: list (string).
    var i: 0, at: -1
    while (at < 0 and i < elements/length) [
      if (elements/$i/kind = 4 and elements/$i/active-in (on)) [at: i]
      i++
    ]
    at
  ]
  button-width: [text-w: number.
    var w: text-w + 2 * padding
    if (w < min-width) [w: min-width]
    if (max-width > 0 and w > max-width) [w: max-width]
    if (w < 1) [1] else [w]
  ]
]

# Places buttons of these widths in a region, 'spacing' apart (negative
# overlaps, by at most half the narrowest), shrunk in proportion if they
# don't fit; each button-height tall (0: the region's) and centred.
layout-buttons: [region: rect, widths: list (number), spacing: number, align: string, button-height: number.
  var out: list (rect) ()
  var n: widths/length
  if (n = 0 or region/width <= 0 or region/height <= 0) [return out]
  var gap: spacing
  if (gap < 0) [
    var narrowest: widths/0
    widths/each [w. if (w < narrowest) [narrowest: w]]
    if (gap < 0 - narrowest / 2) [gap: 0 - narrowest / 2]
  ]
  var ws: list (number) (), sum: 0
  widths/each [w.
    ws/push (w)
    sum: sum + w
  ]
  var avail: region/width
  if (sum + gap * (n - 1) > avail) [
    if (gap * (n - 1) > avail - n) [gap: 0]
    var room: avail - gap * (n - 1), used: 0, i: 0
    while (i < n) [
      var w: widths/$i * room / sum
      if (w < 1) [w: 1]
      ws/$i: w
      used: used + w
      i++
    ]
    sum: used
  ]
  var total: sum + gap * (n - 1)
  var bx: region/x
  if (total < avail) [
    if (align = "right") [bx: bx + avail - total] else if (align = "center") [bx: bx + (avail - total) / 2]
  ]
  var h: if (button-height > 0 and button-height < region/height) [button-height] else [region/height]
  var by: region/y + (region/height - h) / 2
  ws/each [w.
    out/push (make-rect (bx, by, w, h))
    bx: bx + w + gap
  ]
  out
]

button-at: [rects: list (rect), px: number, py: number.
  var i: 0, at: -1
  while (at < 0 and i < rects/length) [
    if (rects/$i/contains (px, py)) [at: i]
    i++
  ]
  at
]

parse-workspace-buttons: [t: *toml.
  var wb: *workspace-buttons (where: area-from-toml ("workspace_buttons", t))
  var i: 0
  while (i < t/keys/length) [
    var k: t/keys/$i, v: t/items/$i
    if (v/is-table ()) [
      if (k = "left" or k = "top" or k = "right" or k = "bottom") [
      ] else if (in-list (button-state-names (), k)) [
        var vars: *var-set (), j: 0
        while (j < v/keys/length) [
          vars/put (v/keys/$j, v/items/$j/text ())
          j++
        ]
        wb/states/$(k): vars
      ] else [
        wb/elements/push (element-from-toml (k, v))
      ]
    ] else if (k = "align") [
      var a: v/text ()
      if (a != "left" and a != "center" and a != "right") [
        fail ("workspace_buttons: align must be left, center or right (got \"$(a)\")")
      ]
      wb/align: a
    ] else if (k = "spacing") [wb/spacing: v/whole ()]
    else if (k = "padding") [wb/padding: v/whole ()]
    else if (k = "min_width") [wb/min-width: v/whole ()]
    else if (k = "max_width") [wb/max-width: v/whole ()]
    else if (k = "button_height") [wb/button-height: v/whole ()]
    else [warn ("workspace_buttons: unknown setting \"$(k)\" ignored")]
    i++
  ]
  wb
]

#
# Sections: one [[windows]] or [[toolbars]] entry
#

section: type [
  border-width: 2
  frame-sides: insets ()
  has-insets: false
  collapsed-height: 0
  shaped: false
  window-gap: 4
  height: 24
  width: 0
  align: "left"
  auto-width: false
  monitor: -1
  position: "top"
  auto-hide: false
  hidden-height: 4
  reveal-ms: 1500
  # Toolbars only: float the bar this many pixels in from the screen edge it
  # sits on and from both sides (see layout-toolbars). margin = "gap" in the
  # theme takes the default [[windows]] entry's window_gap. 0 is flush.
  margin: 0
  margin-gap: false
  elements: list (*element) ()
  states: table (string, *var-set) ()
  buttons: *workspace-buttons ()
  has-buttons: false

  # How much the frame adds round a client.
  frame-insets: [. if (has-insets) [frame-sides] else [uniform-insets (border-width)]]
  # The frame height of a rolled-up window.
  rolled-height: [.
    if (collapsed-height > 0) [collapsed-height]
    else if (has-insets and frame-sides/top > 0) [frame-sides/top]
    else [20]
  ]
  # Variables for drawing: globals, then each active state's overrides (in
  # state order), settled, then run-time ones ($title, $workspace ...).
  resolve-vars: [globals: *var-set, on: list (string), runtime: *var-set.
    var out: globals/copy ()
    state-names ()/each [st.
      if (in-list (on, st) and states/has (st)) [out/merge (states/$(st))]
    ]
    settle-vars (out)
    out/merge (runtime)
    out
  ]
]

parse-section: [a: *toml.
  var sec: *section ()
  var i: 0
  while (i < a/keys/length) [
    var k: a/keys/$i, v: a/items/$i
    if (v/is-table ()) [
      if (k = "workspace_buttons") [
        sec/buttons: parse-workspace-buttons (v)
        sec/has-buttons: true
      ] else if (k = "insets") [
        v/keys/each [sk.
          if (sk != "left" and sk != "top" and sk != "right" and sk != "bottom") [warn ("insets: unknown side \"$(sk)\" ignored")]
        ]
        var side: [s: string. var sv: v/get (s)
          if (sv/missing ()) [0] else [sv/whole ()]]
        sec/frame-sides: insets (left: side ("left"), top: side ("top"), right: side ("right"), bottom: side ("bottom"))
        sec/has-insets: true
      ] else if (in-list (state-names (), k)) [
        var vars: *var-set (), j: 0
        while (j < v/keys/length) [
          vars/put (v/keys/$j, v/items/$j/text ())
          j++
        ]
        sec/states/$(k): vars
      ] else [
        sec/elements/push (element-from-toml (k, v))
      ]
    ] else if (k = "border_width") [sec/border-width: v/whole ()]
    else if (k = "window_gap") [sec/window-gap: v/whole ()]
    else if (k = "shaped") [sec/shaped: v/truth ()]
    else if (k = "collapsed_height") [sec/collapsed-height: v/whole ()]
    else if (k = "height") [sec/height: v/whole ()]
    else if (k = "width") [sec/width: v/whole ()]
    else if (k = "align") [
      var al: v/text ()
      if (al != "left" and al != "center" and al != "right") [
        fail ("toolbar align must be left, center or right (got \"$(al)\")")
      ]
      sec/align: al
    ] else if (k = "auto_width") [sec/auto-width: v/truth ()]
    else if (k = "monitor") [sec/monitor: v/whole ()]
    else if (k = "position") [
      var pos: v/text ()
      if (pos != "top" and pos != "bottom") [
        fail ("toolbar position must be top or bottom (got \"$(pos)\")")
      ]
      sec/position: pos
    ] else if (k = "auto_hide") [sec/auto-hide: v/truth ()]
    else if (k = "hidden_height") [sec/hidden-height: v/whole ()]
    else if (k = "reveal_ms") [sec/reveal-ms: v/whole ()]
    else if (k = "margin") [
      if (v/kind = 2) [
        var mt: v/text ()
        if (mt != "gap") [fail ("toolbar margin must be a number of pixels or \"gap\" (got \"$(mt)\")")]
        sec/margin-gap: true
      ] else [
        var mn: v/whole ()
        if (mn < 0) [fail ("toolbar margin must not be negative (got $(mn))")]
        sec/margin: mn
      ]
    ]
    else [warn ("unknown section setting \"$(k)\" ignored")]
    i++
  ]
  sec
]

# An old theme's $workspaces text becomes a row of clickable text buttons in
# its place, the active one in [brackets].
buttons-from-workspaces-text: [sec: *section.
  var idx: -1, i: 0
  while (idx < 0 and i < sec/elements/length) [
    if (sec/elements/$i/kind = 4 and contains (sec/elements/$i/content, "\$workspaces")) [idx: i]
    i++
  ]
  if (idx < 0) [return nil]
  var old: sec/elements/$idx
  var kept: list (*element) (), j: 0
  while (j < sec/elements/length) [
    if (j != idx) [kept/push (sec/elements/$j)]
    j++
  ]
  sec/elements: kept
  var copy: [nm: string, content: string.
    *element (name: nm, kind: 4, fore: old/fore, back: old/back, direction: old/direction, path: old/path,
      content: content, font: old/font, size: old/size, align: "", action: old/action, scale: old/scale,
      cut: old/cut, shadow: old/shadow, transform: old/transform, outline: old/outline, shaped: old/shaped,
      letter-spacing: old/letter-spacing, fill: old/fill)
  ]
  var plain: copy ("label", "\$workspace")
  plain/when: old/when
  plain/unless: *["active"]
  var marked: copy ("label_active", "[\$workspace]")
  marked/when: *["active"]
  var wb: *workspace-buttons (where: old/where, align: "left", spacing: 8, padding: 0)
  wb/elements/push (plain)
  wb/elements/push (marked)
  sec/buttons: wb
  sec/has-buttons: true
]

# The entry for a monitor: one pinned to it, else the one at its position
# (if not pinned elsewhere), else the first.
pick-section: [sections: list (*section), monitor: number.
  var i: 0, at: -1
  while (at < 0 and i < sections/length) [
    if (sections/$i/monitor = monitor) [at: i]
    i++
  ]
  if (at >= 0) [return at]
  if (monitor >= 0 and monitor < sections/length) [
    if (sections/$(monitor)/monitor < 0) [return monitor]
  ]
  0
]
# The toolbars of a monitor: all pinned to it, else the one pick-section gives.
pick-toolbar-sections: [sections: list (*section), monitor: number.
  var pinned: list (number) (), i: 0
  while (i < sections/length) [
    if (sections/$i/monitor = monitor) [pinned/push (i)]
    i++
  ]
  if (pinned/length = 0) [pinned/push (pick-section (sections, monitor))]
  pinned
]

#
# Themes
#

theme: type [
  vars: *var-set ()
  dir: ""
  windows: list (*section) ()
  toolbars: list (*section) ()
  font-files: list (string) ()
  background: ""
  background-scale: "tile"
  background-filter: "nearest"
  margins: *[0, 0, 0, 0]
  background-slice: list (number) ()
]

readable: [path: string. x/libc/access (path, 4) = 0]

# 'over' laid on 'base': over's keys win, but [vars] merges key by key, and
# 'extends' goes.
merged-roots: [base: *toml, over: *toml, path: string.
  var out: toml-parse ("", path)
  var i: 0
  while (i < base/keys/length) [
    out/put (base/keys/$i, base/items/$i)
    i++
  ]
  i: 0
  while (i < over/keys/length) [
    var k: over/keys/$i, v: over/items/$i
    if (k = "vars" and base/has ("vars")) [
      var merged: toml-parse ("", path), bv: base/get ("vars"), j: 0
      while (j < bv/keys/length) [
        merged/put (bv/keys/$j, bv/items/$j)
        j++
      ]
      j: 0
      while (j < v/keys/length) [
        merged/put (v/keys/$j, v/items/$j)
        j++
      ]
      out/put ("vars", merged)
    ] else if (k != "extends") [
      out/put (k, v)
    ]
    i++
  ]
  out
]

# A theme file with what it extends laid under it ('problem' set on failure).
load-root: [path: string.
  var chain: list (*toml) (), cur: path, depth: 0, going: true
  while (going) [
    if (depth > 4) [
      fail ("$(cur): \"extends\" nests too deeply (a loop?)")
      going: false
    ] else if (not readable (cur)) [
      fail ("cannot read $(cur)")
      going: false
    ] else [
      var got: x/read-file (cur)
      if (not got/ok) [
        fail ("cannot read $(cur)")
        return toml-parse ("", path)
      ]
      var root: toml-parse (got/text, cur)
      if (toml-error () != "") [fail (toml-error ())]
      chain/push (root)
      var ext: root/get ("extends")
      if (ext/missing ()) [going: false] else [cur: join-path (dir-of (cur), ext/text ())]
      depth++
    ]
  ]
  if (problem != "" or chain/length = 0) [return toml-parse ("", path)]
  var out: chain/-1, i: chain/length - 2
  while (i >= 0) [
    out: merged-roots (out, chain/$i, path)
    i: i - 1
  ]
  out
]

theme-root-keys: [. *["extends", "vars", "font_files", "background", "background_scale",
  "background_filter", "background_slice", "margins", "windows", "toolbars"]]

# Loads a theme file: the theme, or nil with 'problem' saying why.
load-theme: [path: string.
  problem: ""
  var th: *theme (dir: dir-of (path))
  var root: load-root (path)
  if (problem != "") [return th]
  root/keys/each [k. if (not in-list (theme-root-keys (), k)) [warn ("theme: unknown top-level key \"$(k)\" ignored")]]
  var v: root/get ("vars"), i: 0
  if (not v/missing ()) [
    while (i < v/keys/length) [
      th/vars/put (v/keys/$i, v/items/$i/text ())
      i++
    ]
  ]
  var ff: root/get ("font_files")
  ff/items/each [f. th/font-files/push (f/text ())]
  var bg: root/get ("background")
  th/background: if (bg/missing ()) [""] else [bg/text ()]
  var bs: root/get ("background_scale")
  th/background-scale: if (bs/missing ()) ["tile"] else [bs/text ()]
  if (not in-list (*["tile", "stretch", "cover", "none", "frame"], th/background-scale)) [
    fail ("background_scale must be tile, stretch, cover, none or frame (got \"$(th/background-scale)\")")
  ]
  var bsl: root/get ("background_slice")
  if (not bsl/missing ()) [
    var bad: false
    bsl/items/each [n.
      th/background-slice/push (n/whole ())
      if (n/whole () < 0) [bad: true]
    ]
    if (th/background-slice/length != 4 or bad) [fail ("background_slice must be [left, top, right, bottom], none negative")]
  ]
  if (th/background-scale = "frame" and th/background-slice/length != 4) [
    fail ("background_scale = \"frame\" needs background_slice = [left, top, right, bottom]")
  ]
  var bf: root/get ("background_filter")
  th/background-filter: if (bf/missing ()) ["nearest"] else [bf/text ()]
  if (th/background-filter != "nearest" and th/background-filter != "linear") [
    fail ("background_filter must be nearest or linear (got \"$(th/background-filter)\")")
  ]
  var m: root/get ("margins")
  if (not m/missing ()) [
    var sides: *["left", "top", "right", "bottom"], j: 0
    while (j < m/keys/length) [
      var k: m/keys/$j, at: -1, s: 0
      while (s < 4) [
        if (sides/$s = k) [at: s]
        s++
      ]
      if (at < 0) [
        warn ("theme: unknown margins side \"$(k)\" ignored")
      ] else [
        var n: m/items/$j/whole ()
        if (n < 0) [fail ("margins.$(k) must not be negative (got $(n))")]
        th/margins/$(at): n
      ]
      j++
    ]
  ]
  root/get ("windows")/items/each [w. th/windows/push (parse-section (w))]
  root/get ("toolbars")/items/each [t.
    var sec: parse-section (t)
    if (not sec/has-buttons) [buttons-from-workspaces-text (sec)]
    th/toolbars/push (sec)
  ]
  if (th/windows/length = 0) [fail ("theme needs at least one [[windows]] entry (the first is the default)")]
  if (th/toolbars/length = 0) [th/toolbars/push (*section ())]
  # margin = "gap": the default window entry's gap, so a floating bar is
  # spaced like the windows.
  var gap: if (th/windows/length > 0) [th/windows/0/window-gap] else [0]
  th/toolbars/each [t. if (t/margin-gap) [t/margin: gap]]
  if (problem != "") [problem: "$(path): $(problem)"]
  th
]
