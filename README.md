# glo55, ported to Qaldron

This is [glo55](https://github.com/poggersinstitute/glo55) (the V tiling window manager with
pixel-exact themes, at its commit 245ce78, plus its two patches of 4 December 2026: floating
toolbars and the new Lilac) rewritten in Qaldron. This build is for Qaldron's `anox` branch at
13fcad6 or later, which has counted buffers (`memory/buffer`) that the canvases, images and glyphs
are kept in, and keeps memory that libraries' own threads take under 4 GB (see "Out of memory
(past 4 GB)" below). It reads the same `config.toml`, loads the same themes, writes the same log
lines, and passes glo55's own test scripts, which are included here (with `test/paper.sh` brought
up to the Paper theme's 4px insets).

Everything glo55's README lists under "What works" is ported: master/stack tiling, per-monitor
workspaces (Xinerama), themed toolbars (workspace buttons, title, clock, CPU meter, auto-hide,
shaped toolbars, several per monitor, floating toolbars with `margin`), focus follows mouse, floating dialogs, every keybinding
action, roll-up (collapse/restore), fullscreen (also `_NET_WM_STATE_FULLSCREEN` from clients),
reload in place (a broken config or theme is refused and logged), restart with every window kept,
shaped frames, 9-slice and pattern elements, font fallback for missing glyphs, and the
`make install` layout (`PREFIX`, `DESTDIR`, `~/.config/glo55`, the installed `share/glo55`).

## Files

    glo55.q          the window manager: state, frames, toolbars, workspaces, events, reload, restart
    layout.q         master/stack tiling, floating and rolled-up windows
    theme.q          theme.toml: elements, states, insets, toolbars, validation
    config.q         config.toml, keybindings, where config and themes are found
    paint.q          drawing: solids, gradients, images (gdk-pixbuf), patterns, text (FreeType + fontconfig)
    toml.q           a TOML reader
    x11.q            the C libraries: Xlib, Xext (shape), Xinerama, Xi, Xrandr, FreeType, fontconfig, gdk-pixbuf, libc
    base.q           rectangles, insets, string helpers
    build/prefix.q   written by build.sh: the install prefix (generated, not tracked)
    build.sh, Makefile
    config.toml, themes/, dist/glo55.desktop, test/    copied from glo55 unchanged (bar the .desktop comment;
                     test/toolbar_margin_layout.* and test/margin/ are the port's own)
    harness/         runs glo55's tests against this build under Xvfb (xvfb-randr.sh: two monitors)

## Building

You need a Qaldron checkout of the `anox` branch at 13fcad6 or later, a C compiler, pkg-config,
and the development libraries for X11, Xext, Xinerama, Xi, Xrandr, FreeType, fontconfig and
gdk-pixbuf (on Ubuntu: `libx11-dev libxext-dev libxinerama-dev libxi-dev libxrandr-dev
libfreetype-dev libfontconfig-dev libgdk-pixbuf-2.0-dev`; on Arch: `libx11 libxext libxinerama
libxi libxrandr freetype2 fontconfig gdk-pixbuf2`).

    QALDRON=~/src/qaldron ./build.sh          # -> build/glo55

build.sh links with the flags `pkg-config --libs` gives (falling back to plain `-l` names), so
it works where the libraries live in `/usr/lib` (Arch) as well as `/usr/lib/x86_64-linux-gnu`
(Debian, Ubuntu). It uses `CC` if set, else `cc`, `clang` or `gcc`. The Qaldron compiler is
the first of `$QALDRON_BIN` (`QC` is still read), Qaldron's native compiler
(`$QALDRON/build/native/qaldron-native`, about 6 seconds for glo55) where it has been built, and
`$QALDRON/bin/qaldron`, which needs Ruby and takes about four minutes. The install prefix is
written to `build/prefix.q`, so `make install PREFIX=...` leaves the source tree as it was.

    make QALDRON=~/src/qaldron && sudo make install     # PREFIX=/usr/local by default
    make install DESTDIR=stage PREFIX=/usr              # staged, for packaging

Run it from `~/.xinitrc` as `glo55` (or `glo55 -c path/to/config.toml`), or pick Glo55 in a
display manager. `GLO55_DEBUG=1` turns on debug logging. Config and theme lookup are as in glo55's
README: `-c`, then `$GLO55_CONFIG`, then `./config.toml`, then `~/.config/glo55/config.toml`,
then the installed one;
themes next to the config, then `~/.config/glo55/themes/`, then the installed themes. The
installed `share/glo55` is found beside the binary (`bin/../share/glo55`) as well as under the
prefix, so an unpacked tree runs from wherever it is.

## Test harness

    harness/run-themes.sh            # every theme
    harness/run-themes.sh --all      # every theme plus every feature test (two-monitor ones too)
    harness/run-themes.sh paper session   # by name (test/NAME.sh; "default" = test/functional.sh)

Each test runs glo55's own script from `test/` in a fresh Xvfb. glo55's scripts drive the session
with xdotool, xwininfo, xprop, wmctrl, xdpyinfo and xterm/xclock/xeyes; the harness puts stand-ins
for those on `PATH` (`harness/fakex.py`, Python and ctypes over libX11 and libXtst), so nothing
from glo55's apt list has to be installed. It needs Xvfb, ImageMagick and python3 (and xrandr for
the two-monitor tests: `harness/bin/Xvfb` turns a two-screen Xvfb into one wide screen with two
RandR monitors side by side, since Xvfb's own screens all sit at 0,0). Logs go to
`harness/results/`, and `harness/RESULTS.txt` has the last full run.

`make unit` (`test/unit.sh`) builds and runs the unit tests in `test/unit/*.q` with the
native Qaldron compiler, plus `test/toolbar_margin_layout.q`, with no X server; `make test`
runs it first. They are ported from glo55's V unit tests (10 files, 157 tests: layout,
workspaces and toolbars, themes, drawing, workspace buttons, config, paths, CPU sampling,
text and X events), each check named after the V test it comes from. 153 of the 157 are
ported, as 2157 checks (a V test usually asserts several things). Not ported:
`client_message_is_decoded_from_the_lp64_layout` and `xinput_raw_motion_becomes_pointer_moved`,
which read X event structs that the port only reads from x11's private event buffer, and
`group_runs_merges_neighbours_with_the_same_font` and `group_runs_of_nothing_is_nothing`,
since the port picks a font per rune instead of building runs (the whole-codepoint and
neutral-rune rules those tests rely on are checked).

### Results (Xvfb on Ubuntu 24.04, 2026-12-16, Qaldron anox 13fcad6)

All 19 themes pass except two checks in Paper, and 9 of the 10 feature tests pass in full:

- **default** (functional) 74, **bluesteel** 15, **fossils** 35, **corpo** 39, **fresh-breath** 95
  (all four palettes), **geo55** 35, **pinkline** 37, **hyper-aero** 21, **red-velvet** 21,
  **cassette-deck** 21, **moss** 21, **sekai-pop** 21, **marigold** 21, **crenelate** 26,
  **crenelate-nocturne** 28, **bareblood** 30, **riso** 30, **lilac** 42 checks, none failing.
- **paper**: 19 pass, 2 fail. `test/paper.sh` still expects the 2px insets that the commit
  "Personal tweaks to the Paper theme" (26facb6) changed to 4px. With the theme from before that
  commit the script passes 21 of 21, so the test is behind the theme, not the port.
- **session** (reload, broken reload, restart) 75, **floating** 46, **screen_margins** 8,
  **shaped_toolbar** 10, **multiple_toolbars** 11, **toolbar_margin** 19, **frame_background** 24, **stress** 8,
  **install** 55, none failing.
- **unicode**: 12 pass, 3 fail. The three checks ask for Noto Sans and a Noto CJK font, which
  aren't installed on the machine the harness ran on.
- **multimonitor** 30 and **workspace_buttons** 42, none failing, with two RandR monitors side by
  side on one Xvfb screen. They aren't in `--all`: Xvfb's own screens all sit at 0,0, so they need
  that RandR setup or Xephyr; run them by name with `XEPHYR=1` and `DISPLAY` set where Xephyr is
  installed.
- **mono_text** 5, none failing: text with antialiasing off (one bit a pixel). Run it by name.
- `test/toolbar_margin_layout.sh` (the floating toolbar layout and its theme setting, no X): ok.

### Out of memory (past 4 GB)

Builds made with Qaldron before 13fcad6 could stop now and then, at start or on a reload, with
`out of memory (past 4 GB)`, most often in themes that load images early (Crenelate Nocturne,
Riso, Corpo). Compiled Qaldron code holds addresses in 32 bits, so its memory has to be under
4 GB. When a library starts threads of its own (newer gdk-pixbuf image loaders can), the C library
gave those threads memory above 4 GB, and memory one of them took and glo55 gave back came round
as glo55's next, so a string copied from C could land there. Qaldron now keeps one memory pool
for every thread, under 4 GB. A test that loads every image with such a helper thread stopped the
earlier build in 8 of 9 starts of those three themes, and this one in none of 25 starts of five themes. When memory can't be had, the
message now says how many bytes were asked for and what for.

### Floating toolbars

`margin = N` on a `[[toolbars]]` entry floats the bar N pixels off the screen edge it sits on and
in from both sides; `margin = "gap"` takes the first `[[windows]]` entry's `window_gap`, so the
bar is spaced like the windows. It works as in glo55 (bottom bars float up, `width` and `align`
place the bar inside the margins, auto-hide bars keep to their edge, fullscreen still covers the
monitor, a margin of half the monitor or more is ignored). Lilac uses `margin = "gap"`.
`test/toolbar_margin.sh` checks it on a real bar, and `test/toolbar_margin_layout.sh` (run by
`make test`, no X needed) checks the layout and the theme setting against the same cases as
glo55's own unit tests.

### Monitor hotplug

glo55 asks RandR for its screen and CRTC change events (`XRRSelectInput`), so a monitor that is
resized, plugged in or unplugged while it runs is picked up without a restart: once the burst of
events is read, the monitors are found again; kept monitors take their new geometry, a new one gets
its workspaces and toolbars as at start, and the windows of a monitor that's gone move to the
current workspace of the last one left. Then everything is laid out again as on a reload. A screen
whose monitors didn't change is left alone. (RandR 1.5 monitors made with `xrandr --setmonitor`
send no event of their own; they are seen at the next mode or CRTC change.) glo55 itself finds its
monitors only at start. `test/monitor_hotplug.sh` (30 checks, in `--all`) switches a headless
Xvfb's output between 1600x600 and 800x600 with xrandr, adding and dropping a second monitor.

## Differences from the V build

- Text is drawn with FreeType and fontconfig directly instead of Xft. Fonts, fallback and
  positions match the tests, but antialiasing can differ from Xft by a shade at glyph edges.
- Colour emoji (FreeType's BGRA bitmap strikes, such as Noto Color Emoji) are drawn in their own
  colours, averaged down from the strike to the text's size; a text outline draws them as a
  silhouette in the outline colour.
- Multi-monitor behaviour has been checked with two RandR monitors on one Xvfb screen (see above),
  not on real hardware.
- Canvases, images and glyphs are counted buffers, given back when nothing holds them, so a
  reload doesn't add up: with Hyper Aero, 200 reloads in a row level off at about 50 MB. (The
  build before buffers grew about 32 MB a reload.) A few fixed scratch areas that are made once
  are still plain `memory/allocate`.
- An image is kept once, as 0xAARRGGBB pixels, not as an RGBA copy plus a drawing copy as in
  glo55; it is read from gdk-pixbuf a row at a time; and the desktop background is decoded for
  the one drawing, not cached. Crenelate Nocturne (1920x1200 desktop art) runs in about 26 MB
  with three windows and after 100 reloads, where it took 75 MB before (glo55 takes about 48 MB).

## Qaldron limits met along the way

The port needed no compiler fixes (counted buffers were added to Qaldron for its memory). These are
the things it works around, in case they're worth
fixing in Qaldron:

- `use` takes only `./relative` paths, and main-program definitions need `var` and must come
  before the `use` that needs them. A `c-library` can't be declared in the main program
  ("'sys' isn't defined"), so all C declarations live in `x11.q`.
- Destructuring a single name doesn't work; `*T` and `T` don't convert; block-type parameters can't
  name a module's types; a top-level `name: [...]` is a block, not a list; a table received as a
  parameter can't be passed on; recursive functions that return `var` fail to compile.
- `$` always interpolates (`\$` to escape), escaped quotes don't parse inside `$( )`, `++` on a
  path fails, the method name `length` can't be used, and integers past i32 need `i64`.
- Module type field defaults are evaluated in the constructor's scope, so types with defaults that
  call module functions get constructor functions; methods taking `list(*T)` can't be called from
  outside their module (wrapped in top-level functions).
- `memory/byte` assignment needs `u8 (...)`, and the compiler stops at the first error.
