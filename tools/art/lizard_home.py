# The lizards' home (designs; not in the app yet): big wild rock with a crevice (warm/cool), a basking lamp clipped under
# a tall driftwood perch (on/off), half-log hide, cork-bark tube, bromeliad,
# wall branch, water droplets, cricket (2 frames), moth (2 frames), mealworm dish, Rumble's "to-KAY!" bubble.
# Every colour is one the Pixelwright palette already has (kennel, plant, bowls, cat home).
# python3 lizard_home.py tools/art -> build/lizard_home.png (the objects on one transparent sheet, 1x)
#                                   + build/lizard_home_contact.png (4x, with mock-ups of a lizard on the rock, in the hide, on the branch)
import math, os, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0] or '.')
from cat_sheet import save_png, hsh

PAL = {
    'O': '#3B2A20', 'R': '#B3A188', 'r': '#D3C4AC', 'h': '#EBD2A6', 'm': '#8A7A68',            # rock (warm top: h)
    'N': '#3A4258', 'n': '#7E8AA6', 'f': '#B8C4D8', 'F': '#F4F7FF', 'Y': '#F2C14E', 'y': '#C99A2E', 'W': '#FFFFFF', 'E': '#E0893C',  # lamp
    'K': '#3B2418', 'w': '#C98F5A', 'd': '#A8703F', 'L': '#DDA874', 'D': '#2A1810', 'i': '#6E4A2A', 'g': '#5FA05A',  # log / branch
    'P': '#2F4A2A', 'G': '#7CC072', 'v': '#357544', 'p': '#C46A43', 'q': '#A1532F', 'Q': '#DB8558', 's': '#4A2E18', 'a': '#A8743F',
    'B': '#56709F', 'c': '#7FC4EE', 'C': '#E3F5FF',                                                    # water
    'x': '#2E170C', 'j': '#8E4D2B', 'k': '#6B3720', 'J': '#B26A3F',                                   # cricket
    'z': '#6B5A44', 't': '#E2CDB0',                                                                  # moth body, wing light
    '1': '#6B5A44', '2': '#C9B48E',                                                                  # rock dark stone, lichen
    '3': '#24222A', '4': '#33303A', '5': '#4C4856',                                                  # basking dome (black enamel)
    '7': '#D6C7AE', '8': '#C9B48E',                                                                  # driftwood (and e, m)
    '9': '#D24B4B', '@': '#E05A4F',                                                                  # bromeliad bloom
    'b': '#4A2418', 'u': '#F2B39A', 'U': '#D9774F', 'S': '#B05A38', 'M': '#D9B98A', 'e': '#A8875A', 'T': '#1D1922',   # dish, worms, ink
}

def inpoly(x, y, pts):
    c = False
    for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
        if (y0 > y) != (y1 > y) and x < (x1 - x0) * (y - y0) / (y1 - y0) + x0: c = not c
    return c

class Canvas:
    def __init__(s, w, h): s.w, s.h = w, h; s.g = [['.'] * w for _ in range(h)]
    def put(s, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < s.w and 0 <= y < s.h: s.g[y][x] = c
    def ell(s, cx, cy, rx, ry, c, keep=None):
        for y in range(s.h):
            for x in range(s.w):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1 and (keep is None or s.g[y][x] in keep): s.g[y][x] = c
    def rect(s, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1): s.put(x, y, c)
    def tube(s, pts, r0, r1, c):
        segs = list(zip(pts, pts[1:])); total = sum(math.dist(a, b) for a, b in segs) or 1; done = 0
        for (x0, y0), (x1, y1) in segs:
            L = math.dist((x0, y0), (x1, y1)); n = int(L * 4) + 1
            for i in range(n + 1):
                t = i / n; cx, cy = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t; r = r0 + (r1 - r0) * (done + L * t) / total
                for y in range(int(cy - r) - 1, int(cy + r) + 2):
                    for x in range(int(cx - r) - 1, int(cx + r) + 2):
                        if (x - cx) ** 2 + (y - cy) ** 2 <= r * r: s.put(x, y, c)
            done += L
    def poly(s, pts, c, keep=None):
        for y in range(s.h):
            for x in range(s.w):
                if inpoly(x + .5, y + .5, pts) and (keep is None or s.g[y][x] in keep): s.g[y][x] = c
    def outline(s, c, skip=''):
        g = [row[:] for row in s.g]
        for y in range(s.h):
            for x in range(s.w):
                if g[y][x] == '.' and any(0 <= x + dx < s.w and 0 <= y + dy < s.h and g[y + dy][x + dx] not in '.' + skip
                                          for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))): s.g[y][x] = c
    def rows(s): return [''.join(r) for r in s.g]

def log_hide():
    """A half log lying on the grass; the open end faces left, dark inside, so a lizard can sleep in it or peek out."""
    c = Canvas(34, 16)
    c.ell(17, 15, 16, 13, 'w'); c.rect(0, 15, 33, 15, '.')
    c.ell(5.5, 15, 5.2, 9.5, 'D')                                     # the hollow at the open end
    for y in range(16):
        for x in range(34):
            if c.g[y][x] == 'w':
                if y < 5 or (x > 28 and y < 12): c.g[y][x] = 'L' if hsh(x, y) % 3 else 'w'
                elif hsh(x // 3, y) % 5 == 0: c.g[y][x] = 'd'        # bark grooves
                elif x > 24 and y > 10: c.g[y][x] = 'd'
    c.ell(5.5, 15, 5.2, 9.5, 'D', keep='Ddw')
    c.ell(5.5, 15, 6.4, 10.6, 'i', keep='wLd')                         # the cut rim
    for x, y in ((20, 3), (21, 3), (22, 3), (21, 2), (27, 5), (28, 5)): c.put(x, y, 'g')   # moss
    c.outline('K')
    return c.rows()

def branch():
    """A branch leaning on the wallpaper, seen flat on: thick at the foot, a fork and a small leaf near the top."""
    c = Canvas(40, 44)
    c.tube([(4, 43), (14, 30), (22, 20), (33, 6)], 2.8, 1.3, 'i')
    c.tube([(18, 25), (12, 15), (9, 9)], 1.5, 0.8, 'i')
    c.tube([(26, 15), (34, 16)], 1.0, 0.6, 'i')
    for y in range(44):
        for x in range(40):
            if c.g[y][x] == 'i':
                if c.g[y - 1][x] == '.' or (x > 0 and c.g[y][x - 1] == '.'): c.g[y][x] = 'a'
                elif y + 1 < 44 and (c.g[y + 1][x] == '.' or (x + 1 < 40 and c.g[y][x + 1] == '.')): c.g[y][x] = 's'
                elif hsh(x, y) % 6 == 0: c.g[y][x] = 's'
    c.ell(36, 14, 2.5, 1.5, 'g'); c.put(36, 14, 'G'); c.put(35, 14, 'G')
    c.ell(8, 7.5, 1.4, 2.4, 'g'); c.put(8, 7, 'G')
    c.outline('K')
    return c.rows()

DROPS = [
    ['.BB.', 'BCcB', 'BccB', '.BB.'],
    ['..B..', '.BCB.', 'BCccB', 'BcccB', '.BBB.'],
    ['..B..', '.BcB.', '.BCB.', 'BCccB', 'BcccB', 'BcccB', '.BBB.'],
]
CRICKET = [   # standing, then mid-hop (legs kicked out)
    ['.x.....x....', '..x...x.....', '...xxxxxx...', '..xkjjJJjx..', '.xkjjjjjjjx.', '..xxkxxkxx..', '.x..x..x.x..'],
    ['x......x....', '.x....x.....', '..xxxxxx....', '.xkjjJJjxx..', 'xkjjjjjjjkx.', '.xxxxxxxx.kx', '..........xx'],
]
MOTH = [  # (wing edges R are drawn darker below)      # wings open (resting on the wall), wings up (fluttering off)
    ['.x.......x.', '..x.....x..', '.OOO.z.OOO.', 'OrrrOzOrrrO', 'OrmrrzrrmrO', 'ORrrrzrrrRO', '.ORRtztRRO.', '..OOOzOOO..', '.....O.....'],
    ['..x.....x..', '...x...x...', '....OzO....', '...OrzrO...', '..OrmzmrO..', '..ORrzrRO..', '...OOzOO...', '.....O.....', '...........'],
]
DISH = ['...ee....ee.....', '..eMMe..eMMe.ee.', '.beMeMbbeMMebMMb', 'bMMeMMMMeMMMeMMb', 'buuuuuuuuuuuuuub', '.bUUUUUUUUUUUUb.', '..bSSSSSSSSSSb..', '...bbbbbbbbbb...']   # mealworm curls over the rim
FONT = {   # 3x5
    't': ['.T.', 'TTT', '.T.', '.T.', '.TT'], 'o': ['...', 'TTT', 'T.T', 'T.T', 'TTT'], '-': ['...', '...', 'TTT', '...', '...'],
    'K': ['T.T', 'TT.', 'T..', 'TT.', 'T.T'], 'A': ['.T.', 'T.T', 'TTT', 'T.T', 'T.T'], 'Y': ['T.T', 'T.T', '.T.', '.T.', '.T.'],
    '!': ['T', 'T', 'T', '.', 'T'],
}
def bubble():
    text = 'to-KAY!'
    glyphs = [FONT[ch] for ch in text]
    tw = sum(len(g[0]) + 1 for g in glyphs) - 1
    c = Canvas(tw + 8, 14)
    c.rect(1, 1, tw + 6, 9, 'W'); c.put(1, 1, '.'); c.put(tw + 6, 1, '.'); c.put(1, 9, '.'); c.put(tw + 6, 9, '.')
    c.rect(5, 10, 7, 10, 'W'); c.rect(4, 11, 5, 11, 'W'); c.put(3, 12, 'W')     # the tail, pointing down-left at the lizard
    x = 4
    for gl in glyphs:
        for dy, row in enumerate(gl):
            for dx, ch in enumerate(row):
                if ch == 'T': c.put(x + dx, 3 + dy, 'T')
        x += len(gl[0]) + 1
    c.outline('T', skip='T')
    return c.rows()

def wild_rock(warm):
    """A big wild rock, side-on: a broad flat slab to bask on, resting on two stones, with a dark crevice under it
    where a lizard can sleep or peek out. Faceted faces, cracks, lichen and moss."""
    c = Canvas(72, 28)
    c.poly([(17, 27), (18, 21), (46, 21), (44, 27)], 'D')                                         # the crevice under the slab
    c.poly([(1, 27), (3, 22), (9, 20), (16, 20), (20, 23), (21, 27)], 'R')                         # left stone
    c.poly([(41, 27), (43, 22), (50, 20), (60, 20), (67, 23), (70, 27)], 'm')                      # right stone, in shade
    slab = [(0, 16), (3, 11), (9, 9), (14, 9), (17, 7), (30, 7), (36, 5), (47, 6), (55, 7), (61, 9), (68, 12), (70, 16),
            (67, 19), (60, 21), (48, 22), (30, 22), (16, 22), (6, 20), (1, 19)]
    c.poly(slab, 'R')
    c.poly([(3, 11), (9, 9), (14, 9), (17, 7), (30, 7), (36, 5), (47, 6), (55, 7), (61, 9), (68, 12), (58, 13), (40, 13), (24, 13.5), (8, 13)],
           'h' if warm else 'r')                                                                  # the flat sunny top
    c.poly([(48, 13), (58, 13), (68, 12), (70, 16), (67, 19), (60, 21), (48, 22), (52, 17)], 'm', keep='R')   # the slab's shaded end
    for y in range(28):
        for x in range(72):
            k = c.g[y][x]
            if k in 'Rm' and hsh(x, y) % 9 == 0: c.g[y][x] = 'm' if k == 'R' else '1'           # grain
            if k in 'Rm' and y > 25: c.g[y][x] = '1' if k == 'm' else 'm'                        # contact shadow
            if k == 'R' and 19 <= y <= 22 and c.g[min(y + 1, 27)][x] in 'D.': c.g[y][x] = 'm'     # the slab's underside
    for pts in (((14, 14), (15, 16), (14, 18)), ((33, 14), (34, 16), (36, 17), (36, 19)), ((52, 15), (51, 17)), ((8, 23), (9, 25)), ((56, 22), (55, 24))):
        for x, y in pts: c.put(x, y, '1')                                                         # cracks
    for x, y in ((6, 16), (7, 16), (24, 17), (25, 17), (25, 18), (44, 16), (62, 15), (63, 15), (4, 23)): c.put(x, y, '2')   # lichen
    for x, y in ((2, 25), (3, 24), (4, 24), (2, 26), (64, 23), (65, 24), (66, 25), (20, 24), (19, 25)): c.put(x, y, 'g')   # moss
    c.put(3, 23, 'G'); c.put(65, 23, 'G')
    c.outline('O')
    return c.rows()

LAMP_HANG = (10, 1)   # where the clamp grips a branch (the lamp's own pixels)
def basking_lamp(on):
    """A reptile basking lamp: a deep black dome with vent slots, clipped by a spring clamp under a branch,
    an amber basking bulb in its mouth and a cable looping off. Warm rays fall from it when it's on."""
    c = Canvas(22, 30)
    c.rect(7, 0, 13, 1, '4'); c.rect(9, 2, 11, 4, '3'); c.put(14, 1, 'n'); c.put(15, 2, 'n')    # clamp jaws + spring lever
    c.rect(9, 5, 11, 6, '5')                                                                      # socket neck
    c.poly([(8, 7), (13, 7), (18, 12), (20, 17), (1, 17), (3, 12)], '4')                          # the bell
    for y in range(7, 18):
        for x in range(22):
            if c.g[y][x] == '4':
                if c.g[y][x - 1] == '.' or (x > 0 and c.g[y - 1][x] == '.'): c.g[y][x] = '5'      # lit left rim
                elif x + 1 < 22 and c.g[y][x + 1] == '.': c.g[y][x] = '3'
    for x in range(6, 16, 3): c.put(x, 11, '3'); c.put(x + 1, 11, '3')                           # vent slots
    c.put(5, 9, 'f'); c.put(4, 10, 'f')                                                          # a glint
    c.rect(1, 17, 20, 17, 'f')                                                                    # the rim
    c.ell(10.5, 18.5, 3.2, 2.4, 'Y' if on else 'f')                                              # bulb
    c.put(10, 18, 'W' if on else 'F'); c.put(11, 18, 'W' if on else 'f')
    if not on: c.put(10, 19, 'n')
    c.tube([(13, 1), (17, 3), (20, 2), (21, 0)], .5, .5, 'T')                                    # cable
    c.outline('T')
    if on:
        for i, (x, y) in enumerate([(5, 23), (4, 26), (10, 23), (10, 26), (16, 23), (17, 26), (7, 28), (14, 28)]):
            c.put(x, y, 'Y' if i % 3 else 'E')
    return c.rows()

PERCH_TOP = (36, 64, 12)   # the lounging limb: flat from x 36 to 64, toes stand on row 12
PERCH_LAMP = (56, 15)      # under the limb: where the lamp's clamp grips
def driftwood():
    """A weathered driftwood perch standing in the grass: the trunk leans up and forks; one arm runs out long and level
    up high, for lounging (and the lamp clips under it); the other rises to a twiggy tip. Roots splay on the ground."""
    c = Canvas(70, 72)
    c.tube([(10, 71), (12, 58), (17, 46), (22, 35)], 3.8, 2.8, '8')                             # trunk
    c.tube([(22, 35), (28, 24), (36, 15.5)], 2.8, 2.2, '8')                                       # arm rising
    c.tube([(36, 15.5), (50, 14.5), (64, 15)], 2.2, 1.6, '8')                                     # the long level limb
    c.tube([(64, 15), (67, 11)], 1.2, .7, '8')                                                    # its tip
    c.tube([(21, 37), (13, 25), (9, 12), (10, 4)], 2.2, 1.0, '8')                                 # the other fork
    c.tube([(12, 22), (17, 15)], 1.0, .6, '8'); c.tube([(9, 12), (5, 7)], .9, .5, '8')            # twigs
    c.tube([(10, 70), (2, 71)], 1.6, 1.2, '8'); c.tube([(11, 70), (21, 71)], 1.6, 1.1, '8')      # roots
    for y in range(72):
        for x in range(70):
            if c.g[y][x] == '8':
                up = c.g[y - 1][x] if y else '.'; lf = c.g[y][x - 1] if x else '.'
                rt = c.g[y][x + 1] if x + 1 < 70 else '.'; dn = c.g[y + 1][x] if y + 1 < 72 else '.'
                if up == '.' or lf == '.': c.g[y][x] = '7'
                elif rt == '.' or dn == '.': c.g[y][x] = 'm'
                elif hsh(x // 3, y) % 5 == 0: c.g[y][x] = 'e'                                     # weathered grain
    for x, y in ((14, 52), (15, 53), (25, 30), (11, 20), (48, 15)): c.put(x, y, '1')             # knots
    c.outline('O')
    return c.rows()

def cork_tube():
    """A hollow cork-bark tube leaning up at an angle: rough ridged bark, the open top end dark inside, for a gecko to sleep in off the ground."""
    c = Canvas(30, 40)
    a, b = (8, 37), (21, 8); r = 5.6
    ax, ay = b[0] - a[0], b[1] - a[1]; L = math.hypot(ax, ay); ux, uy = ax / L, ay / L
    for y in range(40):
        for x in range(30):
            t = ((x - a[0]) * ux + (y - a[1]) * uy); p = (x - a[0]) * -uy + (y - a[1]) * ux
            if -1 <= t <= L and abs(p) <= r:
                k = 'j'
                if p < -r + 1.6: k = 'J'                                                            # lit side
                elif p > r - 1.8: k = 'k'
                if hsh(int(t // 2), int(p + 9)) % 4 == 0: k = 'i' if k != 'J' else 'j'            # ridges
                c.g[y][x] = k
    c.ell(b[0] + .3, b[1], 4.6, 3.2, 'J'); c.ell(b[0] + .3, b[1] + .2, 3.2, 2.0, 'D')             # the open end
    c.outline('x')
    return c.rows()

def bromeliad():
    """A bromeliad growing straight out of the grass: a rosette of strap leaves round a water cup, a red bloom spike in the middle."""
    c = Canvas(46, 40)
    c.tube([(23, 31), (23, 20)], 1.0, 1.0, 'v')                                                   # bloom stalk
    c.ell(23, 17, 3.2, 4.2, '9')                                                                  # the bloom: a cone of red bracts
    for x, y in ((21, 15), (22, 18), (24, 14), (25, 17), (23, 20)): c.put(x, y, '@')
    c.put(23, 12, '@')
    leaves = [((22, 39), (8, 30), (1, 34)), ((24, 39), (38, 30), (45, 34)), ((21, 39), (11, 24), (5, 18)),
              ((25, 39), (35, 24), (41, 17)), ((22, 39), (17, 22), (14, 12)), ((24, 39), (29, 22), (32, 11)),
              ((22, 39), (13, 33), (7, 28)), ((24, 39), (33, 33), (39, 27))]
    for i, (p0, p1, p2) in enumerate(leaves):
        col = 'v' if i < 2 or i > 5 else 'g'
        c.tube([p0, p1, p2], 2.4, .5, col)
        c.tube([p0, p1, p2], .4, .3, 'G' if col == 'g' else 'g')                                 # the lit midrib
    c.ell(23, 31.5, 4.5, 1.4, 'c'); c.put(21, 31, 'C'); c.put(22, 31, 'C')                       # the water cup
    c.outline('P')
    return c.rows()

OBJECTS = {}   # name -> rows, laid out on the sheet below
def build():
    OBJECTS.clear()
    OBJECTS.update({'rock_warm': wild_rock(True), 'rock': wild_rock(False), 'lamp_on': basking_lamp(True), 'lamp_off': basking_lamp(False),
                    'perch': driftwood(), 'log': log_hide(), 'cork': cork_tube(), 'bromeliad': bromeliad(), 'branch': branch(),
                    'drop_s': DROPS[0], 'drop_m': DROPS[1], 'drop_l': DROPS[2], 'cricket0': CRICKET[0], 'cricket1': CRICKET[1],
                    'moth0': [r.replace('R', 'm') for r in MOTH[0]], 'moth1': [r.replace('R', 'm') for r in MOTH[1]], 'dish': DISH, 'bubble': bubble()})
    return OBJECTS

def layout(objs, gap=3):
    """Left to right on one strip, bottoms aligned (objects stand on the grass). Returns (grid, {name: (x, y, w, h)})."""
    hgt = max(len(r) for r in objs.values()); x = 0; place = {}
    for n, r in objs.items(): place[n] = (x, hgt - len(r), len(r[0]), len(r)); x += len(r[0]) + gap
    g = [[None] * (x - gap) for _ in range(hgt)]
    for n, r in objs.items():
        ox, oy, _, _ = place[n]
        for y, row in enumerate(r):
            for xx, ch in enumerate(row):
                if ch != '.': g[oy + y][ox + xx] = PAL[ch]
    return g, place

def stamp(g, rows_hex, ox, oy):
    for y, row in enumerate(rows_hex):
        for x, c in enumerate(row):
            if c and 0 <= oy + y < len(g) and 0 <= ox + x < len(g[0]): g[oy + y][ox + x] = c

def hexed(rows): return [[None if ch == '.' else PAL[ch] for ch in r] for r in rows]

def mockups():
    """The home on the grass: the driftwood perch with Zest lounging on its high limb, the basking lamp clipped under it,
    warming the big rock where Duchess basks; Rumble peeks from the rock's crevice with his bubble; Gremlin asleep in the
    cork tube is just his tail tip; Disco in the bromeliad; the log, dish and a cricket."""
    import lizard_sheet as L
    W, Hh = 300, 96
    g = [[None] * W for _ in range(Hh)]
    GY = 92
    for x in range(W): g[GY][x] = '#7CC072'; g[GY + 1][x] = '#5FA05A'; g[GY + 2][x] = '#5FA05A'; g[GY + 3][x] = '#357544'
    o = build()
    px, py = 2, GY - 71
    stamp(g, hexed(o['perch']), px, py)
    stamp(g, hexed(o['lamp_on']), px + PERCH_LAMP[0] - LAMP_HANG[0], py + PERCH_LAMP[1] - LAMP_HANG[1])
    stamp(g, L.frame('zest', 'side_bask'), px + PERCH_TOP[0] - 12, py + PERCH_TOP[2] - 46)   # lounging on the high limb
    rx = px + 26
    stamp(g, hexed(o['rock_warm']), rx, GY - 27)
    stamp(g, L.frame('duchess', 'side_bask'), rx + 10, GY - 27 + 7 - 46)                         # on the warm top
    rum = [[c if x >= 26 else None for x, c in enumerate(row)] for row in L.frame('rumble', 'side_peek')]
    stamp(g, rum, rx + 18 - 26 + 2, GY - 46)                                                    # his head out of the crevice
    stamp(g, hexed(o['bubble']), rx + 46, GY - 52)
    stamp(g, hexed(o['cork']), 126, GY - 39)
    stamp(g, hexed(o['bromeliad']), 156, GY - 39)
    stamp(g, L.frame('disco', 'side_stand'), 160, GY - 39 + 20 - 45)                             # perched on a leaf
    stamp(g, hexed(o['log']), 200, GY - 15)
    stamp(g, hexed(o['dish']), 240, GY - 7)
    stamp(g, L.frame('gremlin', 'side_stalk'), 236, GY - 46)
    stamp(g, hexed(o['cricket0']), 286, GY - 7)
    return g

if __name__ == '__main__':
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    os.makedirs(f'{root}/build', exist_ok=True)
    g, place = layout(build())
    save_png(f'{root}/build/lizard_home.png', g, scale=1, bg=None)
    import json; json.dump(place, open(f'{root}/build/lizard_home.json', 'w'))
    # the contact sheet: the objects, then a scene, and the branch + droplets with Disco on the wall
    import lizard_sheet as L
    wall = [['#E9E2D4'] * 110 for _ in range(50)]
    stamp(wall, hexed(OBJECTS['branch']), 4, 4)
    stamp(wall, L.frame('disco', 'back_walk1'), 22, 0)
    stamp(wall, hexed(OBJECTS['moth0']), 62, 8)
    for i, d in enumerate(('drop_l', 'drop_m', 'drop_s')): stamp(wall, hexed(OBJECTS[d]), 80 + i * 8, 20 + i * 6)
    glass = [['#C4E6F8'] * 60 for _ in range(50)]
    stamp(glass, L.frame('duchess', 'belly_tongue'), 6, 2)
    stamp(glass, hexed(OBJECTS['drop_m']), 27, 0)
    scene = mockups()
    width = max(len(g[0]), 300, 175)
    def pad(rows): return [r + [None] * (width - len(r)) for r in rows]
    sheet = pad(g) + [[None] * width] * 4 + pad(scene) + [[None] * width] * 4 + pad([w + [None] * 5 + gl for w, gl in zip(wall, glass)])
    save_png(f'{root}/build/lizard_home_contact.png', sheet, scale=4)
    print('wrote', f'{root}/build/lizard_home.png', f'{root}/build/lizard_home_contact.png')
