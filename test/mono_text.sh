#!/usr/bin/env bash
# One-bit text: with antialiasing off (here by a fontconfig rule, since
# Xft.antialias only counts where fontconfig's rules leave it unset)
# FreeType hands over glyphs one bit a pixel, whose rows are an eighth as
# wide as grey ones. Text then draws in
# far fewer colours than antialiased text (only the theme's own edges and
# gradients blend), and glo55 keeps running through titles that need many
# fonts. Screenshot: 30-mono-text.png.
cd "$(dirname "$0")"; source ./lib.sh
command -v python3 >/dev/null || { echo "SKIP: python3 is needed"; exit 0; }
LOG=/tmp/glo55-mono.log
make -C "$ROOT" -s build/glo55 || exit 1
TMP=$(mktemp -d /tmp/glo55-mono.XXXXXX)
trap 'pkill -f titleclient.py; rm -rf "$TMP"; cleanup' EXIT
cat >"$TMP/fonts.conf" <<'CONF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
  <match target="font"><edit name="antialias" mode="assign"><bool>false</bool></edit></match>
</fontconfig>
CONF
T='Mono text: Café naïve 日本語 Ελληνικά ✓ ★ → ∑ 0123456789'

colours() {   # colours: how many colours the top 40 rows hold
    import -window root -crop 1024x40+0+0 +repage -format %k info:
}

run() {       # run RESOURCES: glo55 under those Xft resources, with a title to draw
    start_x 1 1024x700
    python3 xresources.py "$1"
    start_wm "$ROOT/test/config-default.toml"
    python3 titleclient.py utf8 "$T" &
    sleep 2.5
}

echo "== antialiased text"
run "Xft.dpi: 144"
GREY=$(colours)
check "window manager running (antialiased)" kill -0 "$WMPID"
pkill -f titleclient.py; kill "$WMPID"; wait "$WMPID" 2>/dev/null
kill "$XPID"; wait "$XPID" 2>/dev/null

echo "== one-bit text"
FONTCONFIG_FILE="$TMP/fonts.conf" run "Xft.dpi: 144"
MONO=$(colours)
check "the title is read"                    grep -qF "\"$T\" on monitor" "$LOG"
check "one-bit text has fewer colours ($MONO) than antialiased ($GREY)" [ "$MONO" -lt "$GREY" ]
for i in $(seq 40); do python3 titleclient.py utf8 "$T $i ★ $(printf '%*s' $i | tr ' ' 'x')" & done
sleep 3
shot 30-mono-text.png
check "window manager still running (one-bit, many titles)" kill -0 "$WMPID"
check "no X protocol errors"                 bash -c "! grep -E 'BadLength|BadMatch|BadAlloc' '$LOG'"
echo "PASS $PASS FAIL $FAIL"
[ "$FAIL" -eq 0 ]
