# x11.q - the C libraries glo55 calls, and the X connection it keeps.
#
# Xlib for windows and events, the shape and Xinerama extensions, XInput 2
# for raw pointer motion, RandR for monitor changes, FreeType and fontconfig
# for text, gdk-pixbuf for
# theme images, and libc. C structs glo55 only reads or fills once are kept
# in raw memory ('memory/allocate') and read by their C offsets (x86_64),
# given to C as their address (a u64). C's own memory is copied into raw
# memory before it's read ('copy-in'), as Qaldron only reads its own.
#
# A Window, Atom, Pixmap or other XID is a u64 here, as in core/x11.q.

var (upper, slice): use ('./base')

xlib: c-library ("X11") [
  open-display: ("XOpenDisplay", block [name: string. pointer])
  default-screen: ("XDefaultScreen", block [d: pointer. number])
  root-window: ("XRootWindow", block [d: pointer, screen: number. u64])
  display-width: ("XDisplayWidth", block [d: pointer, screen: number. number])
  display-height: ("XDisplayHeight", block [d: pointer, screen: number. number])
  display-height-mm: ("XDisplayHeightMM", block [d: pointer, screen: number. number])
  default-depth: ("XDefaultDepth", block [d: pointer, screen: number. number])
  default-visual: ("XDefaultVisual", block [d: pointer, screen: number. pointer])
  match-visual-info: ("XMatchVisualInfo", block [d: pointer, screen: number, depth: number, class: number, info: u64. number])
  connection-number: ("XConnectionNumber", block [d: pointer. number])
  sync: ("XSync", block [d: pointer, discard: number. number])
  flush: ("XFlush", block [d: pointer. number])
  pending: ("XPending", block [d: pointer. number])
  next-event: ("XNextEvent", block [d: pointer, ev: u64. number])
  peek-event: ("XPeekEvent", block [d: pointer, ev: u64. number])
  events-queued: ("XEventsQueued", block [d: pointer, mode: number. number])
  check-mask-event: ("XCheckMaskEvent", block [d: pointer, mask: i64, ev: u64. number])
  set-error-handler: ("XSetErrorHandler", block [handler: block [d: pointer, e: pointer. number]. pointer])
  get-error-text: ("XGetErrorText", block [d: pointer, code: number, buf: u64, n: number. number])
  refresh-keyboard-mapping: ("XRefreshKeyboardMapping", block [ev: u64. number])
  intern-atom: ("XInternAtom", block [d: pointer, name: string, only-if-exists: number. u64])
  free: ("XFree", block [p: pointer. number])
  select-input: ("XSelectInput", block [d: pointer, w: u64, mask: i64. number])
  create-window: ("XCreateWindow", block [d: pointer, parent: u64, x: number, y: number, w: u32, h: u32,
    bw: u32, depth: number, class: u32, visual: u64, mask: u64, attrs: u64. u64])
  destroy-window: ("XDestroyWindow", block [d: pointer, w: u64. number])
  map-window: ("XMapWindow", block [d: pointer, w: u64. number])
  unmap-window: ("XUnmapWindow", block [d: pointer, w: u64. number])
  move-window: ("XMoveWindow", block [d: pointer, w: u64, x: number, y: number. number])
  move-resize-window: ("XMoveResizeWindow", block [d: pointer, w: u64, x: number, y: number, width: u32, height: u32. number])
  reparent-window: ("XReparentWindow", block [d: pointer, w: u64, parent: u64, x: number, y: number. number])
  configure-window: ("XConfigureWindow", block [d: pointer, w: u64, mask: u32, changes: u64. number])
  raise-window: ("XRaiseWindow", block [d: pointer, w: u64. number])
  set-window-border-width: ("XSetWindowBorderWidth", block [d: pointer, w: u64, bw: u32. number])
  set-window-background: ("XSetWindowBackground", block [d: pointer, w: u64, pixel: u64. number])
  set-window-background-pixmap: ("XSetWindowBackgroundPixmap", block [d: pointer, w: u64, pm: u64. number])
  clear-window: ("XClearWindow", block [d: pointer, w: u64. number])
  add-to-save-set: ("XAddToSaveSet", block [d: pointer, w: u64. number])
  get-window-attributes: ("XGetWindowAttributes", block [d: pointer, w: u64, wa: u64. number])
  query-tree: ("XQueryTree", block [d: pointer, w: u64, root: u64, parent: u64, children: u64, n: u64. number])
  set-input-focus: ("XSetInputFocus", block [d: pointer, w: u64, revert: number, time: u64. number])
  kill-client: ("XKillClient", block [d: pointer, w: u64. number])
  send-event: ("XSendEvent", block [d: pointer, w: u64, propagate: number, mask: i64, ev: u64. number])
  get-wm-protocols: ("XGetWMProtocols", block [d: pointer, w: u64, protos: u64, n: u64. number])
  get-transient-for-hint: ("XGetTransientForHint", block [d: pointer, w: u64, parent: u64. number])
  get-window-property: ("XGetWindowProperty", block [d: pointer, w: u64, prop: u64, off: i64, len: i64,
    del: number, req-type: u64, actual-type: u64, actual-format: u64, nitems: u64, after: u64, data: u64. number])
  delete-property: ("XDeleteProperty", block [d: pointer, w: u64, prop: u64. number])
  change-property: ("XChangeProperty", block [d: pointer, w: u64, prop: u64, kind: u64, format: number,
    mode: number, data: u64, n: number. number])
  get-text-property: ("XGetTextProperty", block [d: pointer, w: u64, prop: u64, atom: u64. number])
  utf8-text-list: ("Xutf8TextPropertyToTextList", block [d: pointer, prop: u64, list: u64, count: u64. number])
  free-string-list: ("XFreeStringList", block [list: pointer. number])
  supports-locale: ("XSupportsLocale", block [. number])
  set-locale-modifiers: ("XSetLocaleModifiers", block [m: string. pointer])
  string-to-keysym: ("XStringToKeysym", block [name: string. u64])
  keysym-to-keycode: ("XKeysymToKeycode", block [d: pointer, keysym: u64. number])
  grab-key: ("XGrabKey", block [d: pointer, keycode: number, mods: u32, w: u64, owner-events: number,
    pmode: number, kmode: number. number])
  ungrab-key: ("XUngrabKey", block [d: pointer, keycode: number, mods: u32, w: u64. number])
  create-font-cursor: ("XCreateFontCursor", block [d: pointer, shape: u32. u64])
  define-cursor: ("XDefineCursor", block [d: pointer, w: u64, cursor: u64. number])
  query-pointer: ("XQueryPointer", block [d: pointer, w: u64, root: u64, child: u64, rx: u64, ry: u64,
    wx: u64, wy: u64, mask: u64. number])
  warp-pointer: ("XWarpPointer", block [d: pointer, src: u64, dst: u64, sx: number, sy: number, sw: u32,
    sh: u32, dx: number, dy: number. number])
  create-pixmap: ("XCreatePixmap", block [d: pointer, drawable: u64, w: u32, h: u32, depth: u32. u64])
  free-pixmap: ("XFreePixmap", block [d: pointer, p: u64. number])
  create-gc: ("XCreateGC", block [d: pointer, drawable: u64, mask: u64, values: u64. pointer])
  init-image: ("XInitImage", block [img: u64. number])
  put-image: ("XPutImage", block [d: pointer, drawable: u64, gc: pointer, img: u64, sx: number, sy: number,
    dx: number, dy: number, w: u32, h: u32. number])
  create-bitmap-from-data: ("XCreateBitmapFromData", block [d: pointer, drawable: u64, data: u64, w: u32, h: u32. u64])
  query-extension: ("XQueryExtension", block [d: pointer, name: string, opcode: u64, ev: u64, err: u64. number])
]

xext: c-library ("Xext") [
  shape-combine-mask: ("XShapeCombineMask", block [d: pointer, w: u64, kind: number, x: number, y: number,
    src: u64, op: number. number])
]
xinerama: c-library ("Xinerama") [
  is-active: ("XineramaIsActive", block [d: pointer. number])
  query-screens: ("XineramaQueryScreens", block [d: pointer, n: u64. pointer])
]
xrandr: c-library ("Xrandr") [
  query-extension: ("XRRQueryExtension", block [d: pointer, ev: u64, err: u64. number])
  select-input: ("XRRSelectInput", block [d: pointer, w: u64, mask: number. number])
  update-configuration: ("XRRUpdateConfiguration", block [ev: u64. number])
]
xi: c-library ("Xi") [
  query-version: ("XIQueryVersion", block [d: pointer, major: u64, minor: u64. number])
  select-events: ("XISelectEvents", block [d: pointer, w: u64, masks: u64, n: number. number])
]

libc: c-library ("c") [
  open-file: ("open", block [path: string, flags: number. number])
  read-into: ("read", block [fd: number, buf: u64, n: u64. i64])
  close-file: ("close", block [fd: number. number])
  read-link: ("readlink", block [path: string, buf: u64, n: u64. i64])
  real-path: ("realpath", block [path: string, out: u64. pointer])
  copy-in: ("memcpy", block [dst: u64, src: pointer, n: u64. u64])
  # (copies the C string at s: strstr finds "" at its start)
  string-at: ("strstr", block [s: pointer, empty: string. string])
  getenv: block [name: string. string]
  setenv: block [name: string, value: string, overwrite: number. number]
  unsetenv: block [name: string. number]
  tzset: block [. number]
  time: block [t: u64. i64]
  localtime-r: ("localtime_r", block [t: u64, tm: u64. pointer])
  clock-gettime: ("clock_gettime", block [clock: number, ts: u64. number])
  poll: block [fds: u64, n: u64, timeout: number. number]
  system: block [command: string. number]
  access: block [path: string, mode: number. number]
  setlocale: block [category: number, locale: string. pointer]
  exit: block [status: number. number]
  execvp: block [file: string, argv: u64. number]
  fflush: block [f: u64. number]
]

#
# Raw memory
#

var scratch: memory/allocate (256)
# Room for the structs one call hands to Xlib (no call here keeps it, and
# none calls another while it holds it), so a long session doesn't leak.
var call-buf: memory/allocate (512)
# Where 'copied' puts what it copies (grown as needed; the next copy reuses it).
var copy-buf: 0
var copy-mem: memory/buffer (8)
var copy-room: 0
var err-buf: memory/allocate (64)

# The u64 at raw address 'a'.
peek-u64: [a: number.
  (u64 (memory/number (a)) & u64 (0xFFFFFFFF)) | (u64 (memory/number (a + 4)) << u64 (32))
]
peek-pointer: [a: number. pointer (peek-u64 (a))]
poke-u64: [a: number, v: u64.
  memory/number (a): number (v & u64 (0xFFFFFFFF))
  memory/number (a + 4): number (v >> u64 (32))
]
# A short (16 bits), with its sign.
peek-short: [a: number.
  var v: number (memory/byte (a)) | (number (memory/byte (a + 1)) << 8)
  if (v >= 0x8000) [v - 0x10000] else [v]
]
is-null: [p: pointer. p = pointer (0)]
# The C string at p ("" for NULL).
c-string: [p: pointer. if (is-null (p)) [""] else [libc/string-at (p, "")]]

# n bytes of C's memory at p, copied to raw memory (until the next copy).
copied: [p: pointer, n: number.
  if (n + 8 > copy-room) [
    copy-room: n + 8
    copy-mem: memory/buffer (copy-room)
    copy-buf: memory/address (copy-mem)
  ]
  var a: copy-buf
  if (not is-null (p) and n > 0) [libc/copy-in (u64 (a), p, u64 (n))]
  a
]

#
# The connection
#

var dpy: pointer (0)
var screen: 0
var root: u64 (0)
var screen-width: 0
var screen-height: 0
var xi-opcode: 0
# RandR's first event code (-1: no RandR)
var randr-event: -1
var gc: pointer (0)

display: [. dpy]
root-id: [. root]
width: [. screen-width]
height: [. screen-height]

var atoms: table (string, u64) ()
atom: [name: string.
  if (not atoms/has (name)) [atoms/$(name): xlib/intern-atom (dpy, name, 0)]
  atoms/$(name)
]
xa-string: u64 (31)
xa-wm-name: u64 (39)
xa-atom: u64 (4)
xa-cardinal: u64 (6)

# event masks
key-press-mask: 0x1
button-press-mask: 0x4
button-release-mask: 0x8
enter-window-mask: 0x10
leave-window-mask: 0x20
pointer-motion-mask: 0x40
exposure-mask: 0x8000
structure-notify-mask: 0x20000
substructure-notify-mask: 0x80000
substructure-redirect-mask: 0x100000
property-change-mask: 0x400000

# event kinds
key-press: 2
button-press: 4
button-release: 5
motion-notify: 6
enter-notify: 7
leave-notify: 8
expose: 12
destroy-notify: 17
unmap-notify: 18
map-request: 20
configure-request: 23
property-notify: 28
client-message: 33
mapping-notify: 34
generic-event: 35

# modifiers
shift-mask: 1
lock-mask: 2
control-mask: 4
mod1-mask: 8
mod2-mask: 16
mod3-mask: 32
mod4-mask: 64
mod5-mask: 128

# Opens $DISPLAY (false if it can't).
x-open: [.
  dpy: xlib/open-display ("")
  if (is-null (dpy)) [return false]
  screen: xlib/default-screen (dpy)
  root: xlib/root-window (dpy, screen)
  screen-width: xlib/display-width (dpy, screen)
  screen-height: xlib/display-height (dpy, screen)
  gc: xlib/create-gc (dpy, root, u64 (0), u64 (0))
  xi-opcode: query-xinput2 ()
  true
]

sync: [. xlib/sync (dpy, 0)]
flush: [. xlib/flush (dpy)]
depth: [. xlib/default-depth (dpy, screen)]
dpi: [.
  var mm: xlib/display-height-mm (dpy, screen)
  if (mm <= 0) [75.0] else [decimal (screen-height) * 25.4 / decimal (mm)]
]

# The Xft settings in the root window's RESOURCE_MANAGER (xrdb, or a
# desktop's settings daemon), as Xft reads them: dpi 0 and -1 elsewhere
# mean "not set". hintstyle runs 0 (none) to 3 (full).
xft-settings: type [dpi: 0.0, antialias: -1, hinting: -1, hintstyle: -1, autohint: -1]
var resource-text: [.
  var a: call-buf
  memory/zero (a, 48)
  # (up to 256 KB: a desktop's resources can run past one page)
  if (xlib/get-window-property (dpy, root, atom ("RESOURCE_MANAGER"), i64 (0), i64 (65536), 0, u64 (0),
      u64 (a), u64 (a + 8), u64 (a + 16), u64 (a + 24), u64 (a + 32)) != 0) [return ""]
  var data: peek-pointer (a + 32)
  if (is-null (data)) [return ""]
  var format: memory/number (a + 8), n: memory/number (a + 16)
  var out: ""
  if (format = 8 and n > 0) [
    var b: copied (data, n), bs: bytes (), i: 0
    while (i < n) [
      bs ++ memory/byte (b + i)
      i++
    ]
    out: bs/text ()
  ]
  xlib/free (data)
  out
]
# (Xft's booleans: true/false, yes/no, on/off, 1/0; -1 if neither)
var resource-flag: [v: string.
  var c: if (v/length > 0) [v/byte-at (0)] else [0]
  if (c = 116 or c = 84 or c = 121 or c = 89 or c = 49) [return 1]
  if (c = 102 or c = 70 or c = 110 or c = 78 or c = 48) [return 0]
  if (v = "on" or v = "On") [return 1]
  if (v = "off" or v = "Off") [return 0]
  -1
]
# (a decimal written as digits, a point and digits; 0 if none)
var resource-decimal: [v: string.
  var whole: 0.0, frac: 0.0, scale: 1.0, i: 0, seen-point: false
  while (i < v/length) [
    var c: v/byte-at (i)
    if (c = 46 and not seen-point) [seen-point: true]
    else if (c >= 48 and c <= 57) [
      if (seen-point) [
        scale: scale / 10.0
        frac: frac + decimal (c - 48) * scale
      ] else [whole: whole * 10.0 + decimal (c - 48)]
    ] else [i: v/length]
    i++
  ]
  whole + frac
]
read-xft-settings: [.
  var out: xft-settings ()
  var text: resource-text (), start: 0, i: 0
  while (i <= text/length) [
    if (i = text/length or text/byte-at (i) = 10) [
      var line: slice (text, start, i)
      start: i + 1
      var colon: 0
      while (colon < line/length and line/byte-at (colon) != 58) [colon++]
      if (colon < line/length) [
        var name: slice (line, 0, colon), v: slice (line, colon + 1, line/length), k: 0
        while (k < v/length and (v/byte-at (k) = 32 or v/byte-at (k) = 9)) [k++]
        v: slice (v, k, v/length)
        if (name = "Xft.dpi") [out/dpi: resource-decimal (v)]
        else if (name = "Xft.antialias") [out/antialias: resource-flag (v)]
        else if (name = "Xft.hinting") [out/hinting: resource-flag (v)]
        else if (name = "Xft.autohint") [out/autohint: resource-flag (v)]
        else if (name = "Xft.hintstyle") [
          out/hintstyle: if (v = "hintnone" or v = "0") [0] else if (v = "hintslight" or v = "1") [1]
            else if (v = "hintmedium" or v = "2") [2] else if (v = "hintfull" or v = "3") [3] else [-1]
        ]
      ]
    ]
    i++
  ]
  out
]

#
# X errors
#

var starting: true
var exit-on-error: false
var error-codes: list (number) ()
var error-debug: libc/getenv ("GLO55_DEBUG") != ""
var error-text: memory/allocate (128)
# A resource id as 0x and lower-case hex digits.
var hex-id: [v: u64.
  var digits: "0123456789abcdef", out: bytes (), n: v, d: list (number) ()
  if (n = u64 (0)) [return "0x0"]
  while (n != u64 (0)) [
    d/push (number (n & u64 (15)))
    n: n >> u64 (4)
  ]
  var i: d/length - 1
  while (i >= 0) [
    out ++ digits/byte-at (d/$(i))
    i: i - 1
  ]
  "0x" + out/text ()
]
var on-error: [d: pointer, e: pointer.
  var a: err-buf
  libc/copy-in (u64 (a), e, u64 (40))
  var code: number (memory/byte (a + 32)), request: number (memory/byte (a + 33))
  if (starting) [
    /extern/warn ("glo55: another window manager is already running (X error $(code) on request $(request))")
    exit-on-error: true
  ] else [
    # (as the original: Xlib's name for the error, and the resource in hex;
    # 3 BadWindow, 8 BadMatch and 9 BadDrawable are races with windows that
    # went, so they show only with GLO55_DEBUG)
    memory/zero (error-text, 128)
    xlib/get-error-text (d, code, u64 (error-text), 127)
    var msg: c-string (pointer (u64 (error-text)))
    var where: "(request $(request), resource " + hex-id (peek-u64 (a + 16)) + ")"
    if (code = 3 or code = 8 or code = 9) [
      if (error-debug) [/extern/warn ("glo55: debug: ignored X error: $(msg) " + where)]
    ] else [
      /extern/warn ("glo55: X error: $(msg) " + where)
    ]
  ]
  0
]

# Claims the root window's substructure (false if another window manager has it).
become-window-manager: [.
  xlib/set-error-handler (on-error)
  xlib/select-input (dpy, root, i64 (substructure-redirect-mask | substructure-notify-mask |
    pointer-motion-mask | property-change-mask))
  xlib/sync (dpy, 0)
  starting: false
  not exit-on-error
]

release-root: [.
  xlib/select-input (dpy, root, i64 (0))
  xlib/ungrab-key (dpy, 0, u32 (32768), root)
  xlib/sync (dpy, 0)
]

#
# Windows
#

# XWindowAttributes: x, y, width, height and whether it's viewable or
# override-redirect; 'false' in ok when the window's gone.
window-attributes: type [
  ok: false
  x: 0
  y: 0
  width: 0
  height: 0
  viewable: false
  override-redirect: false
]
get-attributes: [w: u64.
  var a: call-buf
  memory/zero (a, 144)
  if (xlib/get-window-attributes (dpy, w, u64 (a)) = 0) [return window-attributes ()]
  window-attributes (ok: true, x: memory/number (a), y: memory/number (a + 4),
    width: memory/number (a + 8), height: memory/number (a + 12),
    viewable: memory/number (a + 92) = 2, override-redirect: memory/number (a + 120) != 0)
]

existing-windows: [.
  var out: list (u64) ()
  var a: call-buf
  memory/zero (a, 32)
  if (xlib/query-tree (dpy, root, u64 (a), u64 (a + 8), u64 (a + 16), u64 (a + 24)) = 0) [return out]
  var kids: peek-pointer (a + 16), n: memory/number (a + 24)
  if (n > 0 and not is-null (kids)) [
    var b: copied (kids, n * 8), i: 0
    while (i < n) [
      out/push (peek-u64 (b + i * 8))
      i++
    ]
    xlib/free (kids)
  ]
  out
]

move-resize: [w: u64, x: number, y: number, width: number, height: number.
  xlib/move-resize-window (dpy, w, x, y, u32 (if (width < 1) [1] else [width]), u32 (if (height < 1) [1] else [height]))
]
move-window: [w: u64, x: number, y: number. xlib/move-window (dpy, w, x, y)]
map-window: [w: u64. xlib/map-window (dpy, w)]
unmap-window: [w: u64. xlib/unmap-window (dpy, w)]
raise-window: [w: u64. xlib/raise-window (dpy, w)]
destroy-window: [w: u64. xlib/destroy-window (dpy, w)]
set-input-focus: [w: u64. xlib/set-input-focus (dpy, w, 1, u64 (0))]
set-border-width: [w: u64, bw: number. xlib/set-window-border-width (dpy, w, u32 (bw))]
add-to-save-set: [w: u64. xlib/add-to-save-set (dpy, w)]
select-input: [w: u64, mask: number. xlib/select-input (dpy, w, i64 (mask))]
reparent: [w: u64, parent: u64, x: number, y: number. xlib/reparent-window (dpy, w, parent, x, y)]

# XWindowChanges: x 0, y 4, width 8, height 12, border 16, sibling 24, stack 32
stack-below: [w: u64, sibling: u64.
  var a: call-buf
  memory/zero (a, 40)
  poke-u64 (a + 24, sibling)
  memory/number (a + 32): 1
  xlib/configure-window (dpy, w, u32 (0x20 | 0x40), u64 (a))
]

configure-passthrough: [w: u64, x: number, y: number, width: number, height: number, bw: number,
    above: u64, detail: number, mask: number.
  var a: call-buf
  memory/zero (a, 40)
  memory/number (a): x
  memory/number (a + 4): y
  memory/number (a + 8): width
  memory/number (a + 12): height
  memory/number (a + 16): bw
  poke-u64 (a + 24, above)
  memory/number (a + 32): detail
  xlib/configure-window (dpy, w, u32 (mask), u64 (a))
]

# A window of glo55's own (frames and toolbars): override-redirect, with
# the events in 'mask'. XSetWindowAttributes: event_mask 72, override 88.
create-own-window: [x: number, y: number, width: number, height: number, mask: number.
  var a: call-buf
  memory/zero (a, 112)
  memory/number (a + 72): mask
  memory/number (a + 88): 1
  xlib/create-window (dpy, root, x, y, u32 (max1 (width)), u32 (max1 (height)), u32 (0), 0, u32 (1),
    u64 (0), u64 ((1 << 9) | (1 << 11)), u64 (a))
]
max1: [n: number. if (n < 1) [1] else [n]]

create-frame: [x: number, y: number, width: number, height: number.
  create-own-window (x, y, width, height, substructure-redirect-mask | substructure-notify-mask |
    exposure-mask | enter-window-mask | leave-window-mask | button-press-mask |
    button-release-mask | pointer-motion-mask)
]
create-bar: [x: number, y: number, width: number, height: number.
  create-own-window (x, y, width, height, exposure-mask | button-press-mask | button-release-mask |
    enter-window-mask | leave-window-mask | pointer-motion-mask)
]

clear-shape: [w: u64. xext/shape-combine-mask (dpy, w, 0, 0, 0, u64 (0), 0)]
# Clips a window to the bitmap at raw address 'bits' (LSB first, rows
# padded to bytes; 1 = shown).
set-shape: [w: u64, width: number, height: number, bits: number.
  var bm: xlib/create-bitmap-from-data (dpy, root, u64 (bits), u32 (width), u32 (height))
  xext/shape-combine-mask (dpy, w, 0, 0, 0, bm, 0)
  xlib/free-pixmap (dpy, bm)
]

# Tells a client its geometry (ConfigureNotify), as ICCCM asks when glo55
# says no to a ConfigureRequest.
send-configure-notify: [w: u64, x: number, y: number, width: number, height: number, bw: number.
  var a: call-buf
  memory/zero (a, 192)
  memory/number (a): 22
  poke-u64 (a + 24, u64 (dpy))
  poke-u64 (a + 32, w)
  poke-u64 (a + 40, w)
  memory/number (a + 48): x
  memory/number (a + 52): y
  memory/number (a + 56): width
  memory/number (a + 60): height
  memory/number (a + 64): bw
  xlib/send-event (dpy, w, 0, i64 (structure-notify-mask), u64 (a))
]

#
# Properties
#

# A property's type atom and its bytes (format 8), or type 0.
raw-property: type [kind: u64 (0), data: ""]
read-raw-property: [w: u64, prop: u64.
  var a: call-buf
  memory/zero (a, 48)
  if (xlib/get-window-property (dpy, w, prop, i64 (0), i64 (1024), 0, u64 (0), u64 (a), u64 (a + 8),
      u64 (a + 16), u64 (a + 24), u64 (a + 32)) != 0) [return raw-property ()]
  var data: peek-pointer (a + 32)
  if (is-null (data)) [return raw-property ()]
  var kind: peek-u64 (a), format: memory/number (a + 8), n: memory/number (a + 16)
  var out: raw-property ()
  if (kind != u64 (0) and format = 8 and n > 0) [
    var b: copied (data, n), bs: bytes (), i: 0
    while (i < n) [
      bs ++ memory/byte (b + i)
      i++
    ]
    out: raw-property (kind: kind, data: bs/text ())
  ]
  xlib/free (data)
  out
]

# A format-32 property as numbers ('ok' false if it's unset or not 32-bit).
longs: type [ok: false, items: list (i64) ()]
get-longs: [w: u64, prop: u64.
  var a: call-buf
  memory/zero (a, 48)
  var out: *longs ()
  if (xlib/get-window-property (dpy, w, prop, i64 (0), i64 (1024), 0, u64 (0), u64 (a), u64 (a + 8),
      u64 (a + 16), u64 (a + 24), u64 (a + 32)) != 0) [return out]
  var data: peek-pointer (a + 32)
  if (is-null (data)) [return out]
  var kind: peek-u64 (a), format: memory/number (a + 8), n: memory/number (a + 16)
  if (kind != u64 (0) and format = 32) [
    out/ok: true
    var b: copied (data, n * 8), i: 0
    while (i < n) [
      out/items/push (i64 (peek-u64 (b + i * 8)))
      i++
    ]
  ]
  xlib/free (data)
  out
]

set-longs: [w: u64, prop: u64, kind: u64, vals: list (i64).
  var n: vals/length
  if (n * 8 + 8 > copy-room) [
    copy-room: n * 8 + 8
    copy-mem: memory/buffer (copy-room)
    copy-buf: memory/address (copy-mem)
  ]
  var a: copy-buf, i: 0
  while (i < n) [
    poke-u64 (a + i * 8, u64 (vals/$i))
    i++
  ]
  xlib/change-property (dpy, w, prop, kind, 32, 0, u64 (a), n)
]
set-cardinals: [w: u64, prop: u64, vals: list (i64). set-longs (w, prop, xa-cardinal, vals)]
set-atoms: [w: u64, prop: u64, vals: list (u64).
  var ls: list (i64) ()
  vals/each [v. ls/push (i64 (v))]
  set-longs (w, prop, xa-atom, ls)
]
delete-property: [w: u64, prop: u64. xlib/delete-property (dpy, w, prop)]
has-atom-in: [w: u64, prop: u64, a: u64.
  var ls: get-longs (w, prop), found: false
  ls/items/each [v. if (u64 (v) = a) [found: true]]
  found
]

# A COMPOUND_TEXT (or other) title through Xlib's converters ("" if it can't).
compound-to-utf8: [w: u64, prop: u64, clean: block [s: string. string].
  var tp: call-buf
  memory/zero (tp, 40)
  if (xlib/get-text-property (dpy, w, u64 (tp), prop) = 0) [return ""]
  var a: call-buf + 64
  memory/zero (a, 16)
  var out: ""
  if (xlib/utf8-text-list (dpy, u64 (tp), u64 (a), u64 (a + 8)) >= 0) [
    var lst: peek-pointer (a), count: memory/number (a + 8)
    if (not is-null (lst) and count > 0) [
      var b: copied (lst, count * 8), i: 0, parts: bytes ()
      while (i < count) [
        var p: peek-pointer (b + i * 8)
        if (not is-null (p)) [
          if (parts/text ()/length > 0) [parts ++ " "]
          parts ++ clean (c-string (p))
        ]
        i++
      ]
      out: parts/text ()
      xlib/free-string-list (lst)
    ]
  ]
  var value: peek-pointer (tp)
  if (not is-null (value)) [xlib/free (value)]
  out
]

is-transient: [w: u64.
  var a: call-buf
  memory/zero (a, 8)
  xlib/get-transient-for-hint (dpy, w, u64 (a)) != 0
]

# Asks a window to close (WM_DELETE_WINDOW), or kills its client.
close-window: [w: u64.
  var a: call-buf
  memory/zero (a, 16)
  var supports: false
  var del: atom ("WM_DELETE_WINDOW")
  if (xlib/get-wm-protocols (dpy, w, u64 (a), u64 (a + 8)) != 0) [
    var protos: peek-pointer (a), n: memory/number (a + 8)
    if (not is-null (protos)) [
      var b: copied (protos, n * 8), i: 0
      while (i < n) [
        if (peek-u64 (b + i * 8) = del) [supports: true]
        i++
      ]
      xlib/free (protos)
    ]
  ]
  if (supports) [
    var ev: call-buf + 256
    memory/zero (ev, 192)
    memory/number (ev): client-message
    poke-u64 (ev + 32, w)
    poke-u64 (ev + 40, atom ("WM_PROTOCOLS"))
    memory/number (ev + 48): 32
    poke-u64 (ev + 56, del)
    xlib/send-event (dpy, w, 0, i64 (0), u64 (ev))
  ] else [
    xlib/kill-client (dpy, w)
  ]
]

publish-supported: [.
  var vals: list (u64) ()
  vals/push (atom ("_NET_SUPPORTED"))
  vals/push (atom ("_NET_WM_STATE"))
  vals/push (atom ("_NET_WM_STATE_FULLSCREEN"))
  vals/push (atom ("_NET_WM_DESKTOP"))
  set-atoms (root, atom ("_NET_SUPPORTED"), vals)
]

#
# Monitors, the pointer, the root window
#

monitor-geometry: type [x: 0, y: 0, width: 0, height: 0]
query-monitors: [.
  var out: list (monitor-geometry) ()
  if (xinerama/is-active (dpy) != 0) [
    var a: call-buf
  memory/zero (a, 8)
    var infos: xinerama/query-screens (dpy, u64 (a))
    var n: memory/number (a)
    if (not is-null (infos) and n > 0) [
      # XineramaScreenInfo: screen_number int, then x, y, width, height shorts
      var b: copied (infos, n * 12), i: 0
      while (i < n) [
        var s: b + i * 12
        out/push (monitor-geometry (x: peek-short (s + 4), y: peek-short (s + 6),
          width: peek-short (s + 8) & 0xFFFF, height: peek-short (s + 10) & 0xFFFF))
        i++
      ]
      xlib/free (infos)
    ]
  ]
  if (out/length = 0) [out/push (monitor-geometry (x: 0, y: 0, width: screen-width, height: screen-height))]
  out
]

# The pointer: its root position, the top-level window under it (0 = the
# root) and whether a button is held.
pointer-state: type [x: 0, y: 0, child: u64 (0), button-down: false]
query-pointer: [.
  var a: call-buf
  memory/zero (a, 48)
  xlib/query-pointer (dpy, root, u64 (a), u64 (a + 8), u64 (a + 16), u64 (a + 20), u64 (a + 24),
    u64 (a + 28), u64 (a + 32))
  pointer-state (x: memory/number (a + 16), y: memory/number (a + 20), child: peek-u64 (a + 8),
    button-down: (memory/number (a + 32) & 0x1F00) != 0)
]
warp-pointer: [x: number, y: number.
  xlib/warp-pointer (dpy, u64 (0), root, 0, 0, u32 (0), u32 (0), x, y)
]
init-cursor: [.
  var cur: xlib/create-font-cursor (dpy, u32 (68))
  xlib/define-cursor (dpy, root, cur)
]
set-root-background: [pixel: number.
  xlib/set-window-background (dpy, root, u64 (pixel) & u64 (0xFFFFFFFF))
  xlib/clear-window (dpy, root)
]
set-root-background-pixmap: [pm: u64.
  xlib/set-window-background-pixmap (dpy, root, pm)
  xlib/clear-window (dpy, root)
]

create-pixmap: [w: number, h: number. xlib/create-pixmap (dpy, root, u32 (max1 (w)), u32 (max1 (h)), u32 (depth ()))]
free-pixmap: [p: u64. xlib/free-pixmap (dpy, p)]

# Why glo55 can't draw on this display ("" if it can): every picture is put
# as 32-bit 0x00RRGGBB pixels, so the default visual has to be TrueColor
# with those masks, as on any 24 or 32-bit desktop. (The original refuses a
# display that isn't TrueColor in the same way.) XVisualInfo: depth 20,
# class 24, red, green and blue masks at 32, 40 and 48.
pixel-format-problem: [.
  var d: depth ()
  var vi: call-buf
  memory/zero (vi, 64)
  if (xlib/match-visual-info (dpy, screen, d, 4, u64 (vi)) = 0) [
    return "the default X visual is not TrueColor (depth $(d)); glo55 needs a 24/32 bit TrueColor display"
  ]
  var r: peek-u64 (vi + 32), g: peek-u64 (vi + 40), b: peek-u64 (vi + 48)
  if (r != u64 (0xFF0000) or g != u64 (0xFF00) or b != u64 (0xFF) or (d != 24 and d != 32)) [
    return "the default X visual (depth $(d)) doesn't pack pixels as 0x00RRGGBB; glo55 needs a 24/32 bit TrueColor display"
  ]
  ""
]

# Puts w x h pixels from raw memory (0x00RRGGBB, 4 bytes each, rows w*4
# apart) onto a window or pixmap at (x, y). XImage: width 0, height 4,
# xoffset 8, format 12, data 16, byte_order 24, bitmap_unit 28,
# bitmap_bit_order 32, bitmap_pad 36, depth 40, bytes_per_line 44,
# bits_per_pixel 48, masks 56/64/72.
var image: memory/allocate (160)
put-pixels: [drawable: u64, pixels: number, w: number, h: number, x: number, y: number.
  if (w <= 0 or h <= 0) [return nil]
  memory/zero (image, 160)
  memory/number (image): w
  memory/number (image + 4): h
  memory/number (image + 12): 2
  poke-u64 (image + 16, u64 (pixels))
  memory/number (image + 28): 32
  memory/number (image + 36): 32
  memory/number (image + 40): depth ()
  memory/number (image + 44): w * 4
  memory/number (image + 48): 32
  poke-u64 (image + 56, u64 (0xFF0000))
  poke-u64 (image + 64, u64 (0xFF00))
  poke-u64 (image + 72, u64 (0xFF))
  xlib/init-image (u64 (image))
  xlib/put-image (dpy, drawable, gc, u64 (image), 0, 0, x, y, u32 (w), u32 (h))
]

#
# Events
#

# The event being handled, in raw memory, and what's in it by C offset.
var event: memory/allocate (192)
var peeked: memory/allocate (192)
ev-int: [off: number. memory/number (event + off)]
ev-u64: [off: number. peek-u64 (event + off)]
ev-kind: [. memory/number (event)]
# (most events have their window at 32; a MapRequest or ConfigureRequest at 40)
ev-window: [. peek-u64 (event + 32)]

pending: [. xlib/pending (dpy)]

# Waits up to 'ms' for X to have something to read.
wait-for-events: [ms: number.
  if (xlib/pending (dpy) > 0) [return nil]
  var p: call-buf
  memory/number (p): xlib/connection-number (dpy)
  memory/number (p + 4): 1
  libc/poll (u64 (p), u64 (1), ms)
]

# Whether the queued event 'b' makes the current one 'a' needless: a later
# motion over the same window, or more raw motion.
superseded: [a: number, b: number.
  var t: memory/number (a)
  if (t != memory/number (b)) [return false]
  if (t = motion-notify) [return peek-u64 (a + 32) = peek-u64 (b + 32)]
  if (t = generic-event and xi-opcode != 0) [
    return memory/number (a + 32) = xi-opcode and memory/number (a + 36) = 17 and
      memory/number (b + 32) = xi-opcode and memory/number (b + 36) = 17
  ]
  false
]

# Reads the next event into 'event' (blocking), dropping motion the next
# queued event makes needless.
# After a MappingNotify: Xlib forgets its copy of the keyboard map, so key
# names turn into the new codes.
refresh-mapping: [. xlib/refresh-keyboard-mapping (u64 (event))]
next-event: [.
  xlib/next-event (dpy, u64 (event))
  var more: true
  while (more and xlib/events-queued (dpy, 1) > 0) [
    xlib/peek-event (dpy, u64 (peeked))
    if (superseded (event, peeked)) [xlib/next-event (dpy, u64 (event))] else [more: false]
  ]
  ev-kind ()
]

is-pointer-moved: [.
  ev-kind () = generic-event and xi-opcode != 0 and ev-int (32) = xi-opcode and ev-int (36) = 17
]

# Drops the EnterNotify events queued so far (windows that slid under a
# pointer that didn't move mustn't take the focus).
drop-enter-events: [.
  xlib/sync (dpy, 0)
  var a: call-buf
  memory/zero (a, 192)
  while (xlib/check-mask-event (dpy, i64 (enter-window-mask), u64 (a)) != 0) []
]

# Asks RandR for its screen and CRTC change events on the root: a monitor
# plugged in, unplugged, moved or resized changes the CRTCs and mostly the
# screen's size. (RandR 1.5 monitors that xrandr --setmonitor defines send
# nothing of their own: they are seen at the next such change.) False
# without RandR.
watch-screen-changes: [.
  var a: call-buf
  memory/zero (a, 8)
  if (xrandr/query-extension (dpy, u64 (a), u64 (a + 4)) = 0) [return false]
  randr-event: memory/number (a)
  # (RRScreenChangeNotifyMask | RRCrtcChangeNotifyMask: a CRTC can move or
  # change mode without the screen changing size)
  xrandr/select-input (dpy, root, 1 | 2)
  true
]
# Whether the event is RandR's RRScreenChangeNotify or RRNotify.
is-screen-change: [. randr-event >= 0 and (ev-kind () = randr-event or ev-kind () = randr-event + 1)]
# For a RandR event: Xlib takes the root's new size from an
# RRScreenChangeNotify (true when the event was one of RandR's).
note-screen-change: [.
  if (not is-screen-change ()) [return false]
  xrandr/update-configuration (u64 (event))
  screen-width: xlib/display-width (dpy, screen)
  screen-height: xlib/display-height (dpy, screen)
  true
]

query-xinput2: [.
  var a: call-buf
  memory/zero (a, 16)
  if (xlib/query-extension (dpy, "XInputExtension", u64 (a), u64 (a + 4), u64 (a + 8)) = 0) [return 0]
  var op: memory/number (a)
  memory/number (a): 2
  memory/number (a + 4): 0
  if (xi/query-version (dpy, u64 (a), u64 (a + 4)) != 0 or memory/number (a) < 2) [return 0]
  op
]

# Turns raw pointer motion (XInput 2) on or off.
watch-pointer: [on: flag.
  if (xi-opcode = 0) [return nil]
  var bits: call-buf
  memory/zero (bits, 8)
  if (on) [memory/byte (bits + 2): u8 (2)]
  # XIEventMask: deviceid int 0, mask_len int 4, mask pointer 8
  var m: call-buf + 16
  memory/number (m): 1
  memory/number (m + 4): 3
  poke-u64 (m + 8, u64 (bits))
  xi/select-events (dpy, root, u64 (m), 1)
]

#
# Keys
#

keycode-of: [name: string.
  var ks: xlib/string-to-keysym (name)
  if (ks = u64 (0)) [0] else [xlib/keysym-to-keycode (dpy, ks) & 255]
]
grab-key: [code: number, mods: number.
  xlib/grab-key (dpy, code, u32 (mods), root, 1, 1, 1)
  xlib/grab-key (dpy, code, u32 (mods | 2), root, 1, 1, 1)
  xlib/grab-key (dpy, code, u32 (mods | 16), root, 1, 1, 1)
  xlib/grab-key (dpy, code, u32 (mods | 18), root, 1, 1, 1)
]
ungrab-all-keys: [. xlib/ungrab-key (dpy, 0, u32 (32768), root)]
clean-mods: [state: number. state & (0xFF - 2 - 16)]

#
# Locale and time
#

init-locale: [.
  # (LC_CTYPE is 0)
  libc/setlocale (0, "")
  if (xlib/supports-locale () = 0) [libc/setlocale (0, "C.UTF-8")]
  xlib/set-locale-modifiers ("")
]

# Milliseconds since 1970.
var time-buf: memory/allocate (128)
var path-buf: memory/allocate (4100)

# A file's whole text, read with open and read so that a failure (a folder,
# a file that goes away, a FIFO) comes back as ok false instead of ending
# the program, as Qaldron's own read does.
file-text: type [ok: false, text: ""]
var read-buf: memory/allocate (65536)
read-file: [path: string.
  var fd: libc/open-file (path, 0)
  if (fd < 0) [return file-text ()]
  var out: bytes (), going: true, ok: true
  while (going) [
    var n: number (libc/read-into (fd, u64 (read-buf), u64 (65536)))
    if (n < 0) [
      ok: false
      going: false
    ] else if (n = 0) [
      going: false
    ] else [
      var i: 0
      while (i < n) [
        out ++ memory/byte (read-buf + i)
        i++
      ]
    ]
  ]
  libc/close-file (fd)
  if (ok) [file-text (ok: true, text: out/text ())] else [file-text ()]
]

# A path with links, '.' and '..' resolved, as os.real_path gives it (the
# path as given if it can't be resolved).
real-path: [p: string.
  var r: libc/real-path (p, u64 (path-buf))
  if (is-null (r)) [p] else [c-string (r)]
]

# The running program's own path ("" if it can't be read).
executable: [.
  var n: number (libc/read-link ("/proc/self/exe", u64 (path-buf), u64 (4096)))
  if (n <= 0) [return ""]
  var out: bytes (), i: 0
  while (i < n) [
    out ++ memory/byte (path-buf + i)
    i++
  ]
  out/text ()
]
now-ms: [.
  libc/clock-gettime (0, u64 (time-buf))
  i64 (peek-u64 (time-buf)) * i64 (1000) + i64 (peek-u64 (time-buf + 8)) / i64 (1000000)
]

# The local time, broken down (tm_sec at 0 ... tm_wday at 24, tm_yday 28,
# tm_gmtoff, seconds east of UTC, at 40).
local-time: type [sec: 0, min: 0, hour: 0, mday: 0, mon: 0, year: 0, wday: 0, yday: 0, gmtoff: 0]
local-now: [.
  libc/clock-gettime (0, u64 (time-buf))
  libc/localtime-r (u64 (time-buf), u64 (time-buf + 16))
  var t: time-buf + 16
  local-time (sec: memory/number (t), min: memory/number (t + 4), hour: memory/number (t + 8),
    mday: memory/number (t + 12), mon: memory/number (t + 16), year: memory/number (t + 20) + 1900,
    wday: memory/number (t + 24), yday: memory/number (t + 28), gmtoff: memory/number (t + 40))
]
