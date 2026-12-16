#!/usr/bin/env python3
# Crenelate art: ornate gothic pixel-art ironwork for Glo55, drawn at a low
# native resolution and scaled up 2x (the wallpaper 3x) with nearest
# neighbour, so every native pixel is a crisp block. Run from the theme
# directory:  python3 make-art.py   (writes art/).
#
# Everything is drawn here from scratch - nothing is traced or copied. Each
# piece is built as a grid of (material, tone) cells; a renderer then gives
# every sprite a 1px dark outline, a rim light on its top/left edges, a shade
# on its bottom/right edges, shadows inside recesses, and ordered (Bayer)
# dithering for in-between tones, using a fixed palette:
#   iron  #141014 #2e2126 #3e3640 #5b525f #7f7885 #a6a6ab #c9c6d0 #eeedf3
#   blood #2a070e #5a1019 #8b1a2a #c41e3a #f0607a     outline #0e0a0c
import os
from PIL import Image, ImageDraw

K = 2                       # frame / toolbar art scale
OUT = '#0e0a0c'
PAL = {
    'focused': {
        'I': ['#141014', '#2e2126', '#3e3640', '#5b525f', '#7f7885', '#a6a6ab', '#c9c6d0', '#eeedf3'],
        'R': ['#2a070e', '#5a1019', '#8b1a2a', '#c41e3a', '#f0607a'],
    },
    'unfocused': {   # the same ironwork gone cold: darker, flatter, the blood drained to wine-grey
        'I': ['#100d10', '#1f191c', '#2b252c', '#3d3640', '#524b55', '#6a6570', '#817d88', '#99969f'],
        'R': ['#1a1013', '#2a1a1f', '#3a252b', '#4c3239', '#64454e'],
    },
}
PAL['focused']['D'] = PAL['focused']['I']
PAL['unfocused']['D'] = PAL['unfocused']['I']
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


class Px:
    """A native-resolution sprite: cells are None (clear) or [mat, tone, fixed]."""
    def __init__(s, w, h):
        s.w, s.h = w, h
        s.m = [[None] * w for _ in range(h)]

    def set(s, x, y, mat, tone, fixed=False):
        if 0 <= x < s.w and 0 <= y < s.h:
            s.m[y][x] = None if mat is None else [mat, tone, fixed]

    def rect(s, x0, y0, x1, y1, mat, tone, fixed=False):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                s.set(x, y, mat, tone, fixed)

    def poly(s, pts, mat, tone, fixed=False):
        m = Image.new('L', (s.w, s.h), 0)
        ImageDraw.Draw(m).polygon(pts, fill=255)
        for y in range(s.h):
            for x in range(s.w):
                if m.getpixel((x, y)):
                    s.set(x, y, mat, tone, fixed)

    def disc(s, cx, cy, r, mat, tone, fixed=False):
        for y in range(s.h):
            for x in range(s.w):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                    s.set(x, y, mat, tone, fixed)

    def grid(s, x0, y0, rows, legend):
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch in legend:
                    v = legend[ch]
                    if v is None:
                        s.set(x0 + i, y0 + j, None, 0)
                    else:
                        s.set(x0 + i, y0 + j, *v)

    def tone_rows(s, x0, x1, tones, mat='I'):
        """Give existing iron cells in columns x0..x1 a tone per row (dict row -> tone)."""
        for y, t in tones.items():
            for x in range(x0, x1 + 1):
                c = s.m[y][x] if 0 <= y < s.h else None
                if c and c[0] == mat and not c[2]:
                    c[1] = t

    def mirrored(s):
        o = Px(s.w, s.h)
        o.m = [[(None if c is None else list(c)) for c in reversed(row)] for row in s.m]
        return o


def render(p, pal, oob=lambda x, y: 'empty', dither=True):
    """oob(x, y) -> 'empty' | 'solid' | 'wrap' for cells outside the sprite."""
    def cell(x, y):
        if 0 <= x < p.w and 0 <= y < p.h:
            return p.m[y][x]
        mode = oob(x, y)
        if mode == 'wrap':
            return p.m[y % p.h][x % p.w]
        return ['I', 3, False] if mode == 'solid' else None

    def edge(x, y):   # an opaque cell that touches the outside: it becomes outline
        c = cell(x, y)
        if c is None:
            return False
        return any(cell(x + dx, y + dy) is None for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))

    im = Image.new('RGBA', (p.w, p.h), (0, 0, 0, 0))
    px = im.load()
    for y in range(p.h):
        for x in range(p.w):
            c = p.m[y][x]
            if c is None:
                continue
            mat, tone, fixed = c
            if mat == 'X' or (edge(x, y) and not fixed):
                px[x, y] = hexc(OUT)
                continue
            if not fixed:
                if mat in ('I', 'R'):
                    if edge(x, y - 1) or edge(x - 1, y):
                        tone += 1                       # rim light, top / left
                    if edge(x, y + 1) or edge(x + 1, y):
                        tone -= 1                       # shade, bottom / right
                    up, lf, dn, rt = cell(x, y - 1), cell(x - 1, y), cell(x, y + 1), cell(x + 1, y)
                    if mat == 'I':
                        if dn and dn[0] == 'D': tone -= 1   # the lip over a recess
                        if rt and rt[0] == 'D': tone -= 1
                        if up and up[0] == 'D': tone += 1   # the sill under one catches light
                        if lf and lf[0] == 'D': tone += 1
                elif mat == 'D':
                    up, lf = cell(x, y - 1), cell(x - 1, y)
                    if (up and up[0] != 'D') or (lf and lf[0] != 'D'):
                        tone -= 1                       # shadow cast into the recess
            ramp = pal[mat]
            b = (BAYER[y % 4][x % 4] + 0.5) / 16 if dither else 0.5
            t = int(tone + b) if isinstance(tone, float) else tone
            px[x, y] = hexc(ramp[max(0, min(len(ramp) - 1, t))])
    return im


def hexc(h):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def up(im, k=K):
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


# ------------------------------------------------------------------ pieces
T_N, PZ, S_N, B_N = 30, 12, 8, 12     # top inset, parapet zone, side, bottom (native px)
LW = 32                               # lintel bay width

def lancet(p, x0, x1, y0, y1, glass_from=None):
    """A recessed lancet (pointed niche) in columns x0..x1, rows y0..y1; red glass below glass_from."""
    w = x1 - x0 + 1
    mid = (x0 + x1) / 2
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if y == y0 and abs(x - mid) > 0.6:
                continue                                  # the pointed head
            if y == y0 + 1 and w > 3 and abs(x - mid) > w / 2 - 0.6:
                continue
            if glass_from is not None and y >= glass_from:
                g = 3 if y == glass_from else (2 if y < y1 else 1)
                p.set(x, y, 'R', g)
            else:
                p.set(x, y, 'D', 1)
    if glass_from is not None and w >= 3:
        p.set(x0 + 1 if w > 3 else x0, glass_from, 'R', 4, True)   # a glint on the glass

def beam_rows(p, x0, x1, y0=PZ):
    """The lintel: coping, mouldings and frieze from y0 to T_N-1 (integer tones only: no noise)."""
    p.rect(x0, y0, x1, T_N - 1, 'I', 3)
    p.rect(x0, y0, x1, y0, 'X', 0)                        # shadow under the parapet
    p.tone_rows(x0, x1, {y0 + 1: 6, y0 + 2: 5, y0 + 3: 4, y0 + 4: 2, T_N - 3: 5, T_N - 2: 3})
    p.rect(x0, y0 + 4, x1, y0 + 4, 'X', 0)                # groove above the frieze

def pinnacle(p, cx, base, top, half):
    """A crocketed pinnacle, cx is the left of its two centre columns: a
    capital at base, a spire of 2*half columns up to top, a finial and leaf
    crockets that jut out from its rakes."""
    p.poly([(cx - half + 0.5, base), (cx, top + 2), (cx + 1, top + 2), (cx + half + 0.5, base)], 'I', 4)
    p.rect(cx, top + 2, cx + 1, base, 'I', 4)
    for y in range(top + 3, base + 1):
        p.set(cx, y, 'I', 6)                              # the lit arris
        p.set(cx + 1, y, 'I', 3)
    p.rect(cx, top, cx + 1, top + 1, 'I', 6)              # the finial knob
    p.set(cx - 1, top + 1, 'I', 5); p.set(cx + 2, top + 1, 'I', 4)
    n = base - top - 2
    for y in range(top + 5, base - 1, 3):                 # crockets
        hw = (y - top - 2) * half / n
        xl, xr = int(cx - hw), int(cx + 1 + hw)
        p.set(xl - 1, y, 'I', 5); p.set(xl - 1, y - 1, 'I', 5); p.set(xl - 2, y - 1, 'X', 0)
        p.set(xr + 1, y, 'I', 4); p.set(xr + 1, y - 1, 'I', 4); p.set(xr + 2, y - 1, 'X', 0)

def lintel():
    p = Px(LW, T_N)
    beam_rows(p, 0, LW - 1)
    for i in range(4):                                    # the frieze: a blind arcade with red glass
        x0 = i * 8
        lancet(p, x0 + 1, x0 + 6, PZ + 6, T_N - 4, glass_from=PZ + 11)
        p.rect(x0 + 7, PZ + 5, min(x0 + 8, LW - 1), T_N - 4, 'I', 4)
        p.set(x0 + 7, PZ + 5, 'I', 6)
    p.rect(0, PZ + 5, 0, T_N - 4, 'I', 4)
    # parapet: a solid crocketed gable, lit on its left rake, pierced with a
    # quatrefoil round a ruby; a pinnacle stands at every bay seam
    p.rect(0, PZ - 2, LW - 1, PZ - 1, 'I', 4)
    p.rect(0, PZ - 2, LW - 1, PZ - 2, 'I', 6)
    G = 4                                                 # gable apex row: below the crest and spires
    p.poly([(5, PZ - 2), (15, G), (16, G), (26, PZ - 2)], 'I', 4)
    for y in range(G + 1, PZ - 1):                        # rake mouldings: lit left, dark right
        hw = (y - G) * 10.5 / (PZ - 2 - G)
        xl, xr = int(round(15.5 - hw)), int(round(15.5 + hw))
        p.set(xl + 1, y, 'I', 6); p.set(xr - 1, y, 'I', 2)
    for c in ((15, 6), (16, 6), (14, 7), (17, 7), (15, 8), (16, 8)):
        p.set(*c, None, 0)                                # a pierced lozenge round a ruby
    p.rect(15, 7, 16, 7, 'R', 3); p.set(15, 7, 'R', 4, True)
    for y in (6, 9):                                      # crockets on the rakes
        hw = (y - G) * 10.5 / (PZ - 2 - G)
        xl, xr = int(round(15.5 - hw)), int(round(15.5 + hw))
        p.set(xl - 1, y - 1, 'I', 5); p.set(xr + 1, y - 1, 'I', 3)
    p.rect(15, G - 2, 16, G - 1, 'I', 6); p.set(16, G - 1, 'I', 4)   # finial knob
    # the seam pinnacle: columns 30,31 | 0,1 of the next bay
    for x, t in ((LW - 2, 5), (LW - 1, 6), (0, 3), (1, 2)):
        p.rect(x, 4, x, PZ - 2, 'I', t)
    p.set(LW - 1, 2, 'I', 6); p.set(LW - 1, 3, 'I', 6); p.set(0, 2, 'I', 3); p.set(0, 3, 'I', 3)
    p.set(LW - 1, 1, 'I', 7); p.set(0, 1, 'I', 4)
    p.set(LW - 3, 6, 'I', 5); p.set(2, 6, 'I', 3)
    return p

def side_left():
    p = Px(S_N, 16)
    for x, t in ((1, 6), (2, 5), (3, 4), (4, 4), (5, 3), (6, 3), (7, 2)):
        p.rect(x, 0, x, 15, 'I', t)                       # a round shaft, lit from the left
    lancet(p, 3, 5, 2, 11, glass_from=8)
    p.rect(1, 13, 7, 13, 'I', 6); p.rect(1, 14, 7, 14, 'I', 2)   # a ring round the shaft
    for x, y in ((0, 5), (0, 6), (0, 7)):                 # a crocket leaf on the outer edge
        p.set(x, y, 'I', 5)
    p.set(0, 4, 'X', 0)
    return p

def bottom():
    p = Px(16, B_N)
    p.rect(0, 0, 15, 7, 'I', 3)
    p.tone_rows(0, 15, {1: 6, 2: 4, 6: 2})
    p.rect(0, 3, 15, 3, 'X', 0)
    p.grid(6, 3, [' DD ', 'DSsD', 'DssD', ' DD '],
           {'D': ('D', 1), 'S': ('R', 4, True), 's': ('R', 3)})
    # a pendant gablet per bay with a blood drop
    p.poly([(1, 7), (14, 7), (8, 11), (7, 11)], 'I', 4)
    p.set(7, 8, None, 0); p.set(8, 8, None, 0)
    p.rect(7, 10, 8, 11, 'R', 3); p.set(7, 10, 'R', 4, True)
    return p

def boss(p, x0, y0):
    """A 10x10 square boss with a diamond recess and a ruby rose."""
    p.rect(x0, y0, x0 + 9, y0 + 9, 'I', 5)
    p.rect(x0, y0, x0 + 9, y0, 'X', 0); p.rect(x0, y0 + 9, x0 + 9, y0 + 9, 'X', 0)
    p.rect(x0, y0, x0, y0 + 9, 'X', 0); p.rect(x0 + 9, y0, x0 + 9, y0 + 9, 'X', 0)
    p.grid(x0 + 1, y0 + 1, [
        '6      2',
        '   DD   ',
        '  DrrD  ',
        ' DrSsrD ',
        ' DrssrD ',
        '  DrrD  ',
        '   DD   ',
        '2      2'], {'D': ('D', 1), 'r': ('R', 1), 's': ('R', 3), 'S': ('R', 4, True),
                      '6': ('I', 7, True), '2': ('I', 2, True)})

def corner_tl():
    p = Px(16, T_N)
    beam_rows(p, 8, 15)
    for x, t in ((1, 6), (2, 5), (3, 4), (4, 4), (5, 3), (6, 3), (7, 2)):
        p.rect(x, PZ - 2, x, T_N - 1, 'I', t)            # the pillar head
    p.rect(0, PZ - 2, 9, PZ - 1, 'I', 5); p.rect(0, PZ - 1, 9, PZ - 1, 'I', 3)   # its capital
    boss(p, 1, PZ + 6)
    pinnacle(p, 4, PZ - 2, 0, 5)                          # a tall crocketed spire
    p.rect(4, PZ - 6, 5, PZ - 3, 'R', 2); p.set(4, PZ - 6, 'R', 4, True)   # a slit of red glass in it
    return p

def corner_bl():
    p = Px(16, B_N)
    p.rect(8, 0, 15, 7, 'I', 3)
    p.tone_rows(8, 15, {1: 6, 2: 4, 6: 2})
    p.rect(8, 3, 15, 3, 'X', 0)
    p.rect(0, 0, 9, 7, 'I', 4)                            # the plinth, stepping out past the shaft
    p.tone_rows(0, 9, {1: 6, 2: 5, 6: 2})
    p.grid(3, 2, [' DD ', 'DSsD', 'DssD', ' DD '], {'D': ('D', 1), 's': ('R', 3), 'S': ('R', 4, True)})
    p.rect(1, 8, 8, 8, 'I', 4)                            # an inverted pinnacle, ruby-tipped
    p.rect(2, 9, 7, 9, 'I', 4)
    p.rect(3, 10, 6, 10, 'I', 4)
    p.rect(4, 11, 5, 11, 'R', 3)
    p.rect(4, 9, 5, 10, 'R', 2); p.set(4, 9, 'R', 4, True)
    return p

def crest():
    """The centre gable: steeper and wider than the parapet's, with a rose
    window, a finial cross and a pinnacle at each foot."""
    w, h = 48, 16
    p = Px(w, h)
    p.poly([(9, h), (23, 3), (24, 3), (38, h)], 'I', 4)
    for y in range(4, h):                                 # rake mouldings
        hw = (y - 3) * 14.5 / (h - 3)
        xl, xr = int(round(23.5 - hw)), int(round(23.5 + hw))
        p.set(xl + 1, y, 'I', 6); p.set(xr - 1, y, 'I', 2)
    p.disc(23.5, 11, 3.6, 'D', 1)                         # the rose window, in a dark recess
    p.disc(23.5, 11, 2.7, 'R', 2)
    p.disc(23.5, 11, 1.2, 'R', 3)
    for c in ((23, 8), (24, 8), (21, 11), (26, 11), (23, 14), (24, 14)):
        p.set(*c, 'X', 0)                                 # its tracery
    p.set(22, 10, 'R', 4, True)
    for y in (6, 9, 12):                                  # crockets
        hw = (y - 3) * 14.5 / (h - 3)
        xl, xr = int(round(23.5 - hw)), int(round(23.5 + hw))
        p.set(xl - 1, y - 1, 'I', 5); p.set(xl - 1, y, 'I', 5)
        p.set(xr + 1, y - 1, 'I', 3); p.set(xr + 1, y, 'I', 3)
    p.rect(23, 0, 24, 3, 'I', 6)                          # finial cross
    p.rect(21, 1, 26, 1, 'I', 6)
    p.rect(24, 1, 24, 3, 'I', 3, True)
    for cx in (6, 40):                                    # the flanking pinnacles
        pinnacle(p, cx, h - 1, 2, 3)
    return p

def plate():
    """The title plate: ogee-pointed ends with rubies; the middle columns are identical (stretch-safe)."""
    w, h = 44, 13
    p = Px(w, h)
    p.rect(6, 0, w - 7, h - 1, 'I', 5)
    p.poly([(0, 6), (6, 0), (6, h - 1)], 'I', 5)
    p.poly([(w - 1, 6), (w - 7, 0), (w - 7, h - 1)], 'I', 5)
    p.rect(6, 3, w - 7, h - 4, 'D', 1)
    p.rect(6, 2, w - 7, 2, 'I', 6)
    for gx in (3, w - 5):
        p.grid(gx, 5, ['ab', 'bc'], {'a': ('R', 4, True), 'b': ('R', 3), 'c': ('R', 2)})
    return p

GEMS = {'collapse': ('R', -1), 'fullscreen': ('I', 2), 'close': ('R', 0)}
GLYPH = {
    'collapse':   ['.....', 'X...X', '.X.X.', '..X..', '.....'],
    'fullscreen': ['..X..', '..X..', 'XXXXX', '..X..', '..X..'],
    'close':      ['X...X', '.X.X.', '..X..', '.X.X.', 'X...X'],
}
def button(kind, state):
    n = 11
    p = Px(n, n)
    ring = 4 if state != 'pressed' else 3
    p.disc(5, 5, 5.4, 'I', ring)
    for x, y in ((5, 1), (1, 5), (9, 5), (5, 9)):
        p.set(x, y, 'I', 7 if state == 'hover' else 6, True)
    mat, shift = GEMS[kind]
    shift += {'idle': 0, 'hover': 1, 'pressed': -1}[state]
    for y in range(n):
        for x in range(n):
            if (x - 5) ** 2 + (y - 5) ** 2 <= 3.3 ** 2:
                s = x + y
                t = 4 if s <= 7 else (3 if s <= 10 else 2)   # facets: lit, body, shade
                p.set(x, y, mat, t + shift - 1)
    ink = ('X', 0) if mat == 'I' else ('I', 6 + (state == 'hover'), True)   # bone on the red gems, dark on silver
    p.grid(3, 3, GLYPH[kind], {'X': ink})
    if kind == 'fullscreen':
        p.set(3, 3, mat, 7, True)                         # a glint
    return p

# toolbar pieces
TB = 26
def tb_band():
    p = Px(16, TB)
    p.rect(0, 0, 15, 17, 'I', 3)
    p.tone_rows(0, 15, {0: 2, 1: 4, 2: 6, 3: 0, 14: 0, 15: 6, 16: 3})
    p.rect(0, 3, 15, 3, 'X', 0); p.rect(0, 14, 15, 14, 'X', 0)
    for y in range(4, 14):
        pass
    lancet(p, 2, 5, 5, 12, glass_from=10)
    lancet(p, 10, 13, 5, 12, glass_from=10)
    p.rect(7, 5, 8, 12, 'I', 5)
    # a downward pendant gablet per tile, pierced, with a blood-drop tip
    p.poly([(0, 17), (15, 17), (8, TB - 1), (7, TB - 1)], 'I', 4)
    for x, y in ((2, 20), (3, 21), (13, 20), (12, 21)):
        p.set(x, y, 'I', 4)
    for x, y in ((7, 19), (8, 19), (6, 20), (9, 20), (7, 20), (8, 20)):
        p.set(x, y, None, 0)
    p.rect(7, 22, 8, 23, 'R', 3); p.set(7, 22, 'R', 4, True)
    return p

def tb_cap():
    p = Px(16, TB)
    p.rect(0, 0, 15, 17, 'I', 4)
    p.tone_rows(0, 15, {0: 2, 1: 4, 2: 6, 15: 6, 16: 3})
    p.rect(0, 3, 15, 3, 'X', 0); p.rect(0, 14, 15, 14, 'X', 0)
    boss(p, 3, 4)
    # a long crocketed pendant spire with a ruby drop
    p.poly([(2, 17), (13, 17), (8, TB - 2), (7, TB - 2)], 'I', 4)
    p.rect(7, TB - 2, 8, TB - 1, 'I', 4)
    for x, y in ((1, 18), (14, 18), (3, 20), (12, 20)):
        p.set(x, y, 'I', 4)
    p.rect(6, 19, 9, 20, 'R', 3); p.set(6, 19, 'R', 4, True); p.rect(7, 21, 8, 21, 'R', 2)
    return p

def niche(state):
    """A pointed-arch window, 38x16: the workspace button."""
    w, h = 38, 16
    p = Px(w, h)
    def top(x, inset):
        L, R, apex = inset, w - 1 - inset, inset + 0.0
        r = R - L
        cx = (L + R) / 2
        xx = x if x <= cx else 2 * cx - x
        if xx < L:
            return None
        return (h * 0.55) - (h * 0.55 - apex) * ((max(0, r * r - (xx - R) ** 2)) ** 0.5) / (0.866 * r)
    for x in range(w):
        t = top(x, 0)
        if t is None:
            continue
        for y in range(int(round(t)), h):
            p.set(x, y, 'I', 4)
    glass = {'idle': ('D', 1), 'hover': ('D', 2), 'active': ('R', None), 'pressed': ('R', 1)}[state]
    for x in range(w):
        t = top(x, 2)
        if t is None or x < 2 or x > w - 3:
            continue
        for y in range(int(round(t)) + 1, h - 2):
            if glass[1] is None:
                p.set(x, y, 'R', 3.3 - (y / h) * 1.6)
            else:
                p.set(x, y, glass[0], glass[1])
    # a pierced trefoil in the arch head
    for x, y in ((18, 3), (19, 3), (17, 4), (20, 4)):
        p.set(x, y, 'X', 0)
    p.rect(2, h - 2, w - 3, h - 2, 'I', 6)                # the sill
    return p

def ws_dot():
    p = Px(3, 3)
    p.grid(0, 0, ['ab ', 'bc ', '   '], {'a': ('R', 4, True), 'b': ('R', 3), 'c': ('R', 2)})
    p.disc(1, 1, 1.5, 'R', 3); p.set(0, 0, None, 0); p.set(1, 0, 'R', 4, True)
    return p

# ------------------------------------------------------------------ wallpaper
def wallpaper():
    """A cathedral nave at night, 640x400 native, shown 3x: a rose window over
    tall lancets of blood-red glass between iron columns, dithered throughout."""
    W, H = 640, 400
    pal = PAL['focused']
    sky = ['#0b080a', '#141014', '#1d1519', '#2e2126', '#3e3640']
    red = pal['R']
    iron = pal['I']
    im = Image.new('RGBA', (W, H)); px = im.load()
    def dith(x, y, t, ramp):
        b = (BAYER[y % 4][x % 4] + 0.5) / 16
        return hexc(ramp[max(0, min(len(ramp) - 1, int(t + b)))])
    cx, cy = W / 2, 150
    for y in range(H):
        for x in range(W):
            d = (((x - cx) / W) ** 2 + ((y - 210) / H) ** 2) ** 0.5
            px[x, y] = dith(x, y, 2.9 - d * 4.2, sky)
    lay = Px(W, H)
    # columns
    for x0 in (20, 150, 470, 600):
        lay.rect(x0, 60, x0 + 19, 360, 'I', 2.6)
        lay.rect(x0 + 3, 60, x0 + 5, 360, 'I', 4)
        lay.rect(x0 - 4, 54, x0 + 23, 60, 'I', 3.5)        # capital
        lay.rect(x0 - 4, 352, x0 + 23, 360, 'I', 3)        # base
    # lancets with red glass and lead lines
    def big_lancet(x0, x1, ytop, ybase):
        mid = (x0 + x1) / 2; r = x1 - x0
        for x in range(x0, x1 + 1):
            xx = x if x <= mid else 2 * mid - x
            hgt = (max(0, r * r - (xx - x1) ** 2)) ** 0.5 / (0.866 * r)
            yt = int(ybase - (ybase - ytop) * hgt)
            for y in range(yt, 352):
                edge = x in (x0, x1) or y == yt
                if edge:
                    lay.set(x, y, 'I', 3)
                else:
                    lead = (x - x0) % 12 == 0 or (y - ytop) % 18 == 0
                    t = 2.9 - ((y - ytop) / (352 - ytop)) * 2.2 + (0.6 if abs(x - mid) < 4 else 0)
                    lay.set(x, y, 'X' if lead else 'R', 0 if lead else t)
    for x0 in (52, 92, 500, 540):
        big_lancet(x0, x0 + 30, 90, 150)
    # the rose window
    R0 = 118
    for y in range(int(cy - R0 - 6), int(cy + R0 + 7)):
        for x in range(int(cx - R0 - 6), int(cx + R0 + 7)):
            dx, dy = x - cx, y - cy
            d = (dx * dx + dy * dy) ** 0.5
            if d > R0 + 6:
                continue
            import math
            a = (math.atan2(dy, dx) + math.pi) / (2 * math.pi) * 16
            if d > R0:
                lay.set(x, y, 'I', 4.2 - (dy / R0))
            elif d > R0 - 4:
                lay.set(x, y, 'X', 0)
            elif abs(a - round(a)) * (d / 10) < 0.35 and d > 22:
                lay.set(x, y, 'I', 3)                          # spokes
            elif abs(d - 70) < 2.2 or abs(d - 24) < 2.2:
                lay.set(x, y, 'I', 3.5)                        # rings
            else:
                petal = abs(((a + 0.5) % 1) - 0.5)
                t = 3.2 - d / R0 * 1.8 - petal * 1.2
                lay.set(x, y, 'R', t)
    import math
    for n, rr, cr in ((16, 94, 15), (8, 47, 13)):      # foils: rings of little roundels in the tracery
        for k in range(n):
            a = 2 * math.pi * (k + 0.5) / n
            fx, fy = cx + rr * math.cos(a), cy + rr * math.sin(a)
            for y in range(int(fy - cr - 2), int(fy + cr + 3)):
                for x in range(int(fx - cr - 2), int(fx + cr + 3)):
                    d = ((x - fx) ** 2 + (y - fy) ** 2) ** 0.5
                    if abs(d - cr) < 1.3:
                        lay.set(x, y, 'I', 3.5)
                    elif d < cr - 1.3:
                        lay.set(x, y, 'R', 3.1 - d / cr * 1.3)
    lay.disc(cx, cy, 9, 'R', 4, True)
    # arches springing from the capitals
    for x0, x1 in ((24, 166), (474, 616)):
        mid = (x0 + x1) / 2
        for x in range(x0, x1 + 1):
            yy = 60 - int(36 * (1 - abs(x - mid) / (mid - x0)) ** 0.6)
            for y in range(yy, yy + 6):
                lay.set(x, y, 'I', 3)
    # floor: dark checker tiles
    for y in range(360, H):
        for x in range(W):
            c = ((x // 20) + (y // 10)) % 2
            lay.set(x, y, 'I', 1.4 if c else 0.8)
    # candles along the floor line
    for x0 in range(196, 446, 30):
        lay.rect(x0, 336, x0 + 3, 352, 'I', 6)
        lay.rect(x0 + 1, 330, x0 + 2, 335, 'R', 4, True)
        lay.set(x0 + 1, 329, 'R', 3, True)
    sprite = render(lay, pal)
    im.alpha_composite(sprite)
    return im


if __name__ == '__main__':
    for col in ('focused', 'unfocused'):
        os.makedirs(f'art/{col}', exist_ok=True)
        pal = PAL[col]
        wrapx = lambda e_y: (lambda x, y: 'wrap' if 0 <= y else e_y)
        up(render(lintel(), pal, lambda x, y: 'wrap' if 0 <= y < T_N else 'empty')).save(f'art/{col}/lintel.png')
        up(render(side_left(), pal, lambda x, y: 'wrap' if 0 <= x < S_N else 'empty')).save(f'art/{col}/side-left.png')
        up(render(side_left().mirrored(), pal, lambda x, y: 'wrap' if 0 <= x < S_N else 'empty')).save(f'art/{col}/side-right.png')
        up(render(bottom(), pal, lambda x, y: 'wrap' if 0 <= y < B_N else 'empty')).save(f'art/{col}/bottom.png')
        def tl_oob(x, y):
            if x >= 16 and y >= PZ: return 'solid'
            if y >= T_N and 1 <= x <= 7: return 'solid'
            return 'empty'
        up(render(corner_tl(), pal, tl_oob)).save(f'art/{col}/corner-tl.png')
        up(render(corner_tl().mirrored(), pal, lambda x, y: tl_oob(15 - x, y))).save(f'art/{col}/corner-tr.png')
        def bl_oob(x, y):
            if x >= 16 and y <= 7: return 'solid'
            if y < 0 and 1 <= x <= 7: return 'solid'
            return 'empty'
        up(render(corner_bl(), pal, bl_oob)).save(f'art/{col}/corner-bl.png')
        up(render(corner_bl().mirrored(), pal, lambda x, y: bl_oob(15 - x, y))).save(f'art/{col}/corner-br.png')
        up(render(crest(), pal, lambda x, y: 'solid' if y >= 16 else 'empty')).save(f'art/{col}/crest.png')
        up(render(plate(), pal, dither=False)).save(f'art/{col}/plate.png')
        for k in GEMS:
            up(render(button(k, 'idle'), pal)).save(f'art/{col}/btn-{k}.png')
    for k in GEMS:
        for st in ('hover', 'pressed'):
            up(render(button(k, st), PAL['focused'])).save(f'art/btn-{k}-{st}.png')
    pal = PAL['focused']
    up(render(tb_band(), pal, lambda x, y: 'solid' if y < 0 else ('wrap' if 0 <= y < TB else 'empty'))).save('art/tb-band.png')
    cap_oob = lambda x, y: 'solid' if y < 0 or (x >= 16 and y <= 17) else 'empty'
    up(render(tb_cap(), pal, cap_oob)).save('art/tb-cap-left.png')
    up(render(tb_cap().mirrored(), pal, lambda x, y: cap_oob(15 - x, y))).save('art/tb-cap-right.png')
    up(render(plate(), pal, dither=False)).save('art/tb-plate.png')
    for st in ('idle', 'hover', 'active', 'pressed'):
        up(render(niche(st), pal, lambda x, y: 'solid' if y >= 16 else 'empty')).save(f'art/ws-{st}.png')
    up(render(ws_dot(), pal)).save('art/ws-dot.png')
    up(wallpaper(), 3).convert('RGB').save('art/desktop.png', optimize=True)
    print('crenelate art written')
