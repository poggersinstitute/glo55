#!/usr/bin/env bash
# Toolbar margin: `margin = N` (or "gap", the windows' window_gap) on a
# [[toolbars]] entry floats the bar N px in from the screen edge it sits on
# and from both sides, and the tiling area starts under it, so with
# margin = "gap" the space screen edge / bar / windows is the windows' own
# gap. Bottom bars float up from the bottom, [margins] still apply below the
# bar, fullscreen covers the whole monitor, an auto-hide bar keeps to its
# edge (only its sides move in), and reloading without margin gives back a
# flush bar.
cd "$(dirname "$0")"; source ./lib.sh
LOG=/tmp/glo55-toolbar-margin.log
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

theme() { # theme TOOLBAR-SETTINGS [TOP-LEVEL]
cat >"$TMP/theme.toml" <<THEME
$2

[[windows]]
border_width = 2
window_gap   = 10

[windows.background]
type = "solid"
fore = "#404040"

[[toolbars]]
height = 30
$1

[toolbars.bg]
type = "solid"
fore = "#202020"
THEME
}
barrect() { grep 'monitor 0 toolbar rect:' "$LOG" | tail -1 | sed 's/.*rect: //'; }

theme ""
start_x 1 1024x768
start_wm "$TMP/config.toml"
sleep 0.5
launch_term mterm
sleep 0.4

echo "== flush (no margin)"
eq "the bar is flush with the top" "0:0:1024:30" "$(barrect)"
read -r x0 y0 w0 h0 <<<"$(fgeo mterm)"
eq "the window starts a gap under the bar" "10 40" "$x0 $y0"

echo "== margin = \"gap\""
theme 'margin = "gap"'
key super+r; sleep 0.5
eq "the bar floats 10 px off the top and both sides" "10:10:1004:30" "$(barrect)"
read -r x y w h <<<"$(fgeo mterm)"
eq "the window is one gap under the bar (10 + 30 + 10)" "10 50" "$x $y"
eq "the same gap round the bar as round the window" "10 10" "$(( y - 40 )) $x"
eq "bar and window share their left and right edges" "10 1014" "$x $(( x + w ))"
eq "the bottom of the window keeps its gap" "758" "$(( y + h ))"
ROOTWIN=$(xwininfo -root | awk '/Window id:/ {print $4}')
pmove 5 15; sleep 0.3
eq "the margin beside the bar is the root window" "$((ROOTWIN))" "$(( $(xdotool getmouselocation --shell | sed -n 's/^WINDOW=//p') ))"

echo "== margin = 24, bottom bar"
theme 'margin   = 24
position = "bottom"'
key super+r; sleep 0.5
eq "the bar floats 24 px up from the bottom and in from the sides" "24:714:976:30" "$(barrect)"
read -r x y w h <<<"$(fgeo mterm)"
eq "the window ends a gap above the bar's box" "$(( 768 - 24 - 30 - 10 ))" "$(( y + h ))"
eq "the window starts at the top gap" "10" "$y"

echo "== with [margins]"
theme 'margin = "gap"' '[margins]
top  = 20
left = 40'
key super+r; sleep 0.5
eq "[margins] does not move the bar" "10:10:1004:30" "$(barrect)"
read -r x y w h <<<"$(fgeo mterm)"
eq "[margins] still apply under it" "50 70" "$x $y"

echo "== fullscreen ignores it"
theme 'margin = "gap"'
key super+r; sleep 0.5
hover mterm; key super+f; sleep 0.4
eq "fullscreen covers the monitor" "0 0 1024 768" "$(geo mterm)"
key super+f; sleep 0.4
read -r x y w h <<<"$(fgeo mterm)"
eq "and back under the floating bar" "10 50" "$x $y"

echo "== width and align"
theme 'margin = 16
width  = 400
align  = "right"'
key super+r; sleep 0.5
eq "a right-aligned 400 px bar sits 16 px in from the right and the top" "608:16:400:30" "$(barrect)"

echo "== auto-hide keeps to the edge"
theme 'margin = "gap"
auto_hide = true
hidden_height = 4'
key super+r; sleep 0.8
eq "only the sides move in; the bar (rect) stays at the top" "10:0:1004:30" "$(barrect)"
read -r x y w h <<<"$(fgeo mterm)"
eq "only the strip is kept clear" "10 14" "$x $y"

echo "== reload without margin"
theme ""
key super+r; sleep 0.5
eq "flush again" "0:0:1024:30" "$(barrect)"
eq "the window comes back" "$x0 $y0 $w0 $h0" "$(fgeo mterm)"
check "no unknown theme keys" test -z "$(grep -E 'unknown (property|section setting|top-level key)' "$LOG")"

echo; echo "toolbar margin: $PASS passed, $FAIL failed"; [ "$FAIL" = 0 ]
