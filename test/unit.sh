#!/bin/sh
# unit.sh: builds and runs the unit tests in test/unit/*.q (ported from
# glo55's V unit tests) and test/toolbar_margin_layout.q, with no X server.
# A module is found next to the file that uses it, so each test is built in
# a scratch copy of the sources, as test/toolbar_margin_layout.sh does; the
# tests are built and run in parallel (UNIT_JOBS at a time, default 4).
# Each test prints "ok N checks", or FAIL lines and exits non-zero.
# Prints one summary line per test and a total, and exits 1 on any failure.
#   QALDRON=/path/to/qaldron [QALDRON_BIN=...] [UNIT_JOBS=4] test/unit.sh
R=$(cd "$(dirname "$0")/.." && pwd)
GLO55_BUILD_LIB=1 . "$R/build.sh"
W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
cp "$R"/*.q "$W/"
write_prefix "$W"
set +e   # (build.sh sets -e; failures are reported per test)

# one test: build it as u_NAME.q in its own scratch copy, run it, and leave
# its output and status in $W/NAME.*
run_one() {
  name=$1 src=$2
  d="$W/$name"
  mkdir -p "$d/build" "$d/tmp"
  cp "$W"/*.q "$d/"
  cp "$W/build/prefix.q" "$d/build/"
  cp "$src" "$d/u_$name.q"
  if ! { qc "$d/u_$name.q" "$d/t.o" && link "$d/t.o" "$d/t"; } >"$W/$name.build" 2>&1; then
    echo "build failed" >"$W/$name.out"
    echo 1 >"$W/$name.status"
    return
  fi
  # paths runs from <tmp>/paths/inst/bin, as an installed binary would sit
  if [ "$name" = paths ]; then
    mkdir -p "$d/tmp/paths/inst/bin"
    cp "$d/t" "$d/tmp/paths/inst/bin/paths"
    (cd "$d/tmp" && env -u DISPLAY -u GLO55_DATADIR UNIT_TMP="$d/tmp" UNIT_ROOT="$R" "$d/tmp/paths/inst/bin/paths") \
      >"$W/$name.out" 2>&1
  else
    env -u DISPLAY UNIT_TMP="$d/tmp" UNIT_ROOT="$R" MARGIN_THEMES="$R/test/margin" "$d/t" >"$W/$name.out" 2>&1
  fi
  echo $? >"$W/$name.status"
}

names=""
for f in "$R"/test/unit/*.q; do
  n=$(basename "$f" .q)
  names="$names $n"
  run_one "$n" "$f" &
  while [ "$(jobs | wc -l)" -ge "${UNIT_JOBS:-4}" ]; do wait; done
done
names="$names toolbar_margin_layout"
run_one toolbar_margin_layout "$R/test/toolbar_margin_layout.q" &
wait

failed=0 total_passed=0 total_failed=0
for n in $names; do
  out=$(cat "$W/$n.out")
  status=$(cat "$W/$n.status")
  nfail=$(printf '%s\n' "$out" | grep -c '^FAIL')
  if [ "$n" = toolbar_margin_layout ]; then
    # (it prints "ok" alone; its checks are counted from its source)
    if [ "$status" = 0 ] && [ "$(printf '%s\n' "$out" | head -1)" = ok ]; then
      passed=$(grep -c '^check \|^check-number \|^refused ("' "$R/test/toolbar_margin_layout.q")
      nfail=0
    else
      passed=0
      [ "$nfail" = 0 ] && nfail=1
    fi
  else
    passed=$(printf '%s\n' "$out" | sed -n 's/^ok \([0-9]*\) checks$/\1/p' | tail -1)
    [ -n "$passed" ] || passed=0
    if [ "$status" != 0 ] && [ "$nfail" = 0 ]; then nfail=1; fi
  fi
  if [ "$status" = 0 ] && [ "$nfail" = 0 ]; then result=ok; else result=FAILED; failed=1; fi
  printf '%-24s %-6s %4d passed %4d failed\n' "$n" "$result" "$passed" "$nfail"
  if [ "$result" = FAILED ]; then
    printf '%s\n' "$out" | sed 's/^/    /'
    [ -f "$W/$n.build" ] && sed 's/^/    /' "$W/$n.build"
  fi
  total_passed=$((total_passed + passed))
  total_failed=$((total_failed + nfail))
done
printf '%-24s %-6s %4d passed %4d failed\n' total "$([ $failed = 0 ] && echo ok || echo FAILED)" "$total_passed" "$total_failed"
exit $failed
