# The pets' extra frames for the onboarding: the happy reaction when you point at one, and the way out of the garden.
# Drawn on the pets' own rigs, same sizes and palettes, facing right. Everything else reuses frames the app already has: see REACT and WAY_OUT.
# python3 onboarding_frames.py tools/art -> build/onboarding-<pet>.png (the new frames, one row, 1x, transparent; order = NEW[species])
#                                          + onboarding-reactions.png, onboarding-ways-out.png (every sequence, reused frames included)
import math, os, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0] or '.')
import bird_sheet as B, cat_sheet as C, lizard_sheet as L
from cat_sheet import save_png
from onboarding_garden import SPECIES, SIZE, pet, flip, paste, thing, text

# ---------------------------------------------------------------- cats
def tall_tail(eyes):                    # the greeting stance, tail straight up, with sleepy eyes: the slow blink
    return lambda r: C._stand_base(r, C.QUIVER[0], eyes=eyes)
HEAD = (38, 28)                         # the look-down's head, pitched nose-down
def look_down(tail):                    # at an edge just past its front paws: rump up, chest low, head hung over it, nose pointing down
    def f(r):
        r.leg([(13, 23), (12, C.FLOOR)], 1.4, 'far')
        r.leg([(27, 26), (28, C.FLOOR)], 1.2, 'far')
        r.line(tail, 1.25, 'tail')
        r.ell(19, 21.5, 9.0, 4.6, 'body')
        r.ell(13.5, 21.5, 4.6, 4.8, 'body')
        r.line([(21, 21.5), (30, 23.5)], 3.8, 'body')
        r.leg([(15, 24), (15, C.FLOOR)], 1.6)
        r.ell(28, 24, 3.6, 4.0, 'chest')
        r.leg([(26, 26), (26, C.FLOOR)], 1.4)
        hx, hy = HEAD
        r.tri([(hx + 1, hy - 4), (hx + 5, hy - 2), (hx + 5.4, hy - 7.6)], 'ear')      # far ear, just behind the near one
        r.tri([(hx - 3.6, hy - 3.6), (hx + 1.4, hy - 4), (hx, hy - 9.4)], 'ear')
        r.ell(hx, hy, 5.0, 5.4, 'head')
        r.ell(hx + 1.2, hy + 4, 2.8, 2.8, 'muzzle')
        r.face = (hx, hy, 'none')
    return f
def nose_down(rows, name):              # the rig's face looks straight ahead: draw this one's eye, nose and (Earl's) mask by hand
    rows = [list(r) for r in rows]; hx, hy = HEAD
    if C.CATS[name]['pat'] == 'points':
        for y in range(C.H):
            for x in range(C.W):
                d = ((x - hx - 1.2) / 3.6) ** 2 + ((y - hy - 3.2) / 4.2) ** 2
                if rows[y][x] in 'blsw' and d <= 1.5 and x > hx - 4: rows[y][x] = 'x' if d <= 1 else 'X'
    for dx, dy, k in ((1, 1, 'y'), (2, 1, 'y'), (1, 2, 'y'), (2, 2, 'k'), (3, 6, 'n')): rows[hy + dy][hx + dx] = k
    for x, y in ((hx - 1, hy - 6), (hx - 1, hy - 5)): rows[y][x] = 'e'
    return rows
CAT = {'tailUpHalf': tall_tail('half'), 'tailUpShut': tall_tail('shut'),
       'lookDown1': look_down([(11, 21), (7, 17), (5, 12), (6, 8)]), 'lookDown2': look_down([(11, 21), (6, 18), (3, 14), (2, 10)])}
def cat(name, pose):
    C.EXTRA[pose] = CAT[pose]           # the cat rig builds any pose registered here
    if not pose.startswith('lookDown'): return C.frame(name, pose)
    pal = C.CATS[name]['pal']
    return [[None if k == '.' else pal[k] for k in row] for row in nose_down(C.regions(C.build(pose), name), name)]

# ---------------------------------------------------------------- birds
def ruffled(g):
    """A bird with no crest fluffs up instead: two or three loose feathers lift at the back of the head, swept back, not a crown."""
    head = [(x, y) for y in range(B.H) for x in range(B.W) if g[y][x] in ('y', 'Y')]
    top = min(y for _, y in head); x0 = min(x for x, y in head if y == top)
    for dx, dy in ((-1, 0), (-2, -1), (1, -1), (0, -2)): g[top + dy][x0 + dx] = 'Y'
    for y in range(top - 3, top + 3):
        for x in range(x0 - 4, x0 + 5):
            if g[y][x] is None and any(g[y + b][x + a] in ('y', 'Y') for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))): g[y][x] = 'o'
    return g
def loop(i):
    """One eighth of a loop-the-loop, flying right: nose up, over on its back, down and out again. The head goes round with the body."""
    turn = -45 * i; th = 80 + turn; a = math.radians(th)
    cx, cy = 16 + .8 * math.sin(a), 16 - .8 * math.cos(a)   # keeps beak and tail inside the frame all the way round
    return lambda: B.bird(theta=th, cx=cx, cy=cy, wing=('mid', 'down', 'mid', 'up')[i % 4], legs='tuck', crest='flat', head=dict(rot=turn, dx=0, dy=0))
BIRD = {'perkUp': lambda: B.bird(fluff=1.0, eyes='shut', head=dict(rot=-8)),
        'perkHopA': lambda: B.bird(theta=30, legs='bent', fluff=.4, head=dict(dy=1)),
        'perkHopB': lambda: B.bird(theta=25, cy=19, legs='dangle', wing='spread', far='up'),
        **{f'loop{i}': loop(i) for i in range(1, 8)}}   # loop 0 is flapMid, already in the sheet
def bird(name, pose):
    B.use(name); g = BIRD[pose]()
    if pose.startswith('perk') and not B.SPEC['crest']: ruffled(g)
    return [[k and B.HEX[B.KEY[k]] for k in row] for row in g]

# ---------------------------------------------------------------- lizards
def look_up(name, tongue):
    """Head and shoulders lifted, looking up; the tongue flicks out along the way it's looking."""
    r = L.side(name, 'look_up'); r.T = lambda x, y: (x, y)
    rows = [list(s) for s in L.paint(r, name)]
    tx, ty = int(round(r.tip[0])), int(round(r.tip[1])); 
    reach = {0: [], 1: [(1, 0), (2, 0)], 2: [(1, 0), (2, 0), (3, -1), (4, -1), (5, -2), (5, 0)]}[tongue]   # a forked tip at full stretch
    for dx, dy in reach:
        if tx + dx < 47: rows[ty + dy][tx + dx] = 'T'
    return rows
def over_edge(name, stage):
    """Going over an edge, seen from above, head up like the other wall frames (the app turns it head-down for the window's
    bottom edge). What has crossed lies flat at full length; what hasn't is still on the far side, foreshortened behind the edge row."""
    edge = {1: 14, 2: 24, 3: 34, 4: 41}[stage]                                    # the art row of the rig that sits on the edge
    r = L.top(name, 'back', walk=stage % 4, pose='walk')
    full = L.paint(r, name)
    keep = [full[y] for y in range(edge)]
    behind = [full[y] for y in range(edge, L.H)]
    squashed = [behind[i] for i in range(0, len(behind), 3)]                 # one row in three: the part still on top
    rows = keep + squashed
    body = [y for y, s in enumerate(rows) if s.strip('.')]
    rows = rows[:body[-1] + 1] + ['.' * L.W] * (L.H - body[-1] - 1)
    return [list(s) for s in rows]
LIZARD = {'lookUp': lambda n: look_up(n, 0), 'lookUpTongue1': lambda n: look_up(n, 1), 'lookUpTongue2': lambda n: look_up(n, 2),
          'over1': lambda n: over_edge(n, 1), 'over2': lambda n: over_edge(n, 2), 'over3': lambda n: over_edge(n, 3), 'over4': lambda n: over_edge(n, 4)}
def lizard(name, pose):
    pal = {**L.SHARED, 'T': '#D9576A', **L.LIZARDS[name]['pal']}
    return [[None if k == '.' else pal[k] for k in row] for row in LIZARD[pose](name)]

DRAW = {'cat': cat, 'bird': bird, 'lizard': lizard}
NEW = {'cat': list(CAT), 'bird': list(BIRD), 'lizard': list(LIZARD)}   # dogs and owls need nothing new

# ---------------------------------------------------------------- the sequences: a number is a frame already in the app's sheet, a name is a new one
REACT = {
    'dog': [3, 11, 59, 60, 59, 60],                     # sit side-on, then sitFront, wagFrontA/B: turns to face you, wagging
    'cat': [3, 38, 39, 'tailUpHalf', 'tailUpShut', 'tailUpHalf', 38],   # sit, then greet1/2: gets up, tail straight up; the slow blink
    'bird': [0, 'perkUp', 'perkHopA', 'perkHopB', 'perkUp'],
    'crested': [0, 1, 9, 10, 1],                        # Mango and Pearl: idleCrest, hopA, hopB
    'owl': [1, 5, 1, 6],                                # front, tiltL, tiltR
    'lizard': [0, 'lookUp', 'lookUpTongue1', 'lookUpTongue2', 'lookUp'],
}
WAY_OUT = {
    'dog': [6, 7, 71, 72, 73, 71, 13, 14],              # runA/B, jumpCrouch, jumpUp, jumpDown, land in the crouch, shakeA/B
    'clumsy': [6, 7, 71, 72, 73, 74, 75, 76],           # ... trip, tumbleRoll, tumbleSprawl
    'cat': [6, 18, 0, 'lookDown1', 'lookDown2', 59, 24, 19],   # crouch, leap, stand; look down; twist, fall, pounce
    'bird': [13, 14, 16, 15, *[f'loop{i}' for i in range(1, 8)], 15, 18, 0],   # takeoff, flaps, the loop, flare, idle
    'owl': [15, 16, 18, 19, 19, 20, 0],                 # takeoff, flapUp, flapDown, glide, flare, idle
    'lizard': [1, 3, 'over1', 'over2', 'over3', 'over4', 21, 22, 23, 24],   # walk0/2, over the edge, backWalk0-3 (turned head-down)
}
def get(name, i): return pet(name, i) if isinstance(i, int) else DRAW[SPECIES[name]](name, i)

def strips(rows, scale, path, columns=1):
    """One strip per row: (label, pet, frames). Frames marked new get a red dash under them."""
    blocks = []
    for label, n, f in rows:
        w, h = SIZE[SPECIES[n]]; gs = [get(n, k) for k in f]; flat = SPECIES[n] == 'lizard'
        gs = [turned(g) if flat and (k in range(20, 26) or str(k).startswith('over')) else g for g, k in zip(gs, f)]
        cut_ = min(y for g in gs for y in range(h) if any(g[y])) - 1 if flat else 0
        b = [[None] * (len(f) * w + 8) for _ in range(h - cut_ + 14)]; text(b, label, 4, 1, '#6B4A30')
        for i, (g, k) in enumerate(zip(gs, f)):
            paste(b, g[max(0, cut_):], 4 + i * w, 11)
            if not isinstance(k, int): paste(b, [['#D9576A'] * 5], 4 + i * w + w // 2 - 2, h - cut_ + 12)
        blocks.append(b)
    per = -(-len(blocks) // columns); cols = [sum(([r + [None] * (max(len(b[0]) for b in part) - len(r)) for r in b] for b in part), []) for part in (blocks[i:i + per] for i in range(0, len(blocks), per))]
    tall = max(map(len, cols)); cols = [c + [[None] * len(c[0])] * (tall - len(c)) for c in cols]
    save_png(path, [sum((c[y] for c in cols), []) for y in range(tall)], scale=scale)
def turned(g): return [r[::-1] for r in g[::-1]]   # head-down: half a turn, as the app does it

if __name__ == '__main__':
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    os.makedirs(root + '/build', exist_ok=True)
    for n, s in SPECIES.items():
        if s in NEW:
            fs = [DRAW[s](n, k) for k in NEW[s]]; w, h = SIZE[s]
            assert all(len(f) == h and all(len(r) == w for r in f) for f in fs), n
            save_png(f'{root}/build/onboarding-{n}.png', [sum((f[y] for f in fs), []) for y in range(h)], scale=1, bg=None)
    strips([(n.title(), n, REACT['crested' if n in ('mango', 'pearl') else s]) for n, s in SPECIES.items()], 2, root + '/onboarding-reactions.png', columns=3)
    strips([(a, n, WAY_OUT[k]) for a, n, k in (('Dog', 'ollie', 'dog'), ('A clumsy dog', 'mochi', 'clumsy'), ('Cat', 'miso', 'cat'), ('Bird', 'mango', 'bird'),
            ('Bird without a crest', 'kiwi', 'bird'), ('Owl', 'moth', 'owl'), ('Lizard', 'zest', 'lizard'), ('Lizard', 'duchess', 'lizard'))], 3, root + '/onboarding-ways-out.png')
