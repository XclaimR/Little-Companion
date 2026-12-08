# The lizards' home (designs; not in the app yet): flat rock + heat lamp (on/off), half-log hide, potted plant,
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
    'b': '#4A2418', 'u': '#F2B39A', 'U': '#D9774F', 'S': '#B05A38', 'M': '#D9B98A', 'e': '#A8875A', 'T': '#1D1922',   # dish, worms, ink
}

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
    def outline(s, c, skip=''):
        g = [row[:] for row in s.g]
        for y in range(s.h):
            for x in range(s.w):
                if g[y][x] == '.' and any(0 <= x + dx < s.w and 0 <= y + dy < s.h and g[y + dy][x + dx] not in '.' + skip
                                          for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))): s.g[y][x] = c
    def rows(s): return [''.join(r) for r in s.g]

def rock(warm):
    c = Canvas(34, 10)
    c.ell(17, 6.5, 15.5, 4.2, 'R'); c.rect(2, 7, 31, 8, 'R')
    for x in range(34):          # flat sunny top, shaded lower face, a few cracks
        col = [y for y in range(10) if c.g[y][x] != '.']
        if not col: continue
        c.g[col[0]][x] = 'h' if warm and 6 < x < 28 else 'r'
        if len(col) > 1 and warm and 9 < x < 25: c.g[col[1]][x] = 'h'
        c.g[col[-1]][x] = 'm'
        if len(col) > 2 and x % 7 == 3: c.g[col[-2]][x] = 'm'
    c.outline('O')
    return c.rows()

def lamp(on):
    """A clamp lamp on a pole: the pole stands at the left, the arm reaches over the rock, the dome hangs from it."""
    c = Canvas(26, 44)
    c.rect(3, 4, 4, 42, 'n'); c.rect(3, 4, 3, 42, 'f')           # pole
    c.ell(4, 42.5, 4, 1.4, 'N')                                     # foot
    c.rect(5, 4, 17, 5, 'n'); c.rect(5, 4, 17, 4, 'f')              # arm
    c.rect(16, 6, 17, 8, 'N')                                       # neck
    c.ell(16.5, 13.5, 7, 5.5, 'n')                                  # dome
    c.rect(8, 14, 25, 20, '.')                                      # open underneath
    for x in range(26):
        col = [y for y in range(44) if c.g[y][x] == 'n' and 8 < y < 15]
        if col: c.g[col[0]][x] = 'f'
    c.ell(13.5, 10, 1.5, 1, 'F', keep='nf')                         # shine
    c.rect(10, 13, 23, 13, 'E' if on else 'N')                      # hot rim
    c.ell(16.5, 15, 2.5, 2.0, 'Y' if on else 'f')                   # bulb
    c.put(16, 14.5, 'W' if on else 'F'); c.put(17, 15, 'W' if on else 'f')
    c.outline('T')
    if on:                                                           # a few warm rays toward the rock
        for i, (x, y) in enumerate([(11, 20), (10, 22), (16.5, 21), (16.5, 23), (22, 20), (23, 22)]):
            c.put(x, y, 'Y' if i % 2 == 0 else 'y')
    return c.rows()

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

def plant():
    c = Canvas(26, 44)
    c.rect(7, 33, 18, 43, 'p'); c.rect(6, 31, 19, 33, 'Q'); c.rect(7, 34, 8, 42, 'Q'); c.rect(16, 34, 18, 43, 'q')
    c.rect(7, 31, 18, 31, 's')
    leaves = [((12, 31), (11, 18), (12, 4)), ((13, 31), (17, 20), (21, 10)), ((11, 31), (6, 21), (3, 13)),
              ((13, 31), (19, 26), (24, 22)), ((11, 31), (5, 27), (1, 25)), ((12, 31), (14, 20), (16, 7))]
    for i, (a, b, tip) in enumerate(leaves):
        pts = [a, b, tip]
        c.tube(pts, 0.6, 2.6 if i % 2 == 0 else 2.2, 'v' if i in (3, 4) else 'g')
        c.tube([b, tip], 1.6, 0.4, 'v' if i in (3, 4) else 'g')
        c.tube([a, b, tip], 0.4, 0.4, 'G')                                   # the leaf's middle vein, lit
    c.outline('P', skip='')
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

OBJECTS = {}   # name -> rows, laid out on the sheet below
def build():
    OBJECTS.clear()
    OBJECTS.update({'rock_warm': rock(True), 'rock': rock(False), 'lamp_on': lamp(True), 'lamp_off': lamp(False),
                    'log': log_hide(), 'plant': plant(), 'branch': branch(),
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
    """Lizards at home: Zest basking on the warm rock under the lit lamp; Rumble peeking from the log (with his bubble);
    Disco on the branch (wall view); Duchess asleep on the rock; Gremlin stalking a cricket."""
    import lizard_sheet as L
    W, Hh = 250, 60
    g = [[None] * W for _ in range(Hh)]
    for x in range(W): g[56][x] = '#7CC072'; g[57][x] = '#5FA05A'; g[58][x] = '#5FA05A'; g[59][x] = '#357544'   # grass
    o = build()
    stamp(g, hexed(o['lamp_on']), 4, 13)
    stamp(g, hexed(o['rock_warm']), 10, 47)
    stamp(g, L.frame('zest', 'side_bask'), 3, 47 - 41)
    stamp(g, hexed(o['log']), 64, 41)
    # Rumble peeking out of the log's open end: only his head and shoulders, sliding out of the hollow
    rum = L.frame('rumble', 'side_peek')
    rum = [[c if x >= 24 else None for x, c in enumerate(row)] for row in rum]   # the rest of him is inside
    flip = [list(reversed(row)) for row in rum]                                   # facing left, out of the open end
    stamp(g, flip, 64 - 21, 56 - 46)
    stamp(g, hexed(o['bubble']), 44, 22)
    stamp(g, hexed(o['plant']), 112, 13)
    stamp(g, hexed(o['dish']), 140, 50)
    stamp(g, L.frame('gremlin', 'side_stalk'), 158, 56 - 46)
    stamp(g, hexed(o['cricket0']), 214, 49)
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
    width = max(len(g[0]), 250, 175)
    def pad(rows): return [r + [None] * (width - len(r)) for r in rows]
    sheet = pad(g) + [[None] * width] * 4 + pad(scene) + [[None] * width] * 4 + pad([w + [None] * 5 + gl for w, gl in zip(wall, glass)])
    save_png(f'{root}/build/lizard_home_contact.png', sheet, scale=4)
    print('wrote', f'{root}/build/lizard_home.png', f'{root}/build/lizard_home_contact.png')
