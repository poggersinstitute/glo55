#!/usr/bin/env bash
# Shaped toolbars: `shaped = true` on a [[toolbars]] entry cuts the bar to
# what its elements paint plus its workspace buttons, so the wallpaper shows
# (and clicks fall through) where nothing is drawn; reloading without
# `shaped` restores the plain rectangle.
cd "$(dirname "$0")"; source ./lib.sh
LOG=/tmp/glo55-shaped-toolbar.log
make -C "$ROOT" -s build/glo55 || exit 1
trap 'cleanup; rm -rf "$TMP"' EXIT
TMP=$(mktemp -d)

cat >"$TMP/config.toml" <<CFG
[general]
theme = "$TMP/theme.toml"

[[monitors]]
workspaces = ["main", "web", "code"]

[keybindings]
"Mod+Shift+q" = "quit"
"Mod+r" = "reload"
CFG

theme() { # theme SHAPED
cat >"$TMP/theme.toml" <<THEME
[vars]
desktop_color = "#123456"

[[windows]]
border_width = 2

[windows.background]
type = "solid"
fore = "#404040"

[[toolbars]]
height = 40
shaped = $1

[toolbars.beam]                 # the top half, full width
type   = "solid"
fore   = "#aa0000"
bottom = { edge = "top", offset = 20 }

[toolbars.pendant]              # one tooth hanging into the lower half
type   = "solid"
fore   = "#00aa00"
left   = { edge = "left", offset = 300 }
right  = { edge = "left", offset = 320 }
top    = { edge = "top",  offset = 20 }

[toolbars.workspace_buttons]
left          = { edge = "left", offset = 0 }
right         = { edge = "left", offset = 200 }
top           = { edge = "top",  offset = 22 }
bottom        = { edge = "top",  offset = 38 }
min_width     = 60
button_height = 16

[toolbars.workspace_buttons.face]
type = "solid"
fore = "#0000aa"
THEME
}
theme true
start_x 1 1024x768
start_wm "$TMP/config.toml"
sleep 0.5

ROOTWIN=$(xwininfo -root | awk '/Window id:/ {print $4}')
under() { pmove "$1" "$2"; sleep 0.2; xdotool getmouselocation --shell | sed -n 's/^WINDOW=//p'; }
bar() { [ "$(( $(under "$1" "$2") ))" != "$((ROOTWIN))" ]; }
hexat() { convert "$1" -format '#%[hex:p{'"$2,$3"'}]' info: | tr 'A-F' 'a-f' | cut -c1-7; }

echo "== a shaped bar"
check "the beam (top half) is the bar" bar 600 10
check "below the beam, between the ornaments, is the root window" test "$((ROOTWIN))" = "$(( $(under 600 30) ))"
check "the pendant hanging into the lower half is the bar" bar 310 30
check "a workspace button in the lower half is the bar" bar 30 30
import -window root "$TMP/s.png"
eq "the desktop colour shows through the cut-away part" "#123456" "$(hexat "$TMP/s.png" 600 30)"
eq "the beam is still painted" "#aa0000" "$(hexat "$TMP/s.png" 600 10)"
pmove 90 30; sleep 0.2; xdotool click 1; sleep 0.5
check "the second button still switches (to 'web')" grep -q 'monitor 0: workspace "web"' "$LOG"
shot 58-shaped-toolbar.png

echo "== reloading without shaped restores the rectangle"
theme false
key super+r; sleep 0.6
check "below the beam is the bar again" bar 600 30
import -window root "$TMP/u.png"
check "and it is painted there (not the desktop colour)" test "$(hexat "$TMP/u.png" 600 30)" != "#123456"
check "no runtime X errors" test -z "$(grep 'X error:' "$LOG")"

echo; echo "passed $PASS, failed $FAIL"; [ "$FAIL" = 0 ]
