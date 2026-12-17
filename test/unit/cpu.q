# unit/cpu.q - glo55's cpu_test.v (1 test) ported: parse_cpu_line, the
# /proc/stat reader behind the $cpu meter (base.q's parse-cpu-line). No X
# needed. Prints "ok N checks".

var b: use ('./base')
var x: use ('./x11')

var checks: 0, failures: 0
var test-name: "parse_cpu_line"
var fail: [msg: string.
  /extern/warn ("FAIL $(test-name): $(msg)")
  failures++
]
var eq: [what: string, got: i64, want: number.
  checks++
  if (got != i64 (want)) [fail ("$(what): got $(got), want $(want)")]
]
var yes: [what: string, ok: flag.
  checks++
  if (not ok) [fail (what)]
]

# user nice system idle iowait irq softirq steal
var t: b/parse-cpu-line ("cpu  100 20 30 40 50 60 70 80")
yes ("should parse", t/ok)
eq ("total", t/total, 450)
eq ("idle + iowait", t/idle, 90)
var t2: b/parse-cpu-line ("cpu  1 2 3 4 5")
yes ("should parse short", t2/ok)
eq ("total", t2/total, 15)
eq ("idle", t2/idle, 9)
# a malformed or foreign line is refused, not guessed at
yes ("too few fields refused", not b/parse-cpu-line ("cpu  1 2 3")/ok)
yes ("foreign line refused", not b/parse-cpu-line ("MemTotal: 4096 kB")/ok)
# junk in a field reads as 0 rather than a crash
var t3: b/parse-cpu-line ("cpu  x 2 3 4 5")
yes ("junk parses", t3/ok)
eq ("junk total", t3/total, 14)
eq ("junk idle", t3/idle, 9)

if (failures > 0) [/extern/fail ("$(failures) of $(checks) checks failed")]
/extern/puts ("ok $(checks) checks")
x/libc/exit (0)
