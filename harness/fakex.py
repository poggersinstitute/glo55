#!/usr/bin/python3
"""Stand-ins for the X tools glo55's own test scripts call, so the scripts run
unchanged on a machine with only Xvfb, ImageMagick and python3 (ctypes and
libX11/libXtst, nothing to install).

One file, many names: the command it acts as is the name it was run by
(harness/bin/xdotool is a link to this file, and so on).

  xdotool   click, mousedown, mouseup, key, mousemove, mousemove_relative,
            getmouselocation, search, getwindowfocus, getwindowname
  xwininfo  -root, -id, -tree, -children
  xprop     -id W PROPERTY (atom lists only)
  wmctrl    -i -r W -b add|remove|toggle,fullscreen
  xdpyinfo  (prints the screen size; fails while harness/xvfb-randr.sh is still
            setting up a two-monitor server)
  xterm, xclock, xeyes
            a plain window with the client's title and class, filled with its
            background colour; it leaves when the window manager asks it to
            close (WM_DELETE_WINDOW) or, for xterm -e, when the command ends
  make      install and uninstall run the real make; anything else does
            nothing (the scripts rebuild glo55 with make; build.sh did)
"""
import ctypes
import ctypes.util
import os
import re
import select
import subprocess
import sys
import time

c_ulong, c_int, c_uint, c_void_p, c_char_p, c_long = (
    ctypes.c_ulong, ctypes.c_int, ctypes.c_uint, ctypes.c_void_p, ctypes.c_char_p, ctypes.c_long)

X = ctypes.CDLL(ctypes.util.find_library("X11"))
XT = ctypes.CDLL(ctypes.util.find_library("Xtst") or "libXtst.so.6")


def proto(fn, res, *args):
    fn.restype = res
    fn.argtypes = list(args)


proto(X.XOpenDisplay, c_void_p, c_char_p)
proto(X.XDefaultRootWindow, c_ulong, c_void_p)
proto(X.XDefaultScreen, c_int, c_void_p)
proto(X.XDisplayWidth, c_int, c_void_p, c_int)
proto(X.XDisplayHeight, c_int, c_void_p, c_int)
proto(X.XInternAtom, c_ulong, c_void_p, c_char_p, c_int)
proto(X.XGetAtomName, c_void_p, c_void_p, c_ulong)
proto(X.XFree, c_int, c_void_p)
proto(X.XFlush, c_int, c_void_p)
proto(X.XSync, c_int, c_void_p, c_int)
proto(X.XQueryTree, c_int, c_void_p, c_ulong, ctypes.POINTER(c_ulong), ctypes.POINTER(c_ulong),
      ctypes.POINTER(ctypes.POINTER(c_ulong)), ctypes.POINTER(c_uint))
proto(X.XTranslateCoordinates, c_int, c_void_p, c_ulong, c_ulong, c_int, c_int,
      ctypes.POINTER(c_int), ctypes.POINTER(c_int), ctypes.POINTER(c_ulong))
proto(X.XQueryPointer, c_int, c_void_p, c_ulong, ctypes.POINTER(c_ulong), ctypes.POINTER(c_ulong),
      ctypes.POINTER(c_int), ctypes.POINTER(c_int), ctypes.POINTER(c_int), ctypes.POINTER(c_int),
      ctypes.POINTER(c_uint))
proto(X.XGetInputFocus, c_int, c_void_p, ctypes.POINTER(c_ulong), ctypes.POINTER(c_int))
proto(X.XGetWindowProperty, c_int, c_void_p, c_ulong, c_ulong, c_long, c_long, c_int, c_ulong,
      ctypes.POINTER(c_ulong), ctypes.POINTER(c_int), ctypes.POINTER(c_ulong), ctypes.POINTER(c_ulong),
      ctypes.POINTER(c_void_p))
proto(X.XChangeProperty, c_int, c_void_p, c_ulong, c_ulong, c_ulong, c_int, c_int, c_void_p, c_int)
proto(X.XCreateSimpleWindow, c_ulong, c_void_p, c_ulong, c_int, c_int, c_uint, c_uint, c_uint, c_ulong, c_ulong)
proto(X.XMapWindow, c_int, c_void_p, c_ulong)
proto(X.XSelectInput, c_int, c_void_p, c_ulong, c_long)
proto(X.XSetWMProtocols, c_int, c_void_p, c_ulong, ctypes.POINTER(c_ulong), c_int)
proto(X.XPending, c_int, c_void_p)
proto(X.XNextEvent, c_int, c_void_p, c_void_p)
proto(X.XConnectionNumber, c_int, c_void_p)
proto(X.XSendEvent, c_int, c_void_p, c_ulong, c_int, c_long, c_void_p)
proto(X.XStringToKeysym, c_ulong, c_char_p)
proto(X.XKeysymToKeycode, ctypes.c_ubyte, c_void_p, c_ulong)
proto(X.XSetErrorHandler, c_void_p, c_void_p)
proto(XT.XTestFakeKeyEvent, c_int, c_void_p, c_uint, c_int, c_ulong)
proto(XT.XTestFakeButtonEvent, c_int, c_void_p, c_uint, c_int, c_ulong)
proto(XT.XTestFakeMotionEvent, c_int, c_void_p, c_int, c_int, c_int, c_ulong)
proto(XT.XTestFakeRelativeMotionEvent, c_int, c_void_p, c_int, c_int, c_ulong)


class WindowAttributes(ctypes.Structure):
    _fields_ = [("x", c_int), ("y", c_int), ("width", c_int), ("height", c_int), ("border_width", c_int),
                ("depth", c_int), ("visual", c_void_p), ("root", c_ulong), ("class_", c_int),
                ("bit_gravity", c_int), ("win_gravity", c_int), ("backing_store", c_int),
                ("backing_planes", c_ulong), ("backing_pixel", c_ulong), ("save_under", c_int),
                ("colormap", c_ulong), ("map_installed", c_int), ("map_state", c_int),
                ("all_event_masks", c_long), ("your_event_mask", c_long), ("do_not_propagate_mask", c_long),
                ("override_redirect", c_int), ("screen", c_void_p)]


proto(X.XGetWindowAttributes, c_int, c_void_p, c_ulong, ctypes.POINTER(WindowAttributes))

# a window that vanished between two calls is no reason to stop
ERROR_HANDLER = ctypes.CFUNCTYPE(c_int, c_void_p, c_void_p)(lambda d, e: 0)

dpy = None
root = 0


def connect():
    global dpy, root
    dpy = X.XOpenDisplay(None)
    if not dpy:
        sys.exit(os.path.basename(sys.argv[0]) + ": cannot open display")
    X.XSetErrorHandler(ERROR_HANDLER)
    root = X.XDefaultRootWindow(dpy)


def atom(name):
    return X.XInternAtom(dpy, name.encode(), 0)


def atom_name(a):
    p = X.XGetAtomName(dpy, a)
    if not p:
        return ""
    s = ctypes.string_at(p).decode()
    X.XFree(p)
    return s


def get_property(w, name, kind=0):
    """(type, format, bytes) or None."""
    actual, fmt, n, after, data = c_ulong(), c_int(), c_ulong(), c_ulong(), c_void_p()
    if X.XGetWindowProperty(dpy, w, atom(name), 0, 1 << 20, 0, kind, ctypes.byref(actual), ctypes.byref(fmt),
                            ctypes.byref(n), ctypes.byref(after), ctypes.byref(data)) != 0 or not actual.value:
        return None
    size = {8: 1, 16: ctypes.sizeof(ctypes.c_short), 32: ctypes.sizeof(c_long)}.get(fmt.value, 1)
    raw = ctypes.string_at(data, n.value * size) if data else b""
    if data:
        X.XFree(data)
    return actual.value, fmt.value, raw


def longs(raw):
    n = len(raw) // ctypes.sizeof(c_long)
    return list((c_ulong * n).from_buffer_copy(raw[:n * ctypes.sizeof(c_long)]))


def window_name(w):
    for prop in ("_NET_WM_NAME", "WM_NAME"):
        p = get_property(w, prop)
        if p and p[2]:
            return p[2].decode("utf-8", "replace")
    return ""


def window_class(w):
    p = get_property(w, "WM_CLASS")
    if not p:
        return []
    return [s.decode("utf-8", "replace") for s in p[2].split(b"\0") if s]


def attributes(w):
    a = WindowAttributes()
    if not X.XGetWindowAttributes(dpy, w, ctypes.byref(a)):
        return None
    return a


def tree(w):
    """(root, parent, children bottom first)."""
    r, par, kids, n = c_ulong(), c_ulong(), ctypes.POINTER(c_ulong)(), c_uint()
    if not X.XQueryTree(dpy, w, ctypes.byref(r), ctypes.byref(par), ctypes.byref(kids), ctypes.byref(n)):
        return 0, 0, []
    out = [kids[i] for i in range(n.value)]
    if kids:
        X.XFree(kids)
    return r.value, par.value, out


def all_windows(w=None):
    w = root if w is None else w
    for c in tree(w)[2]:
        yield c
        yield from all_windows(c)


def absolute(w):
    x, y, child = c_int(), c_int(), c_ulong()
    X.XTranslateCoordinates(dpy, w, root, 0, 0, ctypes.byref(x), ctypes.byref(y), ctypes.byref(child))
    return x.value, y.value


def pointer():
    r, child, rx, ry, wx, wy, mask = c_ulong(), c_ulong(), c_int(), c_int(), c_int(), c_int(), c_uint()
    X.XQueryPointer(dpy, root, ctypes.byref(r), ctypes.byref(child), ctypes.byref(rx), ctypes.byref(ry),
                    ctypes.byref(wx), ctypes.byref(wy), ctypes.byref(mask))
    return rx.value, ry.value, child.value


MAP_STATES = {0: "IsUnMapped", 1: "IsUnviewable", 2: "IsViewable"}


def parse_window_id(s):
    return int(s, 0)


#
# xdotool
#

MODIFIER_KEYS = {"super": "Super_L", "shift": "Shift_L", "ctrl": "Control_L", "control": "Control_L",
                 "alt": "Alt_L", "meta": "Meta_L", "mod4": "Super_L", "mod1": "Alt_L"}
KEY_ALIASES = {"return": "Return", "enter": "Return", "tab": "Tab", "escape": "Escape", "esc": "Escape",
               "space": "space", "left": "Left", "right": "Right", "up": "Up", "down": "Down",
               "backspace": "BackSpace", "delete": "Delete", "home": "Home", "end": "End"}


def keycode(name):
    ks = X.XStringToKeysym(KEY_ALIASES.get(name.lower(), name).encode())
    if not ks and len(name) == 1:
        ks = ord(name)
    return X.XKeysymToKeycode(dpy, ks) if ks else 0


def press_combo(combo, delay):
    parts = combo.split("+")
    mods = [keycode(MODIFIER_KEYS.get(p.lower(), p)) for p in parts[:-1]]
    key = keycode(parts[-1])
    if not key:
        sys.stderr.write("xdotool: unknown key %r\n" % parts[-1])
        return
    for m in mods:
        XT.XTestFakeKeyEvent(dpy, m, 1, 0)
    XT.XTestFakeKeyEvent(dpy, key, 1, 0)
    XT.XTestFakeKeyEvent(dpy, key, 0, 0)
    for m in reversed(mods):
        XT.XTestFakeKeyEvent(dpy, m, 0, 0)
    X.XSync(dpy, 0)
    time.sleep(delay / 1000.0)


def search(args):
    visible_only, name_re, class_re = False, None, None
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--onlyvisible":
            visible_only = True
        elif a == "--name":
            name_re = args[i + 1]
            i += 1
        elif a == "--class":
            class_re = args[i + 1]
            i += 1
        elif not a.startswith("--"):
            name_re = a
        i += 1
    found = []
    for w in all_windows():
        if name_re is not None and not re.search(name_re, window_name(w), re.I):
            continue
        if class_re is not None and not any(re.search(class_re, c, re.I) for c in window_class(w)):
            continue
        if visible_only:
            a = attributes(w)
            if not a or a.map_state != 2:
                continue
        found.append(w)
    return found


def xdotool(args):
    connect()
    i, last_window, status = 0, None, 0
    while i < len(args):
        cmd = args[i]
        i += 1
        rest = []
        while i < len(args) and args[i] not in XDOTOOL_COMMANDS:
            rest.append(args[i])
            i += 1
        rest = [r for r in rest if r != "--"]
        if cmd in ("click", "mousedown", "mouseup"):
            repeat, button, j = 1, None, 0
            while j < len(rest):
                if rest[j] == "--repeat":
                    repeat = int(rest[j + 1])
                    j += 1
                elif not rest[j].startswith("--"):
                    button = int(rest[j])
                j += 1
            button = button or 1
            for _ in range(repeat):
                if cmd in ("click", "mousedown"):
                    XT.XTestFakeButtonEvent(dpy, button, 1, 0)
                if cmd in ("click", "mouseup"):
                    XT.XTestFakeButtonEvent(dpy, button, 0, 0)
                X.XSync(dpy, 0)
        elif cmd == "key":
            delay, keys, j = 12, [], 0
            while j < len(rest):
                if rest[j] == "--delay":
                    delay = int(rest[j + 1])
                    j += 1
                elif not rest[j].startswith("--"):
                    keys.append(rest[j])
                j += 1
            for k in keys:
                press_combo(k, delay)
        elif cmd == "mousemove":
            nums = [int(r) for r in rest if re.fullmatch(r"-?\d+", r)]
            if "--screen" in rest:
                nums = nums[1:]
            XT.XTestFakeMotionEvent(dpy, -1, nums[0], nums[1], 0)
            X.XSync(dpy, 0)
        elif cmd == "mousemove_relative":
            nums = [int(r) for r in rest]
            XT.XTestFakeRelativeMotionEvent(dpy, nums[0], nums[1], 0)
            X.XSync(dpy, 0)
        elif cmd == "getmouselocation":
            x, y, child = pointer()
            w = child or root
            if "--shell" in rest:
                print("X=%d\nY=%d\nSCREEN=0\nWINDOW=%d" % (x, y, w))
            else:
                print("x:%d y:%d screen:0 window:%d" % (x, y, w))
        elif cmd == "search":
            found = search(rest)
            for w in found:
                print(w)
            last_window = found[0] if found else None
            if not found:
                status = 1
        elif cmd == "getwindowfocus":
            w, rev = c_ulong(), c_int()
            X.XGetInputFocus(dpy, ctypes.byref(w), ctypes.byref(rev))
            last_window = w.value
            if not (rest or (i < len(args) and args[i] == "getwindowname")):
                print(last_window)
        elif cmd == "getwindowname":
            w = int(rest[0], 0) if rest else last_window
            if w:
                print(window_name(w))
        else:
            sys.stderr.write("xdotool stand-in: %s is not supported\n" % cmd)
            return 1
    X.XSync(dpy, 0)
    return status


XDOTOOL_COMMANDS = {"click", "mousedown", "mouseup", "key", "mousemove", "mousemove_relative",
                    "getmouselocation", "search", "getwindowfocus", "getwindowname"}


#
# xwininfo
#

def describe_child(w):
    a = attributes(w)
    if not a:
        return None
    name = window_name(w)
    shown = '"%s"' % name if name else "(has no name)"
    cls = window_class(w)
    cls_s = ': ("%s" "%s")' % (cls[0], cls[1]) if len(cls) >= 2 else ": ()"
    x, y = absolute(w)
    return "     0x%x %s%s  %dx%d+%d+%d  +%d+%d" % (w, shown, cls_s, a.width, a.height, a.x, a.y, x, y)


def xwininfo(args):
    connect()
    w = root
    if "-id" in args:
        w = parse_window_id(args[args.index("-id") + 1])
    a = attributes(w)
    if not a:
        sys.stderr.write("xwininfo: error: no such window\n")
        return 1
    name = window_name(w)
    if w == root:
        label = "(the root window) (has no name)"
    else:
        label = '"%s"' % name if name else "(has no name)"
    print("\nxwininfo: Window id: 0x%x %s\n" % (w, label))
    if "-tree" in args or "-children" in args:
        r, par, kids = tree(w)
        print("  Root window id: 0x%x (the root window) (has no name)" % r)
        pname = window_name(par) if par else ""
        if par:
            print("  Parent window id: 0x%x %s" % (par, '"%s"' % pname if pname else "(has no name)"))
        print("     %d %s:" % (len(kids), "child" if len(kids) == 1 else "children"))
        todo = list(reversed(kids))  # top first, as xwininfo lists them
        for k in todo:
            line = describe_child(k)
            if line:
                print(line)
            if "-tree" in args:
                for g in all_windows(k):
                    line = describe_child(g)
                    if line:
                        print("   " + line)
        print("")
        return 0
    x, y = absolute(w)
    print("  Absolute upper-left X:  %d" % x)
    print("  Absolute upper-left Y:  %d" % y)
    print("  Relative upper-left X:  %d" % a.x)
    print("  Relative upper-left Y:  %d" % a.y)
    print("  Width: %d" % a.width)
    print("  Height: %d" % a.height)
    print("  Depth: %d" % a.depth)
    print("  Border width: %d" % a.border_width)
    print("  Map State: %s" % MAP_STATES.get(a.map_state, "IsUnMapped"))
    print("  Override Redirect State: %s" % ("yes" if a.override_redirect else "no"))
    print("  -geometry %dx%d+%d+%d\n" % (a.width, a.height, x, y))
    return 0


#
# xprop, wmctrl, xdpyinfo
#

def xprop(args):
    connect()
    w = parse_window_id(args[args.index("-id") + 1]) if "-id" in args else root
    names = [a for a in args if not a.startswith("-") and a not in (args[args.index("-id") + 1] if "-id" in args else "",)]
    for name in names:
        p = get_property(w, name)
        if not p:
            print("%s:  not found." % name)
            continue
        kind = atom_name(p[0])
        if kind == "ATOM":
            print("%s(ATOM) = %s" % (name, ", ".join(atom_name(v) for v in longs(p[2]))))
        elif p[1] == 32:
            print("%s(%s) = %s" % (name, kind, ", ".join(str(v) for v in longs(p[2]))))
        else:
            print('%s(%s) = "%s"' % (name, kind, p[2].decode("utf-8", "replace")))
    return 0


class ClientMessage(ctypes.Structure):
    _fields_ = [("type", c_int), ("serial", c_ulong), ("send_event", c_int), ("display", c_void_p),
                ("window", c_ulong), ("message_type", c_ulong), ("format", c_int), ("data", c_long * 5)]


def wmctrl(args):
    connect()
    if "-r" not in args or "-b" not in args:
        sys.stderr.write("wmctrl stand-in: only -i -r WIN -b ACTION,PROP is supported\n")
        return 1
    w = parse_window_id(args[args.index("-r") + 1])
    parts = args[args.index("-b") + 1].split(",")
    how = {"remove": 0, "add": 1, "toggle": 2}[parts[0]]
    props = [atom("_NET_WM_STATE_" + p.upper()) for p in parts[1:]] + [0, 0]
    ev = ClientMessage()
    ev.type = 33
    ev.send_event = 1
    ev.window = w
    ev.message_type = atom("_NET_WM_STATE")
    ev.format = 32
    ev.data[0], ev.data[1], ev.data[2], ev.data[3] = how, props[0], props[1], 1
    buf = ctypes.create_string_buffer(192)
    ctypes.memmove(buf, ctypes.byref(ev), ctypes.sizeof(ev))
    X.XSendEvent(dpy, root, 0, (1 << 19) | (1 << 20), buf)
    X.XSync(dpy, 0)
    return 0


def xdpyinfo(args):
    # harness/xvfb-randr.sh is still defining a two-monitor server's monitors
    if os.path.exists("/tmp/glo55-randr-pending-" + os.environ.get("DISPLAY", "").lstrip(":").split(".")[0]):
        sys.exit("xdpyinfo: the server's monitors are not ready yet")
    connect()
    s = X.XDefaultScreen(dpy)
    print("name of display:    %s" % os.environ.get("DISPLAY", ""))
    print("screen #0:\n  dimensions:    %dx%d pixels" % (X.XDisplayWidth(dpy, s), X.XDisplayHeight(dpy, s)))
    return 0


#
# Clients: xterm, xclock, xeyes
#

COLOURS = {"white": 0xffffff, "black": 0x000000}


def colour(s, default):
    if s is None:
        return default
    if s.startswith("#") and len(s) == 7:
        return int(s[1:], 16)
    return COLOURS.get(s.lower(), default)


def client(kind, args):
    title, cls = kind, {"xterm": "XTerm", "xclock": "XClock", "xeyes": "XEyes"}[kind]
    size = {"xterm": (324, 174), "xclock": (164, 164), "xeyes": (150, 100)}[kind]
    pos = (0, 0)
    bg = {"xterm": 0x000000, "xclock": 0xffffff, "xeyes": 0xf0f0f0}[kind]
    command = None
    i = 0
    while i < len(args):
        a = args[i]
        if a in ("-T", "-title") and i + 1 < len(args):
            title = args[i + 1]
            i += 1
        elif a == "-geometry" and i + 1 < len(args):
            m = re.fullmatch(r"(\d+)x(\d+)(?:([+-]\d+)([+-]\d+))?", args[i + 1])
            if m:
                w, h = int(m.group(1)), int(m.group(2))
                if kind == "xterm":  # characters, as DejaVu Sans Mono 11 would make them
                    w, h = w * 8 + 4, h * 17 + 4
                size = (w, h)
                if m.group(3):
                    pos = (int(m.group(3)), int(m.group(4)))
            i += 1
        elif a == "-bg" and i + 1 < len(args):
            bg = colour(args[i + 1], bg)
            i += 1
        elif a in ("-fa", "-fs", "-fg", "-fn", "-name", "-class"):
            i += 1
        elif a == "-e":
            command = args[i + 1:]
            break
        i += 1
    connect()
    w = X.XCreateSimpleWindow(dpy, root, pos[0], pos[1], size[0], size[1], 0, 0, bg)
    utf8 = atom("UTF8_STRING")
    t = title.encode()
    X.XChangeProperty(dpy, w, atom("_NET_WM_NAME"), utf8, 8, 0, t, len(t))
    X.XChangeProperty(dpy, w, atom("WM_NAME"), atom("STRING"), 8, 0, t, len(t))
    c = kind.encode() + b"\0" + cls.encode() + b"\0"
    X.XChangeProperty(dpy, w, atom("WM_CLASS"), atom("STRING"), 8, 0, c, len(c))
    delete = atom("WM_DELETE_WINDOW")
    protos = (c_ulong * 1)(delete)
    X.XSetWMProtocols(dpy, w, protos, 1)
    X.XSelectInput(dpy, w, (1 << 15) | (1 << 17))  # Exposure, StructureNotify
    X.XMapWindow(dpy, w)
    X.XFlush(dpy)
    child = None
    if command:
        child = subprocess.Popen(command if len(command) > 1 else ["sh", "-c", command[0]],
                                 stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    fd = X.XConnectionNumber(dpy)
    ev = ctypes.create_string_buffer(192)
    while True:
        while X.XPending(dpy):
            X.XNextEvent(dpy, ev)
            kind_of = ctypes.c_int.from_buffer(ev).value
            if kind_of == 33:
                msg = ClientMessage.from_buffer_copy(ev.raw[:ctypes.sizeof(ClientMessage)])
                if msg.data[0] == delete:
                    return 0
            if kind_of == 17:  # DestroyNotify (killed by the WM)
                return 0
        if child is not None and child.poll() is not None:
            return 0
        try:
            select.select([fd], [], [], 0.1)
        except InterruptedError:
            pass


def main():
    name = os.path.basename(sys.argv[0])
    args = sys.argv[1:]
    if name == "make":
        # building is build.sh's job; install and uninstall are real
        if "install" in args or "uninstall" in args:
            here = os.path.dirname(os.path.abspath(sys.argv[0]))
            for d in os.environ.get("PATH", "").split(os.pathsep):
                real = os.path.join(d, "make")
                if os.path.abspath(d) != here and os.access(real, os.X_OK):
                    os.execv(real, ["make"] + args)
            sys.stderr.write("make: no real make on PATH for install\n")
            return 1
        return 0
    if name == "xdotool":
        return xdotool(args)
    if name == "xwininfo":
        return xwininfo(args)
    if name == "xprop":
        return xprop(args)
    if name == "wmctrl":
        return wmctrl(args)
    if name == "xdpyinfo":
        return xdpyinfo(args)
    if name in ("xterm", "xclock", "xeyes"):
        return client(name, args)
    sys.stderr.write("fakex.py: run me as xdotool, xwininfo, xprop, wmctrl, xdpyinfo, xterm, xclock, xeyes or make\n")
    return 2


if __name__ == "__main__":
    try:
        sys.exit(main())
    except BrokenPipeError:
        sys.exit(0)
