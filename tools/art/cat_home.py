# The cats' home objects: cat tree (its cubby front, the feather wand swinging), small dishes,
# toys (yarn ball + trail, feather wand, crinkle ball), the bug they hunt and a landing dust puff.
# python3 cat_home.py tools/art -> build/cat_tree_mock.png, cat_toys_mock.png, cat_windows_mock.png
import os, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0] or '.')
import cat_sheet as cs

PAL = {
    'o': '#3B2A20',                                                   # outline
    'c': '#7FA3A6', 'C': '#9FC2C2', 'v': '#5E7F84',                   # carpet: base, light, dark
    'h': '#2A1E1A', 'H': '#43312A',                                   # cubby hole, its rim
    's': '#D9B98A', 'S': '#EBD2A6', 'z': '#A8875A',                   # sisal rope
    'u': '#E8A0A8', 'U': '#C97D88',                                   # perch cushion
    'k': '#C9945A', 'K': '#DDB07A', 'q': '#A8743F', 'i': '#6E4A2A', 't': '#E8D2A0', 'O': '#4A2E18',   # cardboard
    'r': '#D9576A', 'R': '#F08A98', 'm': '#A83A4E', 'M': '#5A1E28',   # yarn
    'f': '#B8C4D8', 'F': '#F4F7FF', 'n': '#7E8AA6', 'N': '#3A4258', 'g': '#E8C24A',   # foil crinkle ball (+ gold)
    'w': '#C98F5A', 'W': '#8A5A32', 'l': '#F2E9D8',                   # wand stick, its dark side, string
    'b': '#4FA3C8', 'B': '#8FD0E8', 'd': '#2F6F9A', 'e': '#E0893C',   # feather
    'y': '#F2C14E', 'Y': '#C99A2E', 'x': '#2A2228',                   # butterfly wings, body
    'p': '#D3C4AC', 'P': '#B3A188', 'D': '#9E8E76',                   # dust and its edge
}

class Grid:
    def __init__(self, w, h): self.w, self.h, self.g = w, h, [[None] * w for _ in range(h)]
    def put(self, x, y, k):
        if 0 <= x < self.w and 0 <= y < self.h: self.g[y][x] = k
    def rect(self, x0, y0, x1, y1, k):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1): self.put(x, y, k)
    def ell(self, cx, cy, rx, ry, k, only=None):
        for y in range(self.h):
            for x in range(self.w):
                if ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2 <= 1 and (only is None or (self.g[y][x] or "") and self.g[y][x] in only): self.g[y][x] = k
    def path(self, pts, k):
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = max(abs(x1 - x0), abs(y1 - y0), 1)
            for i in range(n + 1): self.put(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), k)
    def outline(self, k='o', skip=()):
        add = [(x, y) for y in range(self.h) for x in range(self.w) if self.g[y][x] is None and any(
            0 <= x + dx < self.w and 0 <= y + dy < self.h and self.g[y + dy][x + dx] not in (None, *skip) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
        for x, y in add: self.g[y][x] = k
        return self
    def hexes(self, pal=PAL): return [[pal[k] if k else None for k in row] for row in self.g]

# --- cat tree: 64x104, cubby (bottom left), sisal post, top perch with a cushion, feather wand dangling ---
TREE_W, TREE_H = 64, 104
TREE = dict(floor=97, cubby_top=63, perch_top=12, hole=(19, 82, 8.5, 9))   # y of what a cat stands on; mirrored later in PetCore

def tree(wand=True):
    t = Grid(TREE_W, TREE_H)
    t.rect(1, 98, 62, 102, 'c'); t.rect(1, 98, 62, 98, 'C'); t.rect(1, 102, 62, 102, 'v')          # base board
    t.rect(43, 18, 52, 97, 's')                                                                     # the scratching post
    for y in range(18, 98):
        if y % 3 == 0: t.rect(43, y, 52, y, 'z')
        t.put(44, y, 'S'); t.put(52, y, 'z')
    t.rect(3, 66, 38, 97, 'c'); t.rect(36, 66, 38, 97, 'v'); t.rect(3, 66, 4, 97, 'C')              # cubby
    t.rect(1, 63, 40, 66, 'c'); t.rect(1, 63, 40, 63, 'C'); t.rect(1, 66, 40, 66, 'v')              # its roof (first stepping stone)
    hx, hy, rx, ry = TREE['hole']
    t.ell(hx, hy, rx + 1.2, ry + 1.2, 'H'); t.ell(hx, hy, rx, ry, 'h')
    t.rect(22, 18, 63, 22, 'c'); t.rect(22, 18, 63, 18, 'C'); t.rect(22, 22, 63, 22, 'v')           # top perch
    t.ell(43, 15.5, 19, 4.5, 'U'); t.ell(43, 14.5, 16, 2.6, 'u')                                    # cushion bowl
    if wand:                                                                                        # mock-ups only: the app hangs wandA-C here
        t.path([(26, 23), (26, 44)], 'l'); feather(t, 23, 44)
    return t.outline(skip=('l',))

WAND_AT = (26, 23)   # where the wand's string hangs from, in tree pixels (the wand sprite's top centre)

def cubby_front():
    """The cubby's face with the hole cut out, the same size as the tree: drawn over a cat inside so it shows only through the hole."""
    t, f = tree(False), Grid(TREE_W, TREE_H)
    for y in range(60, 99):
        for x in range(0, 42):
            k = t.g[y][x]
            if k and k != 'h' and not (x >= 42): f.g[y][x] = k
    return f

def wand_swing(dx):
    """The feather wand on its string, swung dx pixels (-2, 0, 2); 12 wide, the string hangs from (6, 0)."""
    g = Grid(12, 32)
    g.path([(6, 0), (6 + dx, 21)], 'l')
    feather(g, 6 + dx - 4, 20)
    return g.outline(skip=('l',))

def cat_bowl(kind):
    """A small cat dish (12x6): food full, half, empty, or water."""
    rows = {'full': '..kbkkbk....', 'half': '....kbk.....', 'empty': '............', 'water': '..wwwwwwww..'}[kind]
    g = Grid(12, 6)
    for x, k in enumerate(rows):
        if k != '.': g.put(x, 0, k)
    for x in range(12): g.put(x, 1, 'O')
    for x in range(1, 11): g.put(x, 2, 'R')
    for x in range(2, 10): g.put(x, 3, 'B')
    for x in range(3, 9): g.put(x, 4, 'S')
    g.put(0, 2, 'O'); g.put(11, 2, 'O'); g.put(1, 3, 'O'); g.put(10, 3, 'O'); g.put(2, 4, 'O'); g.put(9, 4, 'O')
    for x in range(3, 9): g.put(x, 5, 'O')
    return g, BOWL_KEYS['water' if kind == 'water' else 'food']

BOWL_KEYS = {'food': dict(k='foodBowl-k', b='foodBowl-b', O='foodBowl-o', R='foodBowl-R', B='foodBowl-B', S='foodBowl-S'),
             'water': dict(w='waterBowl-W', O='waterBowl-o', R='waterBowl-w', B='waterBowl-B', S='waterBowl-S')}

def token(k): return f"cat-home-{k.lower()}{'2' if k.isupper() else ''}"   # PAL letter -> palette.json / Pixelwright token

def grids():
    """For the objects atlas (kennel.py): the cat tree and its cubby front, the wand swinging, the toys, the butterfly,
    the landing puff and the small dishes. Letters map to tokens via KEYS."""
    g = {'catTree': tree(False), 'catCubbyFront': cubby_front(),
         'wandA': wand_swing(-2), 'wandB': wand_swing(0), 'wandC': wand_swing(2),
         'yarn': yarn(0), 'yarn1': yarn(1), 'yarn2': yarn(2), 'yarnTrail': yarn_trail(),
         'crinkle': crinkle(0), 'crinkle1': crinkle(1), 'butterflyA': bug(0), 'butterflyB': bug(1), 'dustA': dust(0), 'dustB': dust(1)}
    out = {k: v.g for k, v in g.items()}
    for kind in ('full', 'half', 'empty', 'water'):
        gr, keys = cat_bowl(kind); name = 'catWater' if kind == 'water' else 'catBowl' + ('' if kind == 'full' else kind.title())
        out[name] = gr.g; KEYS[name] = keys
    for k in g: KEYS[k] = {c: token(c) for c in PAL}
    return out

KEYS = {}

def feather(t, x, y):                    # a pom-pom with two feathers fanning out under it
    for dy, row in enumerate(['   ee   ', '  eYYe  ', '   ee   ', '  r  m  ', ' rR  Rm ', 'rR    Rm', 'rR    Rm', 'r      m']):   # two warm pink feathers fanning apart
        for dx, k in enumerate(row):
            if k != ' ': t.put(x + dx, y + 1 + dy, k)

def cubby_mask(x, y):
    hx, hy, rx, ry = TREE['hole']
    return ((x + .5 - hx) / rx) ** 2 + ((y + .5 - hy) / ry) ** 2 <= 1

def yarn(rot=0, n=10):                    # n: its size (8 for one held in a mouth)
    g = Grid(n, n)
    k = n / 10
    g.ell(n / 2, n / 2, 4.6 * k, 4.6 * k, 'r')
    g.ell(4 * k, 4 * k, 2.6 * k, 2.4 * k, 'R', only='r')
    g.ell(6.5 * k, 7 * k, 2.4 * k, 1.8 * k, 'm', only='r')
    for y in range(n):                                                  # wrapped strands as diagonal bands; rot turns them as it rolls
        for x in range(n):
            if g.g[y][x] in ('r', 'R') and (x + y + rot) % 3 == 0: g.put(x, y, 'm' if g.g[y][x] == 'r' else 'r')
    return g.outline('M')

def yarn_trail(n=28):
    import math
    g = Grid(n, 4)
    g.path([(x, 2 + round(1.2 * math.sin(x / 2.5))) for x in range(n)], 'r')   # one unbroken strand back to the ball
    return g

def crinkle(frame=0):
    g = Grid(9, 9)
    g.ell(4.5, 4.5, 3.8, 3.8, 'f')
    g.ell(5.2, 5.6, 2.6, 2.4, 'n', only='f')
    for x, y in ((3, 3), (5, 2), (2, 5), (6, 5)) if frame == 0 else ((4, 2), (2, 4), (6, 4), (4, 6)): g.put(x, y, 'F')
    g.put(5 if frame == 0 else 3, 4, 'g')
    return g.outline('N')

def wand():
    g = Grid(30, 22)
    g.path([(0, 21), (16, 3)], 'w'); g.path([(1, 21), (17, 3)], 'W')
    g.path([(17, 3), (21, 2), (25, 4), (26, 9)], 'l')
    feather(g, 23, 9)
    return g.outline(skip=('l',))

def bug(frame=0):
    g = Grid(9, 10)
    # a big fore wing and a smaller hind wing each side (a notch between), pale blue, antennae: a butterfly, not a bee
    wings = (['.x...x.', '..x.x..', 'BB.x.BB', 'BBBxBBB', 'BbBxBbB', '.b.x.b.', '.bbxbb.', '..b.b..'] if frame == 0 else
             ['.x...x.', '..x.x..', '..BxB..', '..BxB..', '..bxb..', '...x...', '..bxb..', '.......'])
    for y, row in enumerate(wings):
        for x, k in enumerate(row):
            if k != '.': g.put(x + 1, y + 1, k)
    return g.outline('d')

def dust(frame=0):
    g = Grid(20, 6)
    for cx, r in ((4, 2.2), (9, 2.8), (15, 2.2)) if frame == 0 else ((2, 1.6), (9, 2.0), (17, 1.6)):
        g.ell(cx + (0 if frame == 0 else (-1 if cx < 9 else 1)), 3.2, r + 1, r, 'p')
    g.ell(9, 4, 6, 1.4, 'P', only='p')
    edge = [(x, y) for y in range(g.h) for x in range(g.w) if g.g[y][x] is None and any(   # a soft edge below and at the sides (none on top)
        0 <= x + dx < g.w and 0 <= y + dy < g.h and g.g[y + dy][x + dx] in ('p', 'P') for dx, dy in ((1, 0), (-1, 0), (0, -1)))]
    for x, y in edge: g.g[y][x] = 'D'
    return g

# --- mock-up scenes -----------------------------------------------------------------------------
def blit(dst, src, ox, oy, mask=None, flip=False):
    """Paste a grid of hex colours (None = clear) into dst at (ox, oy)."""
    for y, row in enumerate(src):
        for x, c in enumerate(row[::-1] if flip else row):
            X, Y = ox + x, oy + y
            if c and 0 <= Y < len(dst) and 0 <= X < len(dst[0]) and (mask is None or mask(x, y)): dst[Y][X] = c

def canvas(w, h): return [[None] * w for _ in range(h)]

def floor_line(c, y, color='#CFC6B6'):
    for x in range(len(c[0])): c[y][x] = c[y][x] or color

def tree_scene():
    W, H = 150, 112
    c = canvas(W, H); floor_line(c, 105)
    tx, ty = 30, 2
    t = tree().hexes()
    # Clover peeking out of the cubby: drawn through the hole only
    hx, hy, rx, ry = TREE['hole']
    clover = cs.frame('clover', 'loaf')
    blit(c, t, tx, ty)
    blit(c, clover, tx + hx - 32, ty + hy - 22, mask=lambda x, y: cubby_mask(x + hx - 32, y + hy - 22))
    blit(c, cs.frame('inky', 'sleep'), tx + 19, ty + TREE['perch_top'] - 33 + 2)                          # asleep on the perch cushion
    blit(c, cs.frame('miso', 'scratch1'), tx + 53 - 8, ty + TREE['floor'] - 33, flip=True)              # claws in the post, from the right
    blit(c, cs.frame('earl', 'swat'), tx - 26, ty + TREE['cubby_top'] - 34)                              # batting the feather wand from the cubby roof
    return c

def toys_scene():
    c = canvas(300, 46); floor_line(c, 41)
    blit(c, yarn_trail().hexes(), 2, 37); blit(c, yarn(0).hexes(), 28, 32)              # yarn ball rolling, trail behind
    blit(c, yarn(1).hexes(), 42, 32)
    blit(c, wand().hexes(), 56, 19)                                                      # feather wand
    blit(c, crinkle(0).hexes(), 92, 33); blit(c, crinkle(1).hexes(), 104, 33)            # crinkle ball, two glints
    blit(c, bug(0).hexes(), 118, 10); blit(c, bug(1).hexes(), 130, 6)                    # the butterfly they chase
    blit(c, dust(0).hexes(), 144, 36); blit(c, dust(1).hexes(), 166, 36)                 # landing puff
    # carrying a toy in the mouth: crinkle ball for Miso, yarn (strand dangling) for Earl
    m = cs.frame('miso', 'walkA'); blit(c, m, 188, 6)
    blit(c, crinkle(0).hexes(), 188 + 39, 6 + 16)                                        # held in the mouth, under the chin
    blit(c, cs.frame('clover', 'cup'), 240, 6)                                           # caught it: a wing peeks out under the paws
    for x, y, k in ((279, 36, 'x'), (280, 36, 'x'), (281, 36, 'x'), (282, 37, 'x'), (279, 37, 'y'), (280, 37, 'Y'), (281, 37, 'y'), (278, 37, 'x')): c[y][x] = PAL[k]
    return c

WIN = dict(o='#5A4A42', bar='#DCD3C4', body='#F4EDE0', r='#D24B4B', y='#F2C14E', g='#5FA05A')   # colours already in the palette

def window(c, x0, y0, x1, y1):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            edge = x in (x0, x1) or y in (y0, y1, y0 + 7)
            c[y][x] = WIN['o'] if edge else (WIN['bar'] if y < y0 + 7 else WIN['body'])
    for i, k in enumerate('ryg'): c[y0 + 3][x0 + 3 + 3 * i] = WIN[k]; c[y0 + 4][x0 + 3 + 3 * i] = WIN[k]

def windows_scene():
    """On the windows: sitting on a window top with a toy, hanging after coming up short, climbing a side edge, staring up out of reach."""
    c = canvas(310, 112); floor_line(c, 107)
    window(c, 50, 52, 128, 106); window(c, 172, 30, 258, 106)
    blit(c, cs.frame('miso', 'sit'), 60, 52 - 34)                                        # Miso sat on the window top
    blit(c, yarn(0).hexes(), 100, 52 - 10)                                               # with the yarn she carried up
    blit(c, cs.frame('earl', 'climb'), 50 - 42, 62)                                      # Earl climbing the side of a short window
    blit(c, cs.frame('inky', 'hang'), 174 - 42, 30 - 4)                                  # Inky came up short: paws over the top corner
    blit(c, cs.frame('clover', 'alert'), 258, 107 - 34)                                  # Clover can't reach: stares up
    return c

if __name__ == '__main__':
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    os.makedirs(f'{root}/build', exist_ok=True)
    for name, grid in (('cat_tree_mock', tree_scene()), ('cat_toys_mock', toys_scene()), ('cat_windows_mock', windows_scene())):
        cs.save_png(f'{root}/build/{name}.png', grid, scale=4)
        print('wrote', f'{root}/build/{name}.png')
