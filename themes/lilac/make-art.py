#!/usr/bin/env python3
# Lilac art: crisp Windows 3.1 / 95 style windows in a dusty lilac-grey for
# Glo55. Run from the theme directory:  python3 make-art.py   (needs numpy
# and Pillow; writes art/). Straight, square-cornered double-line frames,
# inset bevels and a soft print grain; every piece is drawn here from
# numbers (original art). The edges are tiles under corner pieces.
import os, math
import numpy as np
from PIL import Image, ImageDraw

SS = 4                       # supersampling, for the round parts only
P = 128                      # period of the edge tiles (only the grain repeats)
C = 12                       # corner piece size
OUT, FR, IN = 2, 5, 2        # outer outline, frame band, inner line
L = R = B = OUT + FR + IN    # 9
ROW = 30                     # the title row
T = L + ROW + 2              # 41: the row and the dark line under it

PLUM, SOFT = '#1c0f1a', '#4e404b'
FACE = {'focused': '#bcadb7', 'unfocused': '#c6bdc3'}
LIGHT = {'focused': '#d6cad2', 'unfocused': '#dbd4d8'}
MID = {'focused': '#a0949e', 'unfocused': '#aca4aa'}
DEEP = {'focused': '#80737e', 'unfocused': '#948b92'}
INK = {'focused': PLUM, 'unfocused': '#3d313b'}
INNER = {'focused': SOFT, 'unfocused': '#665a63'}
BTN_OL = {'focused': '#43313d', 'unfocused': '#5a4c56'}
BTN_FACE, BTN_SHADE, BTN_LIGHT = '#bdadb8', '#9a8a95', '#dcd1d8'
ROSE, ROSE_EDGE, ROSE_LIGHT, ROSE_DEEP = '#d08c99', '#c38a96', '#e2b0b9', '#a46e79'
ROSE_UNF, ROSE_UNF_EDGE = '#cdabb1', '#bb9aa1'
TEAL, TEAL_OL, DOC, DOC_OL = '#5e6b72', '#1c0f1a', '#998a96', '#685c66'
MINT, GRIDL = '#92a8a9', '#b4bfc1'
WALL, WALL_GRID = '#92a8a9', '#b4bfc1'
YELLOW = '#e8c66a'
BARS = {  # face, light bevel, dark bevel, deep (inset box), chip face, chip hover
    'carmine': dict(face='#9e2c40', light='#c0596a', dark='#6d1a2b', deep='#5a1323', chip='#a83347', hover='#b94558', down='#7f2032'),
    'ocher':   dict(face='#a8592b', light='#cc8352', dark='#743a18', deep='#5f2f13', chip='#b2632f', hover='#c2743e', down='#86441d'),
}

def rgb(h): h = h.lstrip('#'); return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)

def grain(a, seed, amount=3.2):
    """Soft print grain: a little gaussian noise and the odd speck."""
    rng = np.random.default_rng(seed); h, w = a.shape[:2]
    n = rng.normal(0, amount, (h, w)) + (rng.random((h, w)) < 0.008) * rng.choice([-1, 1], (h, w)) * 9
    a[..., :3] = np.clip(a[..., :3] + n[..., None], 0, 255)
    return a

class Px:
    """A 1x RGBA canvas filled with crisp rectangles."""
    def __init__(s, w, h): s.a = np.zeros((h, w, 4)); s.w, s.h = w, h
    def rect(s, x0, y0, x1, y1, col):     # [x0, x1) x [y0, y1); negatives count from the far edge
        f = lambda v, n: v + n if v < 0 else v
        s.a[f(y0, s.h):f(y1, s.h) if y1 != 0 else s.h, f(x0, s.w):f(x1, s.w) if x1 != 0 else s.w] = list(rgb(col)) + [255]
    def img(s, seed, amount=3.2):
        return Image.fromarray(grain(s.a.copy(), seed, amount).round().astype(np.uint8), 'RGBA')

# ------------------------------------------------------------ the frame
def frame(st, W, H):
    """The whole frame at W x H: outline, raised frame band, inner line, title row."""
    c = Px(W, H); face, light, mid, deep = FACE[st], LIGHT[st], MID[st], DEEP[st]
    c.rect(0, 0, W, H, INK[st])                                  # outer outline
    c.rect(OUT, OUT, W - OUT, H - OUT, face)                     # the frame band
    c.rect(OUT, OUT, W - OUT, OUT + 1, light); c.rect(OUT, OUT, OUT + 1, H - OUT, light)
    c.rect(OUT, H - OUT - 1, W - OUT, H - OUT, mid); c.rect(W - OUT - 1, OUT, W - OUT, H - OUT, mid)
    k = OUT + FR                                                 # the inner line round row + client
    c.rect(k, k, W - k, H - k, INNER[st])
    # the title row (inset: a deep line along its top and left, a light one along its foot)
    c.rect(L, L, W - L, L + ROW, face)
    c.rect(L, L, W - L, L + 1, deep); c.rect(L, L, L + 1, L + ROW, deep)
    c.rect(L, L + ROW - 1, W - L, L + ROW, light)
    c.rect(L, L + ROW, W - L, T, INK[st])                       # the dark line under the title
    c.rect(L, T, W - L, H - L, '#000000'); c.a[T:H - L, L:W - L, 3] = 0   # the client
    return c.img(seed=11 if st == 'focused' else 12)

def cut_frame(st):
    W0, H0 = 2 * C + P, T + B + P
    im = frame(st, W0, H0); d = f'art/{st}'
    for n, box in {'top': (C, 0, C + P, T), 'bottom': (C, H0 - B, C + P, H0),
                   'left': (0, T, L, T + P), 'right': (W0 - R, T, W0, T + P),
                   'corner-tl': (0, 0, C, T), 'corner-tr': (W0 - C, 0, W0, T),
                   'corner-bl': (0, H0 - B, C, H0), 'corner-br': (W0 - C, H0 - B, W0, H0)}.items():
        im.crop(box).save(f'{d}/{n}.png')

# ------------------------------------------------------------ round bits (supersampled)
def col(h, a=255): return tuple(int(x) for x in rgb(h)) + (a,)
def big(w, h, fill=(0, 0, 0, 0)): return Image.new('RGBA', (w * SS, h * SS), fill)
def down(im): return im.resize((im.width // SS, im.height // SS), Image.LANCZOS)
def sbox(x0, y0, x1, y1): return [x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1]

def sheet(st, w, h, pad=2):
    """The document mark: a plain portrait sheet (2:3) with a dark outline and
    a thin 2px drop shadow down-right, on a transparent ground (it floats)."""
    f = st == 'focused'
    c = Px(w + pad + 2, h + pad + 2)
    c.rect(pad + 2, pad + 2, pad + 2 + w, pad + 2 + h, SOFT if f else '#80737e')    # the shadow
    c.rect(pad, pad, pad + w, pad + h, DOC_OL if f else '#7a7079')
    c.rect(pad + 2, pad + 2, pad + w - 2, pad + h - 2, DOC if f else '#aaa0a8')
    im = c.img(seed=21 if f else 22, amount=2.0)
    a = np.array(im); a[..., 3] = np.where(c.a[..., 3] > 0, 255, 0); return Image.fromarray(a, 'RGBA')

def icon_box(st):
    """The title row's mark: an 18x27 sheet, free of the frame, its top
    breaking over the row's top line (placed at left 14, top 3)."""
    return sheet(st, 18, 27)

RULE_A, RULE_B = 2, 2
def rule(st, which):
    """The staggered double rule along the foot of the title row: line A in
    the dark ink, line B under it in the softer plum. 8px wide, it tiles."""
    c = Px(8, RULE_A if which == 'a' else RULE_B)
    c.rect(0, 0, 8, c.h, INK[st] if which == 'a' else INNER[st])
    return c.img(seed=25, amount=0.0)

BS = 24
def button(kind, st, mode):
    """Win95 buttons: dark outline, raised bevel (inverted when pressed)."""
    f = st == 'focused'
    face, shade, light = BTN_FACE, BTN_SHADE, BTN_LIGHT
    if kind == 'close':
        face, shade, light = (ROSE, ROSE_DEEP, ROSE_LIGHT) if f else (ROSE_UNF, ROSE_UNF_EDGE, '#ddc4c8')
    elif not f:
        face, shade, light = FACE['unfocused'], '#a79ea4', '#dfd8dc'
    if mode == 'hover':
        face = '#%02x%02x%02x' % tuple(int(min(255, v * 1.07)) for v in rgb(face))
    c = Px(BS, BS); c.rect(0, 0, BS, BS, BTN_OL[st]); c.rect(2, 2, BS - 2, BS - 2, face)
    tl, br = (shade, light) if mode == 'pressed' else (light, shade)
    c.rect(2, 2, BS - 2, 4, tl); c.rect(2, 2, 4, BS - 2, tl)
    c.rect(2, BS - 4, BS - 2, BS - 2, br); c.rect(BS - 4, 2, BS - 2, BS - 2, br)
    if kind == 'close':   # the rose edge just inside the bevel
        c.rect(4, 4, BS - 4, 5, ROSE_EDGE if f else ROSE_UNF_EDGE)
    o = 1 if mode == 'pressed' else 0
    g = INK[st]
    if kind == 'collapse':          # a thick bar near the top
        c.rect(6 + o, 6 + o, 18 + o, 10 + o, g)
    elif kind == 'fullscreen':      # a little window: thick top edge
        c.rect(6 + o, 6 + o, 18 + o, 18 + o, g); c.rect(8 + o, 9 + o, 16 + o, 16 + o, face)
    im = c.img(seed={'collapse': 31, 'fullscreen': 32, 'close': 33}[kind] + (0 if f else 10), amount=2.4)
    if kind == 'close':             # a thin dark X, a plum halo under a near-black core
        lay = big(BS, BS); d = ImageDraw.Draw(lay)
        for a, b in (((6.5, 6.5), (17.5, 17.5)), ((6.5, 17.5), (17.5, 6.5))):
            pts = [(a[0] + o) * SS, (a[1] + o) * SS, (b[0] + o) * SS, (b[1] + o) * SS]
            d.line(pts, fill=col('#7f515b'), width=int(3.0 * SS))
            d.line(pts, fill=col(g), width=int(2.0 * SS))
        im.alpha_composite(down(lay))
    return im

# ------------------------------------------------------------ the toolbar
TBH = 36
def strip(bar):
    """The bar's middle (it tiles): a 2px plum outline top and bottom, a light
    bevel under the top one and a dark bevel over the bottom one, as a
    raised Win95 panel floating on the desktop."""
    b = BARS[bar]; c = Px(P, TBH)
    c.rect(0, 0, P, TBH, b['face'])
    c.rect(0, 2, P, 4, b['light'])
    c.rect(0, TBH - 4, P, TBH - 2, b['dark'])
    c.rect(0, 0, P, 2, PLUM); c.rect(0, TBH - 2, P, TBH, PLUM)
    return c.img(seed=41, amount=3.6)

CAP = 4
def cap(bar, side):
    """The bar's closed ends: the plum outline down the side, with the light
    bevel inside the left end and the dark one inside the right."""
    b = BARS[bar]; c = Px(CAP, TBH)
    c.rect(0, 0, CAP, TBH, PLUM)
    if side == 'left':
        c.rect(2, 2, CAP, TBH - 2, b['light']); c.rect(2, TBH - 4, CAP, TBH - 2, b['dark'])
        c.rect(3, TBH - 4, CAP, TBH - 3, b['dark'])
    else:
        c.rect(0, 2, 2, TBH - 2, b['dark']); c.rect(0, 2, 1, 4, b['light'])
    return c.img(seed=43 if side == 'left' else 44, amount=3.6)

def chip(bar, mode, w=40, h=26):
    """A workspace button: raised, or pressed in (the current workspace)."""
    b = BARS[bar]
    face = {'idle': b['chip'], 'hover': b['hover'], 'active': b['down'], 'pressed': b['down']}[mode]
    c = Px(w, h); c.rect(0, 0, w, h, PLUM); c.rect(2, 2, w - 2, h - 2, face)
    tl, br = (b['deep'], b['light']) if mode in ('active', 'pressed') else (b['light'], b['dark'])
    c.rect(2, 2, w - 2, 4, tl); c.rect(2, 2, 4, h - 2, tl)
    c.rect(2, h - 4, w - 2, h - 2, br); c.rect(w - 4, 2, w - 2, h - 2, br)
    return c.img(seed=51, amount=0.0)       # flat: the middle is stretched

def inset(bar, w=40, h=26):
    """The clock's box: sunk into the bar (dark top-left, light bottom-right)."""
    b = BARS[bar]; c = Px(w, h)
    c.rect(0, 0, w, h, b['light']); c.rect(0, 0, w - 2, h - 2, b['dark'])
    c.rect(2, 2, w - 2, h - 2, PLUM); c.rect(4, 4, w - 4, h - 4, b['deep'])
    return c.img(seed=61, amount=0.0)

def logo():
    """The bar's mark: the same floating sheet, 16x24."""
    return sheet('focused', 16, 24)

# ------------------------------------------------------------ the wallpaper
def wallpaper(cell=44, k=8):
    """Mint sea-green (the reference's pane colour) with a pale grey-green square grid (2px lines) and a
    soft grain; it tiles."""
    n = cell * k; a = np.zeros((n, n, 4)); a[..., :3] = rgb(WALL); a[..., 3] = 255
    ys, xs = np.mgrid[0:n, 0:n]
    a[((xs % cell) < 2) | ((ys % cell) < 2), :3] = rgb(WALL_GRID)
    return Image.fromarray(grain(a, 81, 4.0).round().astype(np.uint8), 'RGBA').convert('RGB')

if __name__ == '__main__':
    for st in ('focused', 'unfocused'):
        os.makedirs(f'art/{st}', exist_ok=True)
        cut_frame(st)
        icon_box(st).save(f'art/{st}/icon.png')
        rule(st, 'a').save(f'art/{st}/rule-a.png'); rule(st, 'b').save(f'art/{st}/rule-b.png')
        for k in ('collapse', 'fullscreen', 'close'):
            button(k, st, 'idle').save(f'art/{st}/btn-{k}.png')
            if st == 'focused':
                button(k, st, 'hover').save(f'art/btn-{k}-hover.png')
                button(k, st, 'pressed').save(f'art/btn-{k}-pressed.png')
    for bar in BARS:
        os.makedirs(f'art/{bar}', exist_ok=True)
        strip(bar).save(f'art/{bar}/strip.png')
        cap(bar, 'left').save(f'art/{bar}/cap-left.png'); cap(bar, 'right').save(f'art/{bar}/cap-right.png')
        inset(bar).save(f'art/{bar}/clock.png')
        for m in ('idle', 'hover', 'active', 'pressed'):
            chip(bar, m).save(f'art/{bar}/ws-{m}.png')
        d = Px(6, 3); d.rect(0, 0, 6, 3, YELLOW); d.img(seed=91, amount=0.0).save(f'art/{bar}/ws-dot.png')
    logo().save('art/logo.png')
    wallpaper().save('art/desktop.png', optimize=True)
    print('art written')
