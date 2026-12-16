#!/usr/bin/env bash
# Cassette Deck theme test: brushed aluminium and rosewood tape decks: transport-key buttons, a foot with a jack, LED and tape-counter clock, an aluminium rail toolbar with numbered keys and a green LCD.
# Checks the theme, its bundled font and art load, the frame geometry
# (insets L14 T26 R14 B24, gap 10, 24px top toolbar), focused vs unfocused
# title bars, the toolbar (workspace buttons, clock), the title-bar buttons
# (collapse, fullscreen, close - close rightmost) and takes screenshots.
cd "$(dirname "$0")"; source ./lib.sh
LOG=/tmp/glo55-cassette-deck.log
make -C "$ROOT" -s build/glo55 || exit 1
trap 'cleanup; rm -rf "$TMP"' EXIT
TMP=$(mktemp -d)
start_x 1 1024x768
start_wm "$ROOT/test/config-cassette-deck.toml"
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
check "cassette-deck theme loaded" grep -q "themes/cassette-deck/theme.toml" "$LOG"
check "the bundled Share Tech Mono font is registered" grep -q 'font "Share Tech Mono' "$LOG"
check "every image loaded" test -z "$(grep 'cannot load image' "$LOG")"
check "no unknown theme keys" test -z "$(grep -E 'unknown (property|section setting|top-level key|side)' "$LOG")"
check "one 24px toolbar" grep -q "toolbar(s), \\[24\\]px" "$LOG"
eq "the bar's rect" "0:0:1024:24" "$(grep 'monitor 0 toolbar rect:' "$LOG" | tail -1 | sed 's/.*rect: //')"

echo "== geometry: insets L14 T26 R14 B24, gap 10"
launch_term termA; await_win termA
eq "single window client" "24 60 976 674" "$(geo termA)"
eq "its frame is the cell" "10 34 1004 724" "$(fgeo termA)"
xeyes -geometry 100x100+5+5 & await_win xeyes
xclock -geometry 100x100+5+5 & await_win xclock
launch_term termB; await_win termB; sleep 0.6
read -r fx fy fw fh <<<"$(fgeo termB)"
read -r mx my mw mh <<<"$(geo termB)"
eq "frame = client + insets" "$((mx - 14)) $((my - 26)) $((mw + 28)) $((mh + 50))" "$fx $fy $fw $fh"
check "focused window is termB (the new one)" test "$(focused)" = termB

echo "== focused vs unfocused title bars"
read -r ux uy uw uh <<<"$(fgeo xclock)"
import -window root "$TMP/now.png"
check "the focused title bar has its focused colour" near 210 212 213 "$TMP/now.png" $((fx + 6)) $((fy + 12)) 4
check "an unfocused title bar has its idle colour" near 183 185 187 "$TMP/now.png" $((ux + 6)) $((uy + 12)) 4
convert "$TMP/now.png" -crop 200x$((26 - 4))+$((fx + 8))+$((fy + 2)) +repage "$TMP/t_on.png"
convert "$TMP/now.png" -crop 200x$((26 - 4))+$((ux + 8))+$((uy + 2)) +repage "$TMP/t_off.png"
check "focused and unfocused title bars differ" differ "$TMP/t_on.png" "$TMP/t_off.png"

echo "== toolbar: workspace buttons and clock"
check "five workspace buttons were laid out" test "$(nbtn)" = 5
read -r tx ty tw th <<<"$(grep 'monitor 0 toolbar rect:' "$LOG" | tail -1 | sed 's/.*rect: //' | tr : ' ')"
convert "$TMP/now.png" -crop 60x16+$((tx + 956))+$((ty + 4)) +repage "$TMP/clock.png"
check "the clock area has text (not a flat colour)" test "$(convert "$TMP/clock.png" -format '%[fx:standard_deviation>0.05 ? 1 : 0]' info:)" = 1

# screenshots before the destructive clicks: the desktop, and a 150% closeup
# of the toolbar and the title bars
shot 97-cassette-deck-desktop.png
convert "$SHOTS/97-cassette-deck-desktop.png" -crop 1024x72+0+0 +repage -scale 150% "$SHOTS/98-cassette-deck-closeup.png"
echo "# screenshot: screenshots/98-cassette-deck-closeup.png (toolbar and title bars, 150%)"

echo "== title-bar buttons: collapse, fullscreen, close (close is rightmost)"
read -r cx cy cw ch <<<"$(fgeo xclock)"
pmove $((cx + cw - 20)) $((cy + 15)); nudge; sleep 0.4
import -window root "$TMP/hover.png"
convert "$TMP/now.png" -crop 20x20+$((cx + cw - 20 - 10))+$((cy + 15 - 10)) +repage "$TMP/c0.png"
convert "$TMP/hover.png" -crop 20x20+$((cx + cw - 20 - 10))+$((cy + 15 - 10)) +repage "$TMP/c1.png"
check "hovering close changes its face" differ "$TMP/c0.png" "$TMP/c1.png"
xdotool click 1; sleep 0.7
eq "close (rightmost button) sent xclock away" "none" "$(state xclock)"
read -r ex ey ew eh <<<"$(fgeo xeyes)"
pmove $((ex + ew - 76)) $((ey + 15)); nudge; sleep 0.3; xdotool click 1; sleep 0.7
eq "collapse rolls xeyes up to 26px" "26" "$(fgeo xeyes | awk '{print $4}')"
shot 99-cassette-deck-rolled.png
read -r fx fy fw fh <<<"$(fgeo termB)"
pmove $((fx + fw - 48)) $((fy + 15)); nudge; sleep 0.3; xdotool click 1; sleep 0.7
eq "fullscreen (middle button): termB covers the screen" "0 0 1024 768" "$(geo termB)"
xdotool key super+f; sleep 0.5
eq "mod+f toggles it back" "$mx $my $mh" "$(geo termB | awk '{print $1, $2, $4}')"

echo "== workspace buttons switch on release"
moveto 3; sleep 0.2
xdotool mousedown 1; sleep 0.3; xdotool mouseup 1; sleep 0.6
check "releasing a button switches to 'chat'" grep -q 'monitor 0: workspace "chat"' "$LOG"

echo; echo "passed $PASS, failed $FAIL"; [ "$FAIL" = 0 ]
