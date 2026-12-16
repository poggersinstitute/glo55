#!/usr/bin/env bash
# Screen margins: a theme's [margins] table keeps that many pixels clear on
# each side of the tiling area (inside the toolbars), so a border painted on
# the wallpaper shows round the windows. Fullscreen still covers the monitor,
# and reloading without [margins] gives the room back.
cd "$(dirname "$0")"; source ./lib.sh
LOG=/tmp/glo55-screen-margins.log
make -C "$ROOT" -s build/glo55 || exit 1
trap 'cleanup; rm -rf "$TMP"' EXIT
TMP=$(mktemp -d)

cat >"$TMP/config.toml" <<CFG
[general]
theme = "$TMP/theme.toml"

[[monitors]]
workspaces = ["main", "web"]

[keybindings]
"Mod+Shift+q" = "quit"
"Mod+r" = "reload"
"Mod+f" = "fullscreen"
CFG

theme() { # theme MARGINS-TABLE
cat >"$TMP/theme.toml" <<THEME
$1

[[windows]]
border_width = 2

[windows.background]
type = "solid"
fore = "#404040"

[[toolbars]]
height = 30

[toolbars.bg]
type = "solid"
fore = "#202020"
THEME
}
theme ""
start_x 1 1024x768
start_wm "$TMP/config.toml"
sleep 0.5
launch_term mterm
sleep 0.4

echo "== no margins"
read -r x0 y0 w0 h0 <<<"$(fgeo mterm)"
echo "# frame without margins: $x0 $y0 $w0 $h0"
check "the window fills the width below the bar" [ "$w0" -ge 1000 ]

echo "== margins 40 / 10 / 30 / 20"
theme "[margins]
left   = 40
top    = 10
right  = 30
bottom = 20"
key super+r; sleep 0.4
read -r x y w h <<<"$(fgeo mterm)"
echo "# frame with margins: $x $y $w $h"
eq "left margin moves the frame right" $((x0 + 40)) "$x"
eq "top margin moves the frame down" $((y0 + 10)) "$y"
eq "left + right margins narrow the frame" $((w0 - 70)) "$w"
eq "top + bottom margins shorten the frame" $((h0 - 30)) "$h"
echo "== reload without margins"
theme ""
key super+r; sleep 0.4
eq "the room comes back" "$x0 $y0 $w0 $h0" "$(fgeo mterm)"

echo "== two windows, margins back on"
theme "[margins]
left   = 40
top    = 10
right  = 30
bottom = 20"
key super+r; sleep 0.4
launch_term mterm2
sleep 0.4
read -r ax ay aw ah <<<"$(fgeo mterm)"
read -r bx by bw bh <<<"$(fgeo mterm2)"
echo "# frames: $ax $ay $aw $ah / $bx $by $bw $bh"
inside() { [ "$ax" -ge 40 ] && [ "$bx" -ge 40 ] && [ "$ay" -ge 40 ] && [ "$by" -ge 40 ] &&
    [ $((ax + aw)) -le 994 ] && [ $((bx + bw)) -le 994 ] && [ $((ay + ah)) -le 748 ] && [ $((by + bh)) -le 748 ]; }
check "two tiled windows stay inside the margins" inside

echo "== fullscreen ignores the margins"
hover mterm2; key super+f; sleep 0.3
eq "fullscreen covers the monitor" "0 0 1024 768" "$(fgeo mterm2)"

key super+shift+q
echo "screen margins: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
