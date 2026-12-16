#!/usr/bin/env bash
# Frame backgrounds: background_scale = "frame" with background_slice lays
# the wallpaper out as a 9-slice per monitor: corners copied 1:1, edges and
# the middle tiled, so a painted screen border fits any resolution.
cd "$(dirname "$0")"; source ./lib.sh
LOG=/tmp/glo55-frame-background.log
make -C "$ROOT" -s build/glo55 || exit 1
trap 'cleanup; rm -rf "$TMP"' EXIT
TMP=$(mktemp -d)

# a 60x60 frame: 20px corners red / green / blue / yellow, magenta top and
# bottom edges, cyan left and right edges, grey middle
convert -size 60x60 xc:'#808080' \
    -fill '#ff00ff' -draw 'rectangle 20,0 39,19' -draw 'rectangle 20,40 39,59' \
    -fill '#00ffff' -draw 'rectangle 0,20 19,39' -draw 'rectangle 40,20 59,39' \
    -fill '#ff0000' -draw 'rectangle 0,0 19,19' -fill '#00ff00' -draw 'rectangle 40,0 59,19' \
    -fill '#0000ff' -draw 'rectangle 0,40 19,59' -fill '#ffff00' -draw 'rectangle 40,40 59,59' \
    "$TMP/frame.png"

cat >"$TMP/config.toml" <<CFG
[general]
theme = "$TMP/theme.toml"

[[monitors]]
workspaces = ["main"]

[[monitors]]
workspaces = ["side"]

[keybindings]
"Mod+Shift+q" = "quit"
CFG

cat >"$TMP/theme.toml" <<THEME
background       = "$TMP/frame.png"
background_scale = "frame"
background_slice = [20, 20, 20, 20]

[[windows]]
border_width = 2

[windows.background]
type = "solid"
fore = "#404040"

[[toolbars]]
height = 10

[toolbars.bg]
type = "solid"
fore = "#202020"
THEME

px() { # px X Y: the root background's colour there
    convert "$TMP/root.png" -format '#%[hex:p{'"$1,$2"'}]' info: | tr 'A-F' 'a-f' | cut -c1-7; }
corners() { # corners X0 W H LABEL: check one monitor's 9-slice
    local x0=$1 w=$2 h=$3 l=$4
    eq "$l top-left corner" "#ff0000" "$(px $((x0 + 5)) 15)"
    eq "$l top-right corner" "#00ff00" "$(px $((x0 + w - 5)) 15)"
    eq "$l bottom-left corner" "#0000ff" "$(px $((x0 + 5)) $((h - 5)))"
    eq "$l bottom-right corner" "#ffff00" "$(px $((x0 + w - 5)) $((h - 5)))"
    eq "$l top edge tiles" "#ff00ff" "$(px $((x0 + w / 2)) 15)"
    eq "$l left edge tiles" "#00ffff" "$(px $((x0 + 5)) $((h / 2)))"
    eq "$l right edge tiles" "#00ffff" "$(px $((x0 + w - 5)) $((h / 2)))"
    eq "$l middle tiles" "#808080" "$(px $((x0 + w / 2)) $((h / 2)))"
}

echo "== two 800x600 monitors: a frame each"
start_x 2 800x600
start_wm "$TMP/config.toml"
sleep 0.5
# (each Xvfb screen has its own root: capture them one at a time)
import -window root "$TMP/root.png"
corners 0 800 600 "left monitor"
import -display "$D.1" -window root "$TMP/root.png"
corners 0 800 600 "right monitor"
key super+shift+q
cleanup

echo "== one 1366x768 monitor"
cat >"$TMP/config.toml" <<CFG
[general]
theme = "$TMP/theme.toml"

[[monitors]]
workspaces = ["main"]

[keybindings]
"Mod+Shift+q" = "quit"
CFG
start_x 1 1366x768
start_wm "$TMP/config.toml"
sleep 0.5
import -window root "$TMP/root.png"
corners 0 1366 768 "1366x768"
key super+shift+q

echo "frame background: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
