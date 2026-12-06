# The cats' home objects (mock-ups, design step 1): cat tree, cardboard box (back + front layers so a cat sits inside),
# toys (yarn ball + trail, feather wand, crinkle ball), the bug they hunt and a landing dust puff.
# python3 cat_home.py tools/art -> build/cat_tree_mock.png, cat_box_mock.png, cat_toys_mock.png, cat_windows_mock.png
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
    g = Grid(12, 30)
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
    """For the objects atlas (kennel.py): the cat tree and its cubby front, the wand swinging, the boxes (back + front
    layers), the toys, the butterfly, the landing puff and the small dishes. Letters map to tokens via KEYS."""
    bb, bf, _ = box(); sb, sf, _ = box(22, 10)
    tb = tipped_box()
    tip_front = Grid(tb.w, tb.h)                                 # the tipped box's side panel alone, drawn over the cat inside
    for y in range(tb.h):
        for x in range(tb.w - 16): tip_front.g[y][x] = tb.g[y][x]
    g = {'catTree': tree(False), 'catCubbyFront': cubby_front(),
         'wandA': wand_swing(-2), 'wandB': wand_swing(0), 'wandC': wand_swing(2),
         'boxBack': bb, 'boxFront': bf, 'boxSmallBack': sb, 'boxSmallFront': sf, 'boxTipped': tb, 'boxTippedFront': tip_front,
         'yarn': yarn(0), 'yarn1': yarn(1), 'yarn2': yarn(2), 'yarnTrail': yarn_trail(),
         'crinkle': crinkle(0), 'crinkle1': crinkle(1), 'butterflyA': bug(0), 'butterflyB': bug(1), 'dustA': dust(0), 'dustB': dust(1)}
    out = {k: v.g for k, v in g.items()}
    for kind in ('full', 'half', 'empty', 'water'):
        gr, keys = cat_bowl(kind); name = 'catWater' if kind == 'water' else 'catBowl' + ('' if kind == 'full' else kind.title())
        out[name] = gr.g; KEYS[name] = keys
    for k in g: KEYS[k] = {c: token(c) for c in PAL}
    for cat in cs.CATS:   # per cat: the tail poking out of the box (two wiggle frames) and two paws over its rim
        pal = cs.CATS[cat]['pal']
        tok = {hx.upper(): f'cat-{cat}-{l}' for l, hx in pal.items()}
        for f, suffix in ((0, 'A'), (1, 'B')):
            c = canvas(48, 20)
            sleepy_tail(c, 4, 19, cat, f, marks=False)
            c = [row[20:46] for row in c]   # crop to the tail (26 wide; the rim is the bottom row)
            name = f'tail{cat.title()}{suffix}'
            out[name] = [[(tok[v.upper()] if v else None) for v in row] for row in c]
            KEYS[name] = {f'cat-{cat}-{l}': f'cat-{cat}-{l}' for l in pal}
        name = f'paws{cat.title()}'
        k = 'x' if cs.CATS[cat]['pat'] == 'points' else 'w' if cs.CATS[cat]['pat'] != 'tabby' else 'w'
        out[name] = [[(None if ch == '.' else f'cat-{cat}-' + (k if ch == 'w' else 'o')) for ch in row] for row in
                     ['.oooo..oooo.', 'owwwwooowwwwo'[:12], 'owowwooowoww'[:12], '.oooo..oooo.']]
        KEYS[name] = {f'cat-{cat}-{l}': f'cat-{cat}-{l}' for l in pal}
    return out

KEYS = {}

def feather(t, x, y):                    # a pom-pom with two feathers fanning out under it
    for dy, row in enumerate(['  ee  ', ' eYYe ', '  ee  ', ' b  d ', 'bB  Bd', 'bB  Bd', 'b    d']):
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
    return back.outline('O'), front.outline('O'), (x0, y0, w, h)

def tipped_box(w=34, h=24):
    """On its side, opening to the right: the side panel, then the open end in shadow, flaps out top and bottom."""
    g = Grid(w + 4, h + 6)
    g.rect(1, 3, w - 14, h + 2, 'k'); g.rect(1, 3, w - 14, 3, 'K'); g.rect(1, h + 2, w - 14, h + 2, 'q')
    g.rect(w // 2 - 10, 3, w // 2 - 6, h + 2, 't')
    g.rect(w - 13, 3, w - 2, h + 2, 'i')                               # the open end
    g.rect(w - 13, 3, w - 2, 4, 'q'); g.rect(w - 13, h + 1, w - 2, h + 2, 'q')   # its top and bottom edges
    for i in range(3): g.rect(w - 13 + 2 * i, 2 - i, w - 1 + i, 2 - i, 'K')      # flap folded up and out
    return g.outline('O')

# --- toys ---
def yarn(rot=0):
    g = Grid(10, 10)
    g.ell(5, 5, 4.6, 4.6, 'r')
    g.ell(4, 4, 2.6, 2.4, 'R', only='r')
    g.ell(6.5, 7, 2.4, 1.8, 'm', only='r')
    for y in range(10):                                                 # wrapped strands as diagonal bands; rot turns them as it rolls
        for x in range(10):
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
    g = Grid(9, 7)
    wings = ['.x...x.', 'yy.x.yy', 'yYyxyYy', '.yyxyy.', '.y.x.y.'] if frame == 0 else ['..x.x..', '..yxy..', '..YxY..', '..yxy..', '...x...']
    for y, row in enumerate(wings):
        for x, k in enumerate(row):
            if k != '.': g.put(x + 1, y + 1, k)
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
            sb, sf, (sx, sy, sw, sh) = box(22, 10); blit(c, sb.hexes(), ox + 6, FL - (sh + sy) - 1)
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
    panel(1, 'inky', 'loaf', -2, -6, small=True)
    # 3 paws over the edge
    inky_paw = cs.CATS['clover']['pal']
    def paws(ox, oy):                                                   # two front paws resting over the rim, toes showing
        for px in (ox + 20, ox + 26):
            for y, row in enumerate(['.oooo.', 'owwwwo', 'owowwo', '.oooo.']):
                for x, k in enumerate(row):
                    if k != '.': c[oy + by - 2 + y][px + x] = inky_paw[k]
    panel(2, 'clover', 'sit', -4, -10, extra=paws)
    # 4 pop-up: you moved nearby, up it comes
    panel(3, 'earl', 'alert', -4, -19)
    # 5 asleep in the box: only the tail pokes out, the tip curling one way then the other, a "z" drifting up
    def tail(ox, oy): sleepy_tail(c, ox, oy + by, 'miso', 0)
    panel(4, 'miso', None, 0, 0, extra=tail)
    # 6 box tipped on its side, peeking out sideways
    ox, tb = 5 * P + 4, tipped_box()
    ty = FL - tb.h + 1
    blit(c, tb.hexes(), ox, ty)
    blit(c, cs.frame('inky', 'loaf'), ox - 6, ty - 7, mask=lambda x, y: x - 6 >= 22 and 5 <= y - 7 <= 25)   # only the head shows, inside the open end
    return c

TAIL_TIPS = ([(29, 0), (29, -6), (30, -11), (32, -15), (35, -16), (37, -14)],      # tip hooked right
             [(29, 0), (29, -6), (29, -11), (27, -15), (24, -16), (22, -14)])      # tip hooked left

def sleepy_tail(c, ox, rim, cat, frame, marks=True):
    """A thick striped tail rising out of the box (rim = the rim's y) with a hooked tip, wiggle ticks by the tip and a sleepy z."""
    pal, r = cs.CATS[cat]['pal'], cs.Rig()
    pts = [(x + 4, y + 18) for x, y in TAIL_TIPS[frame]]          # into the rig's frame, rim at y 18
    r.line(pts, 1.3, 'tail')
    g = [[None] * cs.W for _ in range(cs.H)]
    for y in range(cs.H):
        for x in range(cs.W):
            if r.g[y][x]:
                k = 'p' if cs.CATS[cat]['pat'] == 'tabby' and (x + y) % 3 == 0 else ('x' if cs.CATS[cat]['pat'] == 'points' else 'b')
                g[y][x] = pal['l'] if not r.g[y - 1][x] else pal[k]
    for y in range(cs.H):
        for x in range(cs.W):
            if not r.g[y][x] and any(0 <= y + dy < cs.H and 0 <= x + dx < cs.W and r.g[y + dy][x + dx] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                g[y][x] = pal['o']
    for y in range(cs.H):                                          # nothing below the rim: the box's front wall hides it
        for x in range(cs.W):
            if g[y][x] and y < 18: c[rim - 18 + y][ox - 4 + x] = g[y][x]
    if not marks: return
    tx, ty = pts[-1]
    side = 1 if frame == 0 else -1                                  # wiggle ticks on the outside of the curl
    for dx, dy in ((3, -2), (4, -1), (4, 0), (3, 1)):          # a ')' swish beside the tip
        c[rim - 18 + ty + dy][ox - 4 + tx + side * dx] = '#8A7A68'
    zx = ox + (8 if frame == 0 else 40)                             # a small sleepy z over the box
    for x, y in ((0, 0), (1, 0), (2, 0), (3, 0), (2, 1), (1, 2), (0, 3), (1, 3), (2, 3), (3, 3)): c[rim - 17 + y][zx + x] = '#8A7A68'

def tail_wiggle():
    """Two frames of the tail-poke moment, for a little looping preview."""
    back, front, (bx, by, bw, bh) = box()
    frames = []
    for f in (0, 1):
        c = canvas(56, 56); floor_line(c, 51)
        oy = 51 - (bh + by) - 1
        blit(c, back.hexes(), 4, oy); blit(c, front.hexes(), 4, oy)
        sleepy_tail(c, 4, oy + by, 'miso', f)
        frames.append(c)
    return [sum((frames[0][y], frames[1][y]), []) for y in range(56)]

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
    for name, grid in (('cat_tree_mock', tree_scene()), ('cat_box_mock', box_scenes()), ('cat_toys_mock', toys_scene()), ('cat_windows_mock', windows_scene()), ('cat_box_tail_wiggle', tail_wiggle())):
        cs.save_png(f'{root}/build/{name}.png', grid, scale=4)
        print('wrote', f'{root}/build/{name}.png')
