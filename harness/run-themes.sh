#!/usr/bin/env bash
# run-themes.sh [--all | NAME...]: runs glo55's own theme tests (test/THEME.sh)
# against the Qaldron build in build/glo55, each in a fresh headless Xvfb, with
# the stand-in X tools in harness/bin. With no names it runs every theme;
# --all adds glo55's feature tests that run on one screen (reload and
# restart, floating windows, margins, shaped, multiple and floating toolbars, frame
# backgrounds, stress, Unicode titles and fonts, make install). NAME may be a
# theme or a feature test (test/NAME.sh).
#
# --all also runs multimonitor.sh and workspace_buttons.sh, which need two
# monitors side by side: Xvfb puts every screen of its own at 0,0, so
# harness/bin/Xvfb (xvfb-randr.sh) gives them one wide screen split into two
# RandR monitors instead. monitor_hotplug.sh (monitors resized, plugged in
# and unplugged with RandR while glo55 runs) needs xrandr too; without it
# these three are left out.
# mono_text.sh (text with antialiasing off) runs in --all too.
# Logs go to harness/results/THEME.log; a summary is printed at the end and
# kept in harness/results/summary.txt.
#
# Needs: Xvfb, ImageMagick (import, convert, compare), python3, bash, awk,
# xrandr for the two-monitor tests, and a build from ./build.sh.
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
ALL="default bluesteel fossils corpo fresh-breath geo55 pinkline hyper-aero red-velvet cassette-deck paper
     moss sekai-pop marigold crenelate crenelate-nocturne bareblood riso lilac"
FEATURES="session floating screen_margins shaped_toolbar multiple_toolbars toolbar_margin frame_background stress unicode install"
MONITORS="multimonitor workspace_buttons monitor_hotplug"
if [ "$1" = --all ]; then
  THEMES="$ALL $FEATURES mono_text"
  if command -v xrandr >/dev/null; then THEMES="$THEMES $MONITORS"
  else echo "(no xrandr: $MONITORS left out)"; fi
else THEMES=${*:-$ALL}; fi

[ -x "$ROOT/build/glo55" ] || { echo "no build/glo55: run ./build.sh first"; exit 2; }
command -v Xvfb >/dev/null || { echo "Xvfb is needed"; exit 2; }
command -v convert >/dev/null || { echo "ImageMagick is needed"; exit 2; }

export PATH="$HERE/bin:$PATH" NESTED_DISPLAY="${NESTED_DISPLAY:-:9}"
# headless unless asked for Xephyr (HEADLESS= with DISPLAY set and Xephyr on PATH)
if [ -z "${XEPHYR:-}" ]; then export HEADLESS=1; unset DISPLAY; fi
mkdir -p "$HERE/results"
: >"$HERE/results/summary.txt"
failed=0
for t in $THEMES; do
  # the default theme has no theme script of its own: the functional test
  # drives it (config-default.toml)
  script="$ROOT/test/$t.sh"; [ "$t" = default ] && script="$ROOT/test/functional.sh"
  log="$HERE/results/$t.log"
  timeout 300 bash "$script" >"$log" 2>&1
  status=$?
  pass=$(grep -c '^PASS:' "$log"); fail=$(grep -c '^FAIL:' "$log")
  if [ "$status" = 0 ] && [ "$fail" = 0 ] && [ "$pass" -gt 0 ]; then verdict=ok; else verdict=FAILED; failed=$((failed + 1)); fi
  line=$(printf '%-20s %-7s %3d passed, %d failed' "$t" "$verdict" "$pass" "$fail")
  echo "$line" | tee -a "$HERE/results/summary.txt"
  grep '^FAIL:' "$log" | sed 's/^/    /' | tee -a "$HERE/results/summary.txt"
  # a run that died leaves its server behind
  pkill -f "Xvfb $NESTED_DISPLAY " 2>/dev/null; sleep 0.3
done
echo "themes failing: $failed" | tee -a "$HERE/results/summary.txt"
[ "$failed" = 0 ]
