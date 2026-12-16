#!/usr/bin/env python3
# Crenelate Nocturne: the Crenelate ironwork by moonlight. Run from this
# directory:  python3 make-art.py   (writes art/; needs ../crenelate/make-art.py).
#
# The sprite geometry (every gable, spire, boss, gem and pendant) is
# Crenelate's own: this script imports its piece functions and renders them
# with a deeper renderer and a cool night palette, after the way the DS
# Castlevania games build depth (studied for colour and lighting only:
# nothing is copied from them):
#   * shadows that fall to violet and midnight blue instead of black-brown,
#   * a cool moonlight rim on every top/left edge, then a second lit step,
#   * two-step shading on bottom/right edges (deeper, multi-step ramps),
#   * recesses glazed in dark night-blue glass instead of plain black,
#   * a dithered warm glow bleeding from the red glass and gems onto the
#     iron round them - the reds stay the warm accent,
#   * a layered wallpaper: banded sky, moon and halo, a distant blue castle,
#     fog bands, a nearer castle and a violet nave framing the view.
import importlib.util, math, os, sys
from PIL import Image

sys.dont_write_bytecode = True     # leave no __pycache__ in ../crenelate

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location('crenelate_art', os.path.join(HERE, '..', 'crenelate', 'make-art.py'))
bb = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bb)
Px, BAYER, hexc, up = bb.Px, bb.BAYER, bb.hexc, bb.up

OUT = '#07050f'
PAL = {
    'focused': {
        # iron: violet shadows up to a moonlit silver-lavender
        'I': ['#0d0a1c', '#1a1430', '#2a2350', '#3d3470', '#5a5282', '#7f7ba3', '#a9b0d2', '#dfe6fa'],
        # recesses: night-blue glass
        'D': ['#05040c', '#0c0d24', '#151c42', '#22305e', '#33467a'],
        'R': ['#2a070e', '#5a1019', '#8b1a2a', '#c41e3a', '#f0607a'],
        'rim': ['#6f8fd0', '#9ab4e8'],          # moonlight: on dark iron, on lit iron
        'glow': {'I': '#7a2348', 'D': '#4a0f2a'},  # red glass bleeding onto iron / glass
    },
    'unfocused': {
        'I': ['#08070f', '#110e1e', '#1a1730', '#262340', '#353150', '#49456a', '#605d80', '#7c7a98'],
        'D': ['#040309', '#090a18', '#0f142c', '#172040', '#212c50'],
        'R': ['#160b12', '#24111c', '#361926', '#482232', '#5e3242'],
        'rim': ['#3b4a72', '#4f6290'],
        'glow': None,                           # no glow when the window is cold
    },
}


def render(p, pal, oob=lambda x, y: 'empty', dither=True):
    def cell(x, y):
        if 0 <= x < p.w and 0 <= y < p.h:
            return p.m[y][x]
        mode = oob(x, y)
        if mode == 'wrap':
            return p.m[y % p.h][x % p.w]
        return ['I', 3, False] if mode == 'solid' else None

    def edge(x, y):
        c = cell(x, y)
        if c is None:
            return False
        return any(cell(x + dx, y + dy) is None for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))

    def outline(x, y):   # drawn as outline: forced X, or an unfixed edge cell
        c = cell(x, y)
        return c is not None and (c[0] == 'X' or (edge(x, y) and not c[2]))

    def glass(x, y):
        c = cell(x, y)
        return c is not None and c[0] == 'R' and not outline(x, y)

    im = Image.new('RGBA', (p.w, p.h), (0, 0, 0, 0))
    px = im.load()
    for y in range(p.h):
        for x in range(p.w):
            c = p.m[y][x]
            if c is None:
                continue
            mat, tone, fixed = c
            if outline(x, y):
                px[x, y] = hexc(OUT)
                continue
            b = (BAYER[y % 4][x % 4] + 0.5) / 16
            rim = None
            if not fixed:
                if mat == 'I':
                    tl1 = edge(x, y - 1) or edge(x - 1, y)
                    tl2 = edge(x, y - 2) or edge(x - 2, y)
                    br1 = edge(x, y + 1) or edge(x + 1, y)
                    br2 = edge(x, y + 2) or edge(x + 2, y)
                    if tl1:
                        rim = pal['rim'][1 if tone >= 4 else 0]   # the moon catches the edge
                    elif tl2:
                        tone += 1
                    if br1:
                        tone -= 2                                 # deep two-step shade
                    elif br2:
                        tone -= 1
                    up_, lf, dn, rt = cell(x, y - 1), cell(x - 1, y), cell(x, y + 1), cell(x + 1, y)
                    if dn and dn[0] == 'D': tone -= 1
                    if rt and rt[0] == 'D': tone -= 1
                    if up_ and up_[0] == 'D': tone += 1
                    if lf and lf[0] == 'D': tone += 1
                elif mat == 'R':
                    if edge(x, y - 1) or edge(x - 1, y): tone += 1
                    if edge(x, y + 1) or edge(x + 1, y): tone -= 1
                elif mat == 'D':
                    up_, lf = cell(x, y - 1), cell(x - 1, y)
                    if (up_ and up_[0] != 'D') or (lf and lf[0] != 'D'):
                        tone -= 1                                 # shadow under the lip
                    elif not ((cell(x, y - 2) or ['D'])[0] == 'D'):
                        tone -= 0.5                               # ...fading over two steps
            ramp = pal[mat]
            t = int(tone + b) if (isinstance(tone, float) and dither) else int(round(tone))
            col = rim or ramp[max(0, min(len(ramp) - 1, t))]
            # the warm glow: dithered red light on iron and glass next to red glass
            if pal['glow'] and mat in ('I', 'D') and not fixed and rim is None:
                d1 = any(glass(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                d2 = not d1 and any(glass(x + dx, y + dy) for dx, dy in
                                    ((2, 0), (-2, 0), (0, 2), (0, -2), (1, 1), (1, -1), (-1, 1), (-1, -1)))
                if (d1 and b < 0.5) or (d2 and b < 0.1875):
                    col = pal['glow'][mat]
            px[x, y] = hexc(col)
    return im


# ------------------------------------------------------------------ wallpaper
def wallpaper():
    """Night over the castle, 640x400 native, shown 3x. Back to front: a banded
    sky, stars, the moon and its halo, cloud bars, a distant blue castle, fog,
    a nearer violet castle with lit windows, more fog, and the nave you look
    out of: violet stone arches with red lancets and a checkered floor."""
    W, H = 640, 400
    sky = ['#07050f', '#0d0a1c', '#141029', '#1a1430', '#221b42', '#2a2350', '#332b60', '#3d3470', '#4a4180']
    im = Image.new('RGBA', (W, H)); px = im.load()

    def dith(x, y, t, ramp):
        b = (BAYER[y % 4][x % 4] + 0.5) / 16
        return hexc(ramp[max(0, min(len(ramp) - 1, int(t + b)))])

    MX, MY, MR = 392, 146, 56
    for y in range(H):
        for x in range(W):
            t = 1.0 + (y / 260) * 6.2                         # banded: darker up high
            d = math.hypot(x - MX, (y - MY) * 1.1)
            t += max(0, 2.4 - d / 72)                         # moon halo, dithered
            px[x, y] = dith(x, y, t, sky)
    seed = 7                                                  # stars (deterministic)
    for _ in range(220):
        seed = (seed * 1103515245 + 12345) & 0x7fffffff
        sx, sy = seed % W, (seed // W) % 220
        if math.hypot(sx - MX, sy - MY) > MR + 26:
            px[sx, sy] = hexc('#9ab4e8' if seed % 5 else '#dfe6fa')
    moon = ['#5a5282', '#7f7ba3', '#9ab4e8', '#c6d2f2', '#dfe6fa', '#f4f6ff']
    for y in range(MY - MR, MY + MR + 1):
        for x in range(MX - MR, MX + MR + 1):
            d = math.hypot(x - MX, y - MY)
            if d <= MR:
                b = (BAYER[y % 4][x % 4] + 0.5) / 16
                shade = (x - MX + y - MY) / (2.4 * MR)        # lit from the top-left
                m = 0.35 * math.sin(x * 0.21) * math.cos(y * 0.17) + 0.25 * math.sin((x + y) * 0.09)
                t = 3.5 - shade * 1.4 - max(0, m) * 1.6 - (0.7 if d > MR - 2 else 0)
                px[x, y] = hexc(moon[max(0, min(5, int(t + b)))])
    for cy0, cx0, cx1, th in ((118, 300, 560, 3), (166, 340, 640, 4), (184, 230, 450, 2), (70, 0, 230, 3), (96, 40, 330, 2)):
        for y in range(cy0, cy0 + th):                        # cloud bars
            for x in range(cx0, cx1):
                b = (BAYER[y % 4][x % 4] + 0.5) / 16
                e = min(x - cx0, cx1 - x) / 40
                if b < min(1, e) * (0.85 if y == cy0 else 0.6):
                    px[x, y] = hexc('#2a2350' if y > cy0 else '#3d3470')

    def fog(y0, y1, col, peak):
        for y in range(y0, y1):
            k = 1 - abs((y - (y0 + y1) / 2) / ((y1 - y0) / 2))
            for x in range(W):
                if (BAYER[y % 4][x % 4] + 0.5) / 16 < k * peak:
                    px[x, y] = hexc(col)

    def castle(ground, towers, walls, body, rim, win):
        """A castle silhouette. towers: (cx, w, top, roof); walls: (x0, x1, top);
        ground(x) gives the cliff line. The side facing the moon gets a rim."""
        mask = Image.new('L', (W, H), 0); mp = mask.load()
        def fill(x0, x1, y0f):
            for x in range(max(0, int(x0)), min(W, int(x1) + 1)):
                for y in range(max(0, int(y0f(x))), H):
                    mp[x, y] = 255
        fill(0, W - 1, ground)
        for x0, x1, top in walls:
            fill(x0, x1, lambda x, t=top, a=x0: t - (2 if ((x - a) // 3) % 2 == 0 else 0))   # crenels
        for cx, w, top, roof in towers:
            fill(cx - w / 2, cx + w / 2, lambda x, t=top: t)
            if roof:                                          # conical roof with an overhang
                hw = w / 2 + 1
                fill(cx - hw, cx + hw, lambda x, t=top, c=cx, h=hw, r=roof: t - r * (1 - abs(x - c) / h))
                fill(cx, cx, lambda x, t=top, r=roof: t - r - 4)   # the finial
            else:
                fill(cx - w / 2 - 1, cx + w / 2 + 1, lambda x, t=top, c=cx - w / 2 - 1: t - (3 if int(x - c) % 4 < 2 else 0))
        for y in range(H):
            for x in range(W):
                if mp[x, y]:
                    side = x > 0 and not mp[x - 1, y] if x > MX else x < W - 1 and not mp[x + 1, y]
                    px[x, y] = hexc(rim if side else body)
        for cx, w, top, roof in towers:                       # a few lit windows
            for k in range(int(w // 6)):
                wx, wy = int(cx - w / 2 + 3 + k * 6), int(top + 8 + (k * 13) % 20)
                if 0 <= wx < W and wy + 2 < H and mp[wx, wy]:
                    for dy in range(3):
                        px[wx, wy + dy] = hexc(win)

    far_ground = lambda x: 296 + 10 * math.sin(x / 47) + 6 * math.sin(x / 13)
    castle(far_ground,
           [(392, 22, 150, 38), (366, 12, 196, 20), (420, 14, 186, 22), (344, 10, 222, 16), (446, 10, 214, 18),
            (300, 16, 238, 18), (488, 18, 232, 20), (250, 10, 262, 12), (536, 12, 256, 14), (150, 12, 268, 14)],
           [(250, 300, 262), (300, 344, 248), (344, 446, 232), (446, 488, 240), (488, 536, 256), (536, 590, 266)],
           '#2b3570', '#4a5ea0', '#8b1a2a')
    fog(262, 316, '#4a5590', 0.55)
    near_ground = lambda x: 330 + 8 * math.sin(x / 61 + 1)
    castle(near_ground,
           [(180, 26, 270, 30), (214, 14, 292, 18), (590, 30, 262, 34), (552, 14, 290, 0), (40, 20, 288, 0)],
           [(0, 180, 306), (214, 300, 312), (480, 552, 310), (604, 640, 300)],
           '#1a1430', '#3d4f8a', '#c41e3a')
    fog(320, 352, '#2a2350', 0.6)

    # the nave in front: violet masonry, three tall pointed openings onto the night
    nave = Px(W, H)
    nave.rect(0, 0, W - 1, H - 1, 'I', 1)
    opening = Image.new('L', (W, H), 0); op = opening.load()
    for cx, half, top in ((320, 150, 40), (82, 52, 90), (558, 52, 90)):
        r = half * 1.6                                        # two-centred pointed arch
        spring = top + int(math.sqrt(r * r - (r - half) ** 2))
        for y in range(top, 352):
            if y < spring:
                dx = math.sqrt(max(0, r * r - (spring - y) ** 2)) - (r - half)
                if dx <= 0:
                    continue
            else:
                dx = half
            for x in range(int(cx - dx), int(cx + dx) + 1):
                op[x, y] = 255
    from PIL import ImageFilter
    # the arch mouldings round each opening: an inner lit roll, a groove, an outer band
    roll = opening.filter(ImageFilter.MaxFilter(9)).load()
    groove = opening.filter(ImageFilter.MaxFilter(11)).load()
    bp = opening.filter(ImageFilter.MaxFilter(17)).load()
    for y in range(352):
        for x in range(W):
            if op[x, y]:
                nave.set(x, y, None, 0)
            elif roll[x, y]:
                nave.set(x, y, 'I', 4)
            elif groove[x, y]:
                nave.set(x, y, 'I', 0)
            elif bp[x, y]:
                nave.set(x, y, 'I', 3)
            else:                                             # coursed stone: mortar and bevelled blocks
                row = y // 10
                off = (row % 2) * 12
                if y % 10 == 0 or (x + off) % 24 == 0:
                    nave.set(x, y, 'I', 0)
                else:
                    h = ((x + off) // 24 * 7 + row * 13) % 5
                    t = 2 if h == 0 else 1
                    if y % 10 == 1 or (x + off) % 24 == 1:
                        t += 1                                # the top/left arris of each block
                    elif y % 10 == 9:
                        t -= 1
                    nave.set(x, y, 'I', t)
    for xc in (146, 492):                                     # columns, with rings
        nave.rect(xc - 12, 40, xc + 12, 351, 'I', 2)
        nave.rect(xc - 9, 40, xc - 7, 351, 'I', 4)
        nave.rect(xc + 6, 40, xc + 9, 351, 'I', 1)
        for ry in (150, 250):
            nave.rect(xc - 14, ry, xc + 14, ry + 4, 'I', 3)
    for lx in (6, 20, 612, 626):                              # pointed red lancets in the side walls
        for y in range(110, 300):
            k = y - 110
            if k < 4:
                w0 = 3 - k
                nave.rect(lx + w0, y, lx + 7 - w0, y, 'R', 3)
            else:
                nave.rect(lx, y, lx + 7, y, 'R', 3.3 - k / 190 * 2.3)
        for y in range(126, 300, 16):
            nave.rect(lx, y, lx + 7, y, 'X', 0)
        nave.rect(lx + 3, 118, lx + 4, 299, 'X', 0)
    for y in range(352, H):                                   # floor
        for x in range(W):
            c = ((x // 24) + ((y - 352) // 8)) % 2
            nave.set(x, y, 'I', 2.4 if c else 1.2)
    nave.rect(0, 352, W - 1, 353, 'I', 4)
    for x0 in range(214, 430, 36):                            # candles on the great window's sill
        nave.rect(x0, 338, x0 + 3, 351, 'I', 6)
        nave.rect(x0 + 1, 332, x0 + 2, 337, 'R', 4, True)
        nave.set(x0 + 1, 331, 'R', 3, True)
    pal = dict(PAL['focused'])
    pal['glow'] = None
    im.alpha_composite(render(nave, pal, lambda x, y: 'solid'))
    px = im.load()
    for x0 in range(214, 430, 36):                            # candle glow, dithered
        for y in range(322, 372):
            for x in range(x0 - 14, x0 + 18):
                d = math.hypot(x - x0 - 1.5, (y - 334) * 1.3)
                if 3 < d < 16 and (BAYER[y % 4][x % 4] + 0.5) / 16 < (1 - d / 16) * 0.5:
                    r, g, b_, a = px[x, y]
                    if a and (r, g, b_) != hexc(OUT)[:3]:
                        px[x, y] = hexc('#5a1019' if d > 9 else '#8b1a2a')
    return im


def main():
    os.chdir(HERE)
    for col in ('focused', 'unfocused'):
        os.makedirs(f'art/{col}', exist_ok=True)
        pal = PAL[col]
        T_N, PZ, S_N, B_N = bb.T_N, bb.PZ, bb.S_N, bb.B_N
        up(render(bb.lintel(), pal, lambda x, y: 'wrap' if 0 <= y < T_N else 'empty')).save(f'art/{col}/lintel.png')
        up(render(bb.side_left(), pal, lambda x, y: 'wrap' if 0 <= x < S_N else 'empty')).save(f'art/{col}/side-left.png')
        up(render(bb.side_left().mirrored(), pal, lambda x, y: 'wrap' if 0 <= x < S_N else 'empty')).save(f'art/{col}/side-right.png')
        up(render(bb.bottom(), pal, lambda x, y: 'wrap' if 0 <= y < B_N else 'empty')).save(f'art/{col}/bottom.png')
        def tl_oob(x, y):
            if x >= 16 and y >= PZ: return 'solid'
            if y >= T_N and 1 <= x <= 7: return 'solid'
            return 'empty'
        up(render(bb.corner_tl(), pal, tl_oob)).save(f'art/{col}/corner-tl.png')
        up(render(bb.corner_tl().mirrored(), pal, lambda x, y: tl_oob(15 - x, y))).save(f'art/{col}/corner-tr.png')
        def bl_oob(x, y):
            if x >= 16 and y <= 7: return 'solid'
            if y < 0 and 1 <= x <= 7: return 'solid'
            return 'empty'
        up(render(bb.corner_bl(), pal, bl_oob)).save(f'art/{col}/corner-bl.png')
        up(render(bb.corner_bl().mirrored(), pal, lambda x, y: bl_oob(15 - x, y))).save(f'art/{col}/corner-br.png')
        up(render(bb.crest(), pal, lambda x, y: 'solid' if y >= 16 else 'empty')).save(f'art/{col}/crest.png')
        up(render(bb.plate(), pal, dither=False)).save(f'art/{col}/plate.png')
        for k in bb.GEMS:
            up(render(bb.button(k, 'idle'), pal)).save(f'art/{col}/btn-{k}.png')
    pal = PAL['focused']
    for k in bb.GEMS:
        for st in ('hover', 'pressed'):
            up(render(bb.button(k, st), pal)).save(f'art/btn-{k}-{st}.png')
    TB = bb.TB
    up(render(bb.tb_band(), pal, lambda x, y: 'solid' if y < 0 else ('wrap' if 0 <= y < TB else 'empty'))).save('art/tb-band.png')
    cap_oob = lambda x, y: 'solid' if y < 0 or (x >= 16 and y <= 17) else 'empty'
    up(render(bb.tb_cap(), pal, cap_oob)).save('art/tb-cap-left.png')
    up(render(bb.tb_cap().mirrored(), pal, lambda x, y: cap_oob(15 - x, y))).save('art/tb-cap-right.png')
    up(render(bb.plate(), pal, dither=False)).save('art/tb-plate.png')
    for st in ('idle', 'hover', 'active', 'pressed'):
        up(render(bb.niche(st), pal, lambda x, y: 'solid' if y >= 16 else 'empty')).save(f'art/ws-{st}.png')
    up(render(bb.ws_dot(), pal)).save('art/ws-dot.png')
    up(wallpaper(), 3).convert('RGB').save('art/desktop.png', optimize=True)
    print('crenelate-nocturne art written')


if __name__ == '__main__':
    main()
