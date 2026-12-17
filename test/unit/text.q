# unit/text.q - glo55's x11/text_test.v (10 tests) ported: making window
# titles safe to draw, Latin-1 conversion, and font names. The font runs
# (group_runs) are chosen rune by rune in paint.q's font/faces-for, which
# needs opened fonts, so only the neutral-rune rules are checked here.
# No X needed. Each check is named after the V test it comes from.
# Prints "ok N checks".

var (runes, runes-text, rune-text, is-neutral, sanitize-title, latin1-to-utf8): use ('./base')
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
var eqs: [what: string, got: string, want: string.
  checks++
  if (got != want) [fail ("$(what): got \"$(got)\", want \"$(want)\"")]
]
var yes: [what: string, ok: flag.
  checks++
  if (not ok) [fail (what)]
]
# A string from bytes.
var from-bytes: [bs: list (number).
  var out: bytes ()
  bs/each [b. out ++ u8 (b)]
  out/text ()
]
var nums: [ns: list (number).
  var out: list (number) ()
  ns/each [n. out/push (n)]
  out
]
var count-replacement: [s: string.
  var n: 0
  runes (s)/each [c. if (c = 0xFFFD) [n++]]
  n
]
var fffd: rune-text (0xFFFD)

var sample: "Café — naïve 日本語 Ελληνικά ✓ ★ 🙂"

test ("valid_utf8_passes_through_untouched")
eqs ("unchanged", sanitize-title (sample), sample)

test ("invalid_bytes_become_replacement_characters")
# a Latin-1 "é" (0xe9) on its own is not UTF-8; neither is a stray continuation byte
eqs ("latin-1 e9", sanitize-title (from-bytes (nums (*[67, 0xe9, 33]))), "C" + fffd + "!")
eqs ("stray continuation", sanitize-title (from-bytes (nums (*[0x80, 97]))), fffd + "a")
# truncated 3-byte sequence at the end
eqs ("truncated", sanitize-title (from-bytes (nums (*[97, 0xe6, 0x97]))), "a" + fffd + fffd)
# overlong "/" (C0 AF), surrogate (ED A0 80) and > U+10FFFF (F5 ..) are rejected
eqs ("overlong", sanitize-title (from-bytes (nums (*[0xc0, 0xaf]))), fffd + fffd)
eq ("surrogate", count-replacement (sanitize-title (from-bytes (nums (*[0xed, 0xa0, 0x80])))), 3)
eq ("past U+10FFFF", count-replacement (sanitize-title (from-bytes (nums (*[0xf5, 0x80, 0x80, 0x80])))), 4)

test ("control_characters_become_spaces")
eqs ("controls", sanitize-title (from-bytes (nums (*[97, 10, 98, 9, 99, 27, 91, 48, 109, 100]))), "a b c [0md")
eqs ("C1 control U+0085", sanitize-title (from-bytes (nums (*[120, 0xc2, 0x85, 121]))), "x y")

test ("latin1_is_converted_to_utf8")
# "Café naïve" in ISO 8859-1
eqs ("cafe", latin1-to-utf8 (from-bytes (nums (*[67, 97, 102, 0xe9, 32, 110, 97, 0xef, 118, 101]))), "Café naïve")
eqs ("copyright", latin1-to-utf8 (from-bytes (nums (*[0xa9, 0xff]))), "©ÿ")

test ("group_runs_keeps_whole_codepoints")
# every run must be valid UTF-8 and the runs must add up to the input:
# splitting the code points anywhere keeps whole characters.
var codes: runes (sample), at: 0
while (at <= codes/length) [
  var joined: runes-text (codes, 0, at) + runes-text (codes, at, codes/length)
  eqs ("split at $(at)", joined, sample)
  eqs ("valid at $(at)", sanitize-title (runes-text (codes, 0, at)), runes-text (codes, 0, at))
  at++
]

test ("neutral_runes_follow_the_previous_font")
# a variation selector / ZWJ / combining accent stays with its base letter's font
yes ("ZWJ neutral", is-neutral (0x200d))
yes ("VS16 neutral", is-neutral (0xfe0f))
yes ("a not neutral", not is-neutral (97))

test ("requested_family_and_matching")
eqs ("with size", p/requested-family ("Noto Sans:pixelsize=12"), "Noto Sans")
eqs ("plain", p/requested-family ("Noto Sans"), "Noto Sans")
yes ("case", p/family-matches ("Noto Sans", "noto sans"))
yes ("pattern tail is not part of the family", not p/family-matches ("Foo, Noto Sans:x", "Noto Sans"))
yes ("requested family of a list", p/family-matches (p/requested-family ("Foo, Noto Sans:pixelsize=9"), "Noto Sans"))
yes ("other family", not p/family-matches ("Noto Sans Regular", "DejaVu Sans"))
yes ("generic", p/is-generic-family ("monospace") and p/is-generic-family ("Sans-Serif"))
yes ("not generic", not p/is-generic-family ("Noto Sans"))

test ("a_style_name_glued_to_the_family_is_split_off")
# "" when the family doesn't end in a style word (V: none)
eqs ("Regular", p/split-trailing-style ("Noto Sans Regular:pixelsize=12"), "Noto Sans:style=Regular:pixelsize=12")
eqs ("Bold Italic", p/split-trailing-style ("Noto Sans Bold Italic"), "Noto Sans:style=Bold Italic")
eqs ("no style", p/split-trailing-style ("Noto Sans:pixelsize=12"), "")
eqs ("only style", p/split-trailing-style ("Regular"), "")
eqs ("comma list", p/split-trailing-style ("A, B Bold"), "")

if (failures > 0) [/extern/fail ("$(failures) of $(checks) checks failed")]
/extern/puts ("ok $(checks) checks")
x/libc/exit (0)
