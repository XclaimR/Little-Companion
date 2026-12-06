# The cats (designs; not in the app yet): a 48x36 cat rig, same frame size as the dogs, facing right.
# python3 cat_sheet.py tools/art -> tools/art/build/cats_preview.png (+ cat_rows.json: region-letter rows per pose for Pixelwright)
# Regions: o outline, b base, l light, s shade, d far legs, p/q markings, w white, x points, y eye, k pupil, n nose, e inner ear
import json, math, os, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0] or '.')
from compose import png

W, H, FLOOR = 48, 36, 33   # last filled row of a standing paw; the outline sits under it

CATS = {
    'miso':   dict(kind='orange tabby', pat='tabby', pal=dict(b='#E08A3C', l='#F2AE62', s='#B8662A', d='#8F4E22', p='#A8521E', q='#A8521E',
                   w='#F6DDB4', x='#E08A3C', o='#4A2814', y='#B4C84A', k='#1C1410', n='#E07F86', e='#EBA3A3')),
    'inky':   dict(kind='tuxedo', pat='tuxedo', pal=dict(b='#33303A', l='#4C4856', s='#24222A', d='#1C1A21', p='#33303A', q='#33303A',
                   w='#F2EEE6', x='#33303A', o='#121016', y='#E8C24A', k='#121016', n='#D98A92', e='#C98A92')),
    'clover': dict(kind='calico', pat='calico', pal=dict(b='#F4EEE4', l='#FCF8F0', s='#D8CEBE', d='#BDB2A0', p='#E0893C', q='#3A3438',
                   w='#F4EEE4', x='#F4EEE4', o='#3E3530', y='#D4943A', k='#1C1410', n='#E8949A', e='#EBA8AA')),
    'earl':   dict(kind='Siamese', pat='points', pal=dict(b='#EADCC4', l='#F6EEDE', s='#CDBB9C', d='#4A362A', p='#EADCC4', q='#EADCC4',
                   w='#F2E8D6', x='#5A4234', o='#33241B', y='#6AA6E0', k='#1C1410', n='#4A362A', e='#C79A8E')),
}

def hsh(x, y): return ((x * 73856093) ^ (y * 19349663)) >> 3

class Rig:
    def __init__(self):
        self.g = [[None] * W for _ in range(H)]   # part name per pixel
    def put(self, x, y, part):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < W and 0 <= y < H: self.g[y][x] = part
    def ell(self, cx, cy, rx, ry, part):
        for y in range(H):
            for x in range(W):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1: self.g[y][x] = part
    def line(self, pts, r, part):   # a thick polyline (legs, tail)
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = int(max(abs(x1 - x0), abs(y1 - y0)) * 3) + 1
            for i in range(n + 1):
                t = i / n; cx, cy = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                for y in range(int(cy - r) - 1, int(cy + r) + 2):
                    for x in range(int(cx - r) - 1, int(cx + r) + 2):
                        if (x - cx) ** 2 + (y - cy) ** 2 <= r * r and 0 <= x < W and 0 <= y < H: self.g[y][x] = part
    def tri(self, pts, part):
        (ax, ay), (bx, by), (cx, cy) = pts
        def s(px, py, x1, y1, x2, y2): return (px - x2) * (y1 - y2) - (x1 - x2) * (py - y2)
        for y in range(H):
            for x in range(W):
                d1, d2, d3 = s(x, y, ax, ay, bx, by), s(x, y, bx, by, cx, cy), s(x, y, cx, cy, ax, ay)
                if not ((d1 < 0 or d2 < 0 or d3 < 0) and (d1 > 0 or d2 > 0 or d3 > 0)): self.g[y][x] = part

    def head(self, hx, hy, eyes='open', ears=0, tilt=0):
        """Round head, cheeks a little wide; ears are triangles; the face looks right (side-on 3/4)."""
        self.ell(hx, hy, 5.6, 4.8, 'head')
        self.ell(hx + 3.2, hy + 1.6, 3.0, 2.6, 'muzzle')
        for ex, lean in ((hx - 3.4, -1), (hx + 1.6, 1)):
            self.tri([(ex - 2.2, hy - 2.6), (ex + 2.2, hy - 3.4), (ex + lean * 0.6 + ears, hy - 8.4)], 'ear')
        self.face = (hx, hy, eyes)

def build(pose):
    r = Rig()
    if pose in ('stand', 'walkA', 'walkB'):
        sw = {'stand': 0, 'walkA': 1, 'walkB': -1}[pose]
        r.line([(13 - sw, 22), (12 - 3 * sw, FLOOR)], 1.4, 'far')             # far hind
        r.line([(30 + sw, 22), (31 + 3 * sw, FLOOR)], 1.2, 'far')             # far fore
        r.line([(12, 20), (8, 15), (7, 9), (9, 5), (11, 5)], 1.25, 'tail')    # tail up with a hooked tip
        r.ell(21.5, 20.5, 10.5, 4.6, 'body')
        r.ell(14, 21.5, 4.5, 4.6, 'body')                                    # haunch
        r.line([(15 + sw, 23), (15 + 3 * sw, FLOOR)], 1.5, 'leg')             # near hind
        r.line([(28 - sw, 23), (28 - 3 * sw, FLOOR)], 1.3, 'leg')             # near fore
        r.ell(30, 19, 3.6, 4.4, 'chest')
        r.head(36, 14)
    elif pose == 'sit':
        r.line([(16, 31), (11, 32), (8, 31.5), (7, 30)], 1.25, 'tail')       # tail curled round the feet
        r.ell(22, 25, 6.5, 7.0, 'body')
        r.ell(19, 28.5, 5.5, 4.6, 'body')                                    # haunch
        r.line([(25, 22), (25.5, FLOOR)], 1.4, 'far')
        r.ell(26, 21, 3.4, 5.0, 'chest')
        r.line([(28, 22), (28.5, FLOOR)], 1.5, 'leg')
        r.ell(20, 31.6, 3.6, 1.6, 'leg')                                     # hind paw
        r.head(28, 13)
    elif pose == 'loaf':
        r.ell(23, 28.5, 11.5, 5.0, 'body')                                   # paws tucked, a bread loaf
        r.line([(12, 32), (18, 33), (26, 33)], 1.2, 'tail')
        r.ell(31, 28, 3.4, 4.6, 'chest')
        r.head(34, 21, eyes='half')
    elif pose == 'sleep':
        r.ell(22, 27.5, 10.5, 5.8, 'body')                                   # curled up, head on the tail
        r.ell(15, 29, 5.6, 4.8, 'body')
        r.head(31, 28.5, eyes='shut', ears=1)
        r.line([(11, 33), (20, 33.4), (29, 33.4), (35, 33), (38, 31.5)], 1.2, 'tail')
    elif pose == 'crouch':                                                     # pounce-ready: rump up, chin low
        r.line([(15, 22), (13, 27), (15, FLOOR)], 1.6, 'far')
        r.line([(30, 27), (34, FLOOR)], 1.3, 'far')
        r.line([(11, 21), (7, 16), (5, 11), (6, 8)], 1.25, 'tail')
        r.ell(21, 24.5, 10.0, 4.6, 'body')
        r.ell(14, 23, 5.0, 4.8, 'body')
        r.line([(17, 24), (13, 28), (17, FLOOR)], 1.8, 'leg')                 # hind leg folded under, ready to spring
        r.line([(29, 27), (33, FLOOR)], 1.4, 'leg')
        r.ell(30, 27, 3.4, 3.4, 'chest')
        r.head(36, 25, ears=1)
    elif pose == 'stretch':                                                    # front stretch: chest down, rump up
        r.line([(14, 22), (14, FLOOR)], 1.6, 'far')
        r.line([(26, 30), (36, FLOOR)], 1.2, 'far')
        r.line([(11, 21), (7, 17), (6, 12), (7, 8)], 1.25, 'tail')
        r.ell(19, 24, 8.0, 4.4, 'body')
        r.ell(14, 22.5, 4.6, 4.6, 'body')
        r.line([(16, 24), (16, FLOOR)], 1.7, 'leg')
        r.line([(25, 30), (38, FLOOR)], 1.3, 'leg')
        r.ell(26, 28, 4.0, 3.6, 'chest')
        r.head(31, 27, eyes='shut', ears=-1)
    return r

def regions(r, cat):
    pat, g = CATS[cat]['pat'], r.g
    hx, hy, eyes = r.face
    out = [['.'] * W for _ in range(H)]
    def filled(x, y): return 0 <= x < W and 0 <= y < H and g[y][x] is not None
    for y in range(H):
        for x in range(W):
            p = g[y][x]
            if p is None: continue
            k = 'b'
            if p == 'far': k = 'd'
            elif p in ('chest', 'muzzle'): k = 'w' if pat in ('tuxedo', 'calico', 'tabby') else 'b'
            if p not in ('far',) and k == 'b':
                if not filled(x, y - 1): k = 'l'
                elif not filled(x, y + 2) and p in ('body', 'tail', 'leg', 'head'): k = 's'
            # markings
            if pat == 'tabby' and k in 'bls' and p in ('body', 'head', 'tail', 'leg'):
                if p == 'tail' and (x + y) % 3 == 0: k = 'p'
                elif p == 'body' and (x + y // 3) % 4 == 0 and y < 26: k = 'p'
                elif p == 'leg' and y % 3 == 0: k = 'p'
                elif p == 'head' and y <= hy - 2 and x in (hx - 2, hx, hx + 2) and (x + y) % 2 == 0: k = 'p'
            if pat == 'tuxedo' and p == 'leg' and y >= FLOOR - 2: k = 'w'
            if pat == 'calico' and k in 'bls' and p in ('body', 'head', 'tail', 'ear'):
                c = hsh(x // 5, (y + x // 7) // 4) % 5
                if p == 'head': c = 1 if x < hx else (2 if x < hx + 2 and y < hy else 0)
                if p == 'tail': c = 1 + (x // 4) % 2
                if c == 1: k = 'p'
                elif c == 2: k = 'q'
            if pat == 'points':
                if p in ('ear', 'tail', 'leg') and (p != 'leg' or y >= FLOOR - 5): k = 'x'
                if p == 'far' and y >= FLOOR - 5: k = 'x'
                if p == 'muzzle' or (p == 'head' and x >= hx + 1 and y >= hy - 1): k = 'x'
            if p == 'ear' and pat != 'points': k = 'b' if pat != 'calico' else ('q' if x < hx else 'p')
            if p in ('head', 'muzzle') and any(filled(x + dx, y + dy) and g[y + dy][x + dx] in ('body', 'chest', 'tail', 'leg') for dx, dy in ((0, 1), (-1, 0))):
                k = 'o' if eyes == 'shut' else ('s' if k in 'bl' else k)
            out[y][x] = k
    # inner ears
    for y in range(H):
        for x in range(W):
            if g[y][x] == 'ear' and all(filled(x + dx, y + dy) and g[y + dy][x + dx] == 'ear' for dx, dy in ((1, 0), (-1, 0), (0, -1))) and y > hy - 7:
                out[y][x] = 'e'
    # face: side-on, so only the near eye shows (the far one is hidden behind the muzzle)
    ex, ey, nx, ny = int(round(hx + 2)), int(round(hy - 0.5)), int(round(hx + 6)), int(round(hy + 1))
    if eyes == 'open':
        out[ey][ex] = 'y'; out[ey][ex + 1] = 'k'; out[ey + 1][ex] = 'y'; out[ey + 1][ex + 1] = 'y'
    elif eyes == 'half':
        out[ey + 1][ex] = 'y'; out[ey + 1][ex + 1] = 'k'; out[ey][ex] = 'o'; out[ey][ex + 1] = 'o'
    else:
        out[ey + 1][ex] = 'o'; out[ey + 1][ex + 1] = 'o'
    out[ny][nx] = 'n'
    # outline round everything
    for y in range(H):
        for x in range(W):
            if g[y][x] is None and any(filled(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out[y][x] = 'o'
    return [''.join(row) for row in out]

POSES = ['stand', 'walkA', 'walkB', 'sit', 'loaf', 'sleep', 'crouch', 'stretch']

if __name__ == '__main__':
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    os.makedirs(f'{root}/build', exist_ok=True)
    rows, sheet = {}, []
    for cat in CATS:
        rows[cat] = {pose: regions(build(pose), cat) for pose in POSES}
        pal = CATS[cat]['pal']
        sheet.append([[[None if ch == '.' else pal[ch] for ch in line] for line in rows[cat][pose]] for pose in POSES])
    json.dump(rows, open(f'{root}/build/cat_rows.json', 'w'))
    # preview: one row per cat, a pose per column, on a light desk colour
    bg = '#E7E1D6'
    big = [[bg] * (W * len(POSES)) for _ in range(H * len(CATS))]
    for ci, frames in enumerate(sheet):
        for pi, f in enumerate(frames):
            for y in range(H):
                for x in range(W):
                    if f[y][x]: big[ci * H + y][pi * W + x] = f[y][x]
    import compose
    def hx(c): return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))
    PW, PH, S = len(big[0]) * 4, len(big) * 4, 4
    import struct, zlib
    raw = b''.join(b'\x00' + b''.join(bytes(hx(big[y // S][x // S])) for x in range(PW)) for y in range(PH))
    def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    open(f'{root}/build/cats_preview.png', 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', PW, PH, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))
    print('wrote', f'{root}/build/cats_preview.png')
