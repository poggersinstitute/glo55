#!/bin/sh
# build.sh: compiles glo55.q with Qaldron's compiler into build/glo55.
#   QALDRON=/path/to/qaldron [PREFIX=/usr/local] ./build.sh
# QALDRON is a checkout of the Qaldron repo. Its native compiler
# (build/native/qaldron-native) is used where it has been built; otherwise
# bin/qaldron (which needs Ruby, and takes a few minutes for glo55). QC names
# another native compiler binary to use instead. The compiler is run from
# that checkout.
set -e
Q=${QALDRON:-$HOME/src/qaldron}
D=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$D/build"
# the install prefix, built in (make install passes PREFIX)
printf '# prefix.q - written by build.sh: the PREFIX glo55 is installed under, so\n# it finds share/glo55 (config.toml, themes/) when it is not beside it.\ninstall-prefix: "%s"\n' "${PREFIX:-/usr/local}" >"$D/prefix.q"
QC=${QC:-./build/native/qaldron-native}
if (cd "$Q" && [ -x "$QC" ]); then
  # (the native compiler prints its result, 0, on success)
  out=$(cd "$Q" && "$QC" x86_64 "$D/glo55.q" "$D/build/glo55.o" 2>&1) || { echo "$out"; exit 1; }
  [ "$out" = "0" ] || { echo "$out"; exit 1; }
elif [ -x "$Q/bin/qaldron" ]; then
  # (bin/qaldron prints nothing on success, and exits non-zero on an error)
  out=$(cd "$Q" && ./bin/qaldron x86_64 "$D/glo55.q" "$D/build/glo55.o" 2>&1) || { echo "$out"; exit 1; }
  [ -z "$out" ] || { echo "$out"; exit 1; }
else
  echo "build.sh: no Qaldron compiler in $Q (set QALDRON to a Qaldron checkout)"
  exit 1
fi
L=/usr/lib/x86_64-linux-gnu
${CC:-clang} -no-pie "$Q/platforms/standard/stub.c" "$D/build/glo55.o" -lX11 -lXext $L/libXinerama.so.1 $L/libXi.so.6 \
  -lfreetype -lfontconfig $L/libgdk_pixbuf-2.0.so.0 -lgobject-2.0 -lglib-2.0 -lm -o "$D/build/glo55"
echo "built $D/build/glo55"
