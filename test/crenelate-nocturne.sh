#!/usr/bin/env bash
# Crenelate Nocturne theme test: Crenelate by moonlight (it extends Crenelate): violet and midnight-blue shading, a cool moonlit rim on the iron, a glow round the red glass, and a layered moonlit-castle wallpaper, on the same ornate, shaped frames: crocketed parapets, corner spires, a crest with a rose window, buttressed sides, pendant bosses and iron-ringed gem buttons.
# Checks the theme, its bundled font and art load, the frame geometry
# (insets L16 T60 R16 B24, gap 12, 52px top toolbar), focused vs unfocused
# title bars, the toolbar (workspace buttons, clock), the title-bar buttons
# (collapse, fullscreen, close - close rightmost) and takes screenshots.
cd "$(dirname "$0")"; source ./lib.sh
LOG=/tmp/glo55-crenelate-nocturne.log
make -C "$ROOT" -s build/glo55 || exit 1
trap 'cleanup; rm -rf "$TMP"' EXIT
TMP=$(mktemp -d)
start_x 1 1024x768
start_wm "$ROOT/test/config-crenelate-nocturne.toml"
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
check "crenelate-nocturne theme loaded" grep -q "themes/crenelate-nocturne/theme.toml" "$LOG"
check "the bundled Pirata One font is registered" grep -q 'font "Pirata One' "$LOG"
check "every image loaded" test -z "$(grep 'cannot load image' "$LOG")"
check "no unknown theme keys" test -z "$(grep -E 'unknown (property|section setting|top-level key|side)' "$LOG")"
check "one 52px toolbar" grep -q "toolbar(s), \\[52\\]px" "$LOG"
eq "the bar's rect" "0:0:1024:52" "$(grep 'monitor 0 toolbar rect:' "$LOG" | tail -1 | sed 's/.*rect: //')"

echo "== geometry: insets L16 T60 R16 B24, gap 12"
launch_term termA; await_win termA
eq "single window client" "28 124 968 608" "$(geo termA)"
eq "its frame is the cell" "12 64 1000 692" "$(fgeo termA)"
xeyes -geometry 100x100+5+5 & await_win xeyes
xclock -geometry 100x100+5+5 & await_win xclock
launch_term termB; await_win termB; sleep 0.6
read -r fx fy fw fh <<<"$(fgeo termB)"
read -r mx my mw mh <<<"$(geo termB)"
eq "frame = client + insets" "$((mx - 16)) $((my - 60)) $((mw + 32)) $((mh + 84))" "$fx $fy $fw $fh"
check "focused window is termB (the new one)" test "$(focused)" = termB

echo "== focused vs unfocused title bars"
read -r ux uy uw uh <<<"$(fgeo xclock)"
import -window root "$TMP/now.png"
check "the focused title bar has its focused colour" near 169 176 210 "$TMP/now.png" $((fx + 78)) $((fy + 27)) 3
check "an unfocused title bar has its idle colour" near 96 93 128 "$TMP/now.png" $((ux + 78)) $((uy + 27)) 3
convert "$TMP/now.png" -crop 200x$((60 - 4))+$((fx + 8))+$((fy + 2)) +repage "$TMP/t_on.png"
convert "$TMP/now.png" -crop 200x$((60 - 4))+$((ux + 8))+$((uy + 2)) +repage "$TMP/t_off.png"
check "focused and unfocused title bars differ" differ "$TMP/t_on.png" "$TMP/t_off.png"

echo "== toolbar: workspace buttons and clock"
check "five workspace buttons were laid out" test "$(nbtn)" = 5
read -r tx ty tw th <<<"$(grep 'monitor 0 toolbar rect:' "$LOG" | tail -1 | sed 's/.*rect: //' | tr : ' ')"
convert "$TMP/now.png" -crop 60x20+$((tx + 54))+$((ty + 8)) +repage "$TMP/clock.png"
check "the clock area has text (not a flat colour)" test "$(convert "$TMP/clock.png" -format '%[fx:standard_deviation>0.05 ? 1 : 0]' info:)" = 1

# screenshots before the destructive clicks: the desktop, and a 150% closeup
# of the toolbar and the title bars
shot 115-crenelate-nocturne-desktop.png
convert "$SHOTS/115-crenelate-nocturne-desktop.png" -crop 1024x136+0+0 +repage -scale 150% "$SHOTS/116-crenelate-nocturne-closeup.png"
echo "# screenshot: screenshots/116-crenelate-nocturne-closeup.png (toolbar and title bars, 150%)"

echo "== title-bar buttons: collapse, fullscreen, close (close is rightmost)"
read -r cx cy cw ch <<<"$(fgeo xclock)"
pmove $((cx + cw - 47)) $((cy + 44)); nudge; sleep 0.4
import -window root "$TMP/hover.png"
convert "$TMP/now.png" -crop 20x20+$((cx + cw - 47 - 10))+$((cy + 44 - 10)) +repage "$TMP/c0.png"
convert "$TMP/hover.png" -crop 20x20+$((cx + cw - 47 - 10))+$((cy + 44 - 10)) +repage "$TMP/c1.png"
check "hovering close changes its face" differ "$TMP/c0.png" "$TMP/c1.png"
xdotool click 1; sleep 0.7
eq "close (rightmost button) sent xclock away" "none" "$(state xclock)"
read -r ex ey ew eh <<<"$(fgeo xeyes)"
pmove $((ex + ew - 95)) $((ey + 44)); nudge; sleep 0.3; xdotool click 1; sleep 0.7
eq "collapse rolls xeyes up to 60px" "60" "$(fgeo xeyes | awk '{print $4}')"
shot 117-crenelate-nocturne-rolled.png
read -r fx fy fw fh <<<"$(fgeo termB)"
pmove $((fx + fw - 71)) $((fy + 44)); nudge; sleep 0.3; xdotool click 1; sleep 0.7
eq "fullscreen (middle button): termB covers the screen" "0 0 1024 768" "$(geo termB)"
xdotool key super+f; sleep 0.5
eq "mod+f toggles it back" "$mx $my $mh" "$(geo termB | awk '{print $1, $2, $4}')"

echo "== workspace buttons switch on release"
moveto 3; sleep 0.2
xdotool mousedown 1; sleep 0.3; xdotool mouseup 1; sleep 0.6
check "releasing a button switches to 'chat'" grep -q 'monitor 0: workspace "chat"' "$LOG"


echo "== the shaped toolbar: its pendants hang free over the wallpaper"
ROOTWIN=$(xwininfo -root | awk '/Window id:/ {print $4}')
under() { pmove "$1" "$2"; sleep 0.2; xdotool getmouselocation --shell | sed -n 's/^WINDOW=//p'; }
check "between two pendants is the root window" test "$((ROOTWIN))" = "$(( $(under 68 48) ))"
check "a pendant's blood-drop tip is the toolbar" test "$((ROOTWIN))" != "$(( $(under 79 44) ))"
check "the beam above them is the toolbar" test "$((ROOTWIN))" != "$(( $(under 68 20) ))"
echo "== the shaped frame: the sky shows through the parapet"
xdotool key super+1; sleep 0.8
read -r fx fy fw fh <<<"$(fgeo termB)"
check "beside a parapet pinnacle (termB is top-left) the root window shows" test "$((ROOTWIN))" = "$(( $(under $((fx + 34)) $((fy + 6))) ))"
check "the crest's finial cross is part of the frame" test "$((ROOTWIN))" != "$(( $(under $((fx + fw / 2 - 1)) $((fy + 2))) ))"
echo "== it is Crenelate underneath, by night"
check "the theme only extends Crenelate: no window or toolbar tables of its own" test -z "$(grep -E '^\[+(windows|toolbars)' "$ROOT/themes/crenelate-nocturne/theme.toml")"
import -window root "$TMP/night.png"
read -r nr ng nb <<<"$(convert "$TMP/night.png" -format '%[fx:int(255*p{68,48}.r)] %[fx:int(255*p{68,48}.g)] %[fx:int(255*p{68,48}.b)]' info:)"
check "the wallpaper between the pendants is night blue (b $nb > r $nr)" test "$nb" -gt "$nr"

echo; echo "passed $PASS, failed $FAIL"; [ "$FAIL" = 0 ]
