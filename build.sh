#!/bin/sh
# build.sh: compiles glo55.q with Qaldron's native compiler into build/glo55.
#   QALDRON=/path/to/qaldron [PREFIX=/usr/local] ./build.sh
# QALDRON is a checkout of the Qaldron repo in which build/native/qaldron-native
# has been built (see README.md). The compiler is run from that checkout;
# QC names another compiler binary to use instead (run from there too).
set -e
Q=${QALDRON:-$HOME/src/qaldron}
D=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$D/build"
# the install prefix, built in (make install passes PREFIX)
printf '# prefix.q - written by build.sh: the PREFIX glo55 is installed under, so\n# it finds share/glo55 (config.toml, themes/) when it is not beside it.\ninstall-prefix: "%s"\n' "${PREFIX:-/usr/local}" >"$D/prefix.q"
QC=${QC:-./build/native/qaldron-native}
out=$(cd "$Q" && "$QC" x86_64 "$D/glo55.q" "$D/build/glo55.o" 2>&1) || { echo "$out"; exit 1; }
[ "$out" = "0" ] || { echo "$out"; exit 1; }
L=/usr/lib/x86_64-linux-gnu
${CC:-clang} -no-pie "$Q/platforms/standard/stub.c" "$D/build/glo55.o" -lX11 -lXext $L/libXinerama.so.1 $L/libXi.so.6 \
  -lfreetype -lfontconfig $L/libgdk_pixbuf-2.0.so.0 -lgobject-2.0 -lglib-2.0 -lm -o "$D/build/glo55"
echo "built $D/build/glo55"
