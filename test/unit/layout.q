# unit/layout.q - glo55's layout_test.v (19 tests) ported: the master/stack
# layout math (positions, sizes, gaps, borders, rolled-up bars). No X needed.
# Each check is named after the V test it comes from. Prints "ok N checks".

var (rect, make-rect, uniform-insets, insets): use ('./base')
var x: use ('./x11')
var l: use ('./layout')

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
var eq-rect: [what: string, got: rect, want: rect.
  checks++
  if (not got/same (want)) [fail ("$(what): got $(got/text ()), want $(want/text ())")]
]
var has: [xs: list (number), v: number.
  var hit: false
  xs/each [i. if (i = v) [hit: true]]
  hit
]

var mk-win: [id: number. l/new-window (u64 (id))]
var mk-specs: [wins: list (*l/window).
  var out: l/new-specs ()
  wins/each [w. out/push (l/new-spec (w, rect ()))]
  out
]
var wins: [ids: list (number).
  var out: list (*l/window) ()
  ids/each [i. out/push (mk-win (i))]
  out
]
# 1000x800 monitor with a 24px toolbar
var test-area: make-rect (0, 24, 1000, 776)
var tiling: [ratio: decimal, gap: number, border: number.
  l/new-tiling (ratio, gap, border, insets (), 20)
]

test ("no_windows_no_updates")
var t: tiling (0.6, 10, 2)
eq ("updates", l/arrange-specs (t, l/new-specs (), test-area)/length, 0)

test ("single_window_fills_work_area_minus_gap_and_border")
var specs: mk-specs (wins (*[1]))
var ups: l/arrange-specs (t, specs, test-area)
eq ("updates", ups/length, 1)
eq ("window index", ups/0, 0)
# outer cell = work area inset by gap (10); client = outer inset by border (2)
eq-rect ("rect", specs/0/r, make-rect (12, 36, 976, 752))

test ("master_and_stack_widths")
specs: mk-specs (wins (*[1, 2]))
ups: l/arrange-specs (t, specs, test-area)
eq ("updates", ups/length, 2)
# available width = 1000 - 3*10 = 970 ; master = int(970*0.6)=582 ; stack = 388
var m: specs/0/r, s: specs/1/r
eq-rect ("master", m, make-rect (12, 36, 578, 752))
eq ("stack x", s/x, 10 + 10 + 582 + 2)
eq ("stack width", s/width, 388 - 4)
eq ("stack height", s/height, 756 - 4)
# no overlap and exactly one gap between the outer cells
eq ("gap between", (m/x + m/width + 2) + 10, s/x - 2)

test ("stack_splits_height_evenly_and_fills_exactly")
t: tiling (0.5, 8, 1)
specs: mk-specs (wins (*[1, 2, 3, 4]))
l/arrange-specs (t, specs, test-area)
# 3 stacked windows: avail_h = 776 - 4*8 = 744 -> 248 each (exact)
var i: 1
while (i < 4) [
  eq ("stack $(i) height", specs/$i/r/height, 248 - 2)
  i++
]
# column bottom touches the work-area bottom minus the gap
var last: specs/3/r
eq ("column bottom", last/y + last/height + 1, test-area/y + test-area/height - 8)
# stack windows are separated by exactly one gap between outer cells
eq ("gap between stacked", (specs/1/r/y + specs/1/r/height + 1) + 8, specs/2/r/y - 1)

test ("remainder_pixels_are_distributed")
t: tiling (0.5, 0, 0)
var area: make-rect (0, 0, 100, 100)
specs: mk-specs (wins (*[1, 2, 3, 4]))
l/arrange-specs (t, specs, area)
# 100 / 3 = 33 rem 1 -> heights 34,33,33 and the column fills all 100px
eq ("first", specs/1/r/height, 34)
eq ("second", specs/2/r/height, 33)
eq ("third", specs/3/r/height, 33)
eq ("column end", specs/3/r/y + specs/3/r/height, 100)

test ("only_changed_windows_are_updated")
t: tiling (0.6, 10, 2)
specs: mk-specs (wins (*[1, 2]))
l/arrange-specs (t, specs, test-area)
# nothing moved: second arrange must produce no updates
eq ("settled", l/arrange-specs (t, specs, test-area)/length, 0)
# a third window changes the stack, but the master (index 0) is unchanged
specs/push (l/new-spec (mk-win (3), rect ()))
ups: l/arrange-specs (t, specs, test-area)
eq ("updates", ups/length, 2)
yes ("master untouched", not has (ups, 0))

test ("floating_windows_are_ignored")
var f: mk-win (9)
f/floating: true
specs: mk-specs (*[mk-win (1), f, mk-win (2)])
ups: l/arrange-specs (t, specs, test-area)
eq ("updates", ups/length, 2)
yes ("floater not moved", not has (ups, 1))
# with the floater ignored, window 1 is master and 2 is the (only) stack window
eq ("first moved", ups/0, 0)
eq ("second moved", ups/1, 2)

var collapsed-win: [id: number.
  var w: mk-win (id)
  w/collapsed: true
  w
]
# 10px gaps, 2px borders, 20px rolled bars, in test_area (0,24 1000x776)
var bar-layout: [. tiling (0.5, 10, 2)]

test ("collapsed_window_becomes_a_bar_and_others_fill_in")
var c: mk-win (2)
specs: mk-specs (*[mk-win (1), c, mk-win (3)])
l/arrange-specs (t, specs, test-area)
yes ("two stack windows share the column", specs/2/r/height < 400)
c/collapsed: true
l/arrange-specs (t, specs, test-area)
# the bar is a 20px tall *frame* rect at the bottom of the column
eq ("bar height", specs/1/r/height, 20)
eq ("bar bottom", specs/1/r/bottom (), test-area/bottom () - 10)
# window 3 fills the rest of the column above it: its frame ends one gap above the bar
eq ("window above bar", specs/2/r/bottom () + 2 + 10, specs/1/r/y)
eq ("top aligned with the master", specs/2/r/y, specs/0/r/y)
# ... and the bar spans the stack column, like the window above it
eq ("bar x", specs/1/r/x, specs/2/r/x - 2)
eq ("bar width", specs/1/r/width, specs/2/r/width + 4)

test ("bars_sit_at_the_bottom_of_the_stack_in_list_order")
var bl: bar-layout ()
# order: master 1, then stack 2, 3(rolled), 4, 5(rolled)
specs: mk-specs (*[mk-win (1), mk-win (2), collapsed-win (3), mk-win (4), collapsed-win (5)])
l/arrange-specs (bl, specs, test-area)
# normal stack windows (2, 4) are above both bars
yes ("2 above 4", specs/1/r/y < specs/3/r/y)
yes ("4 above bar 3", specs/3/r/bottom () + 2 < specs/2/r/y)
# bar 3 (earlier in the list) is above bar 5; both 20px; one gap between
eq ("bar 3 height", specs/2/r/height, 20)
eq ("bar 5 height", specs/4/r/height, 20)
eq ("gap between bars", specs/2/r/bottom () + 10, specs/4/r/y)
eq ("last bar bottom", specs/4/r/bottom (), test-area/bottom () - 10)
# the master keeps the full height
eq ("master height", specs/0/r/height, 776 - 20 - 4)
# column is exactly filled: stack windows share what bars leave
var total: specs/1/r/height + 4 + specs/3/r/height + 4 + 20 + 20 + 4 * 10
eq ("column filled", total, 776 - 10)

test ("one_remaining_window_fills_the_width_with_bars_underneath")
specs: mk-specs (*[collapsed-win (1), mk-win (2), collapsed-win (3)])
l/arrange-specs (bl, specs, test-area)
# window 2 is the only normal one: full width (gap 10, border 2)
eq ("window x", specs/1/r/x, 10 + 2)
eq ("window width", specs/1/r/width, 1000 - 20 - 4)
# both bars are full width too, under it, in list order
eq ("bar 1 x", specs/0/r/x, 10)
eq ("bar 1 width", specs/0/r/width, 1000 - 20)
eq ("bar 3 x", specs/2/r/x, 10)
eq ("bar 3 width", specs/2/r/width, 1000 - 20)
eq ("window above bar 1", specs/1/r/bottom () + 2 + 10, specs/0/r/y)
eq ("bar 1 above bar 3", specs/0/r/bottom () + 10, specs/2/r/y)
eq ("bar 3 bottom", specs/2/r/bottom (), test-area/bottom () - 10)
# the window takes the rest of the height: 776 - 4 gaps(3 items + 1) - 2 bars - 4 border px
eq ("window height", specs/1/r/height, 776 - 4 * 10 - 40 - 4)

test ("all_collapsed_stacks_the_bars_at_the_bottom")
specs: mk-specs (*[collapsed-win (1), collapsed-win (2), collapsed-win (3)])
ups: l/arrange-specs (bl, specs, test-area)
eq ("updates", ups/length, 3)
specs/each [sp.
  eq ("bar height", sp/r/height, 20)
  eq ("bar x", sp/r/x, 10)
  eq ("bar width", sp/r/width, 1000 - 20)
]
eq ("bar 1 above bar 2", specs/0/r/bottom () + 10, specs/1/r/y)
eq ("bar 2 above bar 3", specs/1/r/bottom () + 10, specs/2/r/y)
eq ("bar 3 bottom", specs/2/r/bottom (), test-area/bottom () - 10)
# settled: asking again changes nothing
eq ("settled", l/arrange-specs (bl, specs, test-area)/length, 0)

test ("collapsed_master_hands_over_to_the_next_window")
var first: collapsed-win (1)
specs: mk-specs (*[first, mk-win (2), mk-win (3)])
l/arrange-specs (bl, specs, test-area)
# 2 is now master (left, full height), 3 the stack window, the bar under 3
eq ("master x", specs/1/r/x, 10 + 2)
eq ("master height", specs/1/r/height, 776 - 20 - 4)
yes ("3 right of master", specs/2/r/x > specs/1/r/right ())
eq ("bar x", specs/0/r/x, specs/2/r/x - 2)
eq ("bar bottom", specs/0/r/bottom (), test-area/bottom () - 10)
# un-collapse: 1 is master again, exactly as before collapsing
var base: mk-specs (wins (*[1, 2, 3]))
l/arrange-specs (bl, base, test-area)
first/collapsed: false
l/arrange-specs (bl, specs, test-area)
i: 0
while (i < 3) [
  eq-rect ("window $(i) as before", specs/$i/r, base/$i/r)
  i++
]

test ("no_collapsed_windows_matches_the_old_layout_exactly")
var cells: bl/outer-cells (3, 0, test-area)
eq ("cells", cells/length, 3)
eq-rect ("master cell", cells/0, make-rect (10, 34, 485, 756))

test ("floating_windows_are_ignored_even_when_collapsed")
var fc: collapsed-win (2)
fc/floating: true
specs: mk-specs (*[mk-win (1), fc])
yes ("floater not moved", not has (l/arrange-specs (bl, specs, test-area), 1))

test ("degenerate_sizes_never_underflow")
t: tiling (0.9, 50, 20)
specs: mk-specs (wins (*[1, 2, 3]))
l/arrange-specs (t, specs, make-rect (0, 0, 40, 40))
specs/each [sp.
  yes ("width >= 1", sp/r/width >= 1)
  yes ("height >= 1", sp/r/height >= 1)
]

test ("ratio_is_clamped_so_stack_keeps_width")
t: tiling (1.5, 0, 0)
specs: mk-specs (wins (*[1, 2]))
l/arrange-specs (t, specs, make-rect (0, 0, 100, 100))
yes ("stack width >= 1", specs/1/r/width >= 1)
eq ("widths fill", specs/0/r/width + specs/1/r/width, 100)

test ("asymmetric_insets_make_room_for_a_title_bar")
# 10 left/right/bottom, 20 top (a title bar), gap 8, one window
t: l/new-tiling (0.5, 8, 2, insets (left: 10, top: 20, right: 10, bottom: 10), 20)
specs: mk-specs (wins (*[1]))
l/arrange-specs (t, specs, make-rect (0, 0, 400, 300))
# outer cell: 8,8 .. 392,292 -> client sits 10px in (left/right/bottom), 20px down
eq-rect ("client", specs/0/r, make-rect (18, 28, 364, 254))
# the frame (client grown by the insets) is exactly the outer cell
var fi: t/frame-insets ()
eq ("inset left", fi/left, 10)
eq ("inset top", fi/top, 20)
eq ("inset right", fi/right, 10)
eq ("inset bottom", fi/bottom, 10)

test ("zero_insets_fall_back_to_border_width")
t: l/new-tiling (0.55, 4, 3, insets (), 20)
fi: t/frame-insets ()
yes ("uniform border", fi/left = 3 and fi/top = 3 and fi/right = 3 and fi/bottom = 3)

test ("insets_with_two_windows_keep_cells_filling_the_area")
t: l/new-tiling (0.5, 6, 2, insets (left: 4, top: 16, right: 4, bottom: 4), 20)
specs: mk-specs (wins (*[1, 2, 3]))
ups: l/arrange-specs (t, specs, make-rect (0, 0, 600, 400))
eq ("updates", ups/length, 3)
# stack windows: frame bottoms line up with the work area minus gap
last: specs/2/r
eq ("frame bottom", last/y + last/height + 4, 400 - 6)

if (failures > 0) [/extern/fail ("$(failures) of $(checks) checks failed")]
/extern/puts ("ok $(checks) checks")
x/libc/exit (0)
