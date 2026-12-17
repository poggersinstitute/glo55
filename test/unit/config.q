# unit/config.q - glo55's config_test.v (9 tests) ported: keybinding
# strings, actions, and whole-file loading. No X needed.
# Each check is named after the V test it comes from. Prints "ok N checks".

var (contains): use ('./base')
var x: use ('./x11')
var cf: use ('./config')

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
var eqf: [what: string, got: decimal, want: decimal.
  checks++
  var d: got - want
  if (d < 0.0) [d: 0.0 - d]
  if (d > 0.000001) [fail ("$(what): got $(got), want $(want)")]
]
var eqs: [what: string, got: string, want: string.
  checks++
  if (got != want) [fail ("$(what): got \"$(got)\", want \"$(want)\"")]
]
var yes: [what: string, ok: flag.
  checks++
  if (not ok) [fail (what)]
]

var mod4: 64, shift: 1

# parse_keybinding: combo and action together here; the modifiers and key.
var binding: [combo: string, mod-mask: number. cf/parse-binding (combo, "quit", mod-mask)]

test ("parse_keybinding_modifiers_and_keys")
cf/problem: ""
var b: binding ("Mod+Shift+Enter", mod4)
eqs ("problem", cf/problem, "")
eq ("Mod+Shift", b/mods, mod4 | shift)
eqs ("Enter is Return", b/key, "Return")
b: binding ("Mod+1", mod4)
yes ("Mod+1", b/mods = mod4 and b/key = "1")
b: binding ("Alt+Ctrl+J", mod4)
eq ("Alt+Ctrl", b/mods, 8 | 4)
eqs ("J is j", b/key, "j")
b: binding ("F5", mod4)
yes ("F5", b/mods = 0 and b/key = "F5")

test ("parse_keybinding_errors")
cf/problem: ""
binding ("Hyper+x", mod4)
yes ("Hyper refused", cf/problem != "")
cf/problem: ""
binding ("Mod+", mod4)
yes ("empty key refused", cf/problem != "")

var action: [text: string.
  cf/problem: ""
  cf/parse-binding ("F1", text, mod4)
]

test ("parse_action_variants")
b: action ("workspace 3")
yes ("workspace 3", b/kind = "workspace" and b/n = 2)
b: action ("warp 10")
yes ("warp 10", b/kind = "warp" and b/n = 9)
b: action ("focus left")
yes ("focus left", b/kind = "focus" and b/dir = "left")
b: action ("move down")
yes ("move down", b/kind = "move" and b/dir = "down")
b: action ("exec kitty --single-instance")
yes ("exec", b/kind = "exec" and b/cmd = "kitty --single-instance")
eqs ("close", action ("close")/kind, "close")
eqs ("collapse", action ("collapse")/kind, "collapse")
eqs ("restore", action ("restore")/kind, "restore")
eqs ("quit", action ("quit")/kind, "quit")

test ("parse_action_errors")
var bad: list (string) ()
bad/push ("workspace")
bad/push ("workspace 0")
bad/push ("workspace 11")
bad/push ("workspace x")
bad/push ("focus sideways")
bad/push ("exec")
bad/push ("dance")
bad/push ("")
bad/each [t.
  action (t)
  yes ("should have failed: \"$(t)\"", cf/problem != "")
]

var sample: "
[general]
mod = \"Mod1\"
theme = \"themes/x.toml\"

[layout]
master_ratio = 0.6

[[monitors]]
workspaces = [\"main\", \"web\"]

[[monitors]]
workspaces = [\"a\", \"b\", \"c\"]

[keybindings]
\"Mod+1\" = \"workspace 1\"
\"Mod+Shift+1\" = \"warp 1\"
\"Mod+j\" = \"focus down\"
\"Mod+Shift+Enter\" = \"exec xterm\"
"

test ("load_whole_config")
var c: cf/parse-config (sample, "/etc/glo55", "config.toml")
eqs ("problem", cf/problem, "")
eq ("Mod1", c/mod-mask, 8)
eqf ("master_ratio", c/master-ratio, 0.6)
eqs ("theme path", c/theme-path, "/etc/glo55/themes/x.toml")
eq ("monitors", c/monitors/length, 2)
yes ("first monitor", c/monitors/0/names/length = 2 and c/monitors/0/names/0 = "main" and c/monitors/0/names/1 = "web")
eq ("second monitor", c/monitors/1/names/length, 3)
eq ("keybindings", c/bindings/length, 4)
b: c/bindings/1
eq ("Mod resolved to Mod1 + Shift", b/mods, 8 | shift)
eqs ("key", b/key, "1")
yes ("warp 1", b/kind = "warp" and b/n = 0)
eqs ("exec xterm", c/bindings/3/cmd, "xterm")

test ("config_defaults_and_validation")
c: cf/parse-config ("", "", "config.toml")
eqs ("problem", cf/problem, "")
eq ("default mod", c/mod-mask, 64)
eqf ("default ratio", c/master-ratio, 0.55)
eq ("no bindings", c/bindings/length, 0)
cf/parse-config ("[layout]\nmaster_ratio = 3.0", "", "config.toml")
yes ("ratio refused", cf/problem != "")
cf/parse-config ("[keybindings]\n\"Mod+x\" = \"nope\"", "", "config.toml")
yes ("action refused", cf/problem != "")
cf/parse-config ("[[monitors]]\nworkspaces = []", "", "config.toml")
yes ("empty workspaces refused", cf/problem != "")
cf/parse-config ("this is not toml", "", "config.toml")
yes ("bad toml refused", cf/problem != "")

test ("timezone_and_time_format")
c: cf/parse-config ("[general]\ntimezone = \"America/Denver\"\ntime_format = \"h:mm a\"\n", ".", "config.toml")
eqs ("problem", cf/problem, "")
eqs ("timezone", c/timezone, "America/Denver")
eqs ("time_format", c/time-format, "h:mm a")
var d: cf/parse-config ("[general]\n", ".", "config.toml")
yes ("defaults empty", d/timezone = "" and d/time-format = "")

test ("parse_workspace_next_prev_reload_restart_fullscreen")
eqs ("next", action ("workspace next")/kind, "workspace-next")
eqs ("prev", action ("workspace prev")/kind, "workspace-prev")
eqs ("previous", action ("workspace previous")/kind, "workspace-prev")
eqs ("reload", action ("reload")/kind, "reload")
eqs ("restart", action ("restart")/kind, "restart")
eqs ("fullscreen", action ("fullscreen")/kind, "fullscreen")
eq ("numbers still work", action ("workspace 3")/n, 2)
action ("workspace sideways")
yes ("sideways refused", cf/problem != "")

test ("default_bindings_are_added_unless_overridden")
var none-set: cf/new-config ()
none-set/mod-mask: mod4
cf/add-default-bindings (none-set)
eq ("five defaults", none-set/bindings/length, 5)
var has-tab: false
none-set/bindings/each [bb.
  if (bb/key = "Tab" and bb/mods = mod4) [
    has-tab: true
    eqs ("Tab is workspace next", bb/kind, "workspace-next")
  ]
]
yes ("has Tab", has-tab)
# the action is already bound to another key: no second default for it
var moved: cf/new-config ()
moved/mod-mask: mod4
moved/bindings/push (cf/parse-binding ("Mod+F5", "reload", mod4))
cf/add-default-bindings (moved)
eq ("F5 reload + the other four defaults", moved/bindings/length, 5)
moved/bindings/each [bb. yes ("no second reload default", not (bb/key = "r" and bb/mods = mod4))]
# the key combination is bound to something else: that wins
var taken: cf/new-config ()
taken/mod-mask: mod4
taken/bindings/push (cf/parse-binding ("Mod+f", "exec thunar", mod4))
cf/add-default-bindings (taken)
taken/bindings/each [bb.
  if (bb/key = "f" and bb/mods = mod4) [eqs ("Mod+f stays thunar", bb/kind, "exec")]
]
eq ("thunar + the other four (fullscreen has no key now)", taken/bindings/length, 5)

if (failures > 0) [/extern/fail ("$(failures) of $(checks) checks failed")]
/extern/puts ("ok $(checks) checks")
x/libc/exit (0)
