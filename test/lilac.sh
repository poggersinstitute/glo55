#!/usr/bin/env bash
# Lilac theme test: crisp Windows 3.1 / 95 style windows in a dusty lilac-grey: a dark plum outline, a raised frame band and a thin inner line (the classic double-line frame), square corners, a lilac title row with an inset bevel, a floating portrait document sheet with a thin shadow, a staggered double rule under the title, bevelled square buttons (a dusty-rose close), and a bevelled carmine (or ocher) toolbar with mustard lettering on a mint-green grid.
# Checks the theme, its bundled font and art load, the frame geometry
# (insets L9 T41 R9 B9, gap 10, 36px top toolbar), focused vs unfocused
# title bars, the toolbar (workspace buttons, clock), the title-bar buttons
# (collapse, fullscreen, close - close rightmost) and takes screenshots.
cd "$(dirname "$0")"; source ./lib.sh
LOG=/tmp/glo55-lilac.log
make -C "$ROOT" -s build/glo55 || exit 1
trap 'cleanup; rm -rf "$TMP"' EXIT
TMP=$(mktemp -d)
start_x 1 1024x768
start_wm "$ROOT/test/config-lilac.toml"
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
check "lilac theme loaded" grep -q "themes/lilac/theme.toml" "$LOG"
check "the bundled Arimo font is registered" grep -q 'font "Arimo' "$LOG"
check "every image loaded" test -z "$(grep 'cannot load image' "$LOG")"
check "no unknown theme keys" test -z "$(grep -E 'unknown (property|section setting|top-level key|side)' "$LOG")"
check "one 36px toolbar" grep -q "toolbar(s), \\[36\\]px" "$LOG"
eq "the bar's rect" "10:10:1004:36" "$(grep 'monitor 0 toolbar rect:' "$LOG" | tail -1 | sed 's/.*rect: //')"

echo "== geometry: insets L9 T41 R9 B9, gap 10"
launch_term termA; await_win termA
eq "single window client" "19 97 986 652" "$(geo termA)"
eq "its frame is the cell" "10 56 1004 702" "$(fgeo termA)"
xeyes -geometry 100x100+5+5 & await_win xeyes
xclock -geometry 100x100+5+5 & await_win xclock
launch_term termB; await_win termB; sleep 0.6
read -r fx fy fw fh <<<"$(fgeo termB)"
read -r mx my mw mh <<<"$(geo termB)"
eq "frame = client + insets" "$((mx - 9)) $((my - 41)) $((mw + 18)) $((mh + 50))" "$fx $fy $fw $fh"
check "focused window is termB (the new one)" test "$(focused)" = termB

echo "== focused vs unfocused title bars"
read -r ux uy uw uh <<<"$(fgeo xclock)"
import -window root "$TMP/now.png"
check "the focused title bar has its focused colour" near 187 172 182 "$TMP/now.png" $((fx + 44)) $((fy + 24)) 3
check "an unfocused title bar has its idle colour" near 199 190 196 "$TMP/now.png" $((ux + 44)) $((uy + 24)) 3
convert "$TMP/now.png" -crop 200x$((41 - 4))+$((fx + 8))+$((fy + 2)) +repage "$TMP/t_on.png"
convert "$TMP/now.png" -crop 200x$((41 - 4))+$((ux + 8))+$((uy + 2)) +repage "$TMP/t_off.png"
check "focused and unfocused title bars differ" differ "$TMP/t_on.png" "$TMP/t_off.png"

echo "== toolbar: workspace buttons and clock"
check "five workspace buttons were laid out" test "$(nbtn)" = 5
read -r tx ty tw th <<<"$(grep 'monitor 0 toolbar rect:' "$LOG" | tail -1 | sed 's/.*rect: //' | tr : ' ')"
convert "$TMP/now.png" -crop 60x22+$((tx + 814))+$((ty + 6)) +repage "$TMP/clock.png"
check "the clock area has text (not a flat colour)" test "$(convert "$TMP/clock.png" -format '%[fx:standard_deviation>0.05 ? 1 : 0]' info:)" = 1

# screenshots before the destructive clicks: the desktop, and a 150% closeup
# of the toolbar and the title bars
shot 124-lilac-desktop.png
convert "$SHOTS/124-lilac-desktop.png" -crop 1024x109+0+0 +repage -scale 150% "$SHOTS/125-lilac-closeup.png"
echo "# screenshot: screenshots/125-lilac-closeup.png (toolbar and title bars, 150%)"

echo "== title-bar buttons: collapse, fullscreen, close (close is rightmost)"
read -r cx cy cw ch <<<"$(fgeo xclock)"
pmove $((cx + cw - 24)) $((cy + 24)); nudge; sleep 0.4
import -window root "$TMP/hover.png"
convert "$TMP/now.png" -crop 20x20+$((cx + cw - 24 - 10))+$((cy + 24 - 10)) +repage "$TMP/c0.png"
convert "$TMP/hover.png" -crop 20x20+$((cx + cw - 24 - 10))+$((cy + 24 - 10)) +repage "$TMP/c1.png"
check "hovering close changes its face" differ "$TMP/c0.png" "$TMP/c1.png"
xdotool click 1; sleep 0.7
eq "close (rightmost button) sent xclock away" "none" "$(state xclock)"
read -r ex ey ew eh <<<"$(fgeo xeyes)"
pmove $((ex + ew - 78)) $((ey + 24)); nudge; sleep 0.3; xdotool click 1; sleep 0.7
eq "collapse rolls xeyes up to 50px" "50" "$(fgeo xeyes | awk '{print $4}')"
shot 126-lilac-rolled.png
read -r fx fy fw fh <<<"$(fgeo termB)"
pmove $((fx + fw - 51)) $((fy + 24)); nudge; sleep 0.3; xdotool click 1; sleep 0.7
eq "fullscreen (middle button): termB covers the screen" "0 0 1024 768" "$(geo termB)"
xdotool key super+f; sleep 0.5
eq "mod+f toggles it back" "$mx $my $mh" "$(geo termB | awk '{print $1, $2, $4}')"

echo "== workspace buttons switch on release"
moveto 3; sleep 0.2
xdotool mousedown 1; sleep 0.3; xdotool mouseup 1; sleep 0.6
check "releasing a button switches to 'chat'" grep -q 'monitor 0: workspace "chat"' "$LOG"


echo "== the frame: square corners, nothing cut away"
ROOTWIN=$(xwininfo -root | awk '/Window id:/ {print $4}')
under() { pmove "$1" "$2"; sleep 0.2; xdotool getmouselocation --shell | sed -n 's/^WINDOW=//p'; }
xdotool key super+1; sleep 0.8
read -r fx fy fw fh <<<"$(fgeo termB)"
check "the very corner pixel is the frame (square corners)" test "$((ROOTWIN))" != "$(( $(under $fx $fy) ))"
import -window root "$TMP/sq.png"
check "the top-left corner pixel is the dark plum outline" near 28 15 26 "$TMP/sq.png" $fx $fy 14
check "the close button's face is dusty rose" near 214 146 159 "$TMP/sq.png" $((fx + fw - 30)) $((fy + 30)) 14
echo "== the title row: a floating sheet with a shadow, a staggered double rule"
check "the sheet's top breaks over the row's top line" near 104 92 102 "$TMP/sq.png" $((fx + 20)) $((fy + 6)) 14
check "frame colour between the border and the sheet (it floats)" near 187 172 182 "$TMP/sq.png" $((fx + 12)) $((fy + 20)) 14
check "the sheet's thin shadow, down-right" near 78 64 75 "$TMP/sq.png" $((fx + 35)) $((fy + 33)) 14
check "line A runs along the row" near 28 15 26 "$TMP/sq.png" $((fx + 200)) $((fy + 30)) 14
check "line B runs under it" near 78 64 75 "$TMP/sq.png" $((fx + 200)) $((fy + 34)) 14
check "frame colour between the two lines" near 187 172 182 "$TMP/sq.png" $((fx + 200)) $((fy + 32)) 14
check "line A reaches to just before the buttons" near 28 15 26 "$TMP/sq.png" $((fx + fw - 96)) $((fy + 30)) 14
check "and stops there" near 187 172 182 "$TMP/sq.png" $((fx + fw - 92)) $((fy + 30)) 14
check "the wallpaper is the panes' mint green" near 146 168 169 "$TMP/sq.png" 5 400 14
echo "== the whole square of a button takes the click"
pmove $((fx + fw - 63 + 1)) $((fy + 13)); nudge; sleep 0.3; xdotool click 1; sleep 0.7
eq "a click in the fullscreen square's corner: termB covers the screen" "0 0 1024 768" "$(geo termB)"
xdotool key super+f; sleep 0.6
echo "== the toolbar's red: carmine by default, ocher through the toolbar var"
import -window root "$TMP/carmine.png"
read -r cr cg cb <<<"$(px "$TMP/carmine.png" 440 25)"
check "the default bar is carmine (r $cr, g $cg < 60)" test "$cr" -gt 140 -a "$cg" -lt 60
mkdir -p "$TMP/v/themes" "$TMP/v/test"; cp -R "$ROOT/themes/lilac" "$TMP/v/themes/"; cp "$ROOT/test/config-lilac.toml" "$TMP/v/test/"
sed -i 's/^toolbar *= "carmine"/toolbar = "ocher"/' "$TMP/v/themes/lilac/theme.toml"
check "the copy asks for ocher" grep -q '^toolbar = "ocher"' "$TMP/v/themes/lilac/theme.toml"
kill "$WMPID"; wait "$WMPID" 2>/dev/null; start_wm "$TMP/v/test/config-lilac.toml"; sleep 0.8
check "the ocher copy loaded with every image" test -z "$(grep 'cannot load image' "$LOG")" -a -n "$(grep "loaded theme $TMP/v/test/../themes/lilac/theme.toml" "$LOG")"
import -window root "$TMP/ocher.png"
read -r or og ob <<<"$(px "$TMP/ocher.png" 440 25)"
check "the bar is now ocher (r $or, g $og between 60 and 120)" test "$or" -gt 140 -a "$og" -ge 60 -a "$og" -le 120
echo "== the toolbar floats, spaced like the windows (margin = "gap")"
read -r bx by bw bh <<<"$(grep 'monitor 0 toolbar rect:' "$LOG" | tail -1 | sed 's/.*rect: //' | tr : ' ')"
eq "the bar is a gap off the top and the sides" "10 10 1004" "$bx $by $bw"
check "above the bar is the desktop, not the bar" test "$((ROOTWIN))" = "$(( $(under 200 5) ))"
check "the bar's top-left pixel is its plum outline" near 28 15 26 "$TMP/ocher.png" 10 10 14
check "its top-right pixel too: the end is closed" near 28 15 26 "$TMP/ocher.png" 1013 10 14

echo; echo "passed $PASS, failed $FAIL"; [ "$FAIL" = 0 ]
