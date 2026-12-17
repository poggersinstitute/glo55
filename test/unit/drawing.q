# unit/drawing.q - glo55's drawing_test.v (27 tests) ported: colour and
# gradient maths, image source mapping, shape masks, text fitting, scaling
# and frame backgrounds. Everything draws into memory canvases and images;
# no X needed.
# Each check is named after the V test it comes from. Prints "ok N checks".

var (rect, make-rect, intersect, runes, runes-text, rune-text, is-neutral, sanitize-title): use ('./base')
var x: use ('./x11')
var p: use ('./paint')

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
var yes: [what: string, ok: flag.
  checks++
  if (not ok) [fail (what)]
]
var eqs: [what: string, got: string, want: string.
  checks++
  if (got != want) [fail ("$(what): got \"$(got)\", want \"$(want)\"")]
]
var eq-rect: [what: string, got: rect, want: rect.
  checks++
  if (not got/same (want)) [fail ("$(what): got $(got/text ()), want $(want/text ())")]
]
var eq-color: [what: string, got: p/color, r: number, g: number, b: number, a: number.
  checks++
  if (not (got/r = r and got/g = g and got/b = b and got/a = a)) [
    fail ("$(what): got $(got/r) $(got/g) $(got/b) $(got/a), want $(r) $(g) $(b) $(a)")
  ]
]
var near: [what: string, got: f32, want: f32.
  checks++
  var d: got - want
  if (d < f32 (0)) [d: f32 (0) - d]
  if (d > f32 (0.0001)) [fail ("$(what): got $(got), want $(want)")]
]

# An image from RGBA bytes given as a flat list (kept as 0xAARRGGBB pixels).
var image-of: [w: number, h: number, rgba: list (number).
  var m: memory/buffer (w * h * 4), at: memory/address (m), i: 0
  while (i < w * h) [
    memory/number (at + i * 4): (rgba/$(i * 4 + 3) << 24) | (rgba/$(i * 4) << 16) | (rgba/$(i * 4 + 1) << 8) | rgba/$(i * 4 + 2)
    i++
  ]
  p/image-of-pixels (m, w, h)
]
# Channel ch (0 red, 1 green, 2 blue, 3 alpha) of a pixel.
var rgba-at: [img: *p/image, x: number, y: number, ch: number.
  var p: memory/number (img/native + (y * img/w + x) * 4)
  if (ch = 3) [(p >> 24) & 255] else [(p >> (16 - ch * 8)) & 255]
]

test ("parse_color_forms")
var pc: p/parse-color ("#ff8000")
yes ("ok", pc/ok)
eq-color ("#ff8000", pc/c, 255, 128, 0, 255)
pc: p/parse-color ("#FF8000")
yes ("ok upper", pc/ok)
eq-color ("#FF8000", pc/c, 255, 128, 0, 255)
pc: p/parse-color ("#f80")
yes ("ok short", pc/ok)
eq-color ("#f80", pc/c, 255, 136, 0, 255)
pc: p/parse-color ("#11223344")
yes ("ok alpha", pc/ok)
eq-color ("#11223344", pc/c, 0x11, 0x22, 0x33, 0x44)
pc: p/parse-color ("#00000000")
eq ("transparent alpha", pc/c/a, 0)
pc: p/parse-color (" #123456 ")
yes ("ok spaces", pc/ok)
eq-color ("spaces", pc/c, 0x12, 0x34, 0x56, 255)

test ("parse_color_rejects_garbage")
var bad: list (string) ()
bad/push ("")
bad/push ("red")
bad/push ("#12")
bad/push ("#12345")
bad/push ("#gg0000")
bad/push ("ff0000")
bad/push ("#1234567")
bad/each [b. yes ("rejects \"$(b)\"", not p/parse-color (b)/ok)]

test ("lerp_color_endpoints_and_midpoint")
var ca: p/color (r: 0, g: 0, b: 0, a: 255)
var cb: p/color (r: 200, g: 100, b: 50, a: 255)
eq-color ("t 0", p/lerp-color (ca, cb, f32 (0)), 0, 0, 0, 255)
eq-color ("t 1", p/lerp-color (ca, cb, f32 (1)), 200, 100, 50, 255)
eq-color ("t 0.5", p/lerp-color (ca, cb, f32 (0.5)), 100, 50, 25, 255)
# t outside 0..1 is clamped
eq-color ("t -3", p/lerp-color (ca, cb, f32 (-3)), 0, 0, 0, 255)
eq-color ("t 9", p/lerp-color (ca, cb, f32 (9)), 200, 100, 50, 255)

test ("normalize_degrees")
eq ("0", p/normalize-degrees (0), 0)
eq ("360", p/normalize-degrees (360), 0)
eq ("450", p/normalize-degrees (450), 90)
eq ("-90", p/normalize-degrees (-90), 270)

test ("gradient_direction_zero_is_left_to_right")
near ("left", p/gradient-t (0, 5, 100, 10, 0), f32 (0))
near ("right", p/gradient-t (99, 5, 100, 10, 0), f32 (1))
near ("180 left", p/gradient-t (0, 0, 100, 10, 180), f32 (1))
near ("180 right", p/gradient-t (99, 0, 100, 10, 180), f32 (0))
# rows don't matter horizontally
near ("rows", p/gradient-t (40, 0, 100, 10, 0), p/gradient-t (40, 9, 100, 10, 0))

test ("gradient_direction_90_is_top_to_bottom")
near ("top", p/gradient-t (7, 0, 100, 10, 90), f32 (0))
near ("bottom", p/gradient-t (7, 9, 100, 10, 90), f32 (1))
near ("270 bottom", p/gradient-t (0, 9, 100, 10, 270), f32 (0))
near ("270 top", p/gradient-t (0, 0, 100, 10, 270), f32 (1))

test ("gradient_diagonal_runs_corner_to_corner")
# 45 degrees: top-left is the start, bottom-right the end, monotonic between
var tl: p/gradient-t (0, 0, 100, 100, 45)
var br: p/gradient-t (99, 99, 100, 100, 45)
var mid: p/gradient-t (50, 50, 100, 100, 45)
yes ("top-left", tl < f32 (0.02))
yes ("bottom-right", br > f32 (0.98))
yes ("middle", mid > f32 (0.45) and mid < f32 (0.55))
yes ("monotonic", p/gradient-t (10, 10, 100, 100, 45) < p/gradient-t (60, 60, 100, 100, 45))

test ("gradient_degenerate_sizes")
near ("1x1 0", p/gradient-t (0, 0, 1, 1, 0), f32 (0))
near ("1x1 90", p/gradient-t (0, 0, 1, 1, 90), f32 (0))
near ("0x0 33", p/gradient-t (0, 0, 0, 0, 33), f32 (0))

test ("blend_respects_alpha")
var dst: p/color (r: 100, g: 100, b: 100, a: 255)
var src: p/color (r: 200, g: 0, b: 0, a: 255)
var blend: [d: p/color, s: p/color.
  if (s/a = 255) [s] else if (s/a = 0) [d] else [
    var px: p/blend-pixel (p/pixel-of (d), p/pixel-of (s), s/a)
    p/color (r: (px >> 16) & 255, g: (px >> 8) & 255, b: px & 255, a: 255)
  ]
]
eq-color ("opaque", blend (dst, src), 200, 0, 0, 255)
eq-color ("transparent", blend (dst, p/color (r: 200, g: 0, b: 0, a: 0)), 100, 100, 100, 255)
var half: blend (p/color (r: 0, g: 0, b: 0, a: 255), p/color (r: 255, g: 255, b: 255, a: 128))
yes ("half", half/r >= 127 and half/r <= 129)
eq ("half alpha", half/a, 255)

# tile_source / scale_source in V: where pixel (px, py) of 'area' comes from
# in an iw x ih image; ok false when nothing is there. paint.q maps each
# axis with source-axis (mode 0 none, 1 tile, 2 stretch, 3 slice).
var src-pt: type [ok: false, sx: 0, sy: 0]
var source-at: [px: number, py: number, area: rect, iw: number, ih: number, mode: number, sl: list (number).
  if (iw <= 0 or ih <= 0 or not area/contains (px, py)) [return src-pt ()]
  var sx: p/source-axis (px - area/x, area/width, iw, mode, sl/0, sl/2)
  var sy: p/source-axis (py - area/y, area/height, ih, mode, sl/1, sl/3)
  if (sx < 0 or sy < 0) [return src-pt ()]
  src-pt (ok: true, sx: sx, sy: sy)
]
var no-slice: list (number) ()
no-slice/push (0)
no-slice/push (0)
no-slice/push (0)
no-slice/push (0)

test ("tile_source_single_image_is_clipped_to_its_size")
var r: make-rect (10, 10, 100, 100)
var q: source-at (10, 10, r, 4, 3, 0, no-slice)
yes ("ok", q/ok)
yes ("origin", q/sx = 0 and q/sy = 0)
q: source-at (13, 12, r, 4, 3, 0, no-slice)
yes ("ok", q/ok)
yes ("3,2", q/sx = 3 and q/sy = 2)
yes ("right of the image", not source-at (14, 10, r, 4, 3, 0, no-slice)/ok)
yes ("below the image", not source-at (10, 13, r, 4, 3, 0, no-slice)/ok)
yes ("outside the rect", not source-at (9, 10, r, 4, 3, 0, no-slice)/ok)
yes ("empty image", not source-at (10, 10, r, 0, 0, 0, no-slice)/ok)

test ("tile_source_pattern_repeats")
r: make-rect (5, 5, 50, 50)
q: source-at (5, 5, r, 4, 4, 1, no-slice)
yes ("origin", q/ok and q/sx = 0 and q/sy = 0)
q: source-at (9, 5, r, 4, 4, 1, no-slice)
yes ("wrapped around", q/ok and q/sx = 0 and q/sy = 0)
q: source-at (11, 14, r, 4, 4, 1, no-slice)
yes ("2,1", q/ok and q/sx = 2 and q/sy = 1)
yes ("outside the rect", not source-at (55, 5, r, 4, 4, 1, no-slice)/ok)

test ("rect_intersect")
var ra: make-rect (0, 0, 100, 100)
eq-rect ("overlap", intersect (ra, make-rect (50, 50, 100, 100)), make-rect (50, 50, 50, 50))
eq-rect ("negative", intersect (ra, make-rect (-20, -20, 30, 30)), make-rect (0, 0, 10, 10))
eq ("disjoint", intersect (ra, make-rect (200, 200, 10, 10))/width, 0)

test ("scale_source_stretch_maps_corners_and_middle")
r: make-rect (10, 20, 100, 40)
q: source-at (10, 20, r, 10, 4, 2, no-slice)
yes ("origin", q/ok and q/sx = 0 and q/sy = 0)
q: source-at (109, 59, r, 10, 4, 2, no-slice)
yes ("far corner", q/ok and q/sx = 9 and q/sy = 3)
q: source-at (60, 30, r, 10, 4, 2, no-slice)
eq ("halfway across -> halfway through the image", q/sx, 5)
yes ("outside the rect", not source-at (9, 20, r, 10, 4, 2, no-slice)/ok)
# a 1-pixel-wide stretch target never divides by zero
q: source-at (0, 0, make-rect (0, 0, 1, 1), 8, 8, 2, no-slice)
yes ("1px", q/ok and q/sx = 0)

test ("scale_source_slice_keeps_edges_unscaled")
# 20x20 image with 4px edges stretched to 100x60
r: make-rect (0, 0, 100, 60)
var sl: list (number) ()
sl/push (4)
sl/push (4)
sl/push (4)
sl/push (4)
var dx: 0
while (dx < 4) [
  eq ("left edge 1:1 $(dx)", source-at (dx, 30, r, 20, 20, 3, sl)/sx, dx)
  dx++
]
dx: 96
while (dx < 100) [
  eq ("right edge 1:1 $(dx)", source-at (dx, 30, r, 20, 20, 3, sl)/sx, 20 - (100 - dx))
  dx++
]
eq ("bottom edge", source-at (50, 59, r, 20, 20, 3, sl)/sy, 19)
# the middle is stretched but stays within the middle band
q: source-at (50, 30, r, 20, 20, 3, sl)
yes ("middle x", q/sx >= 4 and q/sx < 16)
yes ("middle y", q/sy >= 4 and q/sy < 16)
# too small to hold both edges: falls back to a plain stretch
eq ("small", source-at (3, 0, make-rect (0, 0, 6, 6), 20, 20, 3, sl)/sx, 10)

test ("scale_source_none_and_tile_match_tile_source")
r: make-rect (5, 5, 50, 50)
q: source-at (11, 14, r, 4, 4, 1, no-slice)
yes ("tile", q/ok and q/sx = 2 and q/sy = 1)
yes ("none", not source-at (20, 20, r, 4, 4, 0, no-slice)/ok)

test ("shape_mask_marks_rects_and_packs_lsb_first")
var mk: p/new-shape-mask (10, 2)
mk/mark-rect (make-rect (1, 0, 3, 1))
mk/mark-rect (make-rect (8, 1, 50, 50))
var bits: mk/pack ()
# 2 bytes per row
eq ("byte 0", number (memory/byte (bits)), 0x0E)
eq ("byte 1", number (memory/byte (bits + 1)), 0)
eq ("byte 2", number (memory/byte (bits + 2)), 0)
eq ("byte 3", number (memory/byte (bits + 3)), 0x03)

test ("shape_mask_image_alpha_decides_coverage")
# 2x1 image: one opaque pixel, one nearly transparent (below the threshold)
var img: image-of (2, 1, *[1, 2, 3, 255, 4, 5, 6, 100])
mk: p/new-shape-mask (6, 1)
mk/mark-image (make-rect (0, 0, 6, 1), img, 2, no-slice)
# stretched 3x: the left half (opaque) is covered, the right half is not
var xx: 0
while (xx < 6) [
  eq ("cover $(xx)", number (memory/byte (mk/cover + xx)), if (xx < 3) [1] else [0])
  xx++
]

# rune-safe truncation. V measures with a fixed 10px per character; here a
# real monospace font is used, so the expected strings are worked out from
# the font's own advances (checked to be one width per character).
var font: p/font-for ("monospace:pixelsize=14")
var cw: font/width ("a"), ew: font/width ("…")

test ("fit_with_returns_text_that_already_fits")
eqs ("fits", p/fit-text (font, "Café", font/width ("Café"), 0), "Café")

var sample: "Café — naïve 日本語 Ελληνικά ✓ ★ 🙂"
test ("fit_with_never_cuts_inside_a_multibyte_character")
var w: 0
while (w < 330) [
  var out: p/fit-text (font, sample, w, 0)
  # valid UTF-8 whatever the width: round-trips through runes unchanged
  var codes: runes (out)
  eqs ("round trip at $(w)", runes-text (codes, 0, codes/length), out)
  yes ("valid utf-8 at $(w)", sanitize-title (out) = out)
  yes ("fits at $(w)", font/width (out) <= w or out = "")
  w++
]

test ("fit_with_keeps_as_many_characters_as_fit")
var jp: "日本語のテキストです"
var jw: font/width ("日")
# 7 characters fit in 70 = 6 kept + the ellipsis (same proportions here:
# the width for k kept characters plus the ellipsis)
var width-for: [s: string, k: number. font/width (runes-text (runes (s), 0, k)) + ew]
eqs ("six kept", p/fit-text (font, jp, width-for (jp, 6), 0), "日本語のテキ…")
eqs ("ellipsis only", p/fit-text (font, "abcdef", ew, 0), "…")
eqs ("nothing", p/fit-text (font, "abcdef", ew - 1, 0), "")

test ("fit_with_does_not_strand_a_combining_mark")
# "e" + U+0301 (combining acute): cutting between them would drop the accent
# but keep the letter looking wrong, so the cut moves before the letter pair
var acc: "abe" + rune-text (0x0301) + "cdef"
var out4: p/fit-text (font, acc, width-for (acc, 4), 0)
yes ("cut before the pair or after it", out4 = "ab…" or out4 = "abe" + rune-text (0x0301) + "…")

# scaled_opaque in V: here draw-image scales straight onto the canvas.
var drawn: [img: *p/image, dx: number, dy: number, w: number, h: number, mode: number, s: list (number).
  var cv: p/new-canvas (dx + w, dy + h)
  cv/clear (0x123456)
  p/draw-image (cv, make-rect (dx, dy, w, h), img, mode, s)
  cv
]
var slice-1: list (number) ()
slice-1/push (1)
slice-1/push (0)
slice-1/push (1)
slice-1/push (0)

test ("opaque_slice_scaling_is_cached_by_source_and_size")
# Opaque 9-slice artwork keeps its native pixels between frame repaints.
var px3: list (number) ()
*[0, 0, 0, 255, 119, 119, 119, 255, 255, 255, 255, 255]/each [v. px3/push (v)]
var frame: image-of (3, 1, px3)
var cv: drawn (frame, 0, 0, 4, 2, 3, slice-1)
var want: list (number) ()
*[0, 0x777777, 0x777777, 0xffffff, 0, 0x777777, 0x777777, 0xffffff]/each [v. want/push (v)]
var k: 0
while (k < 8) [
  eq ("4x2 pixel $(k)", cv/get (k % 4, k / 4), want/$k)
  k++
]
# (V checks the scaled pixels are cached; here each repaint draws them again,
# so the same request at another place must give the same pixels)
var cv2: drawn (frame, 10, 20, 4, 2, 3, slice-1)
k: 0
while (k < 8) [
  eq ("moved 4x2 pixel $(k)", cv2/get (10 + k % 4, 20 + k / 4), want/$k)
  k++
]
var cv3: drawn (frame, 0, 0, 6, 1, 3, slice-1)
var want6: list (number) ()
*[0, 0x777777, 0x777777, 0x777777, 0x777777, 0xffffff]/each [v. want6/push (v)]
k: 0
while (k < 6) [
  eq ("6x1 pixel $(k)", cv3/get (k, 0), want6/$k)
  k++
]

test ("cover_rect_keeps_aspect_and_centres")
# wide screen, squarer image: scaled to the width, overflow cropped top and bottom
eq-rect ("wide", p/cover-rect (1000, 500, 500, 477), make-rect (0, -227, 1000, 954))
# tall screen: scaled to the height, cropped left and right
eq-rect ("tall", p/cover-rect (500, 1000, 500, 477), make-rect (-274, 0, 1048, 1000))
# same aspect: exact fit
eq-rect ("same", p/cover-rect (1000, 500, 100, 50), make-rect (0, 0, 1000, 500))

test ("scale_bilinear_blends_neighbours_and_keeps_flat_colour")
# 2x1: black | white, scaled to 4x1: the middle pixels are greys
var bw: list (number) ()
*[0, 0, 0, 255, 255, 255, 255, 255]/each [v. bw/push (v)]
var out: p/scale-bilinear (image-of (2, 1, bw), 4, 1)
eq ("left edge pure black", rgba-at (out, 0, 0, 0), 0)
eq ("right edge pure white", rgba-at (out, 3, 0, 0), 255)
yes ("ramps 1", rgba-at (out, 1, 0, 0) > 0 and rgba-at (out, 1, 0, 0) < 128)
yes ("ramps 2", rgba-at (out, 2, 0, 0) > 128 and rgba-at (out, 2, 0, 0) < 255)
yes ("opaque stays opaque", rgba-at (out, 1, 0, 3) = 255 and rgba-at (out, 0, 0, 3) = 255)
# a flat image stays flat at any size
var flat: list (number) ()
var n: 0
while (n < 4) [
  flat/push (10)
  flat/push (20)
  flat/push (30)
  flat/push (255)
  n++
]
var f: p/scale-bilinear (image-of (2, 2, flat), 5, 3)
n: 0
while (n < 15) [
  yes ("flat $(n)", rgba-at (f, n % 5, n / 5, 0) = 10 and rgba-at (f, n % 5, n / 5, 1) = 20 and
    rgba-at (f, n % 5, n / 5, 2) = 30 and rgba-at (f, n % 5, n / 5, 3) = 255)
  n++
]

test ("scale_bilinear_does_not_bleed_transparent_colour")
# opaque red next to a fully transparent (black) pixel: the blend stays red
var rt: list (number) ()
*[255, 0, 0, 255, 0, 0, 0, 0]/each [v. rt/push (v)]
out: p/scale-bilinear (image-of (2, 1, rt), 4, 1)
yes ("stays red", rgba-at (out, 1, 0, 0) = 255 and rgba-at (out, 1, 0, 1) = 0 and rgba-at (out, 1, 0, 2) = 0)
yes ("alpha fades", rgba-at (out, 1, 0, 3) > 0 and rgba-at (out, 1, 0, 3) < 255)

test ("frame_index_keeps_borders_and_tiles_the_middle")
# a 10px source: 3px left border, 2px right border, 5px repeating middle
eq ("0", p/frame-index (0, 20, 3, 2, 10), 0)
eq ("2", p/frame-index (2, 20, 3, 2, 10), 2)
eq ("19", p/frame-index (19, 20, 3, 2, 10), 9)
eq ("18", p/frame-index (18, 20, 3, 2, 10), 8)
# inner run 15 = three whole middles: no cut, starts at the middle's start
eq ("3", p/frame-index (3, 20, 3, 2, 10), 3)
eq ("8", p/frame-index (8, 20, 3, 2, 10), 3)
eq ("17", p/frame-index (17, 20, 3, 2, 10), 7)
# inner run 13: 2px cut in all, 1px off each end
eq ("3 of 18", p/frame-index (3, 18, 3, 2, 10), 4)
eq ("15 of 18", p/frame-index (15, 18, 3, 2, 10), 6)
# the same size as the source is the source
var d: 0
while (d < 10) [
  eq ("same size $(d)", p/frame-index (d, 10, 3, 2, 10), d)
  d++
]
# too small for both borders: half from each end
eq ("small 0", p/frame-index (0, 4, 3, 2, 10), 0)
eq ("small 3", p/frame-index (3, 4, 3, 2, 10), 9)

var sl-2: list (number) ()
*[2, 2, 2, 2]/each [v. sl-2/push (v)]

test ("frame_background_copies_corners_at_any_size")
# 6x6 source, every pixel a distinct value in the red channel
var srcpx: list (number) ()
n: 0
while (n < 36) [
  srcpx/push (n)
  srcpx/push (0)
  srcpx/push (0)
  srcpx/push (255)
  n++
]
var fimg: image-of (6, 6, srcpx)
var sizes: list (number) ()
*[6, 6, 13, 9, 40, 25]/each [v. sizes/push (v)]
n: 0
while (n < 6) [
  var fw: sizes/$n, fh: sizes/$(n + 1)
  var fb: p/frame-background (fimg, fw, fh, sl-2)
  yes ("$(fw)x$(fh) top-left corner", rgba-at (fb, 0, 0, 0) = 0 and rgba-at (fb, 1, 1, 0) = 7)
  yes ("$(fw)x$(fh) top-right", rgba-at (fb, fw - 1, 0, 0) = 5 and rgba-at (fb, fw - 2, 1, 0) = 10)
  yes ("$(fw)x$(fh) bottom corners", rgba-at (fb, 0, fh - 1, 0) = 30 and rgba-at (fb, fw - 1, fh - 1, 0) = 35)
  eq ("$(fw)x$(fh) opaque", rgba-at (fb, 0, 0, 3), 255)
  n: n + 2
]

if (failures > 0) [/extern/fail ("$(failures) of $(checks) checks failed")]
/extern/puts ("ok $(checks) checks")
x/libc/exit (0)
