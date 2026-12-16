#!/usr/bin/env bash
# Riso theme test: lofi, hand-inked retro windows: thick wobbly navy ink, flat beige title bars with an app icon, square inked buttons (a brick-red close), halftone cel shading and a solid offset print shadow, and an illustrated carmine (or ocher) toolbar with yellow lettering on a lavender grid.
# Checks the theme, its bundled font and art load, the frame geometry
# (insets L11 T38 R16 B16, gap 10, 40px top toolbar), focused vs unfocused
# title bars, the toolbar (workspace buttons, clock), the title-bar buttons
# (collapse, fullscreen, close - close rightmost) and takes screenshots.
cd "$(dirname "$0")"; source ./lib.sh
LOG=/tmp/glo55-riso.log
make -C "$ROOT" -s build/glo55 || exit 1
trap 'cleanup; rm -rf "$TMP"' EXIT
TMP=$(mktemp -d)
start_x 1 1024x768
start_wm "$ROOT/test/config-riso.toml"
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
check "riso theme loaded" grep -q "themes/riso/theme.toml" "$LOG"
check "the bundled Sniglet font is registered" grep -q 'font "Sniglet' "$LOG"
check "every image loaded" test -z "$(grep 'cannot load image' "$LOG")"
check "no unknown theme keys" test -z "$(grep -E 'unknown (property|section setting|top-level key|side)' "$LOG")"
check "one 40px toolbar" grep -q "toolbar(s), \\[40\\]px" "$LOG"
eq "the bar's rect" "0:0:1024:40" "$(grep 'monitor 0 toolbar rect:' "$LOG" | tail -1 | sed 's/.*rect: //')"

echo "== geometry: insets L11 T38 R16 B16, gap 10"
launch_term termA; await_win termA
eq "single window client" "21 88 977 654" "$(geo termA)"
eq "its frame is the cell" "10 50 1004 708" "$(fgeo termA)"
xeyes -geometry 100x100+5+5 & await_win xeyes
xclock -geometry 100x100+5+5 & await_win xclock
launch_term termB; await_win termB; sleep 0.6
read -r fx fy fw fh <<<"$(fgeo termB)"
read -r mx my mw mh <<<"$(geo termB)"
eq "frame = client + insets" "$((mx - 11)) $((my - 38)) $((mw + 27)) $((mh + 54))" "$fx $fy $fw $fh"
check "focused window is termB (the new one)" test "$(focused)" = termB

echo "== focused vs unfocused title bars"
read -r ux uy uw uh <<<"$(fgeo xclock)"
import -window root "$TMP/now.png"
check "the focused title bar has its focused colour" near 212 203 187 "$TMP/now.png" $((fx + 34)) $((fy + 20)) 3
check "an unfocused title bar has its idle colour" near 224 219 210 "$TMP/now.png" $((ux + 34)) $((uy + 20)) 3
convert "$TMP/now.png" -crop 200x$((38 - 4))+$((fx + 8))+$((fy + 2)) +repage "$TMP/t_on.png"
convert "$TMP/now.png" -crop 200x$((38 - 4))+$((ux + 8))+$((uy + 2)) +repage "$TMP/t_off.png"
check "focused and unfocused title bars differ" differ "$TMP/t_on.png" "$TMP/t_off.png"

echo "== toolbar: workspace buttons and clock"
check "five workspace buttons were laid out" test "$(nbtn)" = 5
read -r tx ty tw th <<<"$(grep 'monitor 0 toolbar rect:' "$LOG" | tail -1 | sed 's/.*rect: //' | tr : ' ')"
convert "$TMP/now.png" -crop 54x20+$((tx + 874))+$((ty + 5)) +repage "$TMP/clock.png"
check "the clock area has text (not a flat colour)" test "$(convert "$TMP/clock.png" -format '%[fx:standard_deviation>0.05 ? 1 : 0]' info:)" = 1

# screenshots before the destructive clicks: the desktop, and a 150% closeup
# of the toolbar and the title bars
shot 121-riso-desktop.png
convert "$SHOTS/121-riso-desktop.png" -crop 1024x100+0+0 +repage -scale 150% "$SHOTS/122-riso-closeup.png"
echo "# screenshot: screenshots/122-riso-closeup.png (toolbar and title bars, 150%)"

echo "== title-bar buttons: collapse, fullscreen, close (close is rightmost)"
read -r cx cy cw ch <<<"$(fgeo xclock)"
pmove $((cx + cw - 25)) $((cy + 20)); nudge; sleep 0.4
import -window root "$TMP/hover.png"
convert "$TMP/now.png" -crop 20x20+$((cx + cw - 25 - 10))+$((cy + 20 - 10)) +repage "$TMP/c0.png"
convert "$TMP/hover.png" -crop 20x20+$((cx + cw - 25 - 10))+$((cy + 20 - 10)) +repage "$TMP/c1.png"
check "hovering close changes its face" differ "$TMP/c0.png" "$TMP/c1.png"
xdotool click 1; sleep 0.7
eq "close (rightmost button) sent xclock away" "none" "$(state xclock)"
read -r ex ey ew eh <<<"$(fgeo xeyes)"
pmove $((ex + ew - 77)) $((ey + 20)); nudge; sleep 0.3; xdotool click 1; sleep 0.7
eq "collapse rolls xeyes up to 54px" "54" "$(fgeo xeyes | awk '{print $4}')"
shot 123-riso-rolled.png
read -r fx fy fw fh <<<"$(fgeo termB)"
pmove $((fx + fw - 51)) $((fy + 20)); nudge; sleep 0.3; xdotool click 1; sleep 0.7
eq "fullscreen (middle button): termB covers the screen" "0 0 1024 768" "$(geo termB)"
xdotool key super+f; sleep 0.5
eq "mod+f toggles it back" "$mx $my $mh" "$(geo termB | awk '{print $1, $2, $4}')"

echo "== workspace buttons switch on release"
moveto 3; sleep 0.2
xdotool mousedown 1; sleep 0.3; xdotool mouseup 1; sleep 0.6
check "releasing a button switches to 'chat'" grep -q 'monitor 0: workspace "chat"' "$LOG"


echo "== the shaped frame: the offset print shadow is cut where it starts"
ROOTWIN=$(xwininfo -root | awk '/Window id:/ {print $4}')
under() { pmove "$1" "$2"; sleep 0.2; xdotool getmouselocation --shell | sed -n 's/^WINDOW=//p'; }
isroot() { test "$((ROOTWIN))" = "$(( $(under "$1" "$2") ))"; }
notroot() { test "$((ROOTWIN))" != "$(( $(under "$1" "$2") ))"; }
xdotool key super+1; sleep 0.8
read -r fx fy fw fh <<<"$(fgeo termB)"
check "above the shadow's start, at the top-right, is the root window" isroot $((fx + fw - 2)) $((fy + 1))
check "the shadow down the right side is part of the frame" notroot $((fx + fw - 2)) $((fy + 40))
check "left of the shadow's start, at the bottom-left, is the root window" isroot $((fx + 1)) $((fy + fh - 2))
check "the rounded top-left corner is cut away" isroot $fx $fy
echo "== the whole square of a button takes the click"
pmove $((fx + fw - 62 + 1)) $((fy + 11)); nudge; sleep 0.3; xdotool click 1; sleep 0.7
eq "a click in the fullscreen square's corner: termB covers the screen" "0 0 1024 768" "$(geo termB)"
xdotool key super+f; sleep 0.6
echo "== the toolbar's red: carmine by default, ocher through the toolbar var"
import -window root "$TMP/carmine.png"
read -r cr cg cb <<<"$(px "$TMP/carmine.png" 440 12)"
check "the default bar is carmine (r $cr, g $cg < 60)" test "$cr" -gt 150 -a "$cg" -lt 60
mkdir -p "$TMP/v/themes" "$TMP/v/test"; cp -R "$ROOT/themes/riso" "$TMP/v/themes/"; cp "$ROOT/test/config-riso.toml" "$TMP/v/test/"
sed -i 's/^toolbar *= "carmine"/toolbar = "ocher"/' "$TMP/v/themes/riso/theme.toml"
check "the copy asks for ocher" grep -q '^toolbar = "ocher"' "$TMP/v/themes/riso/theme.toml"
kill "$WMPID"; wait "$WMPID" 2>/dev/null; start_wm "$TMP/v/test/config-riso.toml"; sleep 0.8
check "the ocher copy loaded with every image" test -z "$(grep 'cannot load image' "$LOG")" -a -n "$(grep "loaded theme $TMP/v/test/../themes/riso/theme.toml" "$LOG")"
import -window root "$TMP/ocher.png"
read -r or og ob <<<"$(px "$TMP/ocher.png" 440 12)"
check "the bar is now ocher (r $or, g $og between 60 and 110)" test "$or" -gt 150 -a "$og" -ge 60 -a "$og" -le 110

echo; echo "passed $PASS, failed $FAIL"; [ "$FAIL" = 0 ]
