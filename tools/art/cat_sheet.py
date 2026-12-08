# The cats (designs; not in the app yet): a 48x36 cat rig, same frame size as the dogs, facing right.
# python3 cat_sheet.py tools/art -> build/cats_preview.png (base poses), build/cats_new_poses.png (behaviour poses)
# (+ cat_rows.json: region-letter rows per pose for Pixelwright)
# Regions: o outline, b base, l light, s shade, d far legs, p/q markings, w white, x points, y eye, k pupil, n nose, e inner ear
import json, math, os, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0] or '.')
from compose import png

W, H, FLOOR = 48, 36, 33   # last filled row of a standing paw; the outline sits under it

CATS = {
    'miso':   dict(kind='orange tabby', pat='tabby', pal=dict(b='#E08A3C', l='#F2AE62', s='#B8662A', d='#8F4E22', p='#A8521E', q='#A8521E',
                   w='#F6DDB4', x='#E08A3C', o='#4A2814', y='#B4C84A', k='#1C1410', n='#E07F86', e='#EBA3A3')),
    'inky':   dict(kind='tuxedo', pat='tuxedo', pal=dict(b='#3A3644', l='#5A5566', s='#2A2731', d='#25222B', p='#3A3644', q='#3A3644',
                   w='#F2EEE6', x='#3A3644', o='#121016', y='#E8C24A', k='#121016', n='#D98A92', e='#C98A92')),
    'clover': dict(kind='calico', pat='calico', pal=dict(b='#F4EEE4', l='#FCF8F0', s='#D8CEBE', d='#BDB2A0', p='#E0893C', q='#3A3438',
                   w='#F4EEE4', x='#F4EEE4', o='#3E3530', y='#D4943A', k='#1C1410', n='#E8949A', e='#EBA8AA')),
    'earl':   dict(kind='Siamese', pat='points', pal=dict(b='#EADCC4', l='#F6EEDE', s='#CDBB9C', d='#4A362A', p='#EADCC4', q='#EADCC4',
                   w='#F2E8D6', x='#6A4E3E', o='#33241B', y='#6AA6E0', k='#1C1410', n='#4A362A', e='#8E6A5E', X='#8E7262')),
}

for _c in CATS.values(): _c['pal']['g'] = '#F2C14E'   # a butterfly's wing (peeking out from cupped paws)

def hsh(x, y): return ((x * 73856093) ^ (y * 19349663)) >> 3

class Rig:
    def __init__(self):
        self.g = [[None] * W for _ in range(H)]   # part name per pixel
        self.paws = []                             # paw tips (white socks, Siamese points) wherever the leg points
    def leg(self, pts, r, part='leg'):
        self.line(pts, r, part); self.paws.append(pts[-1])
    def near_paw(self, x, y, d):
        return any((x - px) ** 2 + (y - py) ** 2 <= d * d for px, py in self.paws)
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
    elif pose in NEW_BUILDERS:
        NEW_BUILDERS[pose](r)
    elif pose in EXTRA:
        EXTRA[pose](r)
    elif pose in WALK:
        cat_walk(r, WALK.index(pose))
    elif pose in VARIANTS:                                                     # an existing pose with other eyes
        base, eyes = VARIANTS[pose]
        r = build(base); hx, hy, _ = r.face; r.face = (hx, hy, eyes)
    return r

# --- the poses the cat behaviours need (design step 1 mock-ups) ---------------------------------
SIT_TAIL = [(16, 31), (11, 32), (8, 31.5), (7, 30)]

def _sit_base(r, tail=SIT_TAIL):
    r.line(tail, 1.25, 'tail')
    r.ell(22, 25, 6.5, 7.0, 'body')
    r.ell(19, 28.5, 5.5, 4.6, 'body')
    r.leg([(25, 22), (25.5, FLOOR)], 1.4, 'far')
    r.ell(26, 21, 3.4, 5.0, 'chest')
    r.ell(20, 31.6, 3.6, 1.6, 'leg')

def _stand_base(r, tail, tail_r=1.25, eyes='open', ears=0):
    r.leg([(13, 22), (12, FLOOR)], 1.4, 'far')
    r.leg([(30, 22), (31, FLOOR)], 1.2, 'far')
    r.line(tail, tail_r, 'tail')
    r.ell(21.5, 20.5, 10.5, 4.6, 'body')
    r.ell(14, 21.5, 4.5, 4.6, 'body')
    r.leg([(15, 23), (15, FLOOR)], 1.5)
    r.leg([(28, 23), (28, FLOOR)], 1.3)
    r.ell(30, 19, 3.6, 4.4, 'chest')
    r.head(36, 14, eyes=eyes, ears=ears)

def knead(up):                      # lying with the chest raised, front paws pressing in front of it in turns, eyes shut
    def f(r):
        r.line([(11, 31), (6, 32), (3, 31)], 1.2, 'tail')
        r.ell(18, 28.5, 8.5, 4.8, 'body')
        r.leg([(29, 25), (32, 27), (33, 29)] if up == 'far' else [(29, 25), (33, FLOOR)], 1.2, 'far')
        r.ell(24, 25.5, 6, 5, 'body')
        r.ell(28, 23, 3.6, 5, 'chest')
        r.leg([(31, 25), (34, 27), (35, 29)] if up == 'near' else [(31, 25), (35, FLOOR)], 1.4)   # the lifted paw, wrist bent
        if up != 'near': r.ell(35.5, FLOOR - 0.2, 2.2, 0.9, 'leg')                                # toes spread on the pressing paw
        r.head(33, 16, eyes='shut')
    return f

def groom(r):                       # sitting, licking a raised front paw
    _sit_base(r)
    r.head(28, 14, eyes='shut', ears=-1)
    r.leg([(28, 23), (31, 19), (32.5, 17)], 1.5)

def belly(swat):                    # on its back, paws up; swat: one paw bats at you
    def f(r):
        r.line([(12, 30), (6, 31), (3, 29)], 1.2, 'tail')
        r.leg([(15, 25), (12, 19)], 1.2, 'far')
        r.leg([(30, 25), (33, 19)], 1.1, 'far')
        r.ell(22, 28, 10.5, 4.6, 'body')
        r.ell(22, 25.8, 7, 2.4, 'chest')
        r.leg([(17, 25), (17, 18.5)], 1.5)
        r.leg([(28, 25), (35, 20), (39, 19)] if swat else [(28, 25), (29, 19), (31, 17.5)], 1.3)
        r.head(36, 28, eyes='half', ears=1)
    return f

def scratch(phase):                 # up on the hind legs, claws in the post (at the right edge); paws pull down in turns
    def f(r):
        near_hi = phase == 0
        r.line([(14, 28), (9, 30), (5, 28), (4, 25)], 1.25, 'tail')
        r.leg([(17, 27), (18, FLOOR)], 1.4, 'far')
        r.leg([(30, 14), (38, 13 if near_hi else 8)], 1.1, 'far')
        r.line([(18, 26), (24, 20)], 4.6, 'body')        # a body that tapers to the shoulders, not a tube
        r.line([(24, 20), (29, 15)], 3.6, 'body')
        r.ell(17, 27, 4.8, 5, 'body')
        r.leg([(19, 28), (21, FLOOR)], 1.6)
        r.ell(29, 15.5, 2.8, 3.2, 'chest')
        r.head(32, 9 if near_hi else 10, ears=-1, eyes='half')
        r.leg([(30, 16), (39, 9 if near_hi else 14)], 1.4)
    return f

def puff(r):                        # startled: an arched back, stiff legs on tiptoe, fur on end, ears back, wide eyes
    r.leg([(14, 22), (13, FLOOR)], 1.4, 'far')
    r.leg([(30, 21), (31, FLOOR)], 1.2, 'far')
    r.line([(11, 17), (9, 11), (9, 5), (10, 3)], 2.3, 'tail')
    r.line([(13, 22), (17, 14), (25, 13), (29, 19)], 4.6, 'body')
    for x in range(14, 30, 2):                                    # bristling fur along the arch
        top = min((y for y in range(H) if r.g[y][x]), default=None)
        if top: r.put(x, top - 1, 'body')
    r.leg([(15, 23), (15, FLOOR)], 1.5)
    r.leg([(28, 22), (29, FLOOR)], 1.3)
    r.ell(30, 19.5, 3.4, 4.2, 'chest')
    r.head(36, 17, eyes='wide', ears=-1)

def flick(tip):                     # annoyed: tail held low, the tip flicking
    def f(r): _stand_base(r, [(12, 20), (6, 22), (3, 20 + tip), (2, 17 + 2 * tip)], ears=-1)
    return f

def leap(dy):                       # stretched out in the air (dy lowers it into a gallop's long stride)
    def f(r):
        r.line([(9, 16 + dy), (4, 14 + dy), (1, 12 + dy)], 1.25, 'tail')
        r.leg([(12, 18 + dy), (5, 22 + dy)], 1.4, 'far')
        r.leg([(32, 18 + dy), (39, 22 + dy)], 1.2, 'far')
        r.ell(21, 16 + dy, 11, 4.2, 'body')
        r.ell(13, 17 + dy, 4.4, 4.2, 'body')
        r.leg([(14, 19 + dy), (7, 24 + dy), (4, 25 + dy)], 1.5)
        r.ell(31, 16 + dy, 3.4, 3.6, 'chest')
        r.head(37, 11 + dy, ears=-1)
        r.leg([(30, 18 + dy), (37, 21 + dy), (41, 21 + dy)], 1.3)
    return f

def gather(r):                      # the gathered half of a gallop: legs bunched under, not crossing; back arched
    r.line([(11, 20), (5, 17), (2, 14)], 1.25, 'tail')
    r.leg([(15, 23), (19, 28), (20, FLOOR - 1)], 1.3, 'far')
    r.leg([(27, 23), (24, 28), (23, FLOOR)], 1.15, 'far')
    r.ell(21, 19.5, 9.5, 4.8, 'body')
    r.ell(14, 21, 4.4, 4.6, 'body')
    r.leg([(16, 24), (20, 29), (21, FLOOR)], 1.5)
    r.ell(29, 20.5, 3.4, 4, 'chest')
    r.head(35, 15.5, ears=-1)
    r.leg([(28, 23), (26, 28), (25.5, FLOOR)], 1.3)

def pounce(r):                      # landing: front paws pinning the floor, rump still high
    r.line([(12, 14), (7, 10), (5, 6)], 1.25, 'tail')
    r.leg([(14, 17), (10, 22)], 1.4, 'far')
    r.leg([(31, 26), (37, FLOOR)], 1.2, 'far')
    r.line([(15, 16), (29, 24)], 4.3, 'body')
    r.ell(14, 16, 4.4, 4.4, 'body')
    r.leg([(16, 18), (12, 24), (9, 25)], 1.5)
    r.ell(30, 25, 3.3, 3.4, 'chest')
    r.head(36, 25, ears=1)
    r.leg([(30, 26), (39, FLOOR)], 1.4)

def climb(reach=0):                 # up the side edge of a window (the edge is at the right): stretched long, paws reaching in turns
    def f(r):
        r.line([(30, 29), (29, 33), (29, 35)], 1.25, 'tail')             # hanging straight down
        r.leg([(33, 28), (36, 30), (40, 29)] if reach == 0 else [(33, 29), (40, 33)], 1.4, 'far')
        r.leg([(34, 16), (40, 11)] if reach == 0 else [(34, 14), (39, 8), (40, 5)], 1.15, 'far')
        r.ell(32.5, 21, 3.8, 9.5, 'body')
        r.ell(32, 28, 4.4, 4, 'body')
        r.ell(34, 15, 2.8, 3.4, 'chest')
        r.head(34, 9)
        r.leg([(34, 28), (40, 33)] if reach == 0 else [(34, 28), (37, 31), (41, 30)], 1.6)
        r.leg([(35, 15), (39, 9), (41, 5)] if reach == 0 else [(35, 16), (41, 12)], 1.4)
    return f

def hang(kick=0):                   # came up short: front paws hooked over the edge (top right), back legs scrabbling
    def f(r):
        r.line([(26, 29), (21, 33), (18, 34)], 1.25, 'tail')
        r.leg([(31, 13), (36, 7), (39, 4)], 1.2, 'far')
        r.leg([(27, 29), (25, 34)] if kick == 0 else [(27, 29), (25, 30)], 1.3, 'far')
        r.ell(29, 21, 4.4, 8, 'body')
        r.ell(28, 27, 4.4, 4, 'body')
        r.ell(31, 15, 3, 3.4, 'chest')
        r.head(33, 10, eyes='wide', ears=-1)
        r.leg([(29, 29), (33, 33)] if kick == 0 else [(29, 29), (31, 35)], 1.5)
        r.leg([(33, 15), (38, 8), (42, 4)], 1.4)
    return f

def fall(r):                        # dropping: all four legs splayed out and down, tail straight up, eyes wide
    r.line([(11, 16), (9, 10), (8, 4)], 1.25, 'tail')
    r.leg([(14, 19), (12, 25), (12, 31)], 1.2, 'far')
    r.leg([(30, 19), (35, 25), (36, 31)], 1.1, 'far')
    r.ell(21, 16, 10, 4.4, 'body')
    r.ell(14, 17, 4.2, 4.2, 'body')
    r.ell(30, 15.5, 3.4, 3.6, 'chest')
    r.head(36, 11, eyes='wide', ears=-1)
    r.leg([(16, 19), (10, 25), (6, 30)], 1.4)
    r.leg([(28, 19), (36, 24), (41, 29)], 1.3)

def twist(r):                       # righting itself in the air: front half turned over and reaching down, hind legs still up
    r.line([(12, 20), (7, 22), (5, 18)], 1.25, 'tail')
    r.leg([(14, 18), (11, 12)], 1.2, 'far')
    r.ell(21, 19, 10, 4.4, 'body')
    r.ell(14, 18.5, 4.2, 4.2, 'body')
    r.leg([(16, 17), (13, 11)], 1.4)
    r.leg([(30, 21), (32, 27)], 1.1, 'far')
    r.ell(30, 19, 3.4, 3.6, 'chest')
    r.head(36, 14, eyes='wide')
    r.leg([(29, 22), (31, 28)], 1.3)

def splat(r):                       # a clumsy landing: flat on the belly, legs out
    r.leg([(14, 30), (6, 31)], 1.2, 'far')
    r.leg([(30, 30), (40, 31)], 1.1, 'far')
    r.line([(10, 30), (5, 32), (1, 32)], 1.2, 'tail')
    r.ell(22, 30.5, 11, 3, 'body')
    r.leg([(16, 32), (8, 33)], 1.4)
    r.leg([(28, 32), (38, 33)], 1.3)
    r.head(35, 29, eyes='shut', ears=1)

def swat(r):                        # bug hunting: sitting up, one paw batting high
    _sit_base(r)
    r.head(28, 13)
    r.leg([(29, 22), (34, 16), (37, 9)], 1.5)

def cup(r):                         # caught it: rump up, head down over the cupped paws, a wing tip peeking out
    r.line([(12, 30), (7, 32), (3, 31)], 1.2, 'tail')
    r.ell(15, 26, 5, 4.4, 'body')
    r.line([(17, 26), (27, 29)], 4.0, 'body')
    r.leg([(27, 29), (35, 31.5)], 1.2, 'far')
    r.ell(29, 28.5, 3.2, 3.4, 'chest')
    r.head(32, 25.5, ears=1)
    r.leg([(28, 30), (36, 31.5)], 1.4)
    r.ell(37, 31.5, 2.6, 1.6, 'leg')                   # the cupped paws: a little dome
    r.put(40, 32, 'wing'); r.put(40, 31, 'wing')

def snub(r):                        # "where were you": sitting with its back to you
    r.line([(28, 32), (34, 32), (37, 30), (37, 27)], 1.25, 'tail')
    r.ell(24, 25, 8, 8, 'body')
    r.ell(18, 30, 4, 3.4, 'body'); r.ell(30, 30, 4, 3.4, 'body')
    r.ell(24, 12.5, 5.8, 5, 'head')
    r.tri([(18.4, 10), (22.6, 8), (19, 3.5)], 'ear'); r.tri([(25.4, 8), (29.6, 10), (29, 3.5)], 'ear')
    r.face = (24, 12.5, 'none')

def front(eyes):                    # sitting facing you, both eyes on you; tail wrapped round the front paws
    def f(r):
        r.ell(17.5, 29, 4.2, 4.2, 'body'); r.ell(30.5, 29, 4.2, 4.2, 'body')         # haunches
        r.ell(24, 25, 7, 7.5, 'body')
        r.ell(24, 24, 3.6, 5.5, 'chest')
        r.leg([(21.5, 25), (21.5, FLOOR)], 1.5); r.leg([(26.5, 25), (26.5, FLOOR)], 1.5)
        r.line([(31, 29), (33, 32), (28, 33.4), (21, 33.4)], 1.2, 'tail')
        r.tri([(17.6, 10), (21.4, 8.6), (18.2, 3.4)], 'ear'); r.tri([(26.6, 8.6), (30.4, 10), (29.8, 3.4)], 'ear')
        r.ell(24, 13, 6.4, 5.4, 'head'); r.ell(24, 14.5, 7, 3.6, 'head')               # round head, full cheeks
        r.ell(24, 15.6, 2.6, 1.6, 'muzzle')
        r.face = (24, 13, eyes); r.front = True
    return f

def eat(head_y, eyes='open'):      # at a bowl (in front, to the right): hind end crouched, shoulders up on straight front legs, head dipped in
    def f(r):
        r.line([(12, 31), (7, 32.5), (3, 32)], 1.2, 'tail')
        r.leg([(15, 28), (13, FLOOR)], 1.4, 'far')
        r.leg([(27, 23), (28, FLOOR)], 1.2, 'far')
        r.ell(15, 29, 5, 4.2, 'body')
        r.line([(16, 27), (21, 25), (27, 22)], 4.2, 'body')
        r.ell(29, 23, 3.2, 3.6, 'chest')
        r.line([(30, 21), (33, 23)], 2.4, 'body')                        # the neck, dropping to the bowl
        r.head(35, head_y, eyes=eyes, ears=1)
        r.leg([(28, 24), (29, FLOOR)], 1.4)
    return f

def sit_tail(tail):                 # the plain sit with another tail position (for the sitting tail loops)
    def f(r):
        _sit_base(r, tail); r.leg([(28, 22), (28.5, FLOOR)], 1.5); r.head(28, 13)
    return f

CURL = [SIT_TAIL, [(16, 31), (11, 32), (7, 31.5), (5, 29.5), (5, 28)], [(16, 31), (11, 32), (7, 31), (4.5, 28.5), (5, 26), (6.5, 25.5)]]   # content: the tip lifts and settles
SWISH = [[(16, 31), (10, 32.6), (5, 32.8), (2, 32), (1, 30.5)], [(16, 31), (10, 32.6), (5, 32), (2, 29.5)], [(16, 31), (10, 32.6), (5.5, 31), (4, 27)]]   # watching: the tail sweeps the floor
QUIVER = [[(12, 20), (11, 13), (11, 7), (12, 4), (14, 3.5)], [(12, 20), (11, 13), (11.5, 7), (11, 4), (9.5, 3.5)]]   # happy greeting: tail straight up, the tip quivering

NEW_BUILDERS = {
    'knead1': knead('far'), 'knead2': knead('near'), 'groom': groom, 'belly': belly(False), 'bellySwat': belly(True),
    'scratch1': scratch(0), 'scratch2': scratch(1), 'puff': puff, 'flick1': flick(0), 'flick2': flick(3),
    'leap': leap(0), 'pounce': pounce, 'runA': leap(6), 'runB': gather, 'climb': climb(0), 'hang': hang(0),
    'fall': fall, 'splat': splat, 'swat': swat, 'cup': cup, 'snub': snub,
    'front': front('open'), 'frontBlink': front('half'), 'frontShut': front('shut'),
    **{f'curl{i + 1}': sit_tail(t) for i, t in enumerate(CURL)},
    **{f'swish{i + 1}': sit_tail(t) for i, t in enumerate(SWISH)},
    **{f'greet{i + 1}': (lambda t: lambda r: _stand_base(r, t))(t) for i, t in enumerate(QUIVER)},
    'eatA': eat(25), 'eatB': eat(26), 'drinkA': eat(26.5, 'half'), 'drinkB': eat(27, 'half'),
}
VARIANTS = {'standBlink': ('stand', 'shut'), 'alert': ('sit', 'wide'), 'blink': ('sit', 'half'), 'purr': ('loaf', 'shut'), 'peek': ('sleep', 'half')}   # wide-eyed (box pop-up, staring up), slow blink, purring loaf, one eye opens
NEW_POSES = list(NEW_BUILDERS) + list(VARIANTS)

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
            if p == 'wing': out[y][x] = 'g'; continue
            elif p in ('chest', 'muzzle'): k = 'w' if pat in ('tuxedo', 'calico', 'tabby') else 'b'
            if p not in ('far',) and k == 'b':
                if not filled(x, y - 1) or (pat == 'tuxedo' and p != 'chest' and not filled(x - 1, y)): k = 'l'   # dark coats: a rim of light on the back too
                elif not filled(x, y + 2) and p in ('body', 'tail', 'leg', 'head'): k = 's'
            # markings
            if pat == 'tabby' and k in 'bls' and p in ('body', 'head', 'tail', 'leg'):
                if p == 'tail' and (x + y) % 3 == 0: k = 'p'
                elif p == 'body' and (x + y // 3) % 4 == 0 and y < 26: k = 'p'
                elif p == 'leg' and y % 3 == 0 and y < FLOOR - 5: k = 'p'   # stripes stay up on the thigh: none crawling down moving legs
                elif p == 'head' and y <= hy - 2 and x in (hx - 2, hx, hx + 2) and (x + y) % 2 == 0: k = 'p'
            if pat == 'tuxedo' and p == 'leg' and (y >= FLOOR - 2 or r.near_paw(x, y, 2.6)): k = 'w'
            if pat == 'calico' and k in 'bls' and p in ('body', 'head', 'tail', 'ear'):
                c = hsh(x // 5, (y + x // 7) // 4) % 5
                if p == 'head': c = 1 if x < hx else (2 if x < hx + 2 and y < hy else 0)
                if p == 'tail': c = 1 + (x // 4) % 2
                if c == 1: k = 'p'
                elif c == 2: k = 'q'
            if pat == 'points':
                if p in ('ear', 'tail', 'leg') and (p != 'leg' or y >= FLOOR - 5): k = 'x'
                if p == 'far' and y >= FLOOR - 5: k = 'x'
                if p in ('leg', 'far') and r.near_paw(x, y, 4.5): k = 'x'
                if p in ('head', 'muzzle') and eyes != 'none' or getattr(r, 'front', False) and p in ('head', 'muzzle'):
                    cx, cy, rx, ry = (hx - 0.5, hy + 1.5, 4.6, 3.8) if getattr(r, 'front', False) else (hx + 3, hy + 1.5, 4.0, 3.2)
                    d = ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2
                    if d <= 1: k = 'x'            # the mask: an oval over the muzzle, not a box
                    elif d <= 1.6: k = 'X'        # its soft edge
            if p == 'ear' and pat != 'points': k = 'b' if pat != 'calico' else ('q' if x < hx else 'p')
            if p in ('head', 'muzzle') and any(filled(x + dx, y + dy) and g[y + dy][x + dx] in ('body', 'chest', 'tail', 'leg') for dx, dy in (((0, 1),) if getattr(r, 'front', False) else ((0, 1), (-1, 0)))):
                k = 'o' if eyes == 'shut' else ('s' if k in 'bl' else k)
            out[y][x] = k
    # inner ears
    for y in range(H):
        for x in range(W):
            if eyes != 'none' and g[y][x] == 'ear' and all(filled(x + dx, y + dy) and g[y + dy][x + dx] == 'ear' for dx, dy in ((1, 0), (-1, 0), (0, -1))) and y > hy - 7:
                out[y][x] = 'e'
    if getattr(r, 'front', False):                     # facing you: two eyes, pupils toward the middle, a 2-px nose
        ey = int(hy) - 1
        for x0, pupil in ((int(hx) - 4, 1), (int(hx) + 2, 0)):
            if eyes == 'open':
                for dy in (0, 1): out[ey + dy][x0] = out[ey + dy][x0 + 1] = 'y'; out[ey + dy][x0 + pupil] = 'k'
            elif eyes == 'half':
                out[ey][x0] = out[ey][x0 + 1] = 'o'; out[ey + 1][x0] = out[ey + 1][x0 + 1] = 'y'; out[ey + 1][x0 + pupil] = 'k'
            else:
                out[ey + 1][x0] = out[ey + 1][x0 + 1] = 'o'
        out[int(hy) + 2][int(hx) - 1] = out[int(hy) + 2][int(hx)] = 'n'
        eyes = 'none'                                   # the side-on face below is skipped
    # face: side-on, so only the near eye shows (the far one is hidden behind the muzzle)
    ex, ey, nx, ny = int(round(hx + 2)), int(round(hy - 0.5)), int(round(hx + 6)), int(round(hy + 1))
    if eyes == 'none': pass
    elif eyes == 'wide':
        for dx in (0, 1):
            out[ey - 1][ex + dx] = 'y'; out[ey][ex + dx] = 'y'; out[ey + 1][ex + dx] = 'y'
        out[ey][ex + 1] = 'k'
    elif eyes == 'open':
        out[ey][ex] = 'y'; out[ey][ex + 1] = 'k'; out[ey + 1][ex] = 'y'; out[ey + 1][ex + 1] = 'y'
    elif eyes == 'half':
        out[ey + 1][ex] = 'y'; out[ey + 1][ex + 1] = 'k'; out[ey][ex] = 'o'; out[ey][ex + 1] = 'o'
    else:
        out[ey + 1][ex] = 'o'; out[ey + 1][ex + 1] = 'o'
    if eyes != 'none': out[ny][nx] = 'n'
    # outline round everything
    for y in range(H):
        for x in range(W):
            if g[y][x] is None and any(filled(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out[y][x] = 'o'
    return [''.join(row) for row in out]

POSES = ['stand', 'walkA', 'walkB', 'sit', 'loaf', 'sleep', 'crouch', 'stretch']

# A cat's walk: four frames of the diagonal gait, legs bending at the joints (a hind leg's knee forward, its hock back),
# paws lifted softly as they swing through, the head nearly level and the tail swaying. Per frame, leg joints
# (hip/shoulder → knee/elbow → hock/wrist → paw) for near hind, near fore, far hind, far fore.
WALK = ['walk1', 'walk2', 'walk3', 'walk4']
WALK_LEGS = [
    # near hind back, near fore reaching forward; far hind forward, far fore lifting behind
    ([(15, 23), (16, 27), (12, 29.5), (11, 33)], [(28, 23), (29.5, 27), (32, 33)], [(13, 22), (15, 26.5), (13, 29), (14, 33)], [(30, 22), (29, 26.5), (27, 29.5), (26, 32)]),
    # passing: near hind swinging through, near fore under it; far hind back, far fore swinging forward
    ([(15, 23), (17.5, 26.5), (15, 29), (16, 31.5)], [(28, 23), (28.5, 27), (29, 33)], [(13, 22), (14, 26.5), (10.5, 29), (10, 33)], [(30, 22), (31.5, 26), (33, 29), (33.5, 31)]),
    # near hind forward, near fore lifting behind; far hind back, far fore planted forward
    ([(15, 23), (18, 27), (16, 29.5), (18, 33)], [(28, 23), (27.5, 27), (25.5, 30), (24.5, 32)], [(13, 22), (12.5, 26.5), (9.5, 29), (9, 33)], [(30, 22), (31, 27), (33, 33)]),
    # passing: near hind back, near fore swinging forward; far hind swinging through, far fore under it
    ([(15, 23), (15.5, 27), (12, 29.5), (12.5, 33)], [(28, 23), (29.5, 26.5), (31.5, 29.5), (32.5, 31.5)], [(13, 22), (15.5, 26), (13, 28.5), (14, 31.5)], [(30, 22), (30.5, 27), (31, 33)]),
]
WALK_TAIL = [[(12, 20), (8, 15), (7, 9), (9, 5), (11, 5)], [(12, 20), (8, 15), (7.5, 9), (9.5, 5), (12, 5.5)],
             [(12, 20), (8, 15), (7, 9), (8.5, 5), (10.5, 4.5)], [(12, 20), (8, 15), (7.5, 9), (9.5, 5), (12, 5)]]

def cat_walk(r, i):
    nh, nf, fh, ff = WALK_LEGS[i]
    def hind(pts, part, w):   # a thick thigh, a thin shin
        r.line(pts[:2], w, part); r.leg(pts[1:], w * 0.72, part)
    def fore(pts, part, w):
        r.leg(pts, w, part)
    hind(fh, 'far', 1.7); fore(ff, 'far', 1.0)
    r.line(WALK_TAIL[i], 1.25, 'tail')
    r.ell(21.5, 20.5, 10.5, 4.4, 'body')
    r.ell(14, 21.5, 4.6, 4.6, 'body')
    hind(nh, 'leg', 2.0); fore(nf, 'leg', 1.15)
    r.ell(30, 19.5, 3.6, 4.2, 'chest')
    r.head(36, 14.5 if i in (0, 2) else 14)   # a slight head bob as the weight passes over

CARRY = ['carryCrinkleA', 'carryCrinkleB', 'carryYarnA', 'carryYarnB']   # walking with a toy in the mouth (with CARRY2: four steps each)
CARRY2 = ['carryCrinkle2', 'carryCrinkle4', 'carryYarn2', 'carryYarn4']
EXTRA = {'climb2': climb(1), 'hang2': hang(1), 'twist': twist}   # second frames for moving actions, and the mid-air twist
SHEET = POSES + NEW_POSES + CARRY + WALK + list(EXTRA) + CARRY2   # new frames go on the end: the app's frame numbers stay put

CARRY_WALK = {'A': 'walk1', '2': 'walk2', 'B': 'walk3', '4': 'walk4'}   # each carry frame is the walk frame it rides on

def carry(cat, pose):
    """A walk frame with the toy held in the mouth, the lower jaw over its top (the yarn trails a short strand)."""
    import cat_home as ch
    step = pose[-1]
    f = frame(cat, CARRY_WALK[step])
    hy = 14 if step in '24' else 15   # the walk's head bob
    crinkle = 'Crinkle' in pose
    toy = ch.crinkle(0) if crinkle else ch.yarn(0 if step in 'A2' else 1, n=8)
    ox, oy = 40, hy + 2
    for y, row in enumerate(toy.hexes()):
        for x, c in enumerate(row):
            if c and 0 <= oy + y < H and 0 <= ox + x < W: f[oy + y][ox + x] = c
    if not crinkle:   # a strand swinging under it
        for x, y in ((43, oy + 8), (43, oy + 9), (42 if step in 'A2' else 44, oy + 10)): f[y][x] = ch.PAL['r']
    return f

def save_png(path, grid, scale=4, bg='#E7E1D6'):
    """grid: rows of '#rrggbb' or None (shows bg)."""
    import struct, zlib
    alpha = bg is None                         # bg None: transparent background (RGBA), for the app's sheets
    def rgb(c):
        if alpha: return bytes(int(c[i:i + 2], 16) for i in (1, 3, 5)) + b'\xff' if c else b'\0\0\0\0'
        return bytes(int((c or bg)[i:i + 2], 16) for i in (1, 3, 5))
    rows = [b''.join(rgb(c) * scale for c in row) for row in grid]
    raw = b''.join(b'\x00' + r for r in rows for _ in range(scale))
    def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    w, h = len(grid[0]) * scale, len(grid) * scale
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6 if alpha else 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))

def frame(cat, pose):
    if pose in CARRY or pose in CARRY2: return carry(cat, pose)
    pal = CATS[cat]['pal']
    return [[None if ch == '.' else pal[ch] for ch in line] for line in regions(build(pose), cat)]

def sheet(poses, cats=CATS, gap=0):
    """One row per cat, a pose per column."""
    out = []
    for cat in cats:
        fs = [frame(cat, p) for p in poses]
        for y in range(H): out.append(sum(([*f[y], *[None] * gap] for f in fs), []))
    return out

if __name__ == '__main__':
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    os.makedirs(f'{root}/build', exist_ok=True)
    rows = {cat: {pose: regions(build(pose), cat) for pose in POSES + NEW_POSES} for cat in CATS}
    json.dump(rows, open(f'{root}/build/cat_rows.json', 'w'))
    save_png(f'{root}/build/cats_preview.png', sheet(POSES))
    save_png(f'{root}/build/cats_new_poses.png', sheet(NEW_POSES, gap=2))
    for cat in CATS:   # the app's sheets: one row of 48x36 frames, transparent (copy to Sources/LittleCompanion/Resources/)
        save_png(f'{root}/build/{cat}.png', sheet(SHEET, cats=[cat]), scale=1, bg=None)
    print('wrote', f'{root}/build/cats_preview.png', f'{root}/build/cats_new_poses.png')
