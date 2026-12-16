#!/usr/bin/env bash
# Red Velvet theme test: original gothic ironwork: iron title plates with finials and a pointed-arch crest, faceted gem buttons and an iron lintel toolbar.
# Checks the theme, its bundled font and art load, the frame geometry
# (insets L7 T34 R7 B7, gap 10, 36px top toolbar), focused vs unfocused
# title bars, the toolbar (workspace buttons, clock), the title-bar buttons
# (collapse, fullscreen, close - close rightmost) and takes screenshots.
cd "$(dirname "$0")"; source ./lib.sh
LOG=/tmp/glo55-red-velvet.log
make -C "$ROOT" -s build/glo55 || exit 1
trap 'cleanup; rm -rf "$TMP"' EXIT
TMP=$(mktemp -d)
start_x 1 1024x768
start_wm "$ROOT/test/config-red-velvet.toml"
await_win() { for _ in $(seq 60); do [ "$(state "$1")" = IsViewable ] && return; sleep 0.1; done; }
px() { convert "$1" -depth 8 -format "%[fx:int(255*p{$2,$3}.r+0.5)] %[fx:int(255*p{$2,$3}.g+0.5)] %[fx:int(255*p{$2,$3}.b+0.5)]" info:; }
# near R G B FILE X Y TOL
near() { local r g b; read -r r g b <<<"$(px "$4" "$5" "$6")"
         awk -v r="$r" -v g="$g" -v b="$b" -v er="$1" -v eg="$2" -v eb="$3" -v t="$7" \
             'BEGIN{dr=r-er;dg=g-eg;db=b-eb; if(dr<0)dr=-dr; if(dg<0)dg=-dg; if(db<0)db=-db; exit !((dr<=t)&&(dg<=t)&&(db<=t))}'
}
differ() { [ "$(compare -metric AE "$1" "$2" null: 2>&1 | awk '{print $1}')" != 0 ]; }
btn() { local items x y w h; IFS=',' read -ra items <<<"$(grep "monitor 0 toolbar workspace buttons:" "$LOG" | tail -1 | sed 's/.*buttons: //')"
        IFS=':' read -r x y w h <<<"${items[$1]}"; echo "$x $y $w $h"; }
nbtn() { grep 'monitor 0 toolbar workspace buttons:' "$LOG" | tail -1 | sed 's/.*buttons: //' | tr ',' '\n' | grep -c .; }
moveto() { read -r tx ty tw th <<<"$(grep 'monitor 0 toolbar rect:' "$LOG" | tail -1 | sed 's/.*rect: //' | tr : ' ')"
           read -r x y w h <<<"$(btn "$1")"
           pmove $((tx + x + w/2)) $((ty + y + h/2)); sleep 0.35; }

echo "== theme loaded; font and images"
check "red-velvet theme loaded" grep -q "themes/red-velvet/theme.toml" "$LOG"
check "the bundled Cinzel font is registered" grep -q 'font "Cinzel' "$LOG"
check "every image loaded" test -z "$(grep 'cannot load image' "$LOG")"
check "no unknown theme keys" test -z "$(grep -E 'unknown (property|section setting|top-level key|side)' "$LOG")"
check "one 36px toolbar" grep -q "toolbar(s), \\[36\\]px" "$LOG"
eq "the bar's rect" "0:0:1024:36" "$(grep 'monitor 0 toolbar rect:' "$LOG" | tail -1 | sed 's/.*rect: //')"

echo "== geometry: insets L7 T34 R7 B7, gap 10"
launch_term termA; await_win termA
eq "single window client" "17 80 990 671" "$(geo termA)"
eq "its frame is the cell" "10 46 1004 712" "$(fgeo termA)"
xeyes -geometry 100x100+5+5 & await_win xeyes
xclock -geometry 100x100+5+5 & await_win xclock
launch_term termB; await_win termB; sleep 0.6
read -r fx fy fw fh <<<"$(fgeo termB)"
read -r mx my mw mh <<<"$(geo termB)"
eq "frame = client + insets" "$((mx - 7)) $((my - 34)) $((mw + 14)) $((mh + 41))" "$fx $fy $fw $fh"
check "focused window is termB (the new one)" test "$(focused)" = termB

echo "== focused vs unfocused title bars"
read -r ux uy uw uh <<<"$(fgeo xclock)"
import -window root "$TMP/now.png"
check "the focused title bar has its focused colour" near 34 21 24 "$TMP/now.png" $((fx + 24)) $((fy + 22)) 3
check "an unfocused title bar has its idle colour" near 31 28 29 "$TMP/now.png" $((ux + 24)) $((uy + 22)) 3
convert "$TMP/now.png" -crop 200x$((34 - 4))+$((fx + 8))+$((fy + 2)) +repage "$TMP/t_on.png"
convert "$TMP/now.png" -crop 200x$((34 - 4))+$((ux + 8))+$((uy + 2)) +repage "$TMP/t_off.png"
check "focused and unfocused title bars differ" differ "$TMP/t_on.png" "$TMP/t_off.png"

echo "== toolbar: workspace buttons and clock"
check "five workspace buttons were laid out" test "$(nbtn)" = 5
read -r tx ty tw th <<<"$(grep 'monitor 0 toolbar rect:' "$LOG" | tail -1 | sed 's/.*rect: //' | tr : ' ')"
convert "$TMP/now.png" -crop 60x22+$((tx + 16))+$((ty + 8)) +repage "$TMP/clock.png"
check "the clock area has text (not a flat colour)" test "$(convert "$TMP/clock.png" -format '%[fx:standard_deviation>0.05 ? 1 : 0]' info:)" = 1

# screenshots before the destructive clicks: the desktop, and a 150% closeup
# of the toolbar and the title bars
shot 94-red-velvet-desktop.png
convert "$SHOTS/94-red-velvet-desktop.png" -crop 1024x92+0+0 +repage -scale 150% "$SHOTS/95-red-velvet-closeup.png"
echo "# screenshot: screenshots/95-red-velvet-closeup.png (toolbar and title bars, 150%)"

echo "== title-bar buttons: collapse, fullscreen, close (close is rightmost)"
read -r cx cy cw ch <<<"$(fgeo xclock)"
pmove $((cx + cw - 22)) $((cy + 20)); nudge; sleep 0.4
import -window root "$TMP/hover.png"
convert "$TMP/now.png" -crop 20x20+$((cx + cw - 22 - 10))+$((cy + 20 - 10)) +repage "$TMP/c0.png"
convert "$TMP/hover.png" -crop 20x20+$((cx + cw - 22 - 10))+$((cy + 20 - 10)) +repage "$TMP/c1.png"
check "hovering close changes its face" differ "$TMP/c0.png" "$TMP/c1.png"
xdotool click 1; sleep 0.7
eq "close (rightmost button) sent xclock away" "none" "$(state xclock)"
read -r ex ey ew eh <<<"$(fgeo xeyes)"
pmove $((ex + ew - 62)) $((ey + 20)); nudge; sleep 0.3; xdotool click 1; sleep 0.7
eq "collapse rolls xeyes up to 34px" "34" "$(fgeo xeyes | awk '{print $4}')"
shot 96-red-velvet-rolled.png
read -r fx fy fw fh <<<"$(fgeo termB)"
pmove $((fx + fw - 42)) $((fy + 20)); nudge; sleep 0.3; xdotool click 1; sleep 0.7
eq "fullscreen (middle button): termB covers the screen" "0 0 1024 768" "$(geo termB)"
xdotool key super+f; sleep 0.5
eq "mod+f toggles it back" "$mx $my $mh" "$(geo termB | awk '{print $1, $2, $4}')"

echo "== workspace buttons switch on release"
moveto 3; sleep 0.2
xdotool mousedown 1; sleep 0.3; xdotool mouseup 1; sleep 0.6
check "releasing a button switches to 'chat'" grep -q 'monitor 0: workspace "chat"' "$LOG"

echo; echo "passed $PASS, failed $FAIL"; [ "$FAIL" = 0 ]
