# The cats' home objects (mock-ups, design step 1): cat tree, cardboard box (back + front layers so a cat sits inside),
# toys (yarn ball + trail, feather wand, crinkle ball), the bug they hunt and a landing dust puff.
# python3 cat_home.py tools/art -> build/cat_tree_mock.png, build/cat_box_mock.png, build/cat_toys_mock.png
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
    'p': '#D3C4AC', 'P': '#B3A188',                                   # dust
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

def tree():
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
    t.path([(26, 23), (26, 44)], 'l')                                                               # feather wand on a string
    feather(t, 23, 44)
    return t.outline(skip=('l',))

def feather(t, x, y):
    for dy, row in enumerate([' e ', 'bBb', 'bBb', 'bBd', 'bBd', ' bd', ' d ']):
        for dx, k in enumerate(row):
            if k != ' ': t.put(x + 1 + dx, y + 1 + dy, k)

def cubby_mask(x, y):
    hx, hy, rx, ry = TREE['hole']
    return ((x + .5 - hx) / rx) ** 2 + ((y + .5 - hy) / ry) ** 2 <= 1

# --- cardboard box: back layer (inside + flaps, behind the cat) and front layer (front wall, in front of the cat) ---
def box(w=40, h=22):
    back, front = Grid(w + 8, h + 8), Grid(w + 8, h + 8)
    x0, y0 = 4, 8                                                       # front wall's top-left; the rim is at y0
    back.rect(x0 + 1, y0 - 3, x0 + w - 2, y0, 'i')                      # the dark inside, seen over the rim
    back.rect(x0 + 1, y0 - 3, x0 + w - 2, y0 - 3, 'q')                  # back rim
    for i in range(6):                                                  # flaps folded out at the ends
        back.rect(x0 - 4 + i // 2, y0 - 6 + i, x0 + 1, y0 - 6 + i, 'K')
        back.rect(x0 + w - 2, y0 - 6 + i, x0 + w + 3 - i // 2, y0 - 6 + i, 'q')
    front.rect(x0, y0, x0 + w - 1, y0 + h - 1, 'k')
    front.rect(x0, y0, x0 + w - 1, y0, 'K'); front.rect(x0 + w - 3, y0, x0 + w - 1, y0 + h - 1, 'q')
    front.rect(x0 + w // 2 - 3, y0, x0 + w // 2 + 2, y0 + 5, 't')       # tape
    for x in (x0 + 9, x0 + 10): front.put(x, y0 + 12, 'q')              # a little "this way up" mark
    front.put(x0 + 9, y0 + 11, 'q'); front.put(x0 + 10, y0 + 11, 'q')
    return back.outline('O'), front.outline('O'), (x0, y0, w, h)

def tipped_box(w=30, h=24):
    """On its side, opening to the right: the cat peeks out sideways."""
    g = Grid(w + 4, h + 4)
    g.rect(1, 1, w - 6, h, 'k'); g.rect(1, 1, w - 6, 1, 'K'); g.rect(1, h, w - 6, h, 'q')
    for y in range(1, h + 1):                                           # the open end, inside in shadow
        g.rect(w - 5, y, w - 1, y, 'i' if 3 < y < h - 1 else 'q')
    g.rect(w // 2 - 6, 1, w // 2 - 2, h, 't')
    return g.outline('O')

# --- toys ---
def yarn(rot=0):
    g = Grid(10, 10)
    g.ell(5, 5, 4.6, 4.6, 'r')
    g.ell(4, 4, 2.6, 2.4, 'R', only='r')
    g.ell(6.5, 7, 2.4, 1.8, 'm', only='r')
    for i in range(-3, 4):                                              # wrapped strands; rot shifts them as it rolls
        x, y = 5 + i, 5 + ((i + rot) % 3) - 1
        if g.g[y][x] in ('r', 'R'): g.put(x, y, 'm')
    return g.outline('M')

def yarn_trail(n=28):
    g = Grid(n, 4)
    for x in range(n): g.put(x, 2 + (1 if (x // 4) % 2 else 0) - (1 if x % 8 == 0 else 0), 'r')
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
    g = Grid(9, 7)
    wings = [' yy yy ', 'yYyxyYy', ' yy yy ', '  y y  '] if frame == 0 else ['       ', ' yyxyy ', 'yYyxyYy', '  y y  ']
    for y, row in enumerate(wings):
        for x, k in enumerate(row):
            if k != ' ': g.put(x + 1, y + 1, k)
    return g.outline('x')

def dust(frame=0):
    g = Grid(20, 6)
    for cx, r in ((4, 2.2), (9, 2.8), (15, 2.2)) if frame == 0 else ((2, 1.6), (9, 2.0), (17, 1.6)):
        g.ell(cx + (0 if frame == 0 else (-1 if cx < 9 else 1)), 3.2, r + 1, r, 'p')
    g.ell(9, 4, 6, 1.4, 'P', only='p')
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

def box_scenes():
    """The six box moments, one per panel, each with a different cat."""
    P = 60
    FL = 51
    c = canvas(P * 6, 56)
    for i in range(6): floor_line(c, FL)
    back, front, (bx, by, bw, bh) = box()
    B, F = back.hexes(), front.hexes()
    def panel(i, cat, pose, dx, dy, small=False, extra=None):
        ox = i * P + 6
        oy = FL - (bh + by) - 1
        if small:
            sb, sf, (sx, sy, sw, sh) = box(28, 12); blit(c, sb.hexes(), ox + 6, FL - (sh + sy) - 1)
        else: blit(c, B, ox, oy)
        if pose:                                                        # inside the box: nothing pokes out of its sides or bottom
            x0, x1 = (ox + 6 + sx, ox + 6 + sx + sw) if small else (ox + bx + 1, ox + bx + bw - 1)
            blit(c, cs.frame(cat, pose), ox + dx, oy + dy, mask=None if small else (lambda x, y: x0 <= ox + dx + x < x1 and oy + dy + y < oy + by + bh))
        if small: blit(c, sf.hexes(), ox + 6, FL - (sh + sy) - 1)
        else: blit(c, F, ox, oy)
        if extra: extra(ox, oy)
    # 1 peek: just ears and eyes over the rim (eyes follow the cursor)
    panel(0, 'miso', 'sit', -4, -8)
    # 2 squeezed loaf in a box far too small
    panel(1, 'inky', 'loaf', -4, -9, small=True)
    # 3 paws over the edge
    inky_paw = cs.CATS['clover']['pal']
    def paws(ox, oy):                                                   # two front paws resting over the rim, toes showing
        for px in (ox + 20, ox + 26):
            for y, row in enumerate(['.oooo.', 'owwwwo', 'owowwo', '.oooo.']):
                for x, k in enumerate(row):
                    if k != '.': c[oy + by - 2 + y][px + x] = inky_paw[k]
    panel(2, 'clover', 'sit', -4, -10, extra=paws)
    # 4 pop-up: you moved nearby, up it comes
    panel(3, 'earl', 'sit', -4, -19)
    # 5 asleep in the box, only the tail pokes out and curls
    def tail(ox, oy):
        pal = cs.CATS['miso']['pal']
        for (x, y) in ((30, 6), (30, 5), (31, 4), (31, 3), (32, 2), (33, 1), (34, 1), (35, 2)):
            for dx in (0, 1): c[oy + y][ox + x + dx] = pal['b'] if (y % 2) else pal['p']
    panel(4, 'miso', None, 0, 0, extra=tail)
    # 6 box tipped on its side, peeking out sideways
    ox, tb = 5 * P + 4, tipped_box()
    ty = FL - tb.h + 1
    blit(c, tb.hexes(), ox, ty)
    blit(c, cs.frame('inky', 'loaf'), ox - 6, ty - 8, mask=lambda x, y: x - 6 >= 26 and y - 8 <= tb.h - 2)   # only the head out of the open end
    return c

def toys_scene():
    c = canvas(250, 46); floor_line(c, 41)
    blit(c, yarn_trail().hexes(), 2, 37); blit(c, yarn(0).hexes(), 28, 32)              # yarn ball rolling, trail behind
    blit(c, yarn(1).hexes(), 42, 32)
    blit(c, wand().hexes(), 56, 19)                                                      # feather wand
    blit(c, crinkle(0).hexes(), 92, 33); blit(c, crinkle(1).hexes(), 104, 33)            # crinkle ball, two glints
    blit(c, bug(0).hexes(), 118, 10); blit(c, bug(1).hexes(), 130, 6)                    # the butterfly they chase
    blit(c, dust(0).hexes(), 144, 36); blit(c, dust(1).hexes(), 166, 36)                 # landing puff
    # carrying a toy in the mouth: crinkle ball for Miso, yarn (strand dangling) for Earl
    m = cs.frame('miso', 'walkA'); blit(c, m, 188, 6)
    blit(c, crinkle(0).hexes(), 188 + 38, 6 + 15)
    return c

if __name__ == '__main__':
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    os.makedirs(f'{root}/build', exist_ok=True)
    for name, grid in (('cat_tree_mock', tree_scene()), ('cat_box_mock', box_scenes()), ('cat_toys_mock', toys_scene())):
        cs.save_png(f'{root}/build/{name}.png', grid, scale=4)
        print('wrote', f'{root}/build/{name}.png')
