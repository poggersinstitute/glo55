# base.q - what every part of glo55 shares: rectangles, frame insets, and
# the text helpers that Qaldron's strings don't have built in yet.
#
#   var (rect, insets, ...): use ('./base')

max-of: [a: number, b: number. if (a > b) [a] else [b]]
min-of: [a: number, b: number. if (a < b) [a] else [b]]
clamp: [v: number, lo: number, hi: number.
  if (v < lo) [lo] else if (v > hi) [hi] else [v]
]
abs-of: [a: number. if (a < 0) [0 - a] else [a]]

# A rectangle on the screen, in X's pixels (x and y may be negative).
rect: type [
  x: 0
  y: 0
  width: 0
  height: 0

  right: [. x + width]
  bottom: [. y + height]
  center-x: [. x + width / 2]
  center-y: [. y + height / 2]
  contains: [px: number, py: number.
    px >= x and px < x + width and py >= y and py < y + height
  ]
  empty: [. width <= 0 or height <= 0]
  same: [o: rect. x = o/x and y = o/y and width = o/width and height = o/height]
  # (as glo55's tests and logs write one: "x y w h")
  text: [. "$(x) $(y) $(width) $(height)"]
]

make-rect: [x: number, y: number, w: number, h: number.
  rect (x: x, y: y, width: w, height: h)
]

# The overlap of two rectangles (zero size where they don't meet).
intersect: [r: rect, o: rect.
  var x0: max-of (r/x, o/x), y0: max-of (r/y, o/y)
  var x1: min-of (r/x + r/width, o/x + o/width), y1: min-of (r/y + r/height, o/y + o/height)
  if (x1 <= x0 or y1 <= y0) [make-rect (x0, y0, 0, 0)] else [make-rect (x0, y0, x1 - x0, y1 - y0)]
]

# What a window frame adds round its client on each side.
insets: type [
  left: 0
  top: 0
  right: 0
  bottom: 0
  is-zero: [. left = 0 and top = 0 and right = 0 and bottom = 0]
]
uniform-insets: [n: number. insets (left: n, top: n, right: n, bottom: n)]

#
# Text
#

# The bytes of 's' from 'a' up to (not including) 'b'.
slice: [s: string, a: number, b: number.
  var out: bytes ()
  var i: max-of (a, 0), e: min-of (b, s/length)
  while (i < e) [
    out ++ s/byte-at (i)
    i++
  ]
  out/text ()
]

# Where 'needle' first starts in 's' from byte 'start', or -1.
index-from: [s: string, needle: string, start: number.
  var n: s/length, m: needle/length, i: start, found: -1
  if (m = 0) [return start]
  while (found < 0 and i + m <= n) [
    var j: 0, ok: true
    while (ok and j < m) [
      if (s/byte-at (i + j) != needle/byte-at (j)) [ok: false]
      j++
    ]
    if (ok) [found: i]
    i++
  ]
  found
]
index-of: [s: string, needle: string. index-from (s, needle, 0)]
contains: [s: string, needle: string. index-of (s, needle) >= 0]
starts-with: [s: string, p: string. s/length >= p/length and slice (s, 0, p/length) = p]
ends-with: [s: string, p: string. s/length >= p/length and s/from (s/length - p/length) = p]

is-space: [c: number. c = 32 or c = 9 or c = 10 or c = 13]

trim: [s: string.
  var a: 0, b: s/length
  while (a < b and is-space (s/byte-at (a))) [a: a + 1]
  while (b > a and is-space (s/byte-at (b - 1))) [b: b - 1]
  if (a = 0 and b = s/length) [s] else [slice (s, a, b)]
]

# 's' cut at each 'sep' (one piece for no 'sep'; empty pieces kept).
split: [s: string, sep: string.
  var out: list (string) ()
  var start: 0, at: index-from (s, sep, 0)
  while (at >= 0 and sep/length > 0) [
    out/push (slice (s, start, at))
    start: at + sep/length
    at: index-from (s, sep, start)
  ]
  out/push (s/from (start))
  out
]

join: [parts: list (string), sep: string.
  var out: bytes (), i: 0
  parts/each [p.
    if (i > 0) [out ++ sep]
    out ++ p
    i++
  ]
  out/text ()
]

# (ASCII letters only, as V's string case does)
lower: [s: string.
  var out: bytes (), i: 0, n: s/length
  while (i < n) [
    var c: s/byte-at (i)
    out ++ (if (c >= 65 and c <= 90) [c + 32] else [c])
    i++
  ]
  out/text ()
]
upper: [s: string.
  var out: bytes (), i: 0, n: s/length
  while (i < n) [
    var c: s/byte-at (i)
    out ++ (if (c >= 97 and c <= 122) [c - 32] else [c])
    i++
  ]
  out/text ()
]

in-list: [xs: list (string), s: string.
  var found: false
  xs/each [x. if (x = s) [found: true]]
  found
]

# The whole number at the start of 't' after any spaces (0 if none), as V's
# string.int () reads it.
to-whole: [t: string.
  var s: trim (t), i: 0, sign: 1, v: 0
  if (s/byte-at (0) = 45) [
    sign: -1
    i++
  ] else if (s/byte-at (0) = 43) [
    i++
  ]
  while (i < s/length and s/byte-at (i) >= 48 and s/byte-at (i) <= 57) [
    v: v * 10 + s/byte-at (i) - 48
    i++
  ]
  sign * v
]

is-digits: [s: string.
  var ok: s/length > 0, i: 0
  while (i < s/length) [
    var c: s/byte-at (i)
    if (c < 48 or c > 57) [ok: false]
    i++
  ]
  ok
]

#
# UTF-8
#

# Puts code point 'code' on 'out' in UTF-8.
put-utf8: [out: bytes, code: number.
  if (code < 0x80) [
    out ++ code
  ] else if (code < 0x800) [
    out ++ (0xC0 | (code >> 6))
    out ++ (0x80 | (code & 0x3F))
  ] else if (code < 0x10000) [
    out ++ (0xE0 | (code >> 12))
    out ++ (0x80 | ((code >> 6) & 0x3F))
    out ++ (0x80 | (code & 0x3F))
  ] else [
    out ++ (0xF0 | (code >> 18))
    out ++ (0x80 | ((code >> 12) & 0x3F))
    out ++ (0x80 | ((code >> 6) & 0x3F))
    out ++ (0x80 | (code & 0x3F))
  ]
]

# The length of the valid UTF-8 sequence starting at byte i of 's', or 0 if
# the bytes there aren't valid UTF-8 (stray continuation or lead bytes, cut
# short, overlong, surrogates, past U+10FFFF).
utf8-length: [s: string, i: number.
  var c: s/byte-at (i), need: 0, lo: 0
  if (c < 0x80) [return 1]
  if (c >= 0xC2 and c <= 0xDF) [
    need: 1
    lo: 0x80
  ] else if (c >= 0xE0 and c <= 0xEF) [
    need: 2
    lo: 0x800
  ] else if (c >= 0xF0 and c <= 0xF4) [
    need: 3
    lo: 0x10000
  ] else [
    return 0
  ]
  if (i + need >= s/length) [return 0]
  var cp: c & (0x3F >> need), k: 1, ok: true
  while (ok and k <= need) [
    var cc: s/byte-at (i + k)
    if ((cc & 0xC0) != 0x80) [ok: false]
    cp: (cp << 6) | (cc & 0x3F)
    k++
  ]
  if (not ok or cp < lo or cp > 0x10FFFF or (cp >= 0xD800 and cp <= 0xDFFF)) [return 0]
  need + 1
]

# The code points of 's' (an invalid byte reads as itself).
runes: [s: string.
  var out: list (number) (), i: 0, n: s/length
  while (i < n) [
    var k: utf8-length (s, i)
    if (k = 0) [
      out/push (s/byte-at (i))
      i++
    ] else [
      var c: s/byte-at (i)
      var cp: if (k = 1) [c] else if (k = 2) [c & 0x1F] else if (k = 3) [c & 0x0F] else [c & 0x07]
      var j: 1
      while (j < k) [
        cp: (cp << 6) | (s/byte-at (i + j) & 0x3F)
        j++
      ]
      out/push (cp)
      i: i + k
    ]
  ]
  out
]

# The string of code points codes[a..b).
runes-text: [codes: list (number), a: number, b: number.
  var out: bytes (), i: a
  while (i < b) [
    put-utf8 (out, codes/$i)
    i++
  ]
  out/text ()
]

rune-text: [code: number.
  var out: bytes ()
  put-utf8 (out, code)
  out/text ()
]

# Runes with no glyph of their own, that follow the font of the text before
# them: joiners, variation selectors, zero-width and combining marks.
is-neutral: [c: number.
  (c >= 0x200B and c <= 0x200F) or (c >= 0x2060 and c <= 0x2064) or
    (c >= 0xFE00 and c <= 0xFE0F) or c = 0xFEFF or (c >= 0xE0100 and c <= 0xE01EF) or
    (c >= 0x0300 and c <= 0x036F) or (c >= 0x1F3FB and c <= 0x1F3FF) or
    (c >= 0xE0020 and c <= 0xE007F)
]

# Title bytes of any kind made safe to draw on one line: an invalid byte
# becomes U+FFFD, and a control character a space.
sanitize-title: [s: string.
  var out: bytes (), i: 0, n: s/length
  while (i < n) [
    var k: utf8-length (s, i)
    var c: s/byte-at (i)
    if (k = 0) [
      put-utf8 (out, 0xFFFD)
      i++
    ] else [
      if (k = 1 and (c < 32 or c = 127)) [
        out ++ 32
      ] else if (k = 2 and c = 0xC2 and s/byte-at (i + 1) >= 0x80 and s/byte-at (i + 1) <= 0x9F) [
        out ++ 32
      ] else [
        var j: 0
        while (j < k) [
          out ++ s/byte-at (i + j)
          j++
        ]
      ]
      i: i + k
    ]
  ]
  out/text ()
]

# ISO 8859-1 (X's STRING) as UTF-8, cleaned like sanitize-title.
latin1-to-utf8: [s: string.
  var out: bytes (), i: 0, n: s/length
  while (i < n) [
    var c: s/byte-at (i)
    if (c < 0x80) [out ++ c] else [
      out ++ (0xC0 | (c >> 6))
      out ++ (0x80 | (c & 0x3F))
    ]
    i++
  ]
  sanitize-title (out/text ())
]

# A path joined to a directory (an absolute path stays as it is).
join-path: [dir: string, path: string.
  if (path/byte-at (0) = 47 or dir = "") [path]
  else if (ends-with (dir, "/")) [dir + path]
  else [dir + "/" + path]
]
dir-of: [path: string.
  var i: path/length - 1, at: -1
  while (i >= 0 and at < 0) [
    if (path/byte-at (i) = 47) [at: i]
    i: i - 1
  ]
  if (at < 0) ["."] else if (at = 0) ["/"] else [slice (path, 0, at)]
]

# The whole number made of the digits at the start of 't', as a 64-bit
# number (0 if none).
whole-i64: [t: string.
  var v: i64 (0), i: 0
  while (i < t/length and t/byte-at (i) >= 48 and t/byte-at (i) <= 57) [
    v: v * i64 (10) + i64 (t/byte-at (i) - 48)
    i++
  ]
  v
]

# The aggregate "cpu" line of /proc/stat: its total and idle (idle +
# iowait) times. ok is false for a line that isn't one. Junk in a field
# reads as 0. (Times are in 1/100 s, summed over every core since boot:
# past 2^31 within weeks on a big machine, so 64-bit numbers.)
cpu-times: type [ok: false, total: i64 (0), idle: i64 (0)]
parse-cpu-line: [line: string.
  var parts: list (string) ()
  split (line, " ")/each [s. if (s != "") [parts/push (s)]]
  if (parts/length < 5 or parts/0 != "cpu") [return cpu-times ()]
  var total: i64 (0), idle: i64 (0), k: 1
  while (k < parts/length) [
    total: total + whole-i64 (parts/$k)
    if (k = 4 or k = 5) [idle: idle + whole-i64 (parts/$k)]
    k++
  ]
  cpu-times (ok: true, total: total, idle: idle)
]
