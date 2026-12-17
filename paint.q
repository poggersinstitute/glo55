# paint.q - drawing: colours, gradients, theme images, text and shape
# masks, all into canvases of plain pixels that x11.q puts on the screen.
#
# glo55 drew with Xlib, Xft and stb_image; here everything is drawn in
# Qaldron's own raw memory (0x00RRGGBB, 4 bytes a pixel) with FreeType and
# fontconfig for glyphs and gdk-pixbuf for decoding, and put on a window or
# pixmap in one XPutImage. The arithmetic is glo55's, so the pixels are too.

var (rect, make-rect, intersect, max-of, min-of, runes, runes-text, rune-text, is-neutral,
  contains, index-of, lower, trim, slice, split, join): use ('./base')
var x: use ('./x11')

ft: c-library ("freetype") [
  init: ("FT_Init_FreeType", block [lib: u64. number])
  new-face: ("FT_New_Face", block [lib: pointer, path: string, index: i64, face: u64. number])
  set-char-size: ("FT_Set_Char_Size", block [face: pointer, w: i64, h: i64, hres: u32, vres: u32. number])
  char-index: ("FT_Get_Char_Index", block [face: pointer, code: u64. u32])
  load-glyph: ("FT_Load_Glyph", block [face: pointer, index: u32, flags: number. number])
  done-face: ("FT_Done_Face", block [face: pointer. number])
  select-size: ("FT_Select_Size", block [face: pointer, index: number. number])
]
fc: c-library ("fontconfig") [
  name-parse: ("FcNameParse", block [name: string. pointer])
  config-substitute: ("FcConfigSubstitute", block [config: u64, p: pointer, kind: number. number])
  default-substitute: ("FcDefaultSubstitute", block [p: pointer. number])
  font-match: ("FcFontMatch", block [config: u64, p: pointer, result: u64. pointer])
  get-string: ("FcPatternGetString", block [p: pointer, object: string, n: number, s: u64. number])
  get-integer: ("FcPatternGetInteger", block [p: pointer, object: string, n: number, i: u64. number])
  get-bool: ("FcPatternGetBool", block [p: pointer, object: string, n: number, b: u64. number])
  get-double: ("FcPatternGetDouble", block [p: pointer, object: string, n: number, d: u64. number])
  add-bool: ("FcPatternAddBool", block [p: pointer, object: string, b: number. number])
  add-integer: ("FcPatternAddInteger", block [p: pointer, object: string, i: number. number])
  add-charset: ("FcPatternAddCharSet", block [p: pointer, object: string, cs: pointer. number])
  charset-create: ("FcCharSetCreate", block [. pointer])
  charset-add: ("FcCharSetAddChar", block [cs: pointer, code: u32. number])
  charset-destroy: ("FcCharSetDestroy", block [cs: pointer. number])
  pattern-destroy: ("FcPatternDestroy", block [p: pointer. number])
  app-font-add-file: ("FcConfigAppFontAddFile", block [config: u64, file: string. number])
]
pix: c-library ("gdk_pixbuf-2.0") [
  new-from-file: ("gdk_pixbuf_new_from_file", block [path: string, err: u64. pointer])
  width: ("gdk_pixbuf_get_width", block [p: pointer. number])
  height: ("gdk_pixbuf_get_height", block [p: pointer. number])
  rowstride: ("gdk_pixbuf_get_rowstride", block [p: pointer. number])
  channels: ("gdk_pixbuf_get_n_channels", block [p: pointer. number])
  pixels: ("gdk_pixbuf_get_pixels", block [p: pointer. u64])
]
gobject: c-library ("gobject-2.0") [
  unref: ("g_object_unref", block [p: pointer. number])
]

var log-debug: false

# Raw memory that nothing gives back is reused: each slot holds one buffer,
# grown when a bigger one is asked for.
var slot-mem: table (number, *buffer) ()
var slot-size: table (number, number) ()
scratch: [slot: number, size: number.
  if (slot-size/has (slot)) [
    if (slot-size/$(slot) >= size) [return memory/address (slot-mem/$(slot)!)]
  ]
  # (the smaller one it had is given back as it's replaced)
  var m: memory/buffer (max-of (size, 16) + 16)
  slot-mem/$(slot): m
  slot-size/$(slot): size
  memory/address (m)
]
slot-xs: 1
slot-ys: 2
slot-gray: 3
slot-cover: 4
slot-bits: 5
slot-glyph: 6
slot-glyph-rgb: 7
set-debug: [on: flag. log-debug: on]
# A code point as at least four upper-case hex digits (03AC, 1F642).
code-hex: [code: number.
  var digits: "0123456789ABCDEF", out: "", n: code, k: 0
  while (n > 0 or k < 4) [
    out: rune-text (digits/byte-at (n & 15)) + out
    n: n >> 4
    k++
  ]
  out
]
debug: [s: string. if (log-debug) [/extern/warn ("glo55: " + s)]]

#
# Colours
#

color: type [r: 0, g: 0, b: 0, a: 255]
transparent: [. color (r: 0, g: 0, b: 0, a: 0)]

hex-digit: [c: number.
  if (c >= 48 and c <= 57) [c - 48]
  else if (c >= 97 and c <= 102) [c - 87]
  else if (c >= 65 and c <= 70) [c - 55]
  else [-1]
]

# "#rgb", "#rrggbb" or "#rrggbbaa"; 'ok' is false for anything else.
parsed-color: type [ok: false, c: color ()]
parse-color: [s: string.
  var t: trim (s)
  if (t/length = 0 or t/byte-at (0) != 35) [return parsed-color ()]
  var n: t/length - 1
  if (n != 3 and n != 6 and n != 8) [return parsed-color ()]
  var i: 1, ok: true
  while (i <= n) [
    if (hex-digit (t/byte-at (i)) < 0) [ok: false]
    i++
  ]
  if (not ok) [return parsed-color ()]
  var h: [k: number. hex-digit (t/byte-at (k))]
  if (n = 3) [return parsed-color (ok: true, c: color (r: h (1) * 17, g: h (2) * 17, b: h (3) * 17, a: 255))]
  var a: if (n = 8) [h (7) * 16 + h (8)] else [255]
  parsed-color (ok: true, c: color (r: h (1) * 16 + h (2), g: h (3) * 16 + h (4), b: h (5) * 16 + h (6), a: a))
]

pixel-of: [c: color. (c/r << 16) | (c/g << 8) | c/b]

# One channel of src over dst at alpha a (0-255).
mix: [s: number, t: number, a: number. (s * a + t * (255 - a) + 127) / 255]
blend-pixel: [dst: number, src: number, a: number.
  (mix ((src >> 16) & 255, (dst >> 16) & 255, a) << 16) |
    (mix ((src >> 8) & 255, (dst >> 8) & 255, a) << 8) | mix (src & 255, dst & 255, a)
]

lerp-u8: [a: number, b: number, t: f32. number (u8 (f32 (a) + (f32 (b) - f32 (a)) * t + f32 (0.5)))]
lerp-color: [fore: color, back: color, t: f32.
  var tt: if (t < f32 (0)) [f32 (0)] else if (t > f32 (1)) [f32 (1)] else [t]
  color (r: lerp-u8 (fore/r, back/r, tt), g: lerp-u8 (fore/g, back/g, tt), b: lerp-u8 (fore/b, back/b, tt),
    a: lerp-u8 (fore/a, back/a, tt))
]

normalize-degrees: [deg: number. ((deg % 360) + 360) % 360]

pi: 3.141592653589793
# (sin and cos by their series, after bringing x into -pi..pi)
reduce-angle: [x: decimal.
  var r: x
  while (r > pi) [r: r - 2.0 * pi]
  while (r < 0.0 - pi) [r: r + 2.0 * pi]
  r
]
sine: [x0: decimal.
  var x: reduce-angle (x0), term: x, sum: x, k: 1
  while (k < 15) [
    term: 0.0 - term * x * x / (decimal (2 * k) * decimal (2 * k + 1))
    sum: sum + term
    k++
  ]
  sum
]
cosine: [x0: decimal.
  var x: reduce-angle (x0), term: 1.0, sum: 1.0, k: 1
  while (k < 15) [
    term: 0.0 - term * x * x / (decimal (2 * k - 1) * decimal (2 * k))
    sum: sum + term
    k++
  ]
  sum
]
fabs: [v: decimal. if (v < 0.0) [0.0 - v] else [v]]

# Where pixel (px, py) of a w x h rectangle sits along a gradient running
# 'deg' degrees (0 left to right, 90 top to bottom): 0 at the start, 1 at the end.
gradient-t: [px: number, py: number, w: number, h: number, deg: number.
  var d: normalize-degrees (deg)
  if (d = 0 or d = 180) [
    if (w <= 1) [return f32 (0)]
    var t: f32 (px) / f32 (w - 1)
    return if (d = 0) [t] else [f32 (1) - t]
  ]
  if (d = 90 or d = 270) [
    if (h <= 1) [return f32 (0)]
    var t: f32 (py) / f32 (h - 1)
    return if (d = 90) [t] else [f32 (1) - t]
  ]
  var rad: decimal (d) * pi / 180.0
  var dx: cosine (rad), dy: sine (rad)
  var length: fabs (decimal (w) * dx) + fabs (decimal (h) * dy)
  if (length = 0.0) [return f32 (0)]
  var t: ((decimal (px) + 0.5 - decimal (w) / 2.0) * dx + (decimal (py) + 0.5 - decimal (h) / 2.0) * dy) / length + 0.5
  if (t < 0.0) [return f32 (0)]
  if (t > 1.0) [return f32 (1)]
  f32 (t)
]

#
# Canvases
#

canvas: type [
  w: 0
  h: 0
  # (raw memory: w * h pixels, at px, which mem holds)
  px: 0
  mem: memory/buffer (4)

  bounds: [. make-rect (0, 0, w, h)]
  get: [cx: number, cy: number. memory/number (px + (cy * w + cx) * 4)]
  put: [cx: number, cy: number, p: number. memory/number (px + (cy * w + cx) * 4): p]
  clear: [p: number.
    var i: 0, n: w * h
    while (i < n) [
      memory/number (px + i * 4): p
      i++
    ]
  ]
  # A solid rectangle; X draws it opaque, so alpha only says whether to (0 is nothing).
  fill-rect: [r: rect, c: color.
    if (c/a = 0) [return nil]
    var clip: intersect (r, make-rect (0, 0, w, h))
    if (clip/width <= 0 or clip/height <= 0) [return nil]
    var p: pixel-of (c), yy: clip/y, ye: clip/y + clip/height
    while (yy < ye) [
      var row: px + (yy * w + clip/x) * 4, i: 0
      while (i < clip/width) [
        memory/number (row + i * 4): p
        i++
      ]
      yy++
    ]
  ]
  # A linear gradient from fore to back, 'deg' degrees (as glo55 draws it:
  # one rectangle per column, row or pixel, so alpha 0 leaves a gap).
  fill-gradient: [r: rect, fore: color, back: color, deg: number.
    var gw: r/width, gh: r/height
    if (gw <= 0 or gh <= 0) [return nil]
    var nd: normalize-degrees (deg)
    if (nd % 180 = 0) [
      var i: 0
      while (i < gw) [
        fill-rect (make-rect (r/x + i, r/y, 1, gh), lerp-color (fore, back, gradient-t (i, 0, gw, gh, nd)))
        i++
      ]
    ] else if (nd % 180 = 90) [
      var j: 0
      while (j < gh) [
        fill-rect (make-rect (r/x, r/y + j, gw, 1), lerp-color (fore, back, gradient-t (0, j, gw, gh, nd)))
        j++
      ]
    ] else [
      var j: 0
      while (j < gh) [
        var i: 0
        while (i < gw) [
          fill-rect (make-rect (r/x + i, r/y + j, 1, 1), lerp-color (fore, back, gradient-t (i, j, gw, gh, nd)))
          i++
        ]
        j++
      ]
    ]
  ]
]

var canvas-room: 0
var canvas-mem: memory/buffer (4)
# A canvas of w x h (its memory is reused by the next one asked for).
scratch-canvas: [w: number, h: number.
  var need: max-of (w, 1) * max-of (h, 1) * 4
  if (need > canvas-room) [
    canvas-room: need
    canvas-mem: memory/buffer (need)
  ]
  canvas (w: w, h: h, px: memory/address (canvas-mem), mem: canvas-mem)
]
# A canvas of its own (given back when nothing holds it).
new-canvas: [w: number, h: number.
  var m: memory/buffer (max-of (w, 1) * max-of (h, 1) * 4)
  canvas (w: w, h: h, px: memory/address (m), mem: m)
]

# Puts a canvas on a window or pixmap.
present: [c: canvas, drawable: u64. x/put-pixels (drawable, c/px, c/w, c/h, 0, 0)]

#
# Images
#

# A decoded image: w x h pixels as 0xAARRGGBB (4 bytes each, alpha in the
# top byte) in raw memory; w 0 when it couldn't be loaded. The low three
# bytes are the canvas's own 0x00RRGGBB, so one copy serves both drawing and
# alpha (glo55 kept an RGBA copy as well, which doubled every image).
image: type [
  w: 0
  h: 0
  # (raw memory: w * h pixels, at native, which native-mem holds)
  native: 0
  native-mem: memory/buffer (4)
  opaque: true
  source: ""
  alpha: [i: number. number (memory/byte (native + i * 4 + 3))]
]

var images: table (string, *image) ()
var image-dir: ""
set-image-dir: [dir: string. image-dir: dir]
# Forgets loaded images (on reload, so changed files are read again).
clear-images: [. images: table (string, *image) ()]

image-path: [path: string.
  if (path/byte-at (0) = 47 or image-dir = "") [path] else [image-dir + "/" + path]
]

# Loads (once) an image, relative to the theme's directory.
load-image: [path: string.
  var full: image-path (path)
  if (images/has (full)) [return images/$(full)]
  var img: decode-image (full)
  images/$(full): img
  img
]

# Reads an image file (a full path) into an image of its own, not kept in
# the cache: for one that is drawn once, like the desktop background.
decode-image: [full: string.
  var img: *image (source: full)
  var pb: pix/new-from-file (full, u64 (0))
  if (x/is-null (pb)) [
    /extern/warn ("glo55: cannot load image $(full)")
    return img
  ]
  var w: pix/width (pb), h: pix/height (pb), stride: pix/rowstride (pb), ch: pix/channels (pb)
  var base: pix/pixels (pb)
  var native-mem: memory/buffer (max-of (w * h, 1) * 4)
  var native: memory/address (native-mem)
  var opaque: true, yy: 0
  while (yy < h) [
    # (a row at a time, so the copy from C is a row, not the whole picture)
    var s: x/copied (pointer (base + u64 (yy * stride)), w * ch), o: yy * w, i: 0
    while (i < w) [
      var r: number (memory/byte (s)), g: number (memory/byte (s + 1)), b: number (memory/byte (s + 2))
      var a: if (ch = 4) [number (memory/byte (s + 3))] else [255]
      if (a != 255) [opaque: false]
      memory/number (native + (o + i) * 4): (a << 24) | (r << 16) | (g << 8) | b
      s: s + ch
      i++
    ]
    yy++
  ]
  gobject/unref (pb)
  img/w: w
  img/h: h
  img/native: native
  img/native-mem: native-mem
  img/opaque: opaque
  img
]

# The ways an image fills its area
scale-none: 0
scale-tile: 1
scale-stretch: 2
scale-slice: 3

# One axis of a 9-slice: 'lo' and 'hi' source pixels at the ends copied 1:1,
# the middle stretched.
slice-axis: [d: number, size: number, src: number, lo: number, hi: number.
  if (size <= lo + hi or src <= lo + hi) [return d * src / size]
  if (d < lo) [return d]
  if (d >= size - hi) [return src - (size - d)]
  lo + (d - lo) * (src - lo - hi) / (size - lo - hi)
]
source-axis: [d: number, size: number, src: number, mode: number, lo: number, hi: number.
  if (mode = 0) [if (d < src) [d] else [-1]]
  else if (mode = 1) [d % src]
  else if (mode = 2) [d * src / size]
  else [slice-axis (d, size, src, lo, hi)]
]
# source-axis for every offset of an axis, in raw memory (-1: nothing there).
source-map: [slot: number, size: number, src: number, mode: number, lo: number, hi: number.
  var m: scratch (slot, max-of (size, 1) * 4), i: 0
  while (i < size) [
    memory/number (m + i * 4): if (src <= 0) [-1] else [source-axis (i, size, src, mode, lo, hi)]
    i++
  ]
  m
]

# Draws an image over a canvas into 'area' (clipped to the canvas, and to
# the image's size when it isn't scaled), blending by its alpha.
draw-image: [c: canvas, area: rect, img: *image, mode: number, sl: list (number).
  if (img/w <= 0) [return nil]
  var clip: intersect (area, c/bounds ())
  if (mode = 0) [clip: intersect (clip, make-rect (area/x, area/y, img/w, img/h))]
  if (clip/width <= 0 or clip/height <= 0) [return nil]
  var xs: source-map (slot-xs, area/width, img/w, mode, sl/0, sl/2)
  var ys: source-map (slot-ys, area/height, img/h, mode, sl/1, sl/3)
  var x0: clip/x - area/x, yy: 0
  while (yy < clip/height) [
    var sy: memory/number (ys + (clip/y + yy - area/y) * 4)
    if (sy >= 0) [
      var row: sy * img/w, out: c/px + ((clip/y + yy) * c/w + clip/x) * 4, xx: 0
      while (xx < clip/width) [
        var sx: memory/number (xs + (x0 + xx) * 4)
        if (sx >= 0) [
          var p: memory/number (img/native + (row + sx) * 4)
          var a: (p >> 24) & 255
          if (a = 255) [
            memory/number (out + xx * 4): p & 0xFFFFFF
          ] else if (a != 0) [
            memory/number (out + xx * 4): blend-pixel (memory/number (out + xx * 4), p, a)
          ]
        ]
        xx++
      ]
    ]
    yy++
  ]
]

# The rectangle a iw x ih image takes scaled, keeping its shape, to cover
# w x h: centred, the overflow cut evenly.
cover-rect: [w: number, h: number, iw: number, ih: number.
  if (iw <= 0 or ih <= 0) [return make-rect (0, 0, w, h)]
  if (w * ih >= h * iw) [
    var sh: ih * w / iw
    return make-rect (0, (h - sh) / 2, w, sh)
  ]
  var sw: iw * h / ih
  make-rect ((w - sw) / 2, 0, sw, h)
]

# An image of its own from w x h 0xAARRGGBB pixels (the buffer is kept).
image-of-pixels: [mem: *buffer, w: number, h: number.
  var native: memory/address (mem), opaque: true, i: 0
  while (i < w * h and opaque) [
    if (((memory/number (native + i * 4) >> 24) & 255) != 255) [opaque: false]
    i++
  ]
  if (w * h <= 0) [opaque: false]
  *image (w: w, h: h, native: native, native-mem: mem, opaque: opaque, source: "")
]

# An image resampled to w x h with bilinear filtering, colour weighted by
# alpha so transparent edges don't bleed.
scale-bilinear: [img: *image, w: number, h: number.
  var out-mem: memory/buffer (max-of (w * h, 1) * 4)
  var out: memory/address (out-mem)
  if (w <= 0 or h <= 0 or img/w <= 0 or img/h <= 0) [return image-of-pixels (out-mem, max-of (w, 0), max-of (h, 0))]
  var yy: 0
  while (yy < h) [
    var fy: (f32 (yy) + f32 (0.5)) * f32 (img/h) / f32 (h) - f32 (0.5)
    var y0: number (if (fy < f32 (0)) [f32 (0)] else [fy])
    var y1: if (y0 + 1 < img/h) [y0 + 1] else [y0]
    var ty: if (fy < f32 (0)) [f32 (0)] else [fy - f32 (y0)]
    var xx: 0
    while (xx < w) [
      var fx: (f32 (xx) + f32 (0.5)) * f32 (img/w) / f32 (w) - f32 (0.5)
      var x0: number (if (fx < f32 (0)) [f32 (0)] else [fx])
      var x1: if (x0 + 1 < img/w) [x0 + 1] else [x0]
      var tx: if (fx < f32 (0)) [f32 (0)] else [fx - f32 (x0)]
      var ar: f32 (0), ag: f32 (0), ab: f32 (0), aa: f32 (0), k: 0
      while (k < 4) [
        var sxs: if (k % 2 = 0) [x0] else [x1]
        var sys: if (k < 2) [y0] else [y1]
        var wx: if (k % 2 = 0) [f32 (1) - tx] else [tx]
        var wy: if (k < 2) [f32 (1) - ty] else [ty]
        var wgt: wx * wy
        var p: memory/number (img/native + (sys * img/w + sxs) * 4)
        var a: f32 ((p >> 24) & 255)
        ar: ar + wgt * f32 ((p >> 16) & 255) * a
        ag: ag + wgt * f32 ((p >> 8) & 255) * a
        ab: ab + wgt * f32 (p & 255) * a
        aa: aa + wgt * a
        k++
      ]
      if (aa > f32 (0)) [
        var r: number (u8 (ar / aa + f32 (0.5))), g: number (u8 (ag / aa + f32 (0.5)))
        var b: number (u8 (ab / aa + f32 (0.5))), al: number (u8 (aa + f32 (0.5)))
        memory/number (out + (yy * w + xx) * 4): (al << 24) | (r << 16) | (g << 8) | b
      ]
      xx++
    ]
    yy++
  ]
  image-of-pixels (out-mem, w, h)
]

# Where a destination coordinate falls in a frame image whose first lo and
# last hi pixels are its border: the border 1:1 at both ends and the middle
# repeated (centred, both ends cut evenly).
frame-index: [d: number, size: number, lo: number, hi: number, src: number.
  var mid: src - lo - hi
  if (size < lo + hi or mid <= 0) [
    var half: size / 2
    return if (d < half) [if (d < src) [d] else [src - 1]] else [
      if (src - (size - d) >= 0) [src - (size - d)] else [0]
    ]
  ]
  if (d < lo) [return d]
  if (d >= size - hi) [return src - (size - d)]
  var inner: size - lo - hi
  var off: ((mid - inner % mid) % mid) / 2
  lo + (d - lo + off) % mid
]
# An image laid out w x h as a 9-slice frame: corners exact, edges and
# middle tiled.
frame-background: [img: *image, w: number, h: number, sl: list (number).
  var out-mem: memory/buffer (max-of (w * h, 1) * 4)
  var out: memory/address (out-mem)
  if (img/w > 0 and img/h > 0 and sl/length = 4) [
    var xs-mem: memory/buffer (max-of (w, 1) * 4)
    var xs: memory/address (xs-mem), i: 0
    while (i < w) [
      memory/number (xs + i * 4): frame-index (i, w, sl/0, sl/2, img/w)
      i++
    ]
    var yy: 0
    while (yy < h) [
      var row: frame-index (yy, h, sl/1, sl/3, img/h) * img/w, xx: 0
      while (xx < w) [
        memory/number (out + (yy * w + xx) * 4): memory/number (img/native + (row + memory/number (xs + xx * 4)) * 4)
        xx++
      ]
      yy++
    ]
  ]
  image-of-pixels (out-mem, w, h)
]

#
# Fonts and text
#

var ft-lib: pointer (0)

# One glyph, rendered: its coverage (raw memory, 'gw' x 'gh' bytes), where
# it sits from the pen ('left' right, 'top' up) and how far it moves it.
# (cov: raw memory, gw * gh coverage bytes, which cov-mem holds; a colour
# glyph (emoji) also has rgb: gw * gh premultiplied 0xAARRGGBB pixels, which
# rgb-mem holds, else 0)
glyph: type [gw: 0, gh: 0, left: 0, top: 0, advance: 0, cov: 0, cov-mem: memory/buffer (1), rgb: 0,
  rgb-mem: memory/buffer (1)]

# A face: one font file at one size, with the flags its glyphs are loaded with.
face: type [
  ft-face: pointer (0)
  family: ""
  load-flags: 0
  mono: false
  # a bitmap-only font (colour emoji) is drawn from its nearest strike,
  # shrunk by this much to the size asked for
  scale: 1.0
  ascent: 0
  descent: 0
  height: 0
  glyphs: table (number, *glyph) ()

  # (a closed face has no glyphs: see close-face)
  has: [code: number.
    if (x/is-null (ft-face)) [return false]
    number (ft/char-index (ft-face, u64 (code))) != 0
  ]
  glyph-of: [code: number.
    if (glyphs/has (code)) [return glyphs/$(code)]
    var g: *glyph ()
    if (x/is-null (ft-face)) [return g]
    var index: ft/char-index (ft-face, u64 (code))
    if (ft/load-glyph (ft-face, index, load-flags | 4) = 0) [
      var slot: x/peek-pointer (x/copied (ft-face, 168) + 152)
      var s: x/copied (slot, 200)
      g/advance: number ((x/peek-u64 (s + 128) + u64 (32)) >> u64 (6))
      var rows: memory/number (s + 152), bw: memory/number (s + 156), pitch: memory/number (s + 160)
      var mode: number (memory/byte (s + 178))
      g/left: memory/number (s + 192)
      g/top: memory/number (s + 196)
      g/gw: bw
      g/gh: rows
      # (shrunk: the coverage at the strike's size is only a step on the way)
      var shrink: scale < 0.999
      if (not shrink) [g/cov-mem: memory/buffer (max-of (bw * rows, 1))]
      var cov: if (shrink) [scratch (slot-glyph, max-of (bw * rows, 1))] else [memory/address (g/cov-mem)]
      g/cov: cov
      # (a colour strike keeps its colours too, at the strike's size first
      # when it's shrunk)
      var rgb: 0
      if (mode = 7) [
        if (not shrink) [g/rgb-mem: memory/buffer (max-of (bw * rows, 1) * 4)]
        rgb: if (shrink) [scratch (slot-glyph-rgb, max-of (bw * rows, 1) * 4)] else [memory/address (g/rgb-mem)]
        g/rgb: rgb
      ]
      var buf: x/peek-pointer (s + 168)
      if (rows > 0 and bw > 0 and not x/is-null (buf)) [
        var ap: if (pitch < 0) [0 - pitch] else [pitch]
        var raw: x/copied (buf, ap * rows), yy: 0
        while (yy < rows) [
          var src: raw + yy * ap, xx: 0
          while (xx < bw) [
            # (1: one bit a pixel; 7: colour, premultiplied BGRA, so its
            # alpha is the coverage; else 8-bit grey. Each reads only its
            # own bytes of the row: a one-bit row is an eighth as wide.)
            var v: 0
            if (mode = 1) [
              v: if ((number (memory/byte (src + xx / 8)) & (128 >> (xx % 8))) != 0) [255] else [0]
            ] else if (mode = 7) [
              v: number (memory/byte (src + xx * 4 + 3))
              memory/number (rgb + (yy * bw + xx) * 4): (v << 24) | (number (memory/byte (src + xx * 4 + 2)) << 16) |
                (number (memory/byte (src + xx * 4 + 1)) << 8) | number (memory/byte (src + xx * 4))
            ]
            else [v: number (memory/byte (src + xx))]
            memory/byte (cov + yy * bw + xx): u8 (v)
            xx++
          ]
          yy++
        ]
      ]
      if (shrink) [
        # a strike far bigger than the text (a 109 px emoji in a 13 px
        # title): averaged down to the text's size, as Xft scales it
        var nw: max-of (1, number (decimal (bw) * scale + 0.5)), nh: max-of (1, number (decimal (rows) * scale + 0.5))
        g/cov-mem: memory/buffer (nw * nh)
        var out: memory/address (g/cov-mem), dy: 0
        while (dy < nh) [
          var sy0: dy * rows / nh, sy1: max-of ((dy + 1) * rows / nh, dy * rows / nh + 1), dx: 0
          while (dx < nw) [
            var sx0: dx * bw / nw, sx1: max-of ((dx + 1) * bw / nw, dx * bw / nw + 1)
            var sum: 0, n: 0, yy2: sy0
            while (yy2 < sy1 and yy2 < rows) [
              var xx2: sx0
              while (xx2 < sx1 and xx2 < bw) [
                sum: sum + number (memory/byte (cov + yy2 * bw + xx2))
                n++
                xx2++
              ]
              yy2++
            ]
            memory/byte (out + dy * nw + dx): u8 (if (n > 0) [sum / n] else [0])
            dx++
          ]
          dy++
        ]
        g/cov: out
        if (rgb != 0) [
          # the colours averaged the same way, a channel at a time
          # (premultiplied, so transparent pixels don't darken the edges)
          g/rgb-mem: memory/buffer (nw * nh * 4)
          var cout: memory/address (g/rgb-mem)
          dy: 0
          while (dy < nh) [
            var cy0: dy * rows / nh, cy1: max-of ((dy + 1) * rows / nh, dy * rows / nh + 1), dx: 0
            while (dx < nw) [
              var cx0: dx * bw / nw, cx1: max-of ((dx + 1) * bw / nw, dx * bw / nw + 1)
              var sa: 0, sr: 0, sg: 0, sb: 0, n: 0, yy3: cy0
              while (yy3 < cy1 and yy3 < rows) [
                var xx3: cx0
                while (xx3 < cx1 and xx3 < bw) [
                  var q: memory/number (rgb + (yy3 * bw + xx3) * 4)
                  sa: sa + ((q >> 24) & 255)
                  sr: sr + ((q >> 16) & 255)
                  sg: sg + ((q >> 8) & 255)
                  sb: sb + (q & 255)
                  n++
                  xx3++
                ]
                yy3++
              ]
              if (n > 0) [
                memory/number (cout + (dy * nw + dx) * 4): ((sa / n) << 24) | ((sr / n) << 16) | ((sg / n) << 8) | (sb / n)
              ] else [
                memory/number (cout + (dy * nw + dx) * 4): 0
              ]
              dx++
            ]
            dy++
          ]
          g/rgb: cout
        ]
        g/gw: nw
        g/gh: nh
        g/left: number (decimal (g/left) * scale + 0.5)
        g/top: number (decimal (g/top) * scale + 0.5)
        g/advance: number (decimal (g/advance) * scale + 0.5)
      ]
    ]
    glyphs/$(code): g
    g
  ]
]

# The real number of a C double at raw address a (fontconfig hands them over).
double-at: [a: number.
  var lo: memory/number (a), hi: memory/number (a + 4)
  var exp: (hi >> 20) & 0x7FF
  var mant: decimal (hi & 0xFFFFF) * 4294967296.0 + decimal (lo & 0x7FFFFFFF) +
    (if (lo < 0) [2147483648.0] else [0.0])
  if (exp = 0) [return 0.0]
  var v: (4503599627370496.0 + mant), e: exp - 1075
  while (e > 0) [
    v: v * 2.0
    e: e - 1
  ]
  while (e < 0) [
    v: v / 2.0
    e: e + 1
  ]
  if (hi < 0) [0.0 - v] else [v]
]

# Room for what fontconfig and FreeType hand back through a pointer (each
# call reads it before the next one), made once.
var font-out: memory/allocate (16)
var match-out: memory/allocate (16)

# Gives a face that won't be used back to FreeType. Its glyphs' coverage is
# in buffers of their own, not FreeType's, so a glyph still held somewhere
# stays good; the face itself just has no more glyphs to give.
close-face: [f: *face.
  if (not x/is-null (f/ft-face)) [
    ft/done-face (f/ft-face)
    f/ft-face: pointer (0)
  ]
]

# The pixel size a substituted pattern asks for (0.0 if none).
pattern-size: [pat: pointer.
  var a: font-out
  if (fc/get-double (pat, "pixelsize", 0, u64 (a)) = 0) [double-at (a)] else [0.0]
]

# Opens a face from a matched fontconfig pattern (an empty family if it can't).
# (want-size: the pixel size the pattern asked for, which a bitmap-only
# font's match replaces with its strike's; 0 if unknown)
open-matched: [m: pointer, want-size: decimal.
  var f: *face ()
  var a: font-out
  if (fc/get-string (m, "file", 0, u64 (a)) != 0) [return f]
  var file: x/c-string (x/peek-pointer (a))
  var index: 0
  if (fc/get-integer (m, "index", 0, u64 (a)) = 0) [index: memory/number (a)]
  var size: 12.0
  if (fc/get-double (m, "pixelsize", 0, u64 (a)) = 0) [size: double-at (a)]
  var hinting: true, hintstyle: 1, antialias: true, autohint: false
  if (fc/get-bool (m, "hinting", 0, u64 (a)) = 0) [hinting: memory/number (a) != 0]
  if (fc/get-integer (m, "hintstyle", 0, u64 (a)) = 0) [hintstyle: memory/number (a)]
  if (fc/get-bool (m, "antialias", 0, u64 (a)) = 0) [antialias: memory/number (a) != 0]
  if (fc/get-bool (m, "autohint", 0, u64 (a)) = 0) [autohint: memory/number (a) != 0]
  if (fc/get-string (m, "family", 0, u64 (a)) = 0) [f/family: x/c-string (x/peek-pointer (a))]
  if (x/is-null (ft-lib)) [
    ft/init (u64 (a))
    ft-lib: x/peek-pointer (a)
  ]
  if (ft/new-face (ft-lib, file, i64 (index), u64 (a)) != 0) [
    f/family: ""
    return f
  ]
  f/ft-face: x/peek-pointer (a)
  # FT_FaceRec: face_flags at 16 (bit 0: scalable), num_fixed_sizes at 56,
  # available_sizes at 64 (FT_Bitmap_Size, 32 bytes, y_ppem at 24)
  var head: x/copied (f/ft-face, 72)
  var scalable: (x/peek-u64 (head + 16) & u64 (1)) != u64 (0)
  var nfixed: memory/number (head + 56)
  var fixed-at: x/peek-pointer (head + 64)
  var s64: i64 (size * 64.0)
  var colour-strike: false
  if (scalable or nfixed <= 0) [
    ft/set-char-size (f/ft-face, s64, s64, u32 (0), u32 (0))
  ] else [
    # A font of fixed bitmap sizes only (Noto Color Emoji has one, 109 px):
    # setting a size fails, so the nearest strike at least as big is taken
    # and its glyphs are shrunk to the size asked for.
    var asked: if (want-size > 0.0) [want-size] else [size]
    var sizes: x/copied (fixed-at, nfixed * 32), want: number (asked + 0.5)
    var best: 0, best-ppem: 0, k: 0
    while (k < nfixed) [
      var ppem: number ((x/peek-u64 (sizes + k * 32 + 24) + u64 (32)) >> u64 (6))
      var better: true
      if (best-ppem >= want) [better: ppem >= want and ppem < best-ppem]
      else if (best-ppem > 0) [better: ppem > best-ppem]
      if (better) [
        best: k
        best-ppem: ppem
      ]
      k++
    ]
    ft/select-size (f/ft-face, best)
    if (best-ppem > want and want > 0) [f/scale: decimal (want) / decimal (best-ppem)]
    colour-strike: true
  ]
  # (as Xft loads glyphs: no hinting, light hinting, or the font's own)
  var flags: 0
  if (not hinting or hintstyle = 0) [flags: 2] else if (hintstyle = 1) [flags: 0x10000]
  if (autohint) [flags: flags | 0x20]
  if (not antialias) [
    flags: (flags & (0xFFFFFFFF - 0xF0000)) | 0x20000
    f/mono: true
  ]
  # (colour strikes load as BGRA, whose alpha is the glyph's shape)
  if (colour-strike) [flags: flags | 0x100000]
  f/load-flags: flags
  # FT_SizeRec: metrics at 24, ascender 48, descender 56, height 64
  var rec: x/copied (f/ft-face, 168)
  var sz: x/copied (x/peek-pointer (rec + 160), 80)
  var asc: i64 (x/peek-u64 (sz + 48)), desc: i64 (x/peek-u64 (sz + 56)), ht: i64 (x/peek-u64 (sz + 64))
  f/ascent: number ((asc + i64 (32)) >> i64 (6))
  f/descent: number ((i64 (32) - desc) >> i64 (6))
  f/height: number ((ht + i64 (32)) >> i64 (6))
  if (f/scale < 0.999) [
    f/ascent: number (decimal (f/ascent) * f/scale + 0.5)
    f/descent: number (decimal (f/descent) * f/scale + 0.5)
    f/height: number (decimal (f/height) * f/scale + 0.5)
  ]
  f
]

# A font: its pattern, its face, and faces opened for runes it lacks.
font: type [
  spec: ""
  main: *face ()
  ascent: 0
  descent: 0
  height: 0
  fallbacks: list (*face) ()
  # rune -> 0 for the main face, n for fallbacks/(n - 1)
  by-rune: table (number, number) ()

  face-at: [n: number. if (n <= 0 or n > fallbacks/length) [main] else [fallbacks/$(n - 1)]]

  # Looks for a face with a glyph for 'code' (outline fonts first; colour
  # ones last).
  match-fallback: [code: number, allow-color: flag.
    var pat: fc/name-parse (with-dpi (spec))
    if (x/is-null (pat)) [return *face ()]
    var cs: fc/charset-create ()
    fc/charset-add (cs, u32 (code))
    fc/add-charset (pat, "charset", cs)
    fc/charset-destroy (cs)
    fc/add-bool (pat, "scalable", 1)
    if (not allow-color) [fc/add-bool (pat, "color", 0)]
    fc/config-substitute (u64 (0), pat, 0)
    xft-substitute (pat)
    fc/default-substitute (pat)
    var asked: pattern-size (pat)
    var m: fc/font-match (u64 (0), pat, u64 (match-out))
    fc/pattern-destroy (pat)
    if (x/is-null (m)) [return *face ()]
    var f: open-matched (m, asked)
    fc/pattern-destroy (m)
    if (f/family = "" or not f/has (code)) [
      # (as glo55 closes the font it matched when it lacks the glyph)
      close-face (f)
      return *face ()
    ]
    f
  ]

  # The face for a rune: 0 for the main one, else the fallback's number.
  choose: [code: number.
    if (main/has (code)) [return 0]
    if (by-rune/has (code)) [return by-rune/$(code)]
    var idx: 0, i: 0
    while (idx = 0 and i < fallbacks/length) [
      if (fallbacks/$i/has (code)) [
        idx: i + 1
        debug ("glyph fallback for U+$(code-hex (code)): font family \"$(fallbacks/$i/family)\" (reused)")
      ]
      i++
    ]
    if (idx = 0 and fallbacks/length < 24) [
      var f: match-fallback (code, false)
      if (f/family = "") [f: match-fallback (code, true)]
      if (f/family != "") [
        fallbacks/push (f)
        idx: fallbacks/length
        debug ("glyph fallback for U+$(code-hex (code)): font family \"$(f/family)\"")
      ] else [
        debug ("glyph fallback for U+$(code-hex (code)): no installed font has it")
      ]
    ]
    by-rune/$(code): idx
    idx
  ]

  # The face for each rune of 'codes' (a neutral rune follows the one before).
  faces-for: [codes: list (number).
    var out: list (number) (), i: 0, cur: 0
    while (i < codes/length) [
      var c: codes/$i
      var f: if (i > 0 and is-neutral (c)) [cur] else if (c < 128 and main/has (c)) [0] else [choose (c)]
      out/push (f)
      cur: f
      i++
    ]
    out
  ]

  width: [s: string.
    var codes: runes (s), fs: faces-for (codes), w: 0, i: 0
    while (i < codes/length) [
      w: w + face-at (fs/$i)/glyph-of (codes/$i)/advance
      i++
    ]
    w
  ]

  # Stamps 's' with its baseline at (px, py): each glyph's coverage goes to
  # 'stamp' (coverage, w, h, x, y, colours or 0), which draws or marks it.
  each-glyph: [s: string, px: number, py: number, stamp: block [number, number, number, number, number, number.].
    var codes: runes (s), fs: faces-for (codes), pen: px, i: 0
    while (i < codes/length) [
      var g: face-at (fs/$i)/glyph-of (codes/$i)
      stamp (g/cov, g/gw, g/gh, pen + g/left, py - g/top, g/rgb)
      pen: pen + g/advance
      i++
    ]
  ]
]

var screen-dpi: 75.0
set-dpi: [d: decimal. screen-dpi: d]

# The Xft resources (Xft.antialias, Xft.hinting, Xft.hintstyle, Xft.autohint;
# -1 for one that isn't set). As XftDefaultSubstitute, each goes into a
# pattern after fontconfig's own rules, only where those didn't set it.
var xft-antialias: -1
var xft-hinting: -1
var xft-hintstyle: -1
var xft-autohint: -1
set-xft: [antialias: number, hinting: number, hintstyle: number, autohint: number.
  xft-antialias: antialias
  xft-hinting: hinting
  xft-hintstyle: hintstyle
  xft-autohint: autohint
]
xft-substitute: [pat: pointer.
  var a: font-out
  if (xft-antialias >= 0 and fc/get-bool (pat, "antialias", 0, u64 (a)) != 0) [fc/add-bool (pat, "antialias", xft-antialias)]
  if (xft-hinting >= 0 and fc/get-bool (pat, "hinting", 0, u64 (a)) != 0) [fc/add-bool (pat, "hinting", xft-hinting)]
  if (xft-hintstyle >= 0 and fc/get-integer (pat, "hintstyle", 0, u64 (a)) != 0) [fc/add-integer (pat, "hintstyle", xft-hintstyle)]
  if (xft-autohint >= 0 and fc/get-bool (pat, "autohint", 0, u64 (a)) != 0) [fc/add-bool (pat, "autohint", xft-autohint)]
]
# (a pattern with the screen's dpi, as Xft gives it, unless it names one)
with-dpi: [spec: string. if (contains (spec, "dpi=")) [spec] else [spec + ":dpi=$(screen-dpi)"]]

var fonts: table (string, *font) ()

# The face fontconfig matches for a pattern (an empty family if none).
match-spec: [spec: string.
  var pat: fc/name-parse (with-dpi (spec))
  if (x/is-null (pat)) [return *face ()]
  fc/config-substitute (u64 (0), pat, 0)
  xft-substitute (pat)
  fc/default-substitute (pat)
  var asked: pattern-size (pat)
  var m: fc/font-match (u64 (0), pat, u64 (match-out))
  fc/pattern-destroy (pat)
  if (x/is-null (m)) [return *face ()]
  var fa: open-matched (m, asked)
  fc/pattern-destroy (m)
  fa
]

# The family part of a pattern ("Noto Sans:pixelsize=12" -> "Noto Sans").
requested-family: [pattern: string.
  var i: index-of (pattern, ":")
  if (i < 0) [trim (pattern)] else [trim (slice (pattern, 0, i))]
]
# Aliases like "monospace" that fontconfig maps to another family on purpose.
is-generic-family: [family: string.
  var generic: *["monospace", "mono", "sans", "sans-serif", "serif", "cursive", "fantasy", "system-ui", "emoji", "math"]
  var all: true
  split (family, ",")/each [f.
    var g: lower (trim (f)), hit: false
    generic/each [n. if (n = g) [hit: true]]
    if (not hit) [all: false]
  ]
  all
]
# Whether the family fontconfig picked is one of those asked for.
family-matches: [requested: string, matched: string.
  var m: lower (trim (matched)), hit: false
  split (requested, ",")/each [f. if (lower (trim (f)) = m) [hit: true]]
  hit
]
# "Noto Sans Regular:pixelsize=12" -> "Noto Sans:style=Regular:pixelsize=12"
# (font pickers show "Family Style"; fontconfig wants the style apart), or
# "" when the family doesn't end in a style word.
split-trailing-style: [pattern: string.
  var styles: *["regular", "book", "normal", "roman", "bold", "italic", "oblique", "light",
    "medium", "semibold", "extrabold", "thin", "black", "heavy", "condensed"]
  var fam: requested-family (pattern)
  if (contains (fam, ",")) [return ""]
  var words: list (string) ()
  split (fam, " ")/each [w. if (w != "") [words/push (w)]]
  var n: words/length, going: true
  while (going and n > 1) [
    var w: lower (words/$(n - 1)), hit: false
    styles/each [st. if (st = w) [hit: true]]
    if (hit) [n: n - 1] else [going: false]
  ]
  if (n = words/length) [return ""]
  var head: list (string) (), tail: list (string) (), i: 0
  while (i < words/length) [
    if (i < n) [head/push (words/$i)] else [tail/push (words/$i)]
    i++
  ]
  var c: index-of (pattern, ":")
  var rest: if (c < 0) [""] else [slice (pattern, c, pattern/length)]
  join (head, " ") + ":style=" + join (tail, " ") + rest
]

# The font for a fontconfig pattern ("monospace:pixelsize=12"), opened
# once; plain "monospace" when it can't be. fontconfig never fails on an
# unknown family, it substitutes its closest match: so the family it picked
# is checked, a "Family Style" name is retried as family + style, and a
# name that still matches nothing is logged with what replaced it.
font-for: [spec: string.
  if (fonts/has (spec)) [return fonts/$(spec)]
  var f: *font (spec: spec)
  var fa: match-spec (spec), name: spec
  var want: requested-family (spec)
  if (fa/family != "" and not is-generic-family (want) and not family-matches (want, fa/family)) [
    var fixed: false
    var alt: split-trailing-style (spec)
    if (alt != "") [
      var g: match-spec (alt)
      if (g/family != "" and family-matches (requested-family (alt), g/family)) [
        /extern/warn ("glo55: font \"$(spec)\": no such family, using \"$(alt)\" instead")
        close-face (fa)
        fa: g
        name: alt
        fixed: true
      ] else [
        close-face (g)
      ]
    ]
    if (not fixed) [
      /extern/warn ("glo55: warning: font \"$(spec)\": no installed font family \"$(want)\"; fontconfig substituted \"$(fa/family)\" (check with: fc-match \"$(want)\")")
    ]
  ]
  if (fa/family = "") [
    if (spec != "monospace") [return font-for ("monospace")]
  ] else [
    f/spec: name
    f/main: fa
    f/ascent: fa/ascent
    f/descent: fa/descent
    f/height: fa/height
    debug ("font \"$(name)\" opened as family \"$(fa/family)\"")
  ]
  fonts/$(spec): f
  f
]

# Registers a font file for this process (a theme's font_files).
add-app-font: [path: string. fc/app-font-add-file (u64 (0), path) != 0]

# The width of 's' with 'spacing' pixels added between runes.
text-width-spaced: [f: *font, s: string, spacing: number.
  if (spacing <= 0 or s/length = 0) [return f/width (s)]
  var n: runes (s)/length
  if (n <= 1) [return f/width (s)]
  f/width (s) + spacing * (n - 1)
]

ellipsis: "…"

# 's', cut short with an ellipsis to be at most max-w wide: between
# characters (not before a mark that joins the one before), by halving.
fit-text: [f: *font, s: string, max-w: number, spacing: number.
  if (text-width-spaced (f, s, spacing) <= max-w) [return s]
  var codes: runes (s)
  var lo: 0, hi: codes/length - 1, best: -1
  while (lo <= hi) [
    var mid: (lo + hi) / 2
    if (text-width-spaced (f, runes-text (codes, 0, mid) + ellipsis, spacing) <= max-w) [
      best: mid
      lo: mid + 1
    ] else [
      hi: mid - 1
    ]
  ]
  if (best < 0) [return ""]
  while (best > 0 and is-neutral (codes/$best)) [best: best - 1]
  runes-text (codes, 0, best) + ellipsis
]

# Where text goes in r: the (cut) text, and the x and baseline y it's drawn
# at, centred on the font's line box (which may be taller than r).
text-place: type [s: "", x: 0, y: 0]
text-origin: [r: rect, f: *font, text: string, align: string, spacing: number.
  var s: fit-text (f, text, r/width, spacing)
  var tw: text-width-spaced (f, s, spacing)
  var tx: if (align = "center") [r/x + (r/width - tw) / 2] else if (align = "right") [r/x + r/width - tw] else [r/x]
  text-place (s: s, x: tx, y: r/y + (r/height - f/height) / 2 + f/ascent)
]

# Stamps text at (px, py): each glyph's coverage given to 'stamp'; with
# spacing, rune by rune.
stamp-text: [f: *font, s: string, px: number, py: number, spacing: number, stamp: block [number, number, number, number, number, number.].
  if (spacing <= 0) [return f/each-glyph (s, px, py, stamp)]
  var codes: runes (s), pen: px
  codes/each [c.
    var ch: rune-text (c)
    f/each-glyph (ch, pen, py, stamp)
    pen: pen + f/width (ch) + spacing
  ]
]

# A glyph blended onto a canvas in colour c (Xft's OVER: coverage times alpha).
# A colour glyph (emoji) is drawn in its own colours, OVER at c's alpha,
# when 'colours' is on (an outline draws its silhouette in c instead).
glyph-painter: [cv: canvas, c: color, colours: flag.
  var p: pixel-of (c), ca: c/a
  [cov0: number, gw: number, gh: number, gx: number, gy: number, rgb: number.
    if (colours and rgb != 0) [return paint-colour-glyph (cv, rgb, gw, gh, gx, gy, ca)]
    var yy: 0
    while (yy < gh) [
      var ty: gy + yy
      if (ty >= 0 and ty < cv/h) [
        var xx: 0
        while (xx < gw) [
          var tx: gx + xx
          if (tx >= 0 and tx < cv/w) [
            var cov: number (memory/byte (cov0 + yy * gw + xx))
            if (cov != 0) [
              var m: (cov * ca + 127) / 255
              var at: cv/px + (ty * cv/w + tx) * 4
              if (m >= 255) [memory/number (at): p] else if (m > 0) [memory/number (at): blend-pixel (memory/number (at), p, m)]
            ]
          ]
          xx++
        ]
      ]
      yy++
    ]
  ]
]

# A colour glyph's premultiplied pixels OVER a canvas, at alpha ta.
paint-colour-glyph: [cv: canvas, rgb: number, gw: number, gh: number, gx: number, gy: number, ta: number.
  var yy: 0
  while (yy < gh) [
    var ty: gy + yy
    if (ty >= 0 and ty < cv/h) [
      var xx: 0
      while (xx < gw) [
        var tx: gx + xx
        var q: memory/number (rgb + (yy * gw + xx) * 4)
        if (tx >= 0 and tx < cv/w and q != 0) [
          var a: (((q >> 24) & 255) * ta + 127) / 255
          var r: (((q >> 16) & 255) * ta + 127) / 255, g: (((q >> 8) & 255) * ta + 127) / 255
          var b: ((q & 255) * ta + 127) / 255
          var at: cv/px + (ty * cv/w + tx) * 4
          var d: memory/number (at), k: 255 - a
          memory/number (at): (min-of (255, r + (((d >> 16) & 255) * k + 127) / 255) << 16) |
            (min-of (255, g + (((d >> 8) & 255) * k + 127) / 255) << 8) | min-of (255, b + ((d & 255) * k + 127) / 255)
        ]
        xx++
      ]
    ]
    yy++
  ]
]

# Text in r, centred on its line box; align left, center or right.
draw-text: [cv: canvas, r: rect, f: *font, text: string, c: color, align: string, spacing: number.
  if (c/a = 0 or text/length = 0 or r/width <= 0) [return nil]
  var o: text-origin (r, f, text, align, spacing)
  stamp-text (f, o/s, o/x, o/y, spacing, glyph-painter (cv, c, true))
]

# The eight 1px neighbours a text outline is stamped at.
# (k 0-7 in the order -1,-1; 0,-1; 1,-1; -1,0; 1,0; -1,1; 0,1; 1,1)
outline-dx: [k: number. (if (k >= 4) [k + 1] else [k]) % 3 - 1]
outline-dy: [k: number. (if (k >= 4) [k + 1] else [k]) / 3 - 1]

draw-text-outline: [cv: canvas, r: rect, f: *font, text: string, c: color, align: string, spacing: number.
  if (c/a = 0 or text/length = 0 or r/width <= 0) [return nil]
  var o: text-origin (r, f, text, align, spacing)
  var paint: glyph-painter (cv, c, false), k: 0
  while (k < 8) [
    stamp-text (f, o/s, o/x + outline-dx (k), o/y + outline-dy (k), spacing, paint)
    k++
  ]
]

#
# Shapes
#

shape-alpha-threshold: 128

# What a shaped frame or toolbar covers: one byte a pixel (raw memory).
shape-mask: type [
  w: 0
  h: 0
  cover: 0

  mark-rect: [r: rect.
    var clip: intersect (r, make-rect (0, 0, w, h))
    if (clip/width <= 0 or clip/height <= 0) [return nil]
    var yy: clip/y
    while (yy < clip/y + clip/height) [
      var i: 0, at: cover + yy * w + clip/x
      while (i < clip/width) [
        memory/byte (at + i): u8 (1)
        i++
      ]
      yy++
    ]
  ]
  mark-image: [area: rect, img: *image, mode: number, sl: list (number).
    if (img/w <= 0) [return nil]
    var clip: intersect (area, make-rect (0, 0, w, h))
    if (clip/width <= 0 or clip/height <= 0) [return nil]
    var xs: source-map (slot-xs, area/width, img/w, mode, sl/0, sl/2)
    var ys: source-map (slot-ys, area/height, img/h, mode, sl/1, sl/3)
    var yy: clip/y
    while (yy < clip/y + clip/height) [
      var sy: memory/number (ys + (yy - area/y) * 4)
      if (sy >= 0) [
        var row: sy * img/w, xx: clip/x
        while (xx < clip/x + clip/width) [
          var sx: memory/number (xs + (xx - area/x) * 4)
          if (sx >= 0 and img/alpha (row + sx) >= shape-alpha-threshold) [
            memory/byte (cover + yy * w + xx): u8 (1)
          ]
          xx++
        ]
      ]
      yy++
    ]
  ]
  # The glyphs text paints (and its outline), as drawn white on black and
  # cut at half: so a title can rise past a shaped frame's art.
  mark-text: [r: rect, f: *font, text: string, align: string, outlined: flag, spacing: number.
    if (text/length = 0 or r/width <= 0) [return nil]
    var o: text-origin (r, f, text, align, spacing)
    var gray: scratch (slot-gray, max-of (w * h, 1))
    memory/zero (gray, w * h)
    var mw: w, mh: h
    var stamp: [cov0: number, gw: number, gh: number, gx: number, gy: number, rgb: number.
      var yy: 0
      while (yy < gh) [
        var ty: gy + yy
        if (ty >= 0 and ty < mh) [
          var xx: 0
          while (xx < gw) [
            var tx: gx + xx
            if (tx >= 0 and tx < mw) [
              var cov: number (memory/byte (cov0 + yy * gw + xx))
              var at: gray + ty * mw + tx
              var old: number (memory/byte (at))
              memory/byte (at): u8 (mix (255, old, cov))
            ]
            xx++
          ]
        ]
        yy++
      ]
    ]
    stamp-text (f, o/s, o/x, o/y, spacing, stamp)
    if (outlined) [
      var k: 0
      while (k < 8) [
        stamp-text (f, o/s, o/x + outline-dx (k), o/y + outline-dy (k), spacing, stamp)
        k++
      ]
    ]
    var i: 0
    while (i < w * h) [
      if (number (memory/byte (gray + i)) >= shape-alpha-threshold) [memory/byte (cover + i): u8 (1)]
      i++
    ]
  ]
  # The X bitmap: LSB-first bits, rows padded to bytes (raw memory).
  pack: [.
    var stride: (w + 7) / 8
    var out: scratch (slot-bits, max-of (stride * h, 1)), yy: 0
    memory/zero (out, stride * h)
    while (yy < h) [
      var xx: 0
      while (xx < w) [
        if (memory/byte (cover + yy * w + xx) != u8 (0)) [
          var at: out + yy * stride + (xx >> 3)
          memory/byte (at): memory/byte (at) | u8 (1 << (xx & 7))
        ]
        xx++
      ]
      yy++
    ]
    out
  ]
]
# A mask w x h, empty. (Its memory is reused by the next one.)
new-shape-mask: [w: number, h: number.
  var cover: scratch (slot-cover, max-of (w * h, 1))
  memory/zero (cover, w * h)
  *shape-mask (w: w, h: h, cover: cover)
]
# A short fingerprint of packed bits: two hashes and the size, so a window
# is only cut again when its shape changes.
shape-key: [bits: number, w: number, h: number.
  var n: ((w + 7) / 8) * h, i: 0, a: 8388617, b: 5381
  while (i < n) [
    var v: number (memory/byte (bits + i))
    a: ((a ^ v) * 61 + 7) & 0xFFFFFF
    b: ((b * 33) + v) & 0xFFFFFF
    i++
  ]
  "$(w)x$(h):$(a):$(b)"
]
