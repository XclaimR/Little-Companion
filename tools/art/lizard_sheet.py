# The lizards (designs; not in the app yet): Zest, Rumble, Gremlin, Disco, Duchess. See docs/lizards-design.md.
# 48x48 frames, three views on one region-letter scheme:
#   side  (grass): facing right, seen side-on
#   back  (wall):  head up, seen from above (the app turns it with a 90-degree rotation for other headings)
#   belly (glass): head up, belly pressed flat toward you
# python3 lizard_sheet.py tools/art [name...] -> build/lizard-<name>.png (the sheet, one row of frames in SHEET order)
#                                             + build/lizard-<name>_contact.png (4x contact sheet, one row per view)
# Regions: o outline, s shade, b base, l light, p markings, q belly, y eye, e extra (dewlap, light spots),
#          k pupil, t tongue, w shed skin, r regrown tail
import math, os, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0] or '.')
from cat_sheet import save_png, hsh

W = H = 48
GROUND = 45          # the toe row of a lizard standing on the grass
SHARED = dict(k='#1C1410', t='#E07A9A', w='#F2EEE6')
DULL = '#B8B0A4'   # shedding skin goes dull: two washed-out colours per lizard (D base, d light); the regrown tail uses them too

def mix(a, b, t):
    return '#' + ''.join(f'{round(int(a[i:i + 2], 16) * (1 - t) + int(b[i:i + 2], 16) * t):02X}' for i in (1, 3, 5))



LIZARDS = {
    'zest':    dict(kind='giant day gecko', gecko=True, pupil='round',
                    pal=dict(o='#1F3A12', s='#4F9A1E', b='#7CCF2A', l='#B6EC5A', p='#D8402E', q='#E8EEB0', y='#3B6FC4', e='#F07A4A')),
    'rumble':  dict(kind='tokay gecko', gecko=True, pupil='slit', head=1.35,
                    pal=dict(o='#1C2230', s='#56667E', b='#7D90AA', l='#A6B6CC', p='#E07A3A', q='#C8D0DC', y='#D8C84A', e='#F5A868')),
    'gremlin': dict(kind='gargoyle gecko', gecko=True, pupil='slit', body=1.1, tail=0.9,
                    pal=dict(o='#2A1F16', s='#7A5A3E', b='#A5825C', l='#CDB08A', p='#6E5034', q='#D8C4A0', y='#C88A3A', e='#E8D6B4')),
    'disco':   dict(kind='green anole', gecko=False, pupil='round', head=0.85, body=0.85, snout=1.4, tail=1.1,
                    pal=dict(o='#18381C', s='#3F8A2E', b='#62B83E', l='#9AD86A', p='#3F8A2E', q='#D8ECC0', y='#6A4A30', e='#FF6FA8', f='#D84A86')),
    'duchess': dict(kind='crested gecko', gecko=True, pupil='slit', head=1.1, tail=0.85,
                    pal=dict(o='#3A1E10', s='#B0602A', b='#D8893E', l='#F0B070', p='#F2DCA0', q='#F0C890', y='#C8A040', e='#F2DCA0')),
}

for _L in LIZARDS.values():
    _L['pal']['D'] = mix(_L['pal']['b'], DULL, .45); _L['pal']['d'] = mix(_L['pal']['q'], DULL, .35)

class Rig:
    def __init__(self, view):
        self.view = view
        self.g = [[None] * W for _ in range(H)]
        self.eye = None          # (x, y, state)
        self.T = lambda x, y: (x, y)
    def put(self, x, y, part):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < W and 0 <= y < H: self.g[y][x] = part
    def ell(self, cx, cy, rx, ry, part, ang=0.0):
        cx, cy = self.T(cx, cy)
        ca, sa = math.cos(ang), math.sin(ang)
        for y in range(H):
            for x in range(W):
                dx, dy = x - cx, y - cy
                u, v = dx * ca + dy * sa, -dx * sa + dy * ca
                if (u / rx) ** 2 + (v / ry) ** 2 <= 1: self.g[y][x] = part
    def tube(self, pts, r0, r1, part, ry=None):
        """A polyline whose radius tapers from r0 to r1 (tails, legs). ry: squash factor for vertical radius."""
        pts = [self.T(*p) for p in pts]
        segs = list(zip(pts, pts[1:])); total = sum(math.dist(a, b) for a, b in segs) or 1; done = 0
        for (x0, y0), (x1, y1) in segs:
            L = math.dist((x0, y0), (x1, y1)); n = int(L * 4) + 1
            for i in range(n + 1):
                t = i / n; cx, cy = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                r = r0 + (r1 - r0) * (done + L * t) / total; rv = r * (ry or 1)
                for y in range(int(cy - rv) - 1, int(cy + rv) + 2):
                    for x in range(int(cx - r) - 1, int(cx + r) + 2):
                        if ((x - cx) / max(r, .01)) ** 2 + ((y - cy) / max(rv, .01)) ** 2 <= 1 and 0 <= x < W and 0 <= y < H:
                            self.g[y][x] = part
            done += L

# ---------------------------------------------------------------- side view (grass), facing right
def side(name, pose='stand', walk=0, tail='full', eyes='open'):
    L = LIZARDS[name]; hs, bs, sn, ts = L.get('head', 1), L.get('body', 1), L.get('snout', 1), L.get('tail', 1)
    r = Rig('side'); low = 0; tilt = 0.0; head_dy = 0; legs = 'stand'; tongue = 0; lick = 0; fan = 0; call = 0
    if pose in ('bask', 'sleep', 'peek'): low, legs = 1.5, 'splay'
    if pose == 'land': low, legs = 1.2, 'wide'
    if pose == 'stalk': low, head_dy = 0.8, 1
    if pose == 'bob_up': tilt = 0.22
    if pose == 'look_up': tilt = 0.3   # onboarding: the snout lifts as well as the head
    up = 1.6 if pose == 'look_up' else 0
    if pose == 'bob_down': low, head_dy = 1.0, 1.5
    if pose in ('rear_back', 'rear_belly'): tilt = 0.6
    if pose.startswith('tongue'): tongue = int(pose[-1])
    if pose.startswith('lick'): lick = int(pose[-1])
    if pose.startswith('fan'): fan = int(pose[-1]); tilt = 0.18
    eyes = {'bask': 'half', 'sleep': 'shut', 'peek': 'open', 'lick2': 'lick'}.get(pose, eyes)
    if not L['gecko'] and pose == 'lick1': eyes = 'half'          # an anole can't lick its eyes: it blinks
    if not L['gecko'] and pose == 'lick2': eyes = 'shut'
    if not L['gecko']: lick = 0
    bob = [0, .5, 0, .5][walk] if pose == 'walk' else 0
    by = 38.5 + low + bob; hip = (17, by)
    r.qband = {'rear_back': 0, 'rear_belly': 4}.get(pose, 2)
    def rot(x, y):                                                # nose-up tilt about the hip
        dx, dy = x - hip[0], y - hip[1]; c, s = math.cos(-tilt), math.sin(-tilt)
        return hip[0] + dx * c - dy * s, hip[1] + dx * s + dy * c
    # walk: diagonal pairs (near fore + far hind, then far fore + near hind)
    ph = [(3, -3, 0, 0), (0, 0, 2, 0), (-3, 3, 0, 0), (0, 0, 0, 2)][walk] if pose == 'walk' else (0, 0, 0, 0)
    a, b_, liftA, liftB = ph   # pair A (near fore, far hind) foot shift; pair B shift; lifts
    spread = {'stand': 0, 'splay': 2, 'wide': 3}[legs]
    def leg(shoulder, fx, lift, part, front):
        sx, sy = rot(*shoulder) if front else shoulder
        fy = GROUND - lift
        if front and tilt > 0.4:   # reared up: front feet reach forward, off the ground
            fx, fy = sx + 3, sy + 2.5
        if front and part == 'far' and pose == 'rear_back': fx, fy = sx + 2, sy - 2      # the far hand reaches up the wall first
        ex, ey = (sx + fx) / 2 + (1.8 if front else -1.8), max(sy, fy - 2.5) - .3   # elbows and knees bent out
        if legs != 'stand': ey = fy - 1
        r.tube([(sx, sy), (ex, ey)], 1.25, 1.0, part); r.tube([(ex, ey), (fx, fy)], 1.0, 0.8, part)
        for dx in (-1, 0, 1, 2) if front else (-2, -1, 0, 1):
            r.put(fx + dx, fy, 'pad' if part == 'leg' else 'farpad')
    # far legs behind the body
    leg((26.5, by + .5), 25 + b_ - spread * .5 + 0, liftB, 'far', True)
    leg((18.5, by + .5), 20 + a + spread * .5, liftA, 'far', False)
    # tail
    if tail != 'none':
        tl = [(14, by + .5), (8, by + 2), (3.5, by + 2.5), (2, by + 1)]
        if pose in ('sleep', 'bask'): tl = [(14, by + .5), (8, by + 2.5), (3.5, by + 3.5), (2, by + 3.5)]
        if pose == 'walk':   # the whole tail swings with the stride, most at the tip
            sw = [-1, 0, 1, 0][walk]; tl = [(x, y + sw * i * .9) for i, (x, y) in enumerate(tl)]
        if tail == 'stub': r.tube([(14, by + .5), (9.5, by + 1.3)], 2.6, 1.5, 'stub')
        else:
            t2 = [(max(2, x * ts + 14 * (1 - ts)), y) for x, y in tl]
            r.tube(t2, 2.6 * bs, 0.6, 'tail')
    else:
        r.ell(13.5, by + .6, 1.8, 2.0, 'stump')
    # body, neck, head (tilted with rot)
    r.T = rot
    r.ell(21.5, by, 9 * bs, 3.4 * bs, 'body', -tilt)
    r.ell(28.5, by - .5 + head_dy * .4, 3.2, 3.0 * bs, 'neck', -tilt)
    hx, hy = 33 + (sn - 1) * 1.5, by - 1.5 + head_dy
    r.ell(hx, hy, 4.6 * hs, 3.1 * hs, 'head', -tilt)
    r.ell(hx + 3.2 * sn, hy + 0.9 - up, 2.8 * sn, 2.0 * hs * (1.15 if name == 'rumble' else 1), 'head', -tilt)   # Rumble's heavy jaw
    if name == 'duchess':   # the crested gecko's broad triangular head, widest at the back
        r.ell(hx - 1.5, hy - .3, 3.6, 3.6, 'head', -tilt)
    if fan:   # throat: Disco's pink fan, the others puff the throat / open the mouth to call
        if not L['gecko']:   # a half disc hanging from the jaw down the chest
            fy = hy + 1.5
            for y in range(H):
                for x in range(W):
                    X, Y = r.T(hx - 1.5, fy)
                    if y >= Y and ((x - X) / (3.4, 4.6)[fan - 1]) ** 2 + ((y - Y) / (4.0, 5.6)[fan - 1]) ** 2 <= 1 and r.g[y][x] is None:
                        r.g[y][x] = 'dew'
        elif fan == 1: r.ell(hx - 0.5, hy + 2.6, 2.6, 1.6, 'throat', -tilt)
        else: call = 1
    T = rot
    ex, ey = T(hx + 0.8 * hs, hy - 1.2 * min(hs, 1.15))
    if name == 'gremlin':   # knobs: bumps breaking the outline along the back and behind the head
        for x in range(W):
            col = [y for y in range(H) if r.g[y][x] in ('body', 'neck', 'head')]
            if col and x % 3 == 0 and 8 < x < hx + 2: r.g[col[0] - 1][x] = 'knob'
    if name == 'duchess':   # eyelash crests standing above the brow, and the crest fringe down the back
        for dx, dy in ((-2, -2), (-1, -2), (0, -3), (1, -2), (2, -3), (3, -2)): r.put(ex + dx, ey + dy, 'crest')
        for x in range(W):
            col = [y for y in range(H) if r.g[y][x] in ('body', 'neck')]
            if col and x % 2 == 0 and 23 < x < 31: r.g[col[0] - 1][x] = 'crest'   # neck and shoulders only
    r.eye = (int(round(ex)), int(round(ey)), eyes)
    r.mouth = [T(hx + 5.5 * sn - i, hy + 1.2 - up + i * (.12 + up * .15)) for i in range(int(5 * sn))]
    r.tip = T(hx + 3.2 * sn + 2.8 * sn, hy + 1.0 - up)
    r.call = call; r.tongue = tongue; r.lick = lick
    # near legs in front
    r.T = lambda x, y: (x, y)
    leg((15.5, by + 1.5), 13 - b_ - spread, liftB, 'leg', False)
    leg((27, by + 1.5), 30 + a + spread, liftA, 'leg', True)
    return r

# ---------------------------------------------------------------- top-down views (wall: back, glass: belly), head up
def top(name, view='back', walk=0, tail='full', ysc=1.0, pose='stand'):
    L = LIZARDS[name]; hs, bs, sn, ts = L.get('head', 1), L.get('body', 1), L.get('snout', 1), L.get('tail', 1)
    r = Rig(view); cx = 24
    base = 47.0
    lunge = -1.5 if pose == 'lunge' else 0
    r.T = lambda x, y: (x, 22 - (22 - y) * ysc + (1.5 if lunge else 0))
    bend = [1.2, 0, -1.2, 0][walk] if pose == 'walk' else 0
    curl = [3, 1, -3, -1][walk] if pose == 'walk' else 3
    slip = 2 if pose == 'slip' else 0
    def sx(y): return cx + bend * math.sin((y - 4) / 26 * math.pi) + (curl * ((y - 28) / 18) ** 2 if y > 28 else 0)
    duch = 1.2 if name == 'duchess' else 1
    prof = [(3, 1.4), (5, 2.6 * hs / duch), (8.5, 3.9 * hs), (10.5, 3.9 * hs * duch), (12.5, 2.9), (14.5, 3.7 * bs),
            (18, 4.7 * bs), (23, 4.7 * bs), (27, 3.9 * bs), (29.5, 2.7 * bs), (34, 2.0 * bs), (40, 1.3), (min(45, 46 * ts + 29.5 * (1 - ts)), 0.55)]   # the tip's outline stays inside the frame
    end = {'full': min(prof[-1][0], 42.5 if lunge else 99), 'stub': 32.5, 'none': 29.2}[tail]
    def hw(y):
        for (y0, w0), (y1, w1) in zip(prof, prof[1:]):
            if y0 <= y <= y1: return w0 + (w1 - w0) * (y - y0) / (y1 - y0)
        return 0
    y = prof[0][0]
    while y <= end:
        part = 'head' if y < 11.5 else 'neck' if y < 13.5 else 'body' if y < 28.5 else ('stub' if tail == 'stub' and y > 29.5 else 'tail')
        yy = y + (lunge if y < 14 else lunge * (28 - y) / 14 if y < 28 else 0)
        X, Y = r.T(sx(y), yy)
        w = hw(y)
        if tail == 'stub' and y > 29.5: w = max(w, 2.2)
        rv = w * ysc
        for py in range(int(Y - rv) - 1, int(Y + rv) + 2):
            for px in range(int(X - w) - 1, int(X + w) + 2):
                if 0 <= px < W and 0 <= py < H and ((px - X) / w) ** 2 + ((py - Y) / max(rv, .3)) ** 2 <= 1: r.g[py][px] = part
        y += 0.25
    # legs: front pair at the shoulders, hind pair at the hips; diagonal pairs swing together
    ph = [1, 0, -1, 0][walk] if pose == 'walk' else 0
    def leg(side_, hipy, front, swing):
        s = side_
        bx = sx(hipy) + s * hw(hipy) * 0.7
        ex = bx + s * 5.2
        if front: fy = hipy - 4 - swing * 2.5 + lunge * .5; ey = hipy + 0.5
        else: fy = hipy + 5 - swing * 2.5 + slip; ey = hipy + 1
        fx = ex + s * 1.0
        if pose == 'slip' and front: fy -= 1.5; fx = ex
        r.tube([(bx, hipy), (ex, ey)], 1.3 * bs, 1.05, 'leg', ysc)
        r.tube([(ex, ey), (fx, fy)], 1.05, 0.9, 'leg', ysc)
        X, Y = r.T(fx, fy); f = -1 if front else 1
        r.put(X, Y, 'leg')
        for tx, ty in ((-1, 2), (1, 2), (2, 0)) if front else ((2, 0), (1, 2), (-1, 2)):   # three splayed toes
            r.put(X + s * tx * .5, Y + f * ty * .5, 'leg'); r.put(X + s * tx, Y + f * ty, 'pad' if L['gecko'] else 'leg')
    leg(-1, 15.5, True, ph); leg(1, 15.5, True, -ph); leg(-1, 25, False, -ph); leg(1, 25, False, ph)
    # eyes bulge at the sides of the head
    ey = 8.3 + lunge
    r.eyes = [r.T(sx(ey) + s * (3.9 * hs + .4), ey) for s in (-1, 1)]
    if name == 'gremlin':   # knobs bump the outline at the back of the head and along the flanks
        for yy in (11, 17, 21, 25):
            for s_ in (-1, 1):
                X, Y = r.T(sx(yy) + s_ * (hw(yy) + .6), yy); r.put(X, Y, 'knob')
    if name == 'duchess':   # eyelash crests flaring out past the head
        for s_ in (-1, 1):
            for yy, ww in ((6.5, 3.6), (7.5, 4.4)):
                X, Y = r.T(sx(yy) + s_ * ww, yy); r.put(X, Y, 'crest')
    for x, y in r.eyes:   # bulging eyes: two pixels wide, the outer one the eye itself
        for dx in (0, -1 if x > cx else 1):
            r.put(x + dx, y, 'eye'); r.put(x + dx, y + 1, 'eye')
    r.tip = r.T(sx(3), prof[0][0] - 1 + lunge)
    r.tongue = 2 if pose == 'tongue' else 0
    r.spine = sx
    return r

# ---------------------------------------------------------------- colouring
def paint(r, name, shed=None):
    L = LIZARDS[name]; g = r.g
    def at(x, y): return g[y][x] if 0 <= x < W and 0 <= y < H else None
    out = [['.'] * W for _ in range(H)]
    skin = ('body', 'neck', 'head', 'tail', 'throat')
    for y in range(H):
        for x in range(W):
            p = g[y][x]
            if p is None: continue
            k = 'b'
            if r.view == 'side':
                up, dn, dn2 = at(x, y - 1), at(x, y + 1), at(x, y + 2)
                if p in skin:
                    if up is None or up in ('far',): k = 'l'
                    elif dn is None or dn in ('leg', 'far', 'pad', 'farpad') or (p != 'tail' and r.qband and any(at(x, y + i) in (None, 'far', 'farpad', 'leg') for i in range(2, r.qband + 1))):
                        k = ('q' if r.qband else 's') if p in ('body', 'neck', 'head', 'throat') else 's'
                    elif up not in skin and p == 'tail': k = 'l'
                    k = marks_side(name, x, y, p, k, at, r)
                elif p == 'far': k = 's'
                elif p == 'farpad': k = 's'
                elif p == 'pad': k = 'l' if L['gecko'] else 'b'
                elif p == 'leg': k = 'l' if at(x, y - 1) is None else 'b'
                elif p == 'dew': k = 'f' if at(x, y - 1) not in ('dew', None) or at(x - 1, y) not in ('dew', None) else 'e'
                elif p == 'stub': k = 'd' if at(x, y - 1) is None else 'D'
                elif p == 'knob': k = 'e'
                elif p == 'crest': k = 'p'
                elif p == 'stump': k = 's'
            else:
                belly = r.view == 'belly'
                edge = at(x - 1, y) is None or at(x + 1, y) is None
                if p == 'knob': k = 'e'
                elif p == 'crest': k = 'p'
                elif p in skin + ('stub',):
                    if p == 'stub': k = 'd' if belly or at(x - 1, y) is None else 'D'
                    elif belly: k = 'b' if edge else 'q'
                    else:
                        mid = r.spine(y)   # (approximate on the squashed turn frame)
                        k = 's' if at(x + 1, y) is None else 'b'   # light from the top left: the right flank in shade
                        if mid is not None and abs(x - mid + 1) < .6 and not edge: k = 'l'
                        k = marks_back(name, x, y, p, k, mid, edge)
                elif p == 'leg': k = 'q' if belly and not edge else ('s' if edge else 'b')
                elif p == 'pad': k = ('l' if L['gecko'] else 'q') if belly else 'b'
            out[y][x] = k
    face(r, name, out)
    if shed == 'dull':   # the old skin dulls everything before it comes off
        for y in range(H):
            for x in range(W):
                if g[y][x] in skin + ('leg', 'far', 'knob', 'crest'): out[y][x] = {'b': 'D', 'p': 'D', 'e': 'D', 'l': 'd', 'q': 'd'}.get(out[y][x], out[y][x])
    if shed == 'peel':   # two or three loose patches of old skin lifting off, a shadow under each lifted edge
        if r.view == 'side': patches = [(20, 37.3, 3, 1.3), (30, 37.5, 1.8, 1.2), (9, 39.8, 2.2, 1.0)]
        else: patches = [(23, 19, 2.2, 3), (25, 25, 1.8, 2), (24, 32, 1.4, 2)]
        inp = lambda x, y: any(((x - a) / c) ** 2 + ((y - b) / d) ** 2 <= 1 for a, b, c, d in patches)
        for y in range(H):
            for x in range(W):
                if g[y][x] in skin and inp(x, y): out[y][x] = 'w'
        for y in range(H - 1, 0, -1):
            for x in range(W):
                if g[y][x] in skin and not inp(x, y) and inp(x, y - 1): out[y][x] = 'o'
    for y in range(H):   # outline round everything
        for x in range(W):
            if g[y][x] is None and any(at(x + dx, y + dy) is not None for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out[y][x] = 'o'
    if getattr(r, 'tongue', 0) and r.view != 'side':
        tx, ty = int(round(r.tip[0])), int(round(r.tip[1]))
        for i in range(r.tongue + 1):
            if ty - i >= 1: out[ty - i][tx] = 't'
    return [''.join(row) for row in out]

def marks_side(name, x, y, p, k, at, r):
    hx, hy, _ = r.eye
    if name == 'zest':
        if p in ('body', 'neck') and k == 'b' and hsh(x, y) % 9 == 0 and x > 16: return 'p'
        if p == 'head' and k in 'bl' and y == hy + 1 and x > hx + 1: return 'p'          # the red stripe, nostril to eye
        if p == 'tail' and k == 'b' and hsh(x, y) % 13 == 0: return 'p'
    if name == 'rumble':
        if p in ('body', 'neck', 'head', 'tail') and k in 'b':
            if y // 2 % 2 == 0 and (x // 2 + y // 4) % 3 == 0: return 'p'             # round orange spots, staggered
            if hsh(x, y) % 11 == 0: return 'l'                                        # pale flecks
        if p == 'tail' and k in 'bs' and x % 4 == 0: return 'l'                          # pale tail bands
    if name == 'gremlin':
        if p in ('body', 'neck', 'tail', 'head') and k == 'b' and hsh(x // 2, y // 2) % 4 == 0: return 'p'   # mottles
        if p in ('body', 'head', 'neck') and k == 'l' and x % 3 == 0: return 'e'            # knobbly ridge
    if name == 'disco':
        if p in ('body', 'neck') and k == 'b' and at(x, y - 1) is not None and at(x, y - 2) is None: return 'l'
    if name == 'duchess':
        if p in ('body', 'neck', 'head') and k == 'l': return 'p' if x % 2 else 'l'     # the crest fringe
        if p in ('body',) and k == 'b' and hsh(x, y // 2) % 8 == 0: return 's'           # flame flecks
    return k

def marks_back(name, x, y, p, k, mid, edge):
    if mid is None or edge: return k
    d = x - mid
    if name == 'zest':
        if p == 'head' and abs(d) < 1.5 and 6 <= y <= 9: return 'p'                    # the red bar on the snout
        if p == 'body' and y > 18 and y % 3 == 0 and round(d + y) % 3 == 0 and abs(d) < 3: return 'p'   # red dots on the lower back
    if name == 'rumble':
        if p in ('body', 'neck', 'head') and y // 2 % 2 == 0 and (x // 2 + y // 4) % 3 == 0: return 'p'
        if p in ('body', 'neck') and hsh(x, y) % 11 == 0: return 'l'
        if p == 'tail' and y % 4 == 0: return 'l'
    if name == 'gremlin':
        if (p == 'tail' or (p == 'body' and y > 17)) and hsh(x // 2, y // 2) % 4 == 0: return 'p'
        if p == 'body' and hsh(x, y) % 7 == 0: return 'p'
        if p in ('head', 'neck') and hsh(x, y) % 7 == 0: return 'p'                  # sparse on the head: no dark hood
        if p in ('body', 'head') and abs(abs(d) - 2) < .6 and y % 2 == 0: return 'e'     # two rows of knobs
    if name == 'duchess':
        if p in ('body', 'neck', 'head') and abs(abs(d) - 2.6) < .6: return 'p'        # the crests running down each side
        if p == 'tail' and abs(d) < .6: return 'l'
    if name == 'disco' and p == 'body' and abs(d) < .6: return 's'                    # a faint dorsal line
    return k

def face(r, name, out):
    L = LIZARDS[name]
    if r.view != 'side':
        for (x, y) in r.eyes:
            x, y = int(round(x)), int(round(y))
            i = -1 if x > 24 else 1
            out[y][x] = 'y'; out[y + 1][x] = 'k' if L['pupil'] == 'slit' else 'y'
            out[y][x + i] = 'y'; out[y + 1][x + i] = 'y' if L['pupil'] == 'slit' else 'k'
        if name == 'duchess' and r.view == 'back':    # eyelash crests over the eyes
            for (x, y) in r.eyes:
                x, y = int(round(x)), int(round(y)); s = 1 if x > 24 else -1
                out[y - 1][x] = 'p'; out[y - 1][x - s] = 'p'
        return
    ex, ey, st = r.eye
    big = L['gecko']
    for (mx, my) in r.mouth:   # the gecko smile
        mx, my = int(round(mx)), int(round(my))
        if 0 <= my < H and out[my][mx] not in '.': out[my][mx] = 's' if not r.call else 'o'
    if r.call:   # Rumble's bark: the mouth open
        for (mx, my) in r.mouth[1:]:
            mx, my = int(round(mx)), int(round(my)); out[my + 1][mx] = 'k'; out[my + 2][mx] = 'o'
    cells = [(dx, dy) for dy in (-1, 0, 1) for dx in (-1, 0, 1)] if big else [(0, 0), (1, 0), (0, 1), (1, 1)]
    if st in ('open', 'half'):
        for dx, dy in cells: out[ey + dy][ex + dx] = 'y'
        if big and L['pupil'] == 'slit':
            for dy in (-1, 0, 1): out[ey + dy][ex] = 'k'
        elif big: out[ey][ex] = 'k'
        else: out[ey][ex + 1] = 'k'
        if st == 'half':
            for dx, dy in cells:
                if dy == min(c[1] for c in cells): out[ey + dy][ex + dx] = 'o'
    elif st == 'shut':
        mid = 0 if big else 1
        for dx, dy in cells:
            if dy == mid or (not big and dy == 0): out[ey + dy][ex + dx] = 's'
        for dx, dy in cells:
            if dy == mid: out[ey + dy][ex + dx] = 'o'
    elif st == 'lick':   # the tongue wiped across the eye
        for dx, dy in cells: out[ey + dy][ex + dx] = 't'
    if name == 'duchess':   # eyelash crest: a row of little spines above the eye, sweeping back
        for dx, dy in ((-2, -2), (-1, -2), (0, -3), (1, -2), (2, -3)):
            if out[ey + dy][ex + dx] in '.o': out[ey + dy][ex + dx] = 'p'
    if name == 'gremlin':   # bumps behind the eye
        for dx in (-4, -2):
            out[ey - 2][ex + dx] = 'e'
    # nostril
    tx, ty = int(round(r.tip[0])), int(round(r.tip[1]))
    if 0 <= ty - 1 < H and out[ty - 1][tx - 2] in 'bl': out[ty - 1][tx - 2] = 's'
    if r.tongue:
        for i in range(r.tongue * 2 - (1 if r.tongue == 1 else 0) + 1): out[ty][min(W - 2, tx + 1 + i)] = 't'
        if r.tongue == 2: out[ty - 1][min(W - 2, tx + 4)] = 't'
    if r.lick == 1:   # the tongue curling up from the mouth toward the eye
        for (dx, dy) in ((1, 0), (2, -1), (2, -2), (1, -3)):
            out[ty + dy][min(W - 1, tx + dx)] = 't'

# ---------------------------------------------------------------- the dropped tail (wiggling on the ground)
def dropped_tail(name, phase):
    L = LIZARDS[name]; r = Rig('side')
    ys = [0, 1.5, 0, -1.2] if phase == 0 else [0, -1.2, 0.5, 1.5]
    pts = [(12 + i * 6, 42 + ys[i]) for i in range(4)]
    r.tube(pts, 2.4, 0.6, 'tail')
    r.eye = (0, 0, 'none')
    out = [['.'] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            if r.g[y][x]:
                up = r.g[y - 1][x] if y else None
                dn = r.g[y + 1][x] if y + 1 < H else None
                k = 'l' if up is None else 's' if dn is None else 'b'
                if name == 'rumble' and x % 4 == 0 and k != 's': k = 'l'
                if name == 'gremlin' and k == 'b' and hsh(x // 2, y // 2) % 4 == 0: k = 'p'
                out[y][x] = k
    for y in range(H):
        for x in range(W):
            if r.g[y][x] is None and any(0 <= x + dx < W and 0 <= y + dy < H and r.g[y + dy][x + dx] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out[y][x] = 'o'
    out[42 + int(ys[0]) - 1][12] = 's'; out[42 + int(ys[0])][12] = 's'   # the broken end
    return [''.join(row) for row in out]

# ---------------------------------------------------------------- the sheet
SIDE = ['stand', 'walk0', 'walk1', 'walk2', 'walk3', 'stalk', 'bask', 'sleep', 'peek', 'lick1', 'lick2', 'tongue1', 'tongue2',
        'bob_up', 'bob_down', 'fan1', 'fan2', 'land', 'rear_back', 'rear_belly']
TOP = ['stand', 'walk0', 'walk1', 'walk2', 'walk3', 'tongue']
EXTRA_BELLY = ['slip', 'lunge']
SHEET = ([f'side_{p}' for p in SIDE] + [f'back_{p}' for p in TOP] + ['back_turn'] + [f'belly_{p}' for p in TOP + EXTRA_BELLY] + ['belly_turn']
         + ['side_shed_dull', 'side_shed_peel', 'back_shed_peel', 'side_tailless', 'tail_drop0', 'tail_drop1',
            'side_stub', 'back_stub', 'belly_stub']
         + [f'{v}_stubwalk{i}' for v in ('side', 'back', 'belly') for i in range(4)])   # walking on the regrowing stub

def rows(name, key):
    view, _, pose = key.partition('_')
    if view == 'tail': return dropped_tail(name, int(pose[-1]))
    tail = 'stub' if pose.startswith('stub') else 'none' if pose == 'tailless' else 'full'
    if pose.startswith('stubwalk'): pose = pose[4:]
    shed = pose[5:] if pose.startswith('shed_') else None
    base = 'stand' if pose in ('stub', 'tailless') or shed else pose
    walk = int(base[-1]) if base.startswith('walk') else 0
    if view == 'side':
        r = side(name, 'walk' if base.startswith('walk') else base, walk, tail)
    else:
        r = top(name, view, walk, tail, ysc=0.62 if base == 'turn' else 1.0,
                pose='walk' if base.startswith('walk') else base)
    return paint(r, name, shed)

def frame(name, key):
    pal = {**SHARED, **LIZARDS[name]['pal']}
    return [[None if c == '.' else pal[c] for c in line] for line in rows(name, key)]

def strip(fs, gap=2):
    return [sum(([*f[y], *[None] * gap] for f in fs), []) for y in range(H)]

def contact(name):
    """One row per group: side poses; back (wall) + belly (glass); shed, tail drop, regrowth."""
    groups = [[f'side_{p}' for p in SIDE[:10]], [f'side_{p}' for p in SIDE[10:]],
              [f'back_{p}' for p in TOP] + ['back_turn', 'back_shed_peel', 'back_stub'],
              [f'belly_{p}' for p in TOP + EXTRA_BELLY] + ['belly_turn', 'belly_stub'],
              ['side_shed_dull', 'side_shed_peel', 'side_tailless', 'tail_drop0', 'tail_drop1', 'side_stub']]
    width = max(len(g) for g in groups) * (W + 2)
    out = []
    for g in groups:
        s = strip([frame(name, k) for k in g])
        out += [row + [None] * (width - len(row)) for row in s] + [[None] * width] * 2
    return out

if __name__ == '__main__':
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    names = sys.argv[2:] or list(LIZARDS)
    os.makedirs(f'{root}/build', exist_ok=True)
    assert len(SHEET) == len(set(SHEET))
    for n in names:
        for k in SHEET: assert len(rows(n, k)) == H and all(len(r) == W for r in rows(n, k)), (n, k)
        for k in SHEET:   # nothing touches the frame's edge, so no outline is cut off
            g = rows(n, k); assert not (g[0].strip('.') or g[-1].strip('.') or any(r[0] != '.' or r[-1] != '.' for r in g)), (n, k)
        save_png(f'{root}/build/lizard-{n}.png', strip([frame(n, k) for k in SHEET], gap=0), scale=1, bg=None)
        save_png(f'{root}/build/lizard-{n}_contact.png', contact(n), scale=4)
        print('wrote', f'{root}/build/lizard-{n}.png', len(SHEET), 'frames')

def lineup(names=None):
    """The five lizards' three stands side by side (side, back, belly), one lizard per row."""
    out = []
    for n in names or LIZARDS:
        out += strip([frame(n, k) for k in ('side_stand', 'side_walk1', 'back_stand', 'belly_stand', 'side_lick1', 'side_fan2')]) + [[None] * (6 * 50)]
    return out
