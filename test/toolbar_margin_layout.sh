#!/bin/sh
# toolbar_margin_layout.sh: builds test/toolbar_margin_layout.q against the
# port's modules and runs it (no X needed). A module is found next to the
# file that uses it, so the test is built in a scratch copy of the sources.
#   QALDRON=/path/to/qaldron [QALDRON_BIN=...] test/toolbar_margin_layout.sh
set -e
R=$(cd "$(dirname "$0")/.." && pwd)
GLO55_BUILD_LIB=1 . "$R/build.sh"
W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
cp "$R"/*.q "$R/test/toolbar_margin_layout.q" "$W/"
write_prefix "$W"
qc "$W/toolbar_margin_layout.q" "$W/t.o"
link "$W/t.o" "$W/t"
MARGIN_THEMES="$R/test/margin" "$W/t"
