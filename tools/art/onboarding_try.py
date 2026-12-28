# Try the garden for real: a window of its own, at desktop size, that doesn't touch the app or its saves.
# python3 tools/art/onboarding_try.py          -> builds and opens it (D: day or dusk, Esc or Skip: close)
# python3 tools/art/onboarding_try.py --check  -> ten simulated minutes without a window, and a picture of pointing at the cat mid-stroll
# Only the garden: choosing, naming and the way out come with the app itself.
import json, os, subprocess, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0] or '.')
from onboarding_garden import W, SPECIES, SPOTS, FEET, IDLE, FIREFLIES, BALL, DAY, DUSK, LIT, garden, firefly, thing, dim
from onboarding_frames import get
from onboarding_mockups import title, buttons
from onboarding_tag import button
from onboarding_waiting import WAIT, QUIET, check

# Pointing at a pet: (frames and seconds once, then what repeats while the pointer stays)
HAPPY = {
    'dog': ([(11, .25)], [(59, .14), (60, .14)]),
    'cat': ([(38, .3), (39, .3)], [('tailUpHalf', 1.4), ('tailUpShut', .6), ('tailUpHalf', .3), (39, 1.2)]),
    'bird': ([], [('perkUp', .4), ('perkHopA', .12), ('perkHopB', .2), ('perkUp', 1.8)]),
    'crested': ([], [(1, .4), (9, .12), (10, .2), (1, 1.8)]),
    'owl': ([], [(1, .3), (5, 1.1), (1, .3), (6, 1.1)]),
    'lizard': ([], [('lookUp', .7), ('lookUpTongue1', .12), ('lookUpTongue2', .2), ('lookUpTongue1', .12), ('lookUp', 1.2)]),
}
blob, index = bytearray(), {}
def put(name, g):
    index[name] = [len(blob), len(g[0]), len(g)]
    for r in g:
        for k in r: blob.extend(bytes(int(k[i:i + 2], 16) for i in (1, 3, 5)) + b'\xff' if k else b'\0\0\0\0')

if __name__ == '__main__':
    check(); here = os.path.dirname(os.path.abspath(__file__)); out = here + '/build/try'; os.makedirs(out, exist_ok=True)
    ball = thing('ball'); rgb = lambda h: [int(h[i:i + 2], 16) for i in (1, 3, 5)]
    for name, dusk in (('day', False), ('dusk', True)):
        img = garden(dusk, dog=None, ball=False); title(img, ["Who's coming", 'home with you?'], dusk); buttons(img, 'Show me others', 'Skip')
        put(name, img); put('ball-' + name, [[k and (dim(k) if dusk else k) for k in r] for r in ball])
    for i in range(3): put(f'fly{i}', firefly(i))
    pets = {}
    for n, s in SPECIES.items():
        happy = HAPPY['crested' if n in ('mango', 'pearl') else s]
        for k in {IDLE[s], *(k for a in WAIT[s].values() for fs, *_ in a for k in fs), *(k for part in happy for k, _ in part)}: put(f'{n}/{k}', get(n, k))
        pets[n] = dict(species=s, intro=[[str(k), t] for k, t in happy[0]], loop=[[str(k), t] for k, t in happy[1]])
    a, b = button('Show me others'), button('Skip')
    json.dump(dict(images=index, pets=pets, quiet=QUIET, flies=FIREFLIES, ball=BALL, spots={s: [*SPOTS[s], FEET[s]] for s in SPOTS}, idle={s: str(k) for s, k in IDLE.items()},
                   wait={s: {n: [dict(frames=[str(f) for f in fs], each=e, n=c, to=to) for fs, e, c, to in st] for n, st in acts.items()} for s, acts in WAIT.items()},
                   plain=[[rgb(p['g']), rgb(LIT['g'])] for p in (DAY, DUSK)], shade=[rgb(DAY['z']), rgb(DUSK['z'])],
                   others=[(W - len(a[0])) // 2, 168, len(a[0]), len(a)], skip=[W - 12 - len(b[0]), 168, len(b[0]), len(b)]), open(out + '/garden.json', 'w'))
    open(out + '/garden.bin', 'wb').write(blob)
    subprocess.run(['swiftc', '-O', '-o', out + '/garden', here + '/onboarding_try.swift'], check=True)
    sys.exit(subprocess.run([out + '/garden', out, *sys.argv[1:]]).returncode)
