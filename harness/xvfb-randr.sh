#!/usr/bin/env bash
# xvfb-randr.sh: harness/bin/Xvfb. Xvfb gives every -screen of its own the
# origin 0,0, so glo55's two-monitor tests (multimonitor.sh,
# workspace_buttons.sh), which start "Xvfb :N -screen 0 WxHx24 -screen 1
# WxHx24 +xinerama", would see the monitors on top of each other. For more
# than one -screen this starts the real Xvfb with ONE screen as wide as all of
# them, without +xinerama, and defines a RandR monitor for each, side by side
# (xrandr --setmonitor); Xvfb's Xinerama answers from RandR, so glo55 sees
# monitors at 0,0, W,0, 2W,0, ... as Xephyr would give it. One -screen
# starts the real Xvfb unchanged.
#
# Until the monitors are defined, harness/fakex.py's xdpyinfo fails (it looks
# for /tmp/glo55-randr-pending-N), so test/lib.sh's wait for the server also
# waits for them.
HERE=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
# the real Xvfb: the first on PATH that isn't this wrapper
REAL=
IFS=: read -ra dirs <<<"$PATH"
for d in "${dirs[@]}"; do
  [ -x "$d/Xvfb" ] && [ "$(readlink -f "$d/Xvfb")" != "$(readlink -f "$0")" ] && { REAL="$d/Xvfb"; break; }
done
[ -n "$REAL" ] || { echo "xvfb-randr.sh: no Xvfb on PATH" >&2; exit 1; }

disp=$1
n=0 size= other=()
args=("$@")
for ((i = 1; i < ${#args[@]}; i++)); do
  case ${args[i]} in
    -screen) n=$((n + 1)); size=${args[i + 2]}; i=$((i + 2)) ;;
    +xinerama) ;;
    *) other+=("${args[i]}") ;;
  esac
done
[ "$n" -le 1 ] && exec "$REAL" "$@"
command -v xrandr >/dev/null || { echo "xvfb-randr.sh: two monitors need xrandr" >&2; exit 1; }

pending="/tmp/glo55-randr-pending-${disp#:}"
touch "$pending"
w=${size%%x*} rest=${size#*x}; h=${rest%%x*} depth=${rest#*x}
[ "$depth" = "$rest" ] && depth=24
"$REAL" "$disp" -screen 0 "$((w * n))x${h}x${depth}" "${other[@]}" &
xp=$!
trap 'kill "$xp" 2>/dev/null; wait "$xp"; rm -f "$pending"; exit 0' TERM INT HUP
for _ in $(seq 100); do DISPLAY=$disp xrandr --listmonitors >/dev/null 2>&1 && break; sleep 0.1; done
for ((m = 0; m < n; m++)); do
  # (the first monitor takes the server's one output; the rest have none)
  out=none; [ "$m" = 0 ] && out=screen
  DISPLAY=$disp xrandr --setmonitor "glo55-$m" "$w/${w}x$h/${h}+$((m * w))+0" "$out" ||
    echo "xvfb-randr.sh: xrandr --setmonitor failed" >&2
done
rm -f "$pending"
wait "$xp"
