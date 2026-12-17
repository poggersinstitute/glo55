# unit/workspace.q - glo55's workspace_test.v (39 tests) ported: toolbar
# rows and placement, focus navigation, window movement, collapse/restore,
# workspace switching (visibility) and warping. No X needed.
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
var has: [xs: list (u64), v: number.
  var hit: false
  xs/each [i. if (i = u64 (v)) [hit: true]]
  hit
]
var ids-text: [ids: list (u64).
  var parts: list (string) ()
  ids/each [i. parts/push ("$(i)")]
  parts/join (",")
]

var mk-layout: [. l/new-tiling (0.5, 10, 2, insets (), 20)]
var mon-geo: make-rect (0, 0, 1000, 800)

var bar: [h: number, align: string, position: string, auto-hide: flag, hidden: number, margin: number.
  l/new-bar-spec (h, align, position, auto-hide, hidden, margin)
]
var top-bar: [h: number. bar (h, "left", "top", false, 4, 0)]

# A monitor with these bars (and their widths) laid out.
var place: [geo: rect, bars: list (*l/bar-spec), widths: list (number).
  l/place-toolbars (geo, bars, widths)
]
var bars-of: [bs: list (*l/bar-spec).
  var out: l/new-bar-specs ()
  bs/each [b. out/push (b)]
  out
]
var nums: [ns: list (number).
  var out: list (number) ()
  ns/each [n. out/push (n)]
  out
]

# mk_monitor builds a 1000x800 monitor with a 24px toolbar and 3 workspaces.
var mk-monitor: [geo: rect, bars: list (*l/bar-spec), widths: list (number), titles: list (string).
  var m: l/new-monitor (geo)
  titles/each [t. m/workspaces/push (l/new-workspace (t))]
  var placed: l/place-toolbars (geo, bars, widths)
  m/work-area: placed/work
  bars/each [b. m/toolbars/push (l/new-toolbar ())]
  var i: 0
  while (i < bars/length) [
    m/toolbars/$i/r: placed/rects/$i
    m/toolbars/$i/hidden: bars/$i/auto-hide
    i++
  ]
  m
]
var mon3: [. mk-monitor (mon-geo, bars-of (*[top-bar (24)]), nums (*[0]), *["a", "b", "c"])]
var lay: mk-layout ()

# open adds a window the way the WindowManager does: add, arrange.
var relayout: [m: *l/monitor. l/arrange-specs (lay, m/current ()/windows, m/work-area)]
var open: [m: *l/monitor, id: number.
  var w: l/new-window (u64 (id))
  m/current ()/add (w, rect ())
  relayout (m)
  w
]
var order: [m: *l/monitor. ids-text (m/current ()/ids ())]
var ws-order: [ws: *l/workspace. ids-text (ws/ids ())]

test ("toolbar_height_is_subtracted_from_work_area")
var m: mon3 ()
eq-rect ("work area", m/work-area, make-rect (0, 24, 1000, 776))
eq-rect ("toolbar", m/toolbars/0/r, make-rect (0, 0, 1000, 24))

test ("full_width_toolbars_wrap_and_reserve_row_heights")
m: mk-monitor (mon-geo, bars-of (*[top-bar (24), top-bar (18)]), nums (*[0, 0]), *["a", "b"])
eq ("toolbars", m/toolbars/length, 2)
eq-rect ("bar 0", m/toolbars/0/r, make-rect (0, 0, 1000, 24))
eq-rect ("bar 1", m/toolbars/1/r, make-rect (0, 24, 1000, 18))
eq-rect ("work area", m/work-area, make-rect (0, 42, 1000, 758))
var offset: mk-monitor (make-rect (100, 50, 1000, 800), bars-of (*[top-bar (24), top-bar (18)]), nums (*[0, 0]), *["a"])
eq-rect ("moved bar 1", offset/toolbars/1/r, make-rect (100, 74, 1000, 18))
eq-rect ("moved work area", offset/work-area, make-rect (100, 92, 1000, 758))
# (V calls layout_toolbars, whose row rects are cut to the monitor; the
# placed bar itself keeps its full height)
var over: l/layout-toolbars (mon-geo, nums (*[790, 20]), *["left", "left"], nums (*[0, 0]), nums (*[0, 0]), *[false, false])
eq-rect ("oversized row", over/rects/1, make-rect (0, 790, 1000, 10))
eq ("reserved", over/reserved, 800)
var below: if (over/reserved > mon-geo/height) [mon-geo/height] else [over/reserved]
eq-rect ("oversized work area", make-rect (mon-geo/x, mon-geo/y + below, mon-geo/width, mon-geo/height - below),
  make-rect (0, 800, 1000, 0))

test ("toolbars_share_a_row_until_the_next_one_does_not_fit")
var geo800: make-rect (0, 0, 800, 600)
var p: place (geo800, bars-of (*[bar (24, "left", "top", false, 4, 0), bar (18, "right", "top", false, 4, 0)]), nums (*[200, 200]))
eq-rect ("left", p/rects/0, make-rect (0, 0, 200, 24))
eq-rect ("right", p/rects/1, make-rect (600, 0, 200, 18))
eq-rect ("reserved", p/work, make-rect (0, 24, 800, 576))
# Right alignment leaves a real gap in the middle. Later bars use that
# space too; only the fifth 200px bar needs a new row.
p: place (geo800, bars-of (*[bar (24, "left", "top", false, 4, 0), bar (24, "right", "top", false, 4, 0),
  bar (24, "left", "top", false, 4, 0), bar (24, "right", "top", false, 4, 0), bar (20, "left", "top", false, 4, 0)]),
  nums (*[200, 200, 200, 200, 200]))
eq-rect ("packed 0", p/rects/0, make-rect (0, 0, 200, 24))
eq-rect ("packed 1", p/rects/1, make-rect (600, 0, 200, 24))
eq-rect ("packed 2", p/rects/2, make-rect (200, 0, 200, 24))
eq-rect ("packed 3", p/rects/3, make-rect (400, 0, 200, 24))
eq-rect ("packed 4", p/rects/4, make-rect (0, 24, 200, 20))
eq-rect ("packed reserved", p/work, make-rect (0, 44, 800, 556))
p: place (geo800, bars-of (*[bar (24, "left", "top", false, 4, 0), bar (18, "left", "top", false, 4, 0),
  bar (20, "left", "top", false, 4, 0)]), nums (*[200, 200, 500]))
eq-rect ("wrapping 0", p/rects/0, make-rect (0, 0, 200, 24))
eq-rect ("wrapping 1", p/rects/1, make-rect (200, 0, 200, 18))
eq-rect ("wrapping 2", p/rects/2, make-rect (0, 24, 500, 20))
eq-rect ("wrapping reserved", p/work, make-rect (0, 44, 800, 556))

test ("toolbar_resize_keeps_its_row_and_horizontal_anchor")
eq-rect ("left", l/toolbar-resize-rect (geo800, make-rect (200, 42, 200, 18), 300, "left"), make-rect (200, 42, 300, 18))
eq-rect ("right", l/toolbar-resize-rect (geo800, make-rect (600, 42, 200, 18), 300, "right"), make-rect (500, 42, 300, 18))
eq-rect ("center", l/toolbar-resize-rect (geo800, make-rect (300, 42, 200, 18), 300, "center"), make-rect (250, 42, 300, 18))

test ("toolbar_bar_rect_centres_a_narrow_bar")
eq-rect ("full", l/toolbar-bar-rect (mon-geo, 28, 0, "center"), make-rect (0, 0, 1000, 28))
eq-rect ("center", l/toolbar-bar-rect (mon-geo, 28, 400, "center"), make-rect (300, 0, 400, 28))
eq-rect ("left", l/toolbar-bar-rect (mon-geo, 28, 400, "left"), make-rect (0, 0, 400, 28))
eq-rect ("right", l/toolbar-bar-rect (mon-geo, 28, 400, "right"), make-rect (600, 0, 400, 28))
# a width bigger than the monitor is clamped; work area still uses the height
eq-rect ("too wide", l/toolbar-bar-rect (mon-geo, 28, 5000, "center"), make-rect (0, 0, 1000, 28))
eq-rect ("work area", place (mon-geo, bars-of (*[top-bar (28)]), nums (*[0]))/work, make-rect (0, 28, 1000, 772))

test ("new_windows_go_to_master_and_get_focus")
m: mon3 ()
open (m, 1)
open (m, 2)
open (m, 3)
yes ("order", order (m) = "3,2,1")
eq ("focused", number (m/workspaces/0/focused), 3)
# the master (index 0) is the left pane
yes ("master left", m/workspaces/0/windows/0/r/x < m/workspaces/0/windows/1/r/x)

test ("floating_windows_keep_requested_rect_and_go_last")
m: mon3 ()
open (m, 1)
var f: l/new-window (u64 (7))
f/floating: true
m/workspaces/0/add (f, make-rect (300, 300, 200, 100))
relayout (m)
yes ("order", order (m) = "1,7")
eq-rect ("floating rect", m/workspaces/0/windows/1/r, make-rect (300, 300, 200, 100))

test ("focus_up_down_walks_the_stack_column")
m: mon3 ()
*[1, 2, 3, 4]/each [id. open (m, id)]
# order is [4 master | 3, 2, 1 stack top->bottom]
var ws: m/workspaces/0
ws/focused: u64 (3)
eq ("3 down", number (ws/focus-direction ("down")), 2)
ws/focused: u64 (2)
eq ("2 down", number (ws/focus-direction ("down")), 1)
ws/focused: u64 (1)
eq ("bottom of the column: stay", number (ws/focus-direction ("down")), 0)
eq ("1 up", number (ws/focus-direction ("up")), 2)
ws/focused: u64 (3)
eq ("top of the column", number (ws/focus-direction ("up")), 0)

test ("focus_left_right_jumps_between_master_and_stack")
m: mon3 ()
*[1, 2, 3]/each [id. open (m, id)]
# [3 master | 2, 1]
ws: m/workspaces/0
ws/focused: u64 (3)
eq ("master left", number (ws/focus-direction ("left")), 0)
var r: number (ws/focus-direction ("right"))
yes ("master right is a stack window", r = 2 or r = 1)
ws/focused: u64 (1)
eq ("1 left", number (ws/focus-direction ("left")), 3)
ws/focused: u64 (2)
eq ("2 left", number (ws/focus-direction ("left")), 3)
eq ("2 right", number (ws/focus-direction ("right")), 0)

test ("focus_right_from_master_picks_vertically_nearest_stack_window")
m: mon3 ()
*[1, 2, 3, 4, 5]/each [id. open (m, id)]
# [5 | 4, 3, 2, 1]; master centre is mid-height, so the middle stack
# windows (3 or 2) are the nearest, not 4 or 1.
ws: m/workspaces/0
ws/focused: u64 (5)
r: number (ws/focus-direction ("right"))
yes ("nearest is 3 or 2", r = 3 or r = 2)

test ("focus_navigation_includes_rolled_up_windows")
m: mon3 ()
var w1: open (m, 1)
open (m, 2)
open (m, 3)
# [3 | 2, 1]; roll 1 up: [3 | 2, bar 1]
w1/collapsed: true
relayout (m)
ws: m/workspaces/0
ws/focused: u64 (2)
eq ("2 down to the bar", number (ws/focus-direction ("down")), 1)
ws/focused: u64 (1)
eq ("bar up", number (ws/focus-direction ("up")), 2)
eq ("nothing under the bottom bar", number (ws/focus-direction ("down")), 0)
eq ("bar left to the master", number (ws/focus-direction ("left")), 3)
ws/focused: u64 (3)
eq ("master right", number (ws/focus-direction ("right")), 2)

test ("move_keeps_bars_and_windows_apart")
m: mon3 ()
w1: open (m, 1)
var w2: open (m, 2)
open (m, 3)
open (m, 4)
# [4 | 3, 2, 1]: roll up 1 and 2 -> [4 | 3, bar 2, bar 1]
w2/collapsed: true
w1/collapsed: true
relayout (m)
ws: m/workspaces/0
# the normal window 3 can't swap with the bar below it
ws/focused: u64 (3)
yes ("3 can't move down", not ws/move-direction ("down"))
yes ("order", order (m) = "4,3,2,1")
# a bar swaps with another bar: the bars reorder
ws/focused: u64 (2)
yes ("bar moves down", ws/move-direction ("down"))
yes ("order", order (m) = "4,3,1,2")

test ("restore_returns_to_the_original_slot")
m: mon3 ()
open (m, 1)
w2: open (m, 2)
open (m, 3)
# [3 | 2, 1]; roll up 2 -> it stays at index 1
w2/collapsed: true
relayout (m)
yes ("order", order (m) = "3,2,1")
var before: m/workspaces/0/windows/1/r
eq ("a bar", before/height, 20)
# a new window opens at the front; closing others shrinks the list
open (m, 4)
yes ("order", order (m) = "4,3,2,1")
m/workspaces/0/remove (u64 (3))
relayout (m)
yes ("order", order (m) = "4,2,1")
# unroll: still at its slot between 4 and 1, laid out as the first stack window
w2/collapsed: false
relayout (m)
yes ("order", order (m) = "4,2,1")
var r2: m/workspaces/0/windows/1/r, r1: m/workspaces/0/windows/2/r
yes ("unrolled", r2/height > 20 and r2/y < r1/y)

test ("focus_falls_back_to_normal_windows_before_bars")
m: mon3 ()
w1: open (m, 1)
open (m, 2)
var w3: open (m, 3)
# [3 | 2, 1] with 1 rolled up: closing 2 would focus... the only other normal window, 3
w1/collapsed: true
relayout (m)
ws: m/workspaces/0
ws/focused: u64 (2)
ws/remove (u64 (2))
eq ("focus", number (ws/focused), 3)
# only bars left: a bar gets focus (collapsed windows are focusable)
w3/collapsed: true
ws/focused: u64 (3)
ws/remove (u64 (3))
eq ("focus on the bar", number (ws/focused), 1)
ws/remove (u64 (1))
eq ("no focus", number (ws/focused), 0)

test ("move_down_and_up_swap_within_the_stack")
m: mon3 ()
*[1, 2, 3, 4]/each [id. open (m, id)]
yes ("order", order (m) = "4,3,2,1")
m/workspaces/0/focused: u64 (3)
yes ("moved", m/workspaces/0/move-direction ("down"))
relayout (m)
yes ("order", order (m) = "4,2,3,1")
yes ("moved", m/workspaces/0/move-direction ("down"))
yes ("order", order (m) = "4,2,1,3")
relayout (m)
yes ("already at the bottom", not m/workspaces/0/move-direction ("down"))
yes ("moved up", m/workspaces/0/move-direction ("up"))
yes ("order", order (m) = "4,2,3,1")

test ("move_left_swaps_with_master_and_right_swaps_back")
m: mon3 ()
*[1, 2, 3]/each [id. open (m, id)]
yes ("order", order (m) = "3,2,1")
m/workspaces/0/focused: u64 (1)
yes ("moved left", m/workspaces/0/move-direction ("left"))
relayout (m)
yes ("1 is the master now", order (m) = "1,2,3")
# geometry follows the new order
yes ("master left", m/workspaces/0/windows/0/r/x < m/workspaces/0/windows/1/r/x)
yes ("moved right", m/workspaces/0/move-direction ("right"))
yes ("1 no longer master", number (m/workspaces/0/ids ()/0) != 1)

test ("move_is_noop_without_neighbour")
m: mon3 ()
open (m, 1)
yes ("left", not m/workspaces/0/move-direction ("left"))
yes ("up", not m/workspaces/0/move-direction ("up"))
yes ("order", order (m) = "1")

test ("remove_moves_focus_to_a_neighbour")
m: mon3 ()
*[1, 2, 3]/each [id. open (m, id)]
# [3 | 2, 1], 3 focused; closing it focuses the window in its slot (2)
m/workspaces/0/remove (u64 (3))
eq ("focus", number (m/workspaces/0/focused), 2)
m/workspaces/0/remove (u64 (1))
eq ("focus", number (m/workspaces/0/focused), 2)
m/workspaces/0/remove (u64 (2))
eq ("focus", number (m/workspaces/0/focused), 0)

test ("remove_gives_focus_back_to_the_previously_focused_window")
m: mon3 ()
*[1, 2, 3]/each [id. open (m, id)]
ws: m/workspaces/0
ws/focus (u64 (1))
var dlg: l/new-window (u64 (9))
dlg/floating: true
ws/add (dlg, rect ())
eq ("dialog focused", number (ws/focused), 9)
# [3 | 2, 1, 9]: the dialog is last, but 1 had focus before it
ws/remove (u64 (9))
eq ("focus", number (ws/focused), 1)
ws/focus (u64 (2))
ws/focus (u64 (3))
ws/remove (u64 (3))
eq ("focus", number (ws/focused), 2)
ws/remove (u64 (2))
eq ("focus", number (ws/focused), 1)
ws/remove (u64 (1))
eq ("focus", number (ws/focused), 0)
eq ("history", ws/history/length, 0)

test ("focus_history_skips_rolled_up_windows")
m: mon3 ()
open (m, 1)
w2: open (m, 2)
open (m, 3)
ws: m/workspaces/0
ws/focus (u64 (1))
ws/focus (u64 (2))
w2/collapsed: true
ws/focus (u64 (3))
ws/remove (u64 (3))
eq ("focus", number (ws/focused), 1)

test ("warp_gives_the_source_workspace_its_previous_focus")
m: mon3 ()
*[1, 2, 3]/each [id. open (m, id)]
m/workspaces/0/focus (u64 (1))
m/workspaces/0/focus (u64 (3))
yes ("warp", l/warp-to (m, u64 (3), 1)/ok)
eq ("source focus", number (m/workspaces/0/focused), 1)
yes ("target history", ids-text (m/workspaces/1/history) = "3")

test ("set_titles_keeps_the_focus_history_of_dropped_workspaces")
m: mon3 ()
open (m, 1)
l/switch-to (m, 2)
open (m, 2)
l/switch-to (m, 0)
l/set-titles (m, *["a", "b"])
yes ("history", ids-text (m/workspaces/1/history) = "2")

test ("open_point_avoids_covering_rects")
var rr: make-rect (0, 0, 100, 100)
var none: list (rect) ()
var spot: l/open-point (rr, none)
yes ("found", spot/found)
eq ("centre x", spot/x, 50)
eq ("centre y", spot/y, 50)
# a dialog over the middle: the nearest uncovered point, still inside r
var dlg-rect: make-rect (20, 20, 60, 60)
var covers: list (rect) ()
covers/push (dlg-rect)
spot: l/open-point (rr, covers)
yes ("found", spot/found)
yes ("inside r", rr/contains (spot/x, spot/y))
yes ("not under the dialog", not dlg-rect/contains (spot/x, spot/y))
yes ("near the middle", spot/x > 15 and spot/x < 85 and spot/y > 15 and spot/y < 85)
# covered completely (by two dialogs together): nowhere to go
covers: list (rect) ()
covers/push (make-rect (-5, -5, 60, 120))
covers/push (make-rect (50, -5, 60, 120))
yes ("a fully covered rect has no open point", not l/open-point (rr, covers)/found)

test ("collapse_and_restore_last")
m: mon3 ()
w1: open (m, 1)
w2: open (m, 2)
w1/collapsed: true
w1/collapsed-at: 1
w2/collapsed: true
w2/collapsed-at: 2
eq ("last", number (m/workspaces/0/last-collapsed ()), 2)
w2/collapsed: false
eq ("last", number (m/workspaces/0/last-collapsed ()), 1)
w1/collapsed: false
eq ("none", number (m/workspaces/0/last-collapsed ()), 0)

test ("workspace_switch_hides_and_shows_the_right_windows")
m: mon3 ()
open (m, 1)
open (m, 2)
# put window 3 on workspace b (index 1)
m/workspaces/1/add (l/new-window (u64 (3)), rect ())
var sw: l/switch-to (m, 1)
yes ("ok", sw/ok)
eq ("active", m/active, 1)
yes ("hide 1 and 2", sw/hide/length = 2 and has (sw/hide, 1) and has (sw/hide, 2))
yes ("show 3", ids-text (sw/show) = "3")
# switching to the same workspace changes nothing
var same: l/switch-to (m, 1)
yes ("ok", same/ok)
yes ("nothing changes", same/hide/length = 0 and same/show/length = 0)
# out of range
yes ("7 refused", not l/switch-to (m, 7)/ok)
yes ("-1 refused", not l/switch-to (m, -1)/ok)
eq ("active", m/active, 1)

test ("window_on_multiple_workspaces_stays_visible_across_switch")
m: mon3 ()
var both: open (m, 1)
open (m, 2)
m/workspaces/1/add (both, rect ())
sw: l/switch-to (m, 1)
yes ("hide 2", ids-text (sw/hide) = "2")
eq ("1 is already on screen", sw/show/length, 0)

test ("rolled_up_windows_are_shown_on_switch")
m: mon3 ()
w1: open (m, 1)
w1/collapsed: true
sw: l/switch-to (m, 1)
yes ("its bar is hidden with the workspace", ids-text (sw/hide) = "1")
var sw2: l/switch-to (m, 0)
yes ("and comes back with it", ids-text (sw2/show) = "1")

test ("warp_moves_window_to_other_workspace")
m: mon3 ()
open (m, 1)
open (m, 2)
sw: l/warp-to (m, u64 (2), 2)
yes ("ok", sw/ok)
yes ("hidden", ids-text (sw/hide) = "2")
yes ("order", order (m) = "1")
yes ("on target", m/workspaces/2/has (u64 (2)))
yes ("gone from source", not m/workspaces/0/has (u64 (2)))
# warp to current workspace / invalid is rejected
yes ("current refused", not l/warp-to (m, u64 (1), 0)/ok)
yes ("9 refused", not l/warp-to (m, u64 (1), 9)/ok)
yes ("unknown window refused", not l/warp-to (m, u64 (99), 1)/ok)
var all: list (u64) ()
m/workspaces/each [w. w/ids ()/each [id. if (not has (all, number (id))) [all/push (id)]]]
eq ("windows", all/length, 2)

test ("remove_window_everywhere")
m: mon3 ()
both: open (m, 1)
m/workspaces/2/add (both, rect ())
yes ("has", m/has-window (u64 (1)))
m/remove-window (u64 (1))
yes ("removed", not m/has-window (u64 (1)))

test ("next_and_prev_workspace_wrap_around")
m: mon3 ()
eq ("next", m/next-workspace (), 1)
eq ("prev wraps backwards", m/prev-workspace (), 2)
m/active: 2
eq ("next wraps forwards", m/next-workspace (), 0)
eq ("prev", m/prev-workspace (), 1)
var one: mk-monitor (mon-geo, bars-of (*[top-bar (24)]), nums (*[0]), *["only"])
eq ("one next", one/next-workspace (), 0)
eq ("one prev", one/prev-workspace (), 0)

test ("add_at_puts_windows_in_their_old_slots")
m: mon3 ()
# a restart adopts them in slot order
m/workspaces/0/add-at (l/new-window (u64 (1)), rect (), 0)
m/workspaces/0/add-at (l/new-window (u64 (2)), rect (), 1)
m/workspaces/0/add-at (l/new-window (u64 (3)), rect (), 2)
yes ("order", order (m) = "1,2,3")
eq ("the first one keeps the focus", number (m/workspaces/0/focused), 1)
# a missing slot (a window died meanwhile) clamps to the end
m/workspaces/0/add-at (l/new-window (u64 (4)), rect (), 9)
yes ("order", order (m) = "1,2,3,4")

test ("set_titles_renames_grows_and_shrinks")
m: mon3 ()
m/active: 2
var w: open (m, 7)
m/active: 0
# rename + grow
yes ("changed", l/set-titles (m, *["x", "y", "z", "w"]))
eq ("count", m/workspaces/length, 4)
yes ("titles", m/workspaces/0/title = "x" and m/workspaces/3/title = "w")
yes ("windows stay where they were", m/workspaces/2/has (w/id))
# shrink: the dropped workspaces' windows join the last one kept
yes ("changed", l/set-titles (m, *["p", "q"]))
eq ("count", m/workspaces/length, 2)
yes ("moved to the last kept", m/workspaces/1/has (w/id))
m/active: 1
eq ("focus kept", number (m/workspaces/1/focused), number (w/id))
# the active workspace is clamped
var m2: mon3 ()
m2/active: 2
l/set-titles (m2, *["one"])
eq ("active clamped", m2/active, 0)
# renaming only: same count
yes ("same count", not l/set-titles (m2, *["uno"]))
yes ("renamed", m2/active-title () = "uno")
# an empty list is refused
yes ("empty refused", not l/set-titles (m2, list (string) ()))
eq ("count", m2/workspaces/length, 1)

test ("fullscreen_window_is_floating_like_for_the_layout")
m: mon3 ()
var a: open (m, 1)
var b: open (m, 2)
eq ("b", number (b/id), 2)
# fullscreen = floating + flag: the other window gets the whole work area
var win: m/workspaces/0/windows/0/info
win/fullscreen: true
win/floating: true
yes ("fullscreen", win/fullscreen)
relayout (m)
var rest: rect ()
m/workspaces/0/windows/each [s. if (s/info/id = a/id) [rest: s/r]]
yes ("the other window gets the whole work area", rest/width > 900)

test ("bottom_toolbars_stack_up_from_the_bottom_edge")
var bottom-bars: bars-of (*[top-bar (24), bar (20, "left", "bottom", false, 4, 0), bar (10, "left", "bottom", false, 4, 0)])
p: place (mon-geo, bottom-bars, nums (*[0, 0, 0]))
eq-rect ("top", p/rects/0, make-rect (0, 0, 1000, 24))
eq-rect ("bottom 1", p/rects/1, make-rect (0, 780, 1000, 20))
eq-rect ("bottom 2", p/rects/2, make-rect (0, 770, 1000, 10))
eq-rect ("work", p/work, make-rect (0, 24, 1000, 746))
m: mk-monitor (make-rect (100, 50, 1000, 800), bottom-bars, nums (*[0, 0, 0]), *["a"])
eq-rect ("moved bottom", m/toolbars/1/r, make-rect (100, 830, 1000, 20))
eq-rect ("moved work", m/work-area, make-rect (100, 74, 1000, 746))

test ("auto_hide_toolbars_only_reserve_their_hidden_strip")
var bottom: bar (26, "left", "bottom", true, 7, 0)
var top: bar (30, "left", "top", true, 4, 0)
p: place (mon-geo, bars-of (*[bottom, top]), nums (*[0, 0]))
# the rect is the whole bar; only the strip at the edge is kept clear
eq-rect ("bottom", p/rects/0, make-rect (0, 774, 1000, 26))
eq-rect ("top", p/rects/1, make-rect (0, 0, 1000, 30))
eq-rect ("work", p/work, make-rect (0, 4, 1000, 789))
eq-rect ("bottom strip", l/toolbar-window-rect (p/rects/0, 7, "bottom", true), make-rect (0, 793, 1000, 7))
eq-rect ("not hidden", l/toolbar-window-rect (p/rects/0, 7, "bottom", false), p/rects/0)
eq-rect ("top strip", l/toolbar-window-rect (p/rects/1, 4, "top", true), make-rect (0, 0, 1000, 4))
m: mk-monitor (mon-geo, bars-of (*[bottom]), nums (*[0]), *["a"])
yes ("starts hidden", m/toolbars/0/hidden)

test ("toolbar_margin_floats_the_bar_off_the_edge_and_the_sides")
var mt: bar (36, "left", "top", false, 4, 10)
p: place (mon-geo, bars-of (*[mt]), nums (*[0]))
eq-rect ("top bar", p/rects/0, make-rect (10, 10, 980, 36))
eq-rect ("top work", p/work, make-rect (0, 46, 1000, 754))
p: place (mon-geo, bars-of (*[bar (30, "left", "bottom", false, 4, 8)]), nums (*[0]))
eq-rect ("bottom bar", p/rects/0, make-rect (8, 762, 984, 30))
eq-rect ("bottom work", p/work, make-rect (0, 0, 1000, 762))
p: place (make-rect (100, 50, 1000, 800), bars-of (*[mt]), nums (*[0]))
eq-rect ("moved bar", p/rects/0, make-rect (110, 60, 980, 36))
eq-rect ("moved work", p/work, make-rect (100, 96, 1000, 754))

test ("toolbar_margin_with_width_and_align")
var left: bar (20, "left", "top", false, 4, 6)
var right: bar (30, "right", "top", false, 4, 6)
p: place (mon-geo, bars-of (*[left]), nums (*[300]))
eq-rect ("left 300", p/rects/0, make-rect (6, 6, 300, 20))
p: place (mon-geo, bars-of (*[right]), nums (*[300]))
var mright: p/rects/0
eq-rect ("right 300", mright, make-rect (694, 6, 300, 30))
p: place (mon-geo, bars-of (*[bar (20, "center", "top", false, 4, 6)]), nums (*[300]))
eq-rect ("center 300", p/rects/0, make-rect (350, 6, 300, 20))
p: place (mon-geo, bars-of (*[left, right]), nums (*[300, 300]))
eq-rect ("row left", p/rects/0, make-rect (6, 6, 300, 20))
eq-rect ("row right", p/rects/1, make-rect (694, 6, 300, 30))
eq-rect ("row work", p/work, make-rect (0, 36, 1000, 764))
p: place (mon-geo, bars-of (*[left]), nums (*[5000]))
eq-rect ("too wide", p/rects/0, make-rect (6, 6, 988, 20))
p: place (mon-geo, bars-of (*[bar (20, "left", "top", false, 4, 600)]), nums (*[0]))
eq-rect ("huge margin", p/rects/0, make-rect (0, 0, 1000, 20))
eq-rect ("side area", l/toolbar-side-area (mon-geo, 6), make-rect (6, 0, 988, 800))
eq-rect ("resize in side area", l/toolbar-resize-rect (l/toolbar-side-area (mon-geo, 6), mright, 5000, "right"),
  make-rect (6, 6, 988, 30))

test ("toolbar_margin_auto_hide_keeps_to_the_edge")
p: place (mon-geo, bars-of (*[bar (30, "left", "top", true, 4, 10)]), nums (*[0]))
eq-rect ("auto-hide bar", p/rects/0, make-rect (10, 0, 980, 30))
eq-rect ("auto-hide work", p/work, make-rect (0, 4, 1000, 796))
eq-rect ("auto-hide strip", l/toolbar-window-rect (p/rects/0, 4, "top", true), make-rect (10, 0, 980, 4))

test ("toolbar_margin_zero_changes_nothing")
p: place (mon-geo, bars-of (*[top-bar (24), bar (20, "left", "bottom", false, 4, 0)]), nums (*[0, 0]))
eq-rect ("flush top", p/rects/0, make-rect (0, 0, 1000, 24))
eq-rect ("flush bottom", p/rects/1, make-rect (0, 780, 1000, 20))
eq-rect ("flush work", p/work, make-rect (0, 24, 1000, 756))

if (failures > 0) [/extern/fail ("$(failures) of $(checks) checks failed")]
/extern/puts ("ok $(checks) checks")
x/libc/exit (0)
