# unit/events.q - glo55's x11/events_test.v (3 tests): clean_mods, which
# drops NumLock, CapsLock and the button bits from a key state. The other
# two decode XEvent structs (ClientMessage, XInput raw motion); here events
# are read field by field from the module-private event buffer in x11.q, so
# they aren't ported. No X needed (no display is opened).
# Prints "ok N checks".

var x: use ('./x11')

var checks: 0, failures: 0
var test-name: "clean_mods_ignores_numlock_and_capslock"
var eq: [what: string, got: number, want: number.
  checks++
  if (got != want) [
    /extern/warn ("FAIL $(test-name): $(what): got $(got), want $(want)")
    failures++
  ]
]

var mod4-mask: 64, lock-mask: 2, mod2-mask: 16, shift-mask: 1, mod1-mask: 8
eq ("Mod4", x/clean-mods (mod4-mask), mod4-mask)
eq ("NumLock and CapsLock dropped", x/clean-mods (mod4-mask | lock-mask | mod2-mask), mod4-mask)
eq ("Shift kept", x/clean-mods (mod4-mask | shift-mask | mod2-mask), mod4-mask | shift-mask)
# button state bits above the 8 modifier bits are dropped
eq ("button bits dropped", x/clean-mods (mod1-mask | (1 << 8)), mod1-mask)

if (failures > 0) [/extern/fail ("$(failures) of $(checks) checks failed")]
/extern/puts ("ok $(checks) checks")
x/libc/exit (0)
