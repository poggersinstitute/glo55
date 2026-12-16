# toml.q - the part of TOML that glo55's config and themes use: tables,
# arrays of tables, inline tables, arrays, strings, whole numbers,
# decimals and flags. Tables keep their keys in the order the file gives
# them, as glo55's element order depends on it.
#
#   var (toml, toml-parse): use ('./toml')
#   var doc: toml-parse (text, "theme.toml")
#   doc/get ("vars")/get ("font")/text ()

# kinds of value
var table-kind: 0, array-kind: 1, string-kind: 2, int-kind: 3, decimal-kind: 4, flag-kind: 5,
  missing-kind: -1

# The whole number that 't' starts with (0 if none): an optional sign,
# then digits.
text-whole: [t: string.
  var i: 0, sign: 1, v: 0
  if (t/byte-at (0) = 45) [
    sign: -1
    i++
  ] else if (t/byte-at (0) = 43) [
    i++
  ]
  while (i < t/length and t/byte-at (i) >= 48 and t/byte-at (i) <= 57) [
    v: v * 10 + t/byte-at (i) - 48
    i++
  ]
  sign * v
]

# Puts code point 'code' on 'out' in UTF-8.
add-utf8: [out: bytes, code: number.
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

toml: type [
  kind: 0
  str: ""
  int: 0
  dec: 0.0
  flag: false
  # a table's keys, and its values (or an array's items) in the same order
  keys: list (string) ()
  items: list (*toml) ()

  # the value under 'key' in a table, or a value of the missing kind
  get: [key: string.
    var i: 0, n: keys/length
    while (i < n) [
      if (keys/$i = key) [return items/$i]
      i++
    ]
    *toml (kind: -1)
  ]
  has: [key: string.
    var i: 0, n: keys/length, found: false
    while (i < n and not found) [
      if (keys/$i = key) [found: true]
      i++
    ]
    found
  ]
  missing: [. kind = -1]
  is-table: [. kind = 0]
  is-array: [. kind = 1]
  length: [. items/length]
  # the value as text, as V's toml.Any.string () gives it
  text: [.
    if (kind = 2) [str]
    else if (kind = 3) ["$(int)"]
    else if (kind = 4) ["$(dec)"]
    else if (kind = 5) [if (flag) ["true"] else ["false"]]
    else [""]
  ]
  whole: [.
    if (kind = 3) [int]
    else if (kind = 4) [number (dec)]
    else if (kind = 2) [text-whole (str)]
    else if (kind = 5 and flag) [1]
    else [0]
  ]
  decimal-value: [.
    if (kind = 4) [dec] else if (kind = 3) [decimal (int)] else [0.0]
  ]
  truth: [. if (kind = 5) [flag] else [false]]
  # (sets or adds 'key')
  put: [key: string, v: *toml.
    var i: 0, n: keys/length, done: false
    while (i < n and not done) [
      if (keys/$i = key) [
        items/$i: v
        done: true
      ]
      i++
    ]
    if (not done) [
      keys/push (key)
      items/push (v)
    ]
  ]
]

toml-reader: type [
  src: ""
  name: ""
  pos: 0
  line: 1

  error: ""
  # the [table] headers read so far (each path's keys, one per line)
  headers: list (string) ()

  # The first error wins; reading stops (the rest of the text is skipped).
  fail: [msg: string.
    if (error = "") [error: "$(name):$(line): $(msg)"]
    pos: src/length
  ]
  peek: [. if (pos >= src/length) [0] else [src/byte-at (pos)]]
  peek-at: [k: number. if (pos + k >= src/length) [0] else [src/byte-at (pos + k)]]
  at-end: [. pos >= src/length]
  advance: [.
    if (src/byte-at (pos) = 10) [line++]
    pos++
  ]

  # spaces and tabs
  skip-blank: [.
    var c: peek ()
    while (c = 32 or c = 9) [
      pos++
      c: peek ()
    ]
  ]
  # a comment to the end of the line
  skip-comment: [.
    if (peek () = 35) [
      while (not at-end () and peek () != 10) [pos++]
    ]
  ]
  # blanks, comments and new lines (inside arrays)
  skip-all: [.
    var going: true
    while (going) [
      skip-blank ()
      skip-comment ()
      var c: peek ()
      if (c = 10 or c = 13) [advance ()] else [going: false]
    ]
  ]
  # the end of a line, after a key/value or a header
  end-line: [.
    skip-blank ()
    skip-comment ()
    if (peek () = 13) [pos++]
    if (at-end ()) [return nil]
    if (peek () != 10) [fail ("expected the end of the line")]
    advance ()
  ]

  is-bare: [c: number.
    (c >= 97 and c <= 122) or (c >= 65 and c <= 90) or (c >= 48 and c <= 57) or c = 95 or c = 45
  ]

  # a key: bare or quoted
  key: [.
    skip-blank ()
    var c: peek ()
    if (c = 34) [return basic-string ()]
    if (c = 39) [return literal-string ()]
    var out: bytes ()
    while (is-bare (peek ())) [
      out ++ peek ()
      pos++
    ]
    if (out/length = 0) [fail ("expected a key")]
    out/text ()
  ]
  # a dotted key path: a.b."c"
  key-path: [.
    var parts: list (string) ()
    parts/push (key ())
    skip-blank ()
    while (peek () = 46) [
      pos++
      parts/push (key ())
      skip-blank ()
    ]
    parts
  ]

  basic-string: [.
    pos++
    var out: bytes ()
    var going: true
    while (going and error = "") [
      if (at-end ()) [fail ("a string isn't closed")]
      var c: peek ()
      if (c = 34) [
        pos++
        going: false
      ] else if (c = 10) [
        fail ("a string isn't closed")
      ] else if (c = 92) [
        escape (out)
      ] else [
        out ++ c
        pos++
      ]
    ]
    out/text ()
  ]
  # the escape at pos (a backslash and what follows), added to 'out'
  escape: [out: bytes.
    pos++
    var e: peek ()
    pos++
    if (e = 110) [out ++ 10]
    else if (e = 116) [out ++ 9]
    else if (e = 114) [out ++ 13]
    else if (e = 98) [out ++ 8]
    else if (e = 102) [out ++ 12]
    else if (e = 34) [out ++ 34]
    else if (e = 92) [out ++ 92]
    else if (e = 117 or e = 85) [
      var digits: if (e = 117) [4] else [8]
      var code: 0, k: 0
      while (k < digits) [
        code: code * 16 + hex-digit (peek ())
        pos++
        k++
      ]
      add-utf8 (out, code)
    ]
    else [fail ("unknown escape in a string")]
  ]
  # whether s starts with p
  same-start: [s: string, p: string.
    var i: 0, same: s/length >= p/length
    while (same and i < p/length) [
      if (s/byte-at (i) != p/byte-at (i)) [same: false]
      i++
    ]
    same
  ]
  # The number of 'q' quotes in a row from pos.
  quotes-at: [q: number.
    var n: 0
    while (peek-at (n) = q) [n++]
    n
  ]
  # """ or ''': a string over several lines. A new line right after the
  # opening quotes is dropped; up to two quotes may come just before the
  # closing three; a basic one takes escapes, and a backslash at the end of
  # a line drops that line break and the blanks that follow.
  multi-line-string: [q: number.
    pos: pos + 3
    if (peek () = 13 and peek-at (1) = 10) [pos++]
    if (peek () = 10) [advance ()]
    var out: bytes (), going: true
    while (going and error = "") [
      if (at-end ()) [
        fail ("a string isn't closed")
      ] else [
        var c: peek ()
        if (c = q and quotes-at (q) >= 3) [
          var n: quotes-at (q)
          if (n > 5) [fail ("too many quotes at the end of a string")]
          var extra: n - 3
          while (extra > 0) [
            out ++ q
            extra--
          ]
          pos: pos + n
          going: false
        ] else if (c = 92 and q = 34) [
          var k: 1
          while (peek-at (k) = 32 or peek-at (k) = 9) [k++]
          if (peek-at (k) = 13) [k++]
          if (peek-at (k) = 10) [
            pos: pos + k
            var more: true
            while (more) [
              var d: peek ()
              if (d = 10) [advance ()] else if (d = 32 or d = 9 or d = 13) [pos++] else [more: false]
            ]
          ] else [
            escape (out)
          ]
        ] else if (c = 10) [
          out ++ c
          advance ()
        ] else [
          out ++ c
          pos++
        ]
      ]
    ]
    out/text ()
  ]
  literal-string: [.
    pos++
    var out: bytes ()
    while (peek () != 39 and error = "") [
      if (at-end () or peek () = 10) [fail ("a string isn't closed")]
      out ++ peek ()
      pos++
    ]
    pos++
    out/text ()
  ]
  hex-digit: [c: number.
    if (c >= 48 and c <= 57) [c - 48]
    else if (c >= 97 and c <= 102) [c - 87]
    else if (c >= 65 and c <= 70) [c - 55]
    else [
      fail ("bad \\u escape")
      0
    ]
  ]

  value: [.
    skip-blank ()
    var c: peek ()
    if ((c = 34 or c = 39) and quotes-at (c) >= 3) [return *toml (kind: 2, str: multi-line-string (c))]
    if (c = 34) [return *toml (kind: 2, str: basic-string ())]
    if (c = 39) [return *toml (kind: 2, str: literal-string ())]
    if (c = 91) [return array ()]
    if (c = 123) [return inline-table ()]
    if (c = 116 and src/from (pos)/length >= 4 and word-is ("true")) [
      pos: pos + 4
      return *toml (kind: 5, flag: true)
    ]
    if (c = 102 and word-is ("false")) [
      pos: pos + 5
      return *toml (kind: 5, flag: false)
    ]
    number-value ()
  ]
  word-is: [w: string.
    var i: 0, same: true
    while (i < w/length and same) [
      if (src/byte-at (pos + i) != w/byte-at (i)) [same: false]
      i++
    ]
    same and not is-bare (src/byte-at (pos + w/length))
  ]
  number-value: [.
    var out: bytes (), is-decimal: false
    var c: peek ()
    var radix-mark: peek-at (1)
    if (c = 48 and (radix-mark = 120 or radix-mark = 111 or radix-mark = 98)) [return radix-number (radix-mark)]
    while ((c >= 48 and c <= 57) or c = 45 or c = 43 or c = 46 or c = 95 or c = 101 or c = 69) [
      if (c = 46 or c = 101 or c = 69) [is-decimal: true]
      if (c != 95 and c != 43) [out ++ c]
      pos++
      c: peek ()
    ]
    if (out/length = 0) [fail ("expected a value")]
    var t: out/text ()
    if (is-decimal) [*toml (kind: 4, dec: text-decimal (t))]
    else [*toml (kind: 3, int: text-whole (t))]
  ]
  # 0x.., 0o.. or 0b..: a whole number in base 16, 8 or 2 (underscores
  # between digits)
  radix-number: [mark: number.
    var base: if (mark = 120) [16] else if (mark = 111) [8] else [2]
    pos: pos + 2
    var v: 0, digits: 0, going: true
    while (going) [
      var c: peek ()
      var d: -1
      if (c >= 48 and c <= 57) [d: c - 48]
      else if (c >= 97 and c <= 102) [d: c - 87]
      else if (c >= 65 and c <= 70) [d: c - 55]
      if (c = 95 and digits > 0) [pos++]
      else if (d >= 0 and d < base) [
        v: v * base + d
        digits++
        pos++
      ] else [going: false]
    ]
    if (digits = 0) [fail ("expected digits after 0x, 0o or 0b")]
    *toml (kind: 3, int: v)
  ]
  # (a decimal from its digits: sign, whole part, fraction, exponent)
  text-decimal: [t: string.
    var i: 0, sign: 1.0, whole: 0.0, scale: 1.0, exp: 0, exp-sign: 1
    if (t/byte-at (0) = 45) [
      sign: -1.0
      i++
    ]
    while (i < t/length and t/byte-at (i) >= 48 and t/byte-at (i) <= 57) [
      whole: whole * 10.0 + decimal (t/byte-at (i) - 48)
      i++
    ]
    if (i < t/length and t/byte-at (i) = 46) [
      i++
      while (i < t/length and t/byte-at (i) >= 48 and t/byte-at (i) <= 57) [
        scale: scale / 10.0
        whole: whole + decimal (t/byte-at (i) - 48) * scale
        i++
      ]
    ]
    if (i < t/length and (t/byte-at (i) = 101 or t/byte-at (i) = 69)) [
      i++
      if (t/byte-at (i) = 45) [
        exp-sign: -1
        i++
      ]
      while (i < t/length) [
        exp: exp * 10 + t/byte-at (i) - 48
        i++
      ]
    ]
    var v: sign * whole
    while (exp > 0) [
      v: if (exp-sign > 0) [v * 10.0] else [v / 10.0]
      exp--
    ]
    v
  ]
  array: [.
    pos++
    var out: *toml (kind: 1)
    skip-all ()
    while (peek () != 93 and error = "") [
      out/items/push (value ())
      skip-all ()
      if (peek () = 44) [
        pos++
        skip-all ()
      ] else if (peek () != 93) [
        fail ("expected , or ] in an array")
      ]
    ]
    pos++
    out
  ]
  inline-table: [.
    pos++
    var out: *toml (kind: 0)
    skip-blank ()
    while (peek () != 125 and error = "") [
      var path: key-path ()
      skip-blank ()
      if (peek () != 61) [fail ("expected = in an inline table")]
      pos++
      var v: value ()
      put-path (out, path, v)
      skip-blank ()
      if (peek () = 44) [
        pos++
        skip-blank ()
      ] else if (peek () != 125) [
        fail ("expected , or } in an inline table")
      ]
    ]
    pos++
    out
  ]

  # 'path' from 'at', making the tables on the way; an array of tables on
  # the way stands for its last table
  table-at: [at: *toml, path: list (string), upto: number.
    var t: at, i: 0
    while (i < upto) [
      var k: path/$i
      var next: t/get (k)
      if (next/missing ()) [
        next: *toml (kind: 0)
        t/put (k, next)
      ]
      if (next/kind = 1) [
        if (next/items/length = 0) [fail ("'$(k)' is an empty array, not a table")]
        next: next/items/-1
      ]
      if (next/kind != 0) [fail ("'$(k)' is a value, not a table")]
      t: next
      i++
    ]
    t
  ]
  put-path: [at: *toml, path: list (string), v: *toml.
    var t: table-at (at, path, path/length - 1)
    # (TOML allows a key once in a table: a second one is an error, not a
    # quiet replacement that drops the first)
    if (not t/get (path/-1)/missing ()) [
      fail ("'$(path/-1)' is defined twice")
      return nil
    ]
    t/put (path/-1, v)
  ]

  document: [.
    var root: *toml (kind: 0)
    var current: root
    skip-all ()
    while (not at-end ()) [
      if (peek () = 91 and peek-at (1) = 91) [
        pos: pos + 2
        var path: key-path ()
        skip-blank ()
        if (peek () != 93 or peek-at (1) != 93) [fail ("expected ]] after an array table's name")]
        pos: pos + 2
        var parent: table-at (root, path, path/length - 1)
        var arr: parent/get (path/-1)
        if (arr/missing ()) [
          arr: *toml (kind: 1)
          parent/put (path/-1, arr)
        ]
        if (arr/kind != 1) [fail ("'$(path/-1)' isn't an array of tables")]
        current: *toml (kind: 0)
        arr/items/push (current)
        # (tables under this array belong to its new item: their headers
        # may come again)
        var prefix: "", pk: 0
        while (pk < path/length) [
          prefix: prefix + path/$(pk) + "\n"
          pk++
        ]
        var hi: 0
        while (hi < headers/length) [
          var h: headers/$(hi)
          if (h/length > prefix/length and same-start (h, prefix)) [headers/$(hi): ""]
          hi++
        ]
        end-line ()
      ] else if (peek () = 91) [
        pos++
        var path: key-path ()
        skip-blank ()
        if (peek () != 93) [fail ("expected ] after a table's name")]
        pos++
        # (a [table] may be opened once; a second header for it is an error)
        var id: "", hk: 0
        while (hk < path/length) [
          id: id + path/$(hk) + "\n"
          hk++
        ]
        var seen: false
        headers/each [h. if (h = id) [seen: true]]
        if (seen) [fail ("the table [" + path/-1 + "] is defined twice")]
        headers/push (id)
        current: table-at (root, path, path/length)
        end-line ()
      ] else [
        var path: key-path ()
        skip-blank ()
        if (peek () != 61) [fail ("expected = after a key")]
        pos++
        var v: value ()
        put-path (current, path, v)
        end-line ()
      ]
      skip-all ()
    ]
    root
  ]
]

var last-error: ""

# Reads TOML text; 'name' is for error messages. On broken syntax the
# result is what was read before it, and toml-error () says what and where.
toml-parse: [src: string, name: string.
  var p: *toml-reader (src: src, name: name)
  # (a UTF-8 byte-order mark at the start is skipped)
  if (src/byte-at (0) = 239 and src/byte-at (1) = 187 and src/byte-at (2) = 191) [p/pos: 3]
  var out: p/document ()
  last-error: p/error
  out
]
toml-error: [. last-error]

