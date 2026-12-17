#!/usr/bin/env bash
# Monitor hotplug: glo55 listens for RandR's screen and CRTC change events,
# so a monitor that is resized, plugged in or unplugged while it runs is
# picked up: kept monitors are laid out again in their new geometry, a new
# one gets its workspaces and toolbar as at start, and the windows of one
# that's gone move to the last monitor left. The changes are real RandR mode
# switches on a one-output Xvfb (xrandr --output screen --mode, which resizes
# the screen); the second monitor is a RandR 1.5 monitor (xrandr
# --setmonitor), which the server reports from the next such change on.
# Needs Xvfb (with RandR) and xrandr; headless only.
cd "$(dirname "$0")"; source ./lib.sh
LOG=/tmp/glo55-monitor-hotplug.log
make -C "$ROOT" -s build/glo55 || exit 1
trap cleanup EXIT
command -v xrandr >/dev/null || { echo "FAIL: xrandr is needed"; exit 1; }
# one screen, 1600x600, without +xinerama: Xinerama then answers from RandR
for _ in $(seq 50); do [ -e "/tmp/.X11-unix/X${D#:}" ] || break; sleep 0.1; done
echo "# X server: Xvfb $D (headless), one RandR output 1600x600"
Xvfb "$D" -screen 0 1600x600x24 -ac -noreset >/dev/null 2>&1 &
XPID=$!
for _ in $(seq 100); do DISPLAY="$D" xdpyinfo >/dev/null 2>&1 && break; sleep 0.1; done
export DISPLAY="$D"
# an 800x600 mode for the output, beside its own 1600x600
xrandr --newmode glo55-800 40 800 840 968 1056 600 601 605 628
xrandr --addmode screen glo55-800
start_wm
bars() { xwininfo -root -tree | grep -c " $1x26+"; }
# changes N: how many times the log says the screen changed to N monitors
changes() { grep -c "screen changed: found $1 monitor(s)" "$LOG"; }
mode() { xrandr --output screen --mode "$1"; sleep 1; }

check "WM found 1 monitor" grep -q "found 1 monitor(s)" "$LOG"
check "it watches RandR screen changes" grep -q "watching RandR screen changes" "$LOG"
check "monitor 0 is the whole screen" grep -q "monitor 0: 1600x600+0+0" "$LOG"
pmove 400 300; sleep 0.3
launch_term termA; launch_term termB
eq "one 1600px toolbar" 1 "$(bars 1600)"
read -r bx by bw bh <<<"$(geo termB)"
check "termB (master) is over half of 1600px wide" test "$bw" -gt 800

echo "== resize: the output switches to 800x600"
mode glo55-800
eq "the change was seen: 1 monitor" 1 "$(changes 1)"
check "monitor 0's new size logged" grep -q "monitor 0: now 800x600+0+0" "$LOG"
eq "its toolbar is 800 wide" 1 "$(bars 800)"
eq "termB master in 800px" "11 37 420 552" "$(geo termB)"
eq "termA stack in 800px"  "445 37 344 552" "$(geo termA)"

echo "== plug in: a second monitor to the right, the screen 1600 wide again"
xrandr --setmonitor glo55-0 800/800x600/600+0+0 screen
xrandr --setmonitor glo55-1 800/800x600/600+800+0 none
mode 1600x600
eq "the change was seen: 2 monitors" 1 "$(changes 2)"
check "monitor 1 set up as at start" grep -q "monitor 1: 800x600+800+0, 10 workspaces, 1 toolbar(s)" "$LOG"
eq "two 800px toolbars" 2 "$(bars 800)"
eq "monitor 0 keeps its windows: termB" "11 37 420 552" "$(geo termB)"
pmove 1200 300; sleep 0.3
launch_term termC
eq "a new window on monitor 1 fills it" "811 37 778 552" "$(geo termC)"
check "and is managed on monitor 1" grep -q '"termC" on monitor 1' "$LOG"
key super+2
eq "monitor 1 has workspaces of its own" IsUnviewable "$(state termC)"
eq "monitor 0 unaffected" IsViewable "$(state termB)"
key super+1
eq "back on monitor 1's first workspace" IsViewable "$(state termC)"

echo "== unplug: monitor 1 goes, the screen 800 wide"
xrandr --delmonitor glo55-1
mode glo55-800
eq "the change was seen: 1 monitor again" 2 "$(changes 1)"
check "monitor 1 logged as gone" grep -q "monitor 1: gone; its windows moved to monitor 0" "$LOG"
eq "one 800px toolbar" 1 "$(bars 800)"
eq "termC moved to monitor 0, as its master" "11 37 420 552" "$(geo termC)"
eq "termC is visible" IsViewable "$(state termC)"
eq "termB visible" IsViewable "$(state termB)"
eq "termA visible" IsViewable "$(state termA)"
pmove 400 300; sleep 0.3
launch_term termD
check "a new window is managed on monitor 0" grep -q '"termD" on monitor 0' "$LOG"

echo "== the same screen again is not a change"
n=$(grep -c "screen changed" "$LOG")
xrandr --output screen --mode glo55-800; sleep 1
eq "no relayout for an unchanged screen" "$n" "$(grep -c "screen changed" "$LOG")"
check "WM still running" kill -0 "$WMPID"
check "no X errors" bash -c "! grep -q 'X error' '$LOG'"
shot 40-monitor-hotplug.png
echo "== $PASS passed, $FAIL failed"
exit $((FAIL>0))
