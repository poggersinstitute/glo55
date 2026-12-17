# config.q - config.toml: the modifier, theme path, clock, master ratio,
# each monitor's workspaces and the keybindings. Also the clock and date
# text for the toolbar, in glo55's (V's) time formats.

var (toml, toml-parse, toml-error): use ('./toml')
var pfx: use ('./build/prefix')
var (trim, split, lower, slice, index-of, join-path, dir-of, starts-with, is-digits, to-whole, in-list): use ('./base')
var x: use ('./x11')

problem: ""
fail: [msg: string. if (problem = "") [problem: msg]]

# A key and what it does. kind is one of workspace, warp, focus, move, exec,
# close, collapse, restore, quit, workspace-next, workspace-prev, reload,
# restart, fullscreen; n is a 0-based workspace, dir up/down/left/right.
binding: type [
  mods: 0
  key: ""
  kind: ""
  n: 0
  dir: ""
  cmd: ""
  source: ""
]

workspace-titles: type [names: list (string) ()]

config: type [
  mod-mask: 64
  master-ratio: 0.55
  theme-path: ""
  timezone: ""
  time-format: ""
  date-format: ""
  monitors: list (*workspace-titles) ()
  bindings: list (*binding) ()
]

# An X modifier mask for a name ("Mod" is the configured one); -1 if unknown.
modifier-mask: [name: string, mod-mask: number.
  var n: lower (name)
  if (n = "shift") [1]
  else if (n = "ctrl" or n = "control") [4]
  else if (n = "alt" or n = "mod1") [8]
  else if (n = "mod2") [16]
  else if (n = "mod3") [32]
  else if (n = "super" or n = "win" or n = "mod4") [64]
  else if (n = "mod5") [128]
  else if (n = "mod") [
    if (mod-mask = 0) [
      fail ("\"Mod\" cannot be used to define itself")
      -1
    ] else [mod-mask]
  ] else [
    fail ("unknown modifier \"$(name)\"")
    -1
  ]
]

# The X keysym name for a key as config.toml writes it.
key-name: [k: string.
  var n: lower (k)
  if (n = "enter" or n = "return") ["Return"]
  else if (n = "space") ["space"]
  else if (n = "tab") ["Tab"]
  else if (n = "esc" or n = "escape") ["Escape"]
  else if (n = "backspace") ["BackSpace"]
  else if (n = "left") ["Left"]
  else if (n = "right") ["Right"]
  else if (n = "up") ["Up"]
  else if (n = "down") ["Down"]
  else if (k/length = 1) [n]
  else [k]
]

# "Mod+Shift+j" and an action text as a binding ('problem' set if bad).
parse-binding: [combo: string, action: string, mod-mask: number.
  var b: *binding (source: combo)
  var parts: split (combo, "+")
  var last: trim (parts/-1)
  if (last = "") [
    fail ("keybinding \"$(combo)\": empty key")
    return b
  ]
  var i: 0
  while (i < parts/length - 1) [
    var m: modifier-mask (trim (parts/$i), mod-mask)
    if (m < 0) [
      problem: "keybinding \"$(combo)\": $(problem)"
      return b
    ]
    b/mods: b/mods | m
    i++
  ]
  b/key: key-name (last)
  var text: trim (action)
  var sp: index-of (text, " ")
  var word: if (sp < 0) [text] else [slice (text, 0, sp)]
  var arg: if (sp < 0) [""] else [trim (text/from (sp + 1))]
  var bad: [msg: string. fail ("keybinding \"$(combo)\" action \"$(action)\": $(msg)")]
  if (word = "workspace" or word = "warp") [
    if (word = "workspace" and (arg = "next" or arg = "prev" or arg = "previous")) [
      b/kind: if (arg = "next") ["workspace-next"] else ["workspace-prev"]
    ] else [
      var n: if (is-digits (arg)) [to-whole (arg)] else [0]
      if (sp < 0 or n < 1 or n > 10 or "$(n)" != arg) [
        bad ("\"$(word)\" needs a workspace number 1..10" + (if (word = "workspace") [", \"next\" or \"prev\""] else [""]))
      ]
      b/kind: word
      b/n: n - 1
    ]
  ] else if (word = "focus" or word = "move") [
    if (not in-list (*["up", "down", "left", "right"], arg)) [bad ("\"$(word)\" needs up, down, left or right")]
    b/kind: word
    b/dir: arg
  ] else if (word = "exec") [
    if (arg = "") [bad ("\"exec\" needs a command")]
    b/kind: "exec"
    b/cmd: arg
  ] else if (in-list (*["close", "collapse", "restore", "quit", "reload", "restart", "fullscreen"], word)) [
    b/kind: word
  ] else [
    bad ("unknown action \"$(word)\"")
  ]
  b
]

# Reads config.toml text ('base-dir' is its folder): the config, with
# 'problem' saying what's wrong if anything is.
parse-config: [text: string, base-dir: string, name: string.
  problem: ""
  var c: *config ()
  var root: toml-parse (text, name)
  if (toml-error () != "") [
    fail (toml-error ())
    return c
  ]
  var mod: 0
  var g: root/get ("general")
  if (not g/missing ()) [
    var m: g/get ("mod")
    if (not m/missing ()) [
      mod: modifier-mask (m/text (), 0)
      if (mod < 0) [
        problem: "general.mod: $(problem)"
        return c
      ]
    ]
    var t: g/get ("theme")
    if (not t/missing ()) [
      var p: t/text ()
      c/theme-path: if (starts-with (p, "/") or base-dir = "") [p] else [join-path (base-dir, p)]
    ]
    var tz: g/get ("timezone")
    if (not tz/missing ()) [c/timezone: tz/text ()]
    var tf: g/get ("time_format")
    if (not tf/missing ()) [c/time-format: tf/text ()]
    var df: g/get ("date_format")
    if (not df/missing ()) [c/date-format: df/text ()]
  ]
  if (mod = 0) [mod: 64]
  c/mod-mask: mod
  var l: root/get ("layout")
  if (not l/missing ()) [
    var r: l/get ("master_ratio")
    if (not r/missing ()) [
      var ratio: r/decimal-value ()
      if (ratio < 0.1 or ratio > 0.9) [
        fail ("layout.master_ratio must be between 0.1 and 0.9")
        return c
      ]
      c/master-ratio: ratio
    ]
  ]
  root/get ("monitors")/items/each [m.
    var titles: *workspace-titles ()
    m/get ("workspaces")/items/each [t. titles/names/push (t/text ())]
    if (titles/names/length = 0 or titles/names/length > 10) [fail ("each [[monitors]] entry needs 1..10 workspaces")]
    c/monitors/push (titles)
  ]
  var kb: root/get ("keybindings"), i: 0
  while (i < kb/keys/length) [
    c/bindings/push (parse-binding (kb/keys/$i, kb/items/$i/text (), mod))
    i++
  ]
  c
]

# Adds the built-in bindings whose key and action are both still free.
add-default-bindings: [c: *config.
  var defaults: *["Mod+Tab", "workspace next", "Mod+Shift+Tab", "workspace prev",
    "Mod+r", "reload", "Mod+Shift+r", "restart", "Mod+f", "fullscreen"]
  var saved: problem, i: 0
  while (i < defaults/length) [
    var d: parse-binding (defaults/$i, defaults/$(i + 1), c/mod-mask)
    var taken: false
    c/bindings/each [b.
      if ((b/mods = d/mods and b/key = d/key) or b/kind = d/kind) [taken: true]
    ]
    if (not taken) [c/bindings/push (d)]
    i: i + 2
  ]
  problem: saved
]

# Reads a config file ('problem' set on failure).
load-config: [path: string.
  problem: ""
  if (x/libc/access (path, 4) != 0) [
    fail ("cannot read $(path)")
    return *config ()
  ]
  var got: x/read-file (path)
  if (not got/ok) [
    fail ("cannot read $(path)")
    return *config ()
  ]
  var c: parse-config (got/text, dir-of (path), path)
  if (problem != "" and not starts-with (problem, path)) [problem: "$(path): $(problem)"]
  c
]

# Where config.toml is: -c PATH, $GLO55_CONFIG, ./config.toml, then
# ~/.config/glo55/config.toml.
# Where an installed glo55 keeps its sample config.toml and themes/, best
# first, existing folders only: $GLO55_DATADIR, then <binary's folder>/../
# share/glo55 (so an unpacked tarball works where it is), then
# PREFIX/share/glo55 (PREFIX as build.sh was given it).
data-dirs: [.
  var cands: list (string) ()
  var env: x/libc/getenv ("GLO55_DATADIR")
  if (env != "") [cands/push (env)]
  var exe: x/executable ()
  if (exe != "") [cands/push (join-path (dir-of (dir-of (exe)), "share/glo55"))]
  cands/push (pfx/install-prefix + "/share/glo55")
  var out: list (string) ()
  cands/each [c. if (x/libc/access (c + "/.", 0) = 0 and not in-list (out, c)) [out/push (c)]]
  out
]
user-config-dir: [.
  var home: x/libc/getenv ("XDG_CONFIG_HOME")
  if (home = "") [x/libc/getenv ("HOME") + "/.config"] else [home]
]

# Where config.toml is: -c PATH, $GLO55_CONFIG, ./config.toml,
# ~/.config/glo55/config.toml, then the installed sample.
find-config: [args: list (string).
  var i: 0, found: ""
  while (i < args/length) [
    if (args/$i = "-c" and i + 1 < args/length and found = "") [found: args/$(i + 1)]
    i++
  ]
  if (found != "") [return found]
  var env: x/libc/getenv ("GLO55_CONFIG")
  if (env != "") [return env]
  if (x/libc/access ("config.toml", 0) = 0) [return "config.toml"]
  var user: user-config-dir () + "/glo55/config.toml"
  if (x/libc/access (user, 0) = 0) [return user]
  var installed: ""
  data-dirs ()/each [d.
    if (installed = "" and x/libc/access (d + "/config.toml", 0) = 0) [installed: d + "/config.toml"]
  ]
  if (installed != "") [installed] else ["config.toml"]
]

# The theme file: theme.toml next to the config if none is named; else the
# one named where it is written, or the same name under
# ~/.config/glo55/themes/, then under each data folder's themes/ (a leading
# "themes/" is optional for those two).
theme-path-for: [config-path: string, configured: string.
  var base: dir-of (config-path)
  if (configured = "") [return join-path (base, "theme.toml")]
  if (x/libc/access (configured, 0) = 0 or not starts-with (configured, base + "/")) [return configured]
  var rel: configured/from (base/length + 1)
  var name: if (starts-with (rel, "themes/")) [rel/from (7)] else [rel]
  var cands: list (string) ()
  cands/push (user-config-dir () + "/glo55/themes/" + name)
  data-dirs ()/each [d. cands/push (d + "/themes/" + name)]
  var found: ""
  cands/each [c. if (found = "" and x/libc/access (c, 0) = 0) [found: c]]
  if (found != "") [found] else [configured]
]

# Local time follows TZ ('' = the system zone).
apply-timezone: [tz: string.
  if (tz = "") [x/libc/unsetenv ("TZ")] else [x/libc/setenv ("TZ", tz, 1)]
  x/libc/tzset ()
]

#
# The clock: V's time.custom_format. Its tokens are read longest first (four
# letters, then three, then two), any other letter stands for itself, and a
# letter that names nothing is kept as written.
#

month-names: [. *["January", "February", "March", "April", "May", "June", "July",
  "August", "September", "October", "November", "December"]]
# (V's order: Monday first)
day-names: [. *["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]]
pad: [n: number, width: number.
  var s: "$(n)"
  while (s/length < width) [s: "0" + s]
  s
]
two: [n: number. pad (n, 2)]
ordinal: [n: number.
  if (n > 3 and n < 21) [return "$(n)th"]
  var last: n % 10
  if (last = 1) ["$(n)st"] else if (last = 2) ["$(n)nd"] else if (last = 3) ["$(n)rd"] else ["$(n)th"]
]
# (four letters, then three, then two: the first that matches is taken)
time-tokens: [. *["MMMM", "DDDD", "DDDo", "dddd", "YYYY",
  "MMM", "DDD", "ZZZ", "ddd",
  "MM", "Mo", "DD", "Do", "YY", "ss", "kk", "NN", "mm", "hh", "HH", "ii", "ZZ",
  "dd", "Qo", "QQ", "wo", "ww"]]
days-in-year: [y: number. if ((y % 4 = 0 and y % 100 != 0) or y % 400 = 0) [366] else [365]]
# The ISO 8601 week: the week of the year that holds this week's Thursday.
iso-week: [t: x/local-time.
  var dow: if (t/wday = 0) [7] else [t/wday]
  var th: t/yday + 1 + 4 - dow
  if (th < 1) [th: th + days-in-year (t/year - 1)]
  else if (th > days-in-year (t/year)) [th: th - days-in-year (t/year)]
  (th - 1) / 7 + 1
]
# The local offset from UTC, as Z (+1), ZZ (+0100) or ZZZ (+01:00).
zone-offset: [tok: string, t: x/local-time.
  var sign: if (t/gmtoff < 0) ["-"] else ["+"]
  var off: if (t/gmtoff < 0) [0 - t/gmtoff] else [t/gmtoff]
  var hours: off / 3600, minutes: (off % 3600) / 60
  if (tok = "Z") [return sign + "$(hours)"]
  if (tok = "ZZ") [return sign + two (hours) + two (minutes)]
  sign + two (hours) + ":" + two (minutes)
]

format-time: [fmt: string, t: x/local-time.
  var out: "", i: 0
  var month: t/mon + 1, yday: t/yday + 1, dow: if (t/wday = 0) [7] else [t/wday]
  var h12: (t/hour + 11) % 12 + 1
  var hi: if (t/hour > 12) [t/hour - 12] else [t/hour]
  var hk: if (t/hour = 0) [24] else [t/hour]
  var quarter: (month - 1) / 3 + 1
  var day-name: day-names ()/$(dow - 1)
  while (i < fmt/length) [
    var tok: ""
    time-tokens ()/each [k.
      if (tok = "" and i + k/length <= fmt/length) [
        if (slice (fmt, i, i + k/length) = k) [tok: k]
      ]
    ]
    if (tok = "") [tok: slice (fmt, i, i + 1)]
    out: out + (
      if (tok = "YYYY") [pad (t/year, 4)]
      else if (tok = "YY") [two (t/year % 100)]
      else if (tok = "MMMM") [month-names ()/$(t/mon)]
      else if (tok = "MMM") [slice (month-names ()/$(t/mon), 0, 3)]
      else if (tok = "MM") [two (month)]
      else if (tok = "Mo") [ordinal (month)]
      else if (tok = "M") ["$(month)"]
      else if (tok = "DDDD") [pad (yday, 3)]
      else if (tok = "DDDo") [ordinal (yday)]
      else if (tok = "DDD") ["$(yday)"]
      else if (tok = "DD") [two (t/mday)]
      else if (tok = "Do") [ordinal (t/mday)]
      else if (tok = "D") ["$(t/mday)"]
      else if (tok = "dddd") [day-name]
      else if (tok = "ddd") [slice (day-name, 0, 3)]
      else if (tok = "dd") [slice (day-name, 0, 2)]
      else if (tok = "d") ["$(dow % 7)"]
      else if (tok = "c") ["$(dow)"]
      else if (tok = "HH") [two (t/hour)]
      else if (tok = "H") ["$(t/hour)"]
      else if (tok = "hh") [two (h12)]
      else if (tok = "h") ["$(h12)"]
      else if (tok = "ii") [two (hi)]
      else if (tok = "i") ["$(hi)"]
      else if (tok = "kk") [two (hk)]
      else if (tok = "k") ["$(hk)"]
      else if (tok = "mm") [two (t/min)]
      else if (tok = "m") ["$(t/min)"]
      else if (tok = "ss") [two (t/sec)]
      else if (tok = "s") ["$(t/sec)"]
      else if (tok = "ww") [two (iso-week (t))]
      else if (tok = "wo") [ordinal (iso-week (t))]
      else if (tok = "w") ["$(iso-week (t))"]
      else if (tok = "QQ") [two (quarter)]
      else if (tok = "Qo") [ordinal (quarter)]
      else if (tok = "Q") ["$(quarter)"]
      else if (tok = "NN") ["Anno Domini"]
      else if (tok = "N") ["AD"]
      else if (tok = "ZZZ" or tok = "ZZ" or tok = "Z") [zone-offset (tok, t)]
      else if (tok = "A") [if (t/hour < 12) ["AM"] else ["PM"]]
      else if (tok = "a") [if (t/hour < 12) ["am"] else ["pm"]]
      else [tok]
    )
    i: i + tok/length
  ]
  out
]

clock-text: [c: *config.
  format-time (if (c/time-format = "") ["HH:mm"] else [c/time-format], x/local-now ())
]
date-text: [c: *config.
  format-time (if (c/date-format = "") ["ddd DD MMM"] else [c/date-format], x/local-now ())
]

# (made here: see layout.q)
new-config: [. *config ()]
