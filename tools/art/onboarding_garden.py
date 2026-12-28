# The onboarding garden (docs/onboarding-design.md, step 1): a 320x192 px scene (480x288 pt at 1.5 pt per pixel), by day and at dusk.
# python3 onboarding_garden.py tools/art -> build/onboarding_day.png, build/onboarding_dusk.png (the empty scenes, 1x)
#                                          + onboarding-garden.png (4 looks at 2x, with pets on their spots)
# Every colour is one the Pixelwright palette already has. The scene is drawn in material letters, coloured by DAY or DUSK.
# The rock, ball and lantern are the app's own objects; the pets are the app's own frames.
import json, os, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0] or '.')
from cat_sheet import save_png, hsh
from lizard_home import Canvas, PAL as LIZ, wild_rock
from pixel_font import GLYPHS, width
from readme_media import load, RES

W, H = 320, 192
HORIZON = 126
# Where each species waits: the x of its middle and the y of the surface it stands on.
SPOTS = {'cat': (103, 98), 'lizard': (46, 137), 'dog': (170, 158), 'bird': (222, 100), 'owl': (292, 92)}
BALL, LANTERN, ROCK = (204, 152), (146, 100), (10, 130)      # top-left corners

DAY = dict(
    a='#9FD3F0', c='#C4E6F8', d='#E3F5FF', w='#FFFFFF', W='#E3F5FF',        # sky, top to horizon; cloud, its underside
    h='#9FC2C2', H='#89B46C',                                                            # far hills, near hill
    g='#7CC072', G='#9AD86A', s='#5FA05A', S='#357544',                                  # grass: base, light, dark, deepest
    p='#D3C4AC', P='#F2E3C6', q='#B3A188', Q='#8A7A68', o='#3B2418',                     # weathered fence; outline
    t='#8A5A32', T='#A8743F', u='#6B3720',                                               # bark
    l='#5FA05A', L='#7CC072', m='#357544', O='#2F4A2A',                                  # leaves; their outline
    f='#F2E3C6', F='#F2C14E', r='#E07A9A', R='#F2A7B5',                                  # flowers
    z='#5FA05A')                                                                         # contact shadows on the grass
DUSK = dict(
    a='#3A4258', b='#5C4E85', e='#6E5E9E', c='#8C7BB8', d='#E8A0A8', w='#B7A9DA', W='#8C7BB8',
    h='#6E5E9E', H='#3A4258',
    g='#357544', G='#3B8F5A', s='#2F4A2A', S='#18381C',
    p='#6B5A44', P='#8A7A68', q='#5A4A42', Q='#3E3530', o='#1D1922',
    t='#5A3420', T='#7A4E2A', u='#3E1E10',
    l='#2F4A2A', L='#357544', m='#18381C', O='#1D1922',
    f='#D8CDBF', F='#C99A2E', r='#B85A7A', R='#C97D88',
    z='#18381C')
# what the lantern's light does to the materials near it
LIT = dict(g='#5FA05A', G='#7CC072', s='#357544', p='#EBD2A6', P='#F2DCA0', q='#C9945A', Q='#A8743F')

def fence(c):
    """Weathered pickets with a broad flat top board a cat can walk along."""
    for x in range(-2, 138, 13):
        c.rect(x, 104, x + 7, 140, 'p'); c.rect(x, 104, x, 140, 'P'); c.rect(x + 7, 104, x + 7, 140, 'q')
        if x % 2: c.rect(x + 3, 120, x + 3, 126, 'q')                      # grain
    for y in (108, 130):                                                    # two rails, behind the light of the pickets
        c.rect(0, y, 145, y + 3, 'p'); c.rect(0, y, 145, y, 'P'); c.rect(0, y + 3, 145, y + 3, 'q')
    c.rect(0, 98, 145, 103, 'p'); c.rect(0, 98, 145, 98, 'P'); c.rect(0, 102, 145, 103, 'q')      # the top board
    for x in (38, 90, 131): c.rect(x, 99, x, 103, 'q')                      # joints
    c.rect(139, 92, 147, 143, 'p'); c.rect(139, 92, 140, 143, 'P'); c.rect(146, 92, 147, 143, 'q')   # the end post
    c.rect(137, 89, 149, 91, 'p'); c.rect(137, 89, 149, 89, 'P')
    c.outline('o')

def tree(c):
    """An apple-tree sort of tree leaning in at the right: its crown runs off the top, two level branches wait below it."""
    c.tube([(258, 158), (257, 120), (260, 80), (257, 20)], 9, 6.5, 't')
    for y in range(146, 162):                                                                       # the foot spreads into roots, like the owls' oak
        e = round(((y - 146) / 15) ** 2.2 * 8); c.rect(249 - e, y, 266 + e, y, 't')
    c.tube([(258, 118), (246, 108), (236, 102.5), (204, 102.5)], 4, 2, 't')                         # left branch (the bird's)
    c.tube([(260, 106), (270, 98), (278, 94.5), (311, 94.5)], 4, 2, 't')                            # right branch (the owl's)
    c.rect(206, 101, 238, 104, 't'); c.rect(277, 93, 309, 96, 't')                                  # level where they perch
    g = [r[:] for r in c.g]
    at = lambda x, y: g[y][x] if 0 <= x < c.w and 0 <= y < c.h else '.'
    for y in range(c.h):
        for x in range(c.w):
            if g[y][x] != 't': continue
            if at(x, y - 1) == '.' or at(x - 1, y) == '.' or at(x - 2, y) == '.' and y < 150: c.g[y][x] = 'T'
            elif at(x, y + 1) == '.' or at(x + 1, y) == '.' or at(x + 2, y) == '.' and y > 40: c.g[y][x] = 'u'
            elif hsh(x // 2, y // 6) % 7 == 0: c.g[y][x] = 'u'                                      # long marks in the bark
    c.outline('o')
    c.rect(230, 160, 290, 175, '.')                                                                 # it goes into the lawn along one level line
    leaves = Canvas(c.w, c.h)
    CLUMPS = [(214, 30, 17, 10), (300, 34, 24, 13), (232, 16, 26, 17), (286, 14, 34, 20), (258, 32, 24, 14), (322, 24, 16, 16),
              (203, 105, 4.6, 2.7), (199, 102, 4.6, 2.7), (205, 100, 3.6, 2.6), (313, 97, 4.6, 2.7), (317, 93, 4.6, 2.7), (311, 91, 3.6, 2.6)]
    for x, y, rx, ry in CLUMPS: leaves.ell(x, y, rx, ry, 'm')
    for x, y, rx, ry in CLUMPS:                                                                     # each clump lit from the top left
        leaves.ell(x - 1, y - ry * .18, rx * .88, ry * .78, 'l')
        leaves.ell(x - rx * .22, y - ry * .42, rx * .55, ry * .36, 'L')
    for y in range(c.h):                                                                            # leafy edges: small bites, small sprigs
        for x in range(c.w):
            if leaves.g[y][x] == 'l' and hsh(x // 2, y // 2) % 13 == 0: leaves.g[y][x] = 'm'
            elif leaves.g[y][x] == 'm' and hsh(x // 2, y // 2) % 9 == 0: leaves.g[y][x] = 'l'
            elif leaves.g[y][x] == 'l' and hsh(x // 2 + 5, y // 2) % 15 == 0: leaves.g[y][x] = 'L'
    leaves.outline('O')
    over(c, leaves)

def over(c, top, dx=0, dy=0):
    for y, row in enumerate(top.g):
        for x, k in enumerate(row):
            if k != '.' and 0 <= y + dy < c.h and 0 <= x + dx < c.w: c.g[y + dy][x + dx] = k

def scenery(dusk, dog=170, ball=True):
    """Sky, hills, fence, tree and grass, in material letters."""
    c = Canvas(W, H)
    bands = ((0, 'a'), (24, 'b'), (50, 'e'), (72, 'c'), (94, 'd')) if dusk else ((0, 'a'), (52, 'c'), (92, 'd'))
    for y, k in bands: c.rect(0, y, W - 1, H - 1, k)
    for (_, a), (y, b) in zip(bands, bands[1:]):                                                     # long soft steps where the bands meet
        for x in range(W):
            if (x // 22) % 3 == 0: c.put(x, y, a)
            if (x // 17) % 4 == 1: c.put(x, y - 1, b)
    clouds = [(174, 74, .9)]                                                                        # one, clear of the words at the left
    for x, y, s in clouds:
        c.ell(x, y, 15 * s, 4 * s, 'w'); c.ell(x - 4 * s, y - 4 * s, 7 * s, 5 * s, 'w'); c.ell(x + 6 * s, y - 2 * s, 6 * s, 4 * s, 'w')
        c.rect(round(x - 14 * s), round(y + 3 * s), round(x + 14 * s), round(y + 4 * s), 'W')
    c.ell(196, 142, 92, 31.6, 'h'); c.ell(20, 140, 90, 25.6, 'h')
    c.ell(126, 146, 74, 23.6, 'H'); c.ell(300, 144, 84, 23.6, 'H')
    c.rect(0, HORIZON, W - 1, H - 1, 'g')
    for x in range(W):                                                                              # the far edge of the lawn, tufted
        if hsh(x // 2, 3) % 3 == 0: c.put(x, HORIZON - 1, 'g')
    for y0, k in ((HORIZON, 'G'), (HORIZON + 1, 'G')): c.rect(0, y0, W - 1, y0, k)
    fc = Canvas(W, H); fence(fc); over(c, fc)
    for x in range(0, 152):                                                                         # grass growing up in front of the pickets
        h = hsh(x // 2, 7) % 4
        c.rect(x, 140 - h, x, 144, 'g')
        if h > 1: c.put(x, 140 - h, 'G')
    tc = Canvas(W, H); tree(tc); over(c, tc)
    for x, h in ((237, 2), (239, 4), (241, 2), (252, 3), (254, 5), (256, 3), (270, 2), (272, 5), (274, 3), (277, 2)): c.rect(x, 160 - h, x, 160, 'g' if h < 4 else 'G')
    c.ell(46, 158, 39, 2.4, 'z')                                                                    # the rock's shadow
    if dog: c.ell(dog, 158, 21, 2.2, 'z')                                                           # the dog's, wherever it sits
    if ball: c.ell(208, 160, 6, 1.4, 'z')
    for x, y in ((94, 158), (214, 142), (296, 156), (228, 156), (20, 170), (180, 134), (44, 186), (306, 142), (152, 136)):
        for dx, h in ((0, 3), (2, 5), (4, 3)): c.rect(x + dx, y - h, x + dx, y, 's' if dx else 'G')  # tufts
    for x, y, a, b in ((92, 150, 'f', 'F'), (54, 168, 'R', 'r'), (290, 150, 'f', 'F'), (304, 160, 'R', 'r'), (232, 146, 'R', 'r'), (8, 174, 'f', 'F'), (32, 182, 'R', 'r')):
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)): c.put(x + dx, y + dy, a)
        c.put(x, y, b); c.put(x, y + 2, 's'); c.put(x, y + 3, 's')
    return c

# ---------------------------------------------------------------- pictures: grids of '#rrggbb' or None
def dim(hx):   # an object at dusk: cooler and darker, snapped to a colour the scene already has
    r, g, b = (int(hx[i:i + 2], 16) for i in (1, 3, 5)); r, g, b = r * .62 + 12, g * .58 + 12, b * .74 + 22
    return min(SCENE_COLOURS, key=lambda h: sum((int(h[i:i + 2], 16) - v) ** 2 for i, v in zip((1, 3, 5), (r, g, b))))
SCENE_COLOURS = sorted({*LIZ.values(), '#B23A33', '#6B3B48', '#7A3B4A', '#A33A3A'} - {'#7E8AA6', '#B8C4D8', '#56709F', '#7FC4EE', '#E3F5FF'})

_sheets = {}
def sheet(name):
    if name not in _sheets: _sheets[name] = load(RES + name + '.png')
    return _sheets[name]
def cut(name, x0, y0, w, h):
    _, _, s = sheet(name)
    return [['#%02X%02X%02X' % tuple(s[y][x * 4:x * 4 + 3]) if s[y][x * 4 + 3] > 127 else None for x in range(x0, x0 + w)] for y in range(y0, y0 + h)]
RECTS = json.load(open(RES + 'objects.json'))
def thing(name): return cut('objects', *RECTS[name])
SPECIES = {**dict.fromkeys(('ollie', 'biscuit', 'mochi', 'bean', 'pepper'), 'dog'), **dict.fromkeys(('mango', 'pearl', 'kiwi', 'sunny'), 'bird'),
           **dict.fromkeys(('moth', 'pip', 'hedwig', 'bramble'), 'owl'), **dict.fromkeys(('miso', 'inky', 'clover', 'earl'), 'cat'),
           **dict.fromkeys(('zest', 'rumble', 'gremlin', 'disco', 'duchess'), 'lizard')}
SIZE = {'dog': (48, 36), 'cat': (48, 36), 'bird': (32, 32), 'owl': (32, 32), 'lizard': (48, 48)}
FEET = {'dog': 34, 'cat': 34, 'bird': 31, 'owl': 31, 'lizard': 46}   # the art row that rests on the surface
def pet(name, i):
    w, h = SIZE[SPECIES[name]]; return cut(name, i * w, 0, w, h)
def flip(g): return [r[::-1] for r in g]

def paste(img, g, x, y):
    for j, row in enumerate(g):
        for i, k in enumerate(row):
            if k and 0 <= y + j < len(img) and 0 <= x + i < len(img[0]): img[y + j][x + i] = k
def stand(img, g, species, x, y): paste(img, g, x - len(g[0]) // 2, y - FEET[species])
def text(img, s, x, y, colour, scale=1):
    for ch in s:
        for i, bits in enumerate(GLYPHS[ch]):
            for j in range(9):
                if bits >> j & 1:
                    for a in range(scale):
                        for b in range(scale): img[y + j * scale + a][x + i * scale + b] = colour
        x += (len(GLYPHS[ch]) + 1) * scale
    return x

def firefly(n):
    """Three brightnesses: a spark, a glow, and out again."""
    return [[[None, '#C9DC4A', None], ['#C9DC4A', '#F4F7E6', '#C9DC4A'], [None, '#C9DC4A', None]],
            [[None, None, None], [None, '#F2DCA0', None], [None, None, None]],
            [[None, None, None], [None, '#9DB032', None], [None, None, None]]][n]
FIREFLIES = [(82, 116, 0), (190, 112, 0), (238, 134, 1), (122, 148, 0), (276, 142, 0), (62, 86, 1), (210, 70, 2), (174, 100, 1), (306, 126, 0), (24, 108, 2)]

def garden(dusk=False, dog=170, ball=True):
    """The empty scene, with its rock, ball and lantern."""
    c = scenery(dusk, dog, ball); pal = DUSK if dusk else DAY
    img = [[pal[k] for k in row] for row in c.g]
    if dusk:                                                                                        # lantern light: warm rings on the fence and the grass
        for y in range(H):
            for x in range(W):
                k, dx, dy = c.g[y][x], x - (LANTERN[0] + 4), y - (LANTERN[1] + 8)
                if k in LIT and (k in 'pPqQ' and dx * dx + dy * dy < 26 ** 2 or k in 'gGs' and (dx / 38) ** 2 + ((y - 148 + hsh(x // 2, 5) % 5) / 11) ** 2 < 1): img[y][x] = LIT[k]   # its edge broken by blades of grass
        for x, y in ((22, 14), (188, 40), (60, 50), (176, 10), (150, 54), (196, 58)): img[y][x] = '#F2EEE6'      # first stars
    tone = dim if dusk else (lambda h: h)
    rock = [[None if k == '.' else tone(LIZ[k]) for k in row] for row in wild_rock(not dusk)]
    paste(img, rock, *ROCK)
    if ball: paste(img, [[k and tone(k) for k in r] for r in thing('ball')], *BALL)
    lx, ly = LANTERN
    for x, y in ((lx + 1, ly - 4), (lx + 2, ly - 4), (lx + 3, ly - 4), (lx + 4, ly - 4), (lx + 4, ly - 3), (lx + 4, ly - 2), (lx + 4, ly - 1)): img[y][x] = pal['o']   # its hook
    paste(img, thing('lanternLit' if dusk else 'lantern'), lx, ly)
    return img

def fireflies(img, step=0):
    for x, y, n in FIREFLIES: paste(img, firefly((n + step) % 3), x - 1, y - 1)

IDLE = {'dog': 3, 'cat': 3, 'bird': 0, 'owl': 1, 'lizard': 0}
def with_pets(img, names, frames={}):
    for n in names:
        s = SPECIES[n]; g = frames.get(n) or pet(n, IDLE[s])
        stand(img, g, s, *SPOTS[s])

if __name__ == '__main__':
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    os.makedirs(root + '/build', exist_ok=True)
    looks = []
    for dusk, names in ((False, ('ollie', 'miso', 'mango', 'moth', 'zest')), (True, ('pepper', 'inky', 'sunny', 'bramble', 'gremlin')),
                        (False, ('mochi', 'clover', 'kiwi', 'hedwig', 'disco')), (True, ('bean', 'earl', 'pearl', 'pip', 'rumble'))):
        img = garden(dusk)
        save_png(f"{root}/build/onboarding_{'dusk' if dusk else 'day'}.png", img, scale=1)
        with_pets(img, names)
        if dusk: fireflies(img)
        looks.append(img)
    gap = [[None] * (2 * W + 8)] * 8
    save_png(root + '/onboarding-garden.png', [a + [None] * 8 + b for a, b in zip(*looks[:2])] + gap + [a + [None] * 8 + b for a, b in zip(*looks[2:])], scale=2)
