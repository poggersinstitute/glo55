# unit/paths.q - glo55's paths_test.v (2 tests) ported: where an installed
# glo55 keeps its default config and bundled themes, and how a theme named
# in a config is found. Builds a folder tree under $UNIT_TMP; no X needed.
# Each check is named after the V test it comes from. Prints "ok N checks".

var (join-path, in-list): use ('./base')
var x: use ('./x11')
var cf: use ('./config')

var checks: 0, failures: 0
var test-name: ""
var test: [name: string. test-name: name]
var fail: [msg: string.
  /extern/warn ("FAIL $(test-name): $(msg)")
  failures++
]
var eqs: [what: string, got: string, want: string.
  checks++
  if (got != want) [fail ("$(what): got \"$(got)\", want \"$(want)\"")]
]
var yes: [what: string, ok: flag.
  checks++
  if (not ok) [fail (what)]
]

var tmp: x/libc/getenv ("UNIT_TMP")
var root: "$(tmp)/paths"
var write-text: [path: string.
  var b: bytes ()
  /extern/write (path, b)
]
var mk-tree: [.
  x/libc/system ("rm -rf '$(root)' && mkdir -p '$(root)/cfg/themes/mine' '$(root)/data1/themes/steel' '$(root)/data2/themes/steel' '$(root)/user/glo55/themes/steel' '$(root)/etc'")
  write-text ("$(root)/cfg/themes/mine/theme.toml")
  write-text ("$(root)/data1/themes/steel/theme.toml")
  write-text ("$(root)/data2/themes/steel/theme.toml")
  write-text ("$(root)/user/glo55/themes/steel/theme.toml")
  write-text ("$(root)/data2/themes/only2.toml")
]

# resolve_theme: the config names the theme relative to its own folder, so
# the path handed to theme-path-for is that joined path (as parse-config does).
var resolve-theme: [cfg: string, rel: string.
  cf/theme-path-for ("$(cfg)/config.toml", join-path (cfg, rel))
]

test ("resolve_theme_prefers_the_config_dir_then_user_then_installed")
mk-tree ()
var cfg: "$(root)/cfg"
x/libc/setenv ("XDG_CONFIG_HOME", "$(root)/user", 1)
x/libc/setenv ("GLO55_DATADIR", "$(root)/data1", 1)
# next to the config file
eqs ("config dir", resolve-theme (cfg, "themes/mine/theme.toml"), "$(cfg)/themes/mine/theme.toml")
# ~/.config/glo55/themes before the installed ones; "themes/" prefix optional
eqs ("user", resolve-theme (cfg, "steel/theme.toml"), "$(root)/user/glo55/themes/steel/theme.toml")
eqs ("user, themes/ prefix", resolve-theme (cfg, "themes/steel/theme.toml"), "$(root)/user/glo55/themes/steel/theme.toml")
# no user copy: the first data dir that has it
x/libc/setenv ("XDG_CONFIG_HOME", "$(root)/nouser", 1)
eqs ("first data dir", resolve-theme (cfg, "steel/theme.toml"), "$(root)/data1/themes/steel/theme.toml")
x/libc/setenv ("GLO55_DATADIR", "$(root)/data2", 1)
eqs ("second data dir", resolve-theme (cfg, "only2.toml"), "$(root)/data2/themes/only2.toml")
# absolute paths are left alone; unknown names give the config-relative path (for the error message)
x/libc/setenv ("XDG_CONFIG_HOME", "$(root)/user", 1)
x/libc/setenv ("GLO55_DATADIR", "$(root)/data1", 1)
eqs ("absolute", cf/theme-path-for ("$(cfg)/config.toml", "/nonexistent/t.toml"), "/nonexistent/t.toml")
eqs ("unknown", resolve-theme (cfg, "nope/theme.toml"), "$(cfg)/nope/theme.toml")

# V's installed_config: config.toml in the first data dir that has one.
var installed-config: [.
  var found: ""
  cf/data-dirs ()/each [d.
    if (found = "" and x/libc/access ("$(d)/config.toml", 0) = 0) [found: "$(d)/config.toml"]
  ]
  found
]

test ("data_dirs_env_override_and_binary_relative")
mk-tree ()
# data-dirs looks beside the running binary, so run this test from
# <root>/inst/bin (the runner copies it there).
var exe: x/executable ()
var inst: "$(root)/inst"
var rel: "$(inst)/share/glo55"
x/libc/system ("mkdir -p '$(inst)/bin' '$(rel)'")
x/libc/unsetenv ("GLO55_DATADIR")
var dd: cf/data-dirs ()
checks++
var first: if (dd/length = 0) ["nothing"] else [dd/0]
if (dd/length = 0 or dd/0 != rel) [fail ("<bin>/../share/glo55 first: got $(first), want $(rel) (binary $(exe))")]
x/libc/setenv ("GLO55_DATADIR", "$(root)/data1", 1)
eqs ("the override comes first", cf/data-dirs ()/0, "$(root)/data1")
yes ("binary-relative still listed", in-list (cf/data-dirs (), rel))
x/libc/setenv ("GLO55_DATADIR", "$(root)/does-not-exist", 1)
eqs ("only existing directories are listed", cf/data-dirs ()/0, rel)
x/libc/unsetenv ("GLO55_DATADIR")
# installed_config looks for config.toml in the data dirs. The override and
# the binary-relative dir both come before the baked prefix, so the test
# stays hermetic even on a machine with glo55 installed under it.
write-text ("$(root)/data1/config.toml")
x/libc/setenv ("GLO55_DATADIR", "$(root)/data1", 1)
eqs ("the override wins", installed-config (), "$(root)/data1/config.toml")
x/libc/unsetenv ("GLO55_DATADIR")
write-text ("$(rel)/config.toml")
eqs ("<bin>/../share/glo55 before the baked prefix", installed-config (), "$(rel)/config.toml")

if (failures > 0) [/extern/fail ("$(failures) of $(checks) checks failed")]
/extern/puts ("ok $(checks) checks")
x/libc/exit (0)
