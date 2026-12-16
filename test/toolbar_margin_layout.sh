#!/bin/sh
# toolbar_margin_layout.sh: builds test/toolbar_margin_layout.q against the
# port's modules and runs it (no X needed). A module is found next to the
# file that uses it, so the test is built in a scratch copy of the sources.
#   QALDRON=/path/to/qaldron [QC=./build/anox/qb3] test/toolbar_margin_layout.sh
set -e
Q=${QALDRON:-$HOME/src/qaldron}
QC=${QC:-./build/native/qaldron-native}
D=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
cp "$D"/*.q "$D/test/toolbar_margin_layout.q" "$W/"
out=$(cd "$Q" && "$QC" x86_64 "$W/toolbar_margin_layout.q" "$W/t.o" 2>&1) || { echo "$out"; exit 1; }
[ "$out" = "0" ] || { echo "$out"; exit 1; }
L=/usr/lib/x86_64-linux-gnu
${CC:-clang} -no-pie "$Q/platforms/standard/stub.c" "$W/t.o" -lX11 -lXext $L/libXinerama.so.1 $L/libXi.so.6 \
  -lfreetype -lfontconfig $L/libgdk_pixbuf-2.0.so.0 -lgobject-2.0 -lglib-2.0 -lm -o "$W/t"
MARGIN_THEMES="$D/test/margin" "$W/t"
