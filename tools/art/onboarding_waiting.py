# What the five pets do in the garden while you make up your mind, all with frames the app already has.
# python3 onboarding_waiting.py tools/art -> onboarding-alive-day.gif, onboarding-alive-dusk.gif (needs ffmpeg), onboarding-waiting.png (every act as a strip)
# Pointing at a pet must stay special, so nothing here uses a frame from REACT: no wagging at you, no tail straight up, no crest and hop, no tilt, no tongue flick.
import subprocess, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0] or '.')
from onboarding_garden import W, H, SPECIES, SPOTS, FEET, IDLE, FIREFLIES, BALL, DAY, DUSK, LIT, garden, firefly, pet, flip, paste, thing, dim
from onboarding_frames import REACT, get, strips
from onboarding_mockups import window, title, buttons, cursor

# act -> steps: (frames shown in turn, seconds each, how many are shown, where it ends up: px from its spot, None = stays put).
# A pet turns to walk; birds and owls sidle, facing the same way.
WAIT = {
    'dog': {
        'ball':    [([0], .4, 1, None), ([1, 2], .4, 2, 13), ([88, 89], .3, 4, None), ([88], .2, 1, None), ([0], .5, 8, None), ([1, 2], .4, 2, 0), ([0], .4, 1, None)],   # noses it; it rolls to the tree and back
        'sniff':   [([0], .4, 1, None), ([88, 89], .3, 6, None), ([0], .5, 1, None)],
        'scratch': [([79, 80], .15, 10, None)],
        'lookBack': [([0], .4, 1, None), ([10], 1.4, 1, None), ([0], .4, 1, None)],
        'blink':   [([82], .2, 1, None)]},
    'cat': {
        'stroll':  [([0], .2, 1, None), ([53, 54, 55, 56], .2, 14, -42), ([0], .2, 1, None), ([3], 1.6, 1, None), ([0], .2, 1, None), ([53, 54, 55, 56], .2, 14, 0), ([0], .2, 1, None)],   # along the fence and back; it sits at the far end, as standing still with its tail up is its greeting
        'wash':    [([10, 3], .45, 7, None)],
        'swish':   [([35, 36, 37, 36], .25, 8, None)],
        'loaf':    [([4], 4.5, 1, None)],
        'blink':   [([46], .2, 1, None)]},
    'bird': {
        'sidle':   [([0, 4], .25, 6, -6), ([0], .8, 1, None), ([0, 4], .25, 6, 0)],
        'preen':   [([3], .4, 1, None), ([20, 21], .3, 8, None)],
        'stretch': [([22], 1.2, 1, None)],
        'lookBack': [([3], 1.4, 1, None)],
        'blink':   [([8], .2, 1, None)]},
    'owl': {
        'lookRound': [([0], .4, 1, None), ([4], 2, 1, None), ([0], .4, 1, None)],
        'fluff':   [([8], 1.6, 1, None)],
        'stretch': [([22], 1.4, 1, None)],
        'blink':   [([3], .2, 1, None), ([2], .3, 1, None), ([3], .2, 1, None)]},
    'lizard': {
        'stroll':  [([1, 2, 3, 4], .2, 4, 12), ([0], 1, 1, None), ([1, 2, 3, 4], .2, 4, 0)],
        'pushups': [([13, 14], .3, 6, None)],
        'bask':    [([6], 4, 1, None)]},
}

def play(steps, t, turns):
    """(frame, px from its spot, facing left) t seconds in; None once it's over."""
    x = 0
    for frames, each, n, to in steps:
        if t < each * n:
            i = int(t / each); left = turns and to is not None and to < x
            return frames[i % len(frames)], x if to is None else round(x + (to - x) * t / (each * n)), left
        t -= each * n; x = x if to is None else to
    return None
def length(steps): return sum(each * n for _, each, n, _ in steps)

# The two pictures: who, and when each does what. In the app it is by chance, under the same rule: never more than two at once (QUIET ones don't count).
LOOP, FPS = 24, 10
QUIET = ('blink', 'loaf', 'bask')
SHOW = {
    'day': (False, {
        'ollie': [(1, 'ball'), (12.5, 'blink'), (20, 'scratch')],
        'miso':  [(3, 'blink'), (10.7, 'wash'), (14, 'react'), (21.2, 'swish')],
        'mango': [(2, 'blink'), (6.8, 'sidle'), (12, 'preen'), (22.5, 'blink')],
        'moth':  [(3.5, 'blink'), (11.4, 'blink'), (17, 'lookRound')],
        'zest':  [(1.5, 'bask'), (15.3, 'pushups'), (17.6, 'stroll')]}),
    'dusk': (True, {
        'biscuit': [(2, 'blink'), (9.5, 'lookBack'), (13, 'blink'), (19, 'sniff')],
        'clover':  [(1, 'stroll'), (11.5, 'loaf'), (20, 'blink')],
        'kiwi':    [(1.8, 'stretch'), (6, 'blink'), (13.5, 'preen')],
        'bramble': [(4, 'lookRound'), (8, 'blink'), (17, 'fluff')],
        'rumble':  [(7.2, 'bask'), (19.4, 'stroll')]}),
}
REACTION = {'cat': [0, .35, .7, 1.0, 1.4, 2.0, 2.3, 2.6]}

def ball_dx(t):
    """After the nudge: rolls into the tree's foot, comes gently back."""
    if not 0 < t < 3.9: return 0
    return round(33 * t / .7 * (1.4 - .4 * t / .7)) if t < .7 else round(33 * (1 - (t - .7) / 3.2) ** 2)

def shadow(img, plain, colour, x, y, rx, ry):
    for j in range(int(y - ry), int(y + ry) + 1):
        for i in range(int(x - rx), int(x + rx) + 1):
            if ((i - x) / rx) ** 2 + ((j - y) / ry) ** 2 <= 1 and img[j][i] in plain: img[j][i] = colour

def frames(key):
    dusk, who = SHOW[key]; pal = DUSK if dusk else DAY
    base = garden(dusk, dog=None, ball=False); plain = {pal['g'], LIT['g']}
    ball = [[k and (dim(k) if dusk else k) for k in r] for r in thing('ball')]
    title(base, ["Who's coming", 'home with you?'], dusk); buttons(base, 'Show me others', 'Skip')
    for f in range(LOOP * FPS):
        t = f / FPS; img = [r[:] for r in base]; drawn = []; bdx = 0; busy = 0
        for n, acts in who.items():
            s = SPECIES[n]; k, dx, left = IDLE[s], 0, False
            for at, act in acts:
                if act == 'react':
                    ts = REACTION[s]
                    if at <= t < at + ts[-1]: k = REACT[s][max(i for i, a in enumerate(ts) if at + a <= t)]; busy += 1
                    continue
                if act == 'ball': bdx = ball_dx(t - at - sum(e * m for _, e, m, _ in WAIT[s][act][:3]) - .1)
                if t >= at and (p := play(WAIT[s][act], t - at, s in ('dog', 'cat', 'lizard'))): k, dx, left = p; busy += act not in QUIET
            g = get(n, k); drawn.append((s, flip(g) if left else g, dx))
        assert busy <= 2, (key, t, busy)
        for s, g, dx in drawn:
            if s == 'dog': shadow(img, plain, pal['z'], SPOTS[s][0] - 4 + dx, 158, 21, 2.2)
        shadow(img, plain, pal['z'], 208 + bdx, 160, 6, 1.4); paste(img, ball, BALL[0] + bdx, BALL[1])
        for s, g, dx in drawn: x, y = SPOTS[s]; paste(img, g, x + dx - len(g[0]) // 2, y - FEET[s])
        if dusk:
            for i, (x, y, b) in enumerate(FIREFLIES):                                                 # each glows slowly in its own time
                paste(img, firefly((b + int((t * 5 / 4 + i) % 3)) % 3), x - 1, y - 1)
        if key == 'day':                                                                             # the pointer drifts in, rests on the cat, drifts off
            u = min(1, max(0, (t - 12.6) / 1.3)) - min(1, max(0, (t - 16.8) / 1.3))
            cursor(img, round(196 - 88 * u), round(112 - 26 * u))
        yield window(img, dusk)

def check():
    for n in (n for n, s in SPECIES.items() if s == 'dog'):                                            # every dog's nose reaches the ball, and doesn't sink into it
        nose = max(x for r in pet(n, 88)[FEET['dog'] - 8:FEET['dog']] for x, k in enumerate(r) if k) + SPOTS['dog'][0] - 24 + 13
        assert abs(BALL[0] - nose) <= 3, (n, nose)
    for s, acts in WAIT.items():
        used = {k for a in acts.values() for fs, *_ in a for k in fs}
        for r in (REACT[s], REACT['crested'] if s == 'bird' else []): assert not used & (set(r) - {IDLE[s]}), s
        for name, a in acts.items(): assert [0] + [to for *_, to in a if to is not None] == [0] or [to for *_, to in a if to is not None][-1] == 0, name   # everyone ends where they began

if __name__ == '__main__':
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    check()
    strips([(''.join(' ' + c.lower() if c.isupper() else c for c in act).capitalize(), n, [IDLE[s]] + [k for fs, *_ in steps for k in fs][:7])
            for n, s in (('ollie', 'dog'), ('miso', 'cat'), ('mango', 'bird'), ('moth', 'owl'), ('zest', 'lizard')) for act, steps in WAIT[s].items()], 2, root + '/onboarding-waiting.png', columns=3)
    for key in SHOW:
        p = None
        for img in frames(key):
            h, w = len(img), len(img[0])
            if not p: p = subprocess.Popen(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{w}x{h}', '-r', str(FPS), '-i', '-', '-vf',
                                            'scale=iw*2:ih*2:flags=neighbor,split[a][b];[a]palettegen=reserve_transparent=0[p];[b][p]paletteuse=dither=none', '-loop', '0', f'{root}/onboarding-alive-{key}.gif'], stdin=subprocess.PIPE)
            p.stdin.write(bytes(int((k or '#DCD3C4')[i:i + 2], 16) for r in img for k in r for i in (1, 3, 5)))
        p.stdin.close(); assert p.wait() == 0
