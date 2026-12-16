# xresources.py "Name: value\nName: value": sets the root window's
# RESOURCE_MANAGER, as xrdb does (for tests where xrdb isn't installed)
import ctypes, sys
X = ctypes.CDLL("libX11.so.6"); X.XOpenDisplay.restype = ctypes.c_void_p
d = ctypes.c_void_p(X.XOpenDisplay(None)); root = X.XDefaultRootWindow(d)
atom = X.XInternAtom(d, b"RESOURCE_MANAGER", 0)
text = sys.argv[1].encode().replace(b"\\n", b"\n")
X.XChangeProperty(d, ctypes.c_ulong(root), ctypes.c_ulong(atom), ctypes.c_ulong(31), 8, 0, text, len(text))
X.XCloseDisplay(d)
