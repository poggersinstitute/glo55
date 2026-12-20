#!/bin/sh
# build.sh: compiles glo55.q with Qaldron's compiler into build/glo55.
#   QALDRON=/path/to/qaldron [PREFIX=/usr/local] [CC=cc] ./build.sh
# QALDRON is a checkout of the Qaldron repo (default ~/src/qaldron). The
# compiler used is the first of:
#   $QALDRON_BIN                          a native compiler binary (QC is the old name)
#   $QALDRON/build/native/qaldron-native  where it has been built (seconds)
#   $QALDRON/bin/qaldron                  needs Ruby, and takes a few minutes
# The compiler is run from the Qaldron checkout. The C libraries are found with
# pkg-config, so the same script links on Debian/Ubuntu and on Arch.
set -e
Q=${QALDRON:-$HOME/src/qaldron}
D=$(cd "$(dirname "$0")" && pwd)
B="$D/build"
mkdir -p "$B"

# write-prefix DIR: DIR/build/prefix.q, the install prefix built into glo55
# (make install passes PREFIX). It lives in build/, not the source tree, so an
# install leaves git status clean; it is rewritten only when it changes.
write_prefix() {
  mkdir -p "$1/build"
  printf '# prefix.q - written by build.sh: the PREFIX glo55 is installed under, so\n# it finds share/glo55 (config.toml, themes/) when it is not beside it.\ninstall-prefix: "%s"\n' \
    "${PREFIX:-/usr/local}" >"$1/build/prefix.q.new"
  if cmp -s "$1/build/prefix.q.new" "$1/build/prefix.q"; then rm -f "$1/build/prefix.q.new"
  else mv "$1/build/prefix.q.new" "$1/build/prefix.q"; fi
}

# qc SOURCE OBJECT: compile one Qaldron program
qc() {
  QB=${QALDRON_BIN:-${QC:-}}
  [ -z "$QB" ] && [ -x "$Q/build/native/qaldron-native" ] && QB="$Q/build/native/qaldron-native"
  # a relative compiler path is taken from the Qaldron checkout
  case $QB in ""|/*) ;; *) QB="$(cd "$Q" && cd "$(dirname "$QB")" && pwd)/$(basename "$QB")" ;; esac
  if [ -n "$QB" ]; then
    [ -x "$QB" ] || { echo "build.sh: $QB is not an executable Qaldron compiler"; exit 1; }
    # (the native compiler prints its result, 0, on success)
    out=$(cd "$Q" && "$QB" x86_64 "$1" "$2" 2>&1) || { echo "$out"; exit 1; }
    [ "$out" = "0" ] || { echo "$out"; exit 1; }
  elif [ -x "$Q/bin/qaldron" ]; then
    # (bin/qaldron prints nothing on success, and exits non-zero on an error)
    out=$(cd "$Q" && ./bin/qaldron x86_64 "$1" "$2" 2>&1) || { echo "$out"; exit 1; }
    [ -z "$out" ] || { echo "$out"; exit 1; }
  else
    echo "build.sh: no Qaldron compiler in $Q (set QALDRON to a Qaldron checkout, or QALDRON_BIN)"
    exit 1
  fi
}

# the C compiler: CC, else cc, else clang or gcc
if [ -z "${CC:-}" ]; then
  for c in cc clang gcc; do command -v $c >/dev/null 2>&1 && { CC=$c; break; }; done
  [ -n "${CC:-}" ] || { echo "build.sh: no C compiler (set CC)"; exit 1; }
fi
# the libraries, by pkg-config where it knows them all (Debian/Ubuntu and Arch
# keep them in different directories), else by their usual names
PKGS="x11 xext xinerama xi xrandr freetype2 fontconfig gdk-pixbuf-2.0"
LIBS=$(pkg-config --libs $PKGS 2>/dev/null) ||
  LIBS="-lX11 -lXext -lXinerama -lXi -lXrandr -lfreetype -lfontconfig -lgdk_pixbuf-2.0 -lgobject-2.0 -lglib-2.0"

# link OBJECT BINARY: link a compiled program with Qaldron's C stub and the libraries
link() {
  # (a newer Qaldron stub has the program's start of its own, from anox
  # 5681215 on, and then the C library's start files are left out)
  start=
  grep -q '"_start:' "$Q/platforms/standard/stub.c" && start=-nostartfiles
  $CC -no-pie $start "$Q/platforms/standard/stub.c" "$1" $LIBS -lm -o "$2"
}

# sourced with GLO55_BUILD_LIB=1 (the unit tests), it only defines the above
[ -n "${GLO55_BUILD_LIB:-}" ] && return 0
write_prefix "$D"
qc "$D/glo55.q" "$B/glo55.o"
link "$B/glo55.o" "$B/glo55"
echo "built $B/glo55"
