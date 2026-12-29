# The onboarding art the app carries: every picture the garden, the tag, the way home and the note need.
# python3 tools/art/onboarding_bundle.py -> Sources/LittleCompanion/Resources/garden.png (all pictures' pixels end to end, 320 a row) and garden.json (where each is, and how everyone moves)
import json, os, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0] or '.')
from bird_sheet import write_png
from onboarding_garden import W, H, SPECIES, SPOTS, FEET, IDLE, FIREFLIES, BALL, DAY, DUSK, LIT, garden, firefly, thing, dim, paste
from onboarding_frames import get, WAY_OUT
from onboarding_mockups import title, buttons
from onboarding_tag import button, large, tiny, note, HANG, BRASS, TAG_W
from pixel_font import GLYPHS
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
# How each comes and goes: frames, seconds each, px a second, where it's out of sight (from its spot), the frame it lands in
MOVE = {'dog': ([6, 7], .123, 87, (176, 0), 0), 'cat': ([20, 21], .123, 87, (-131, 0), 0), 'bird': ([14, 15, 16, 15], .083, 110, (-60, -130), 18), 'owl': ([16, 17, 18, 17], .125, 70, (52, -50), 20), 'lizard': ([1, 2, 3, 4], .067, 50, (-72, 0), 0)}
FRONT, TAG = (124, 158), (222 - TAG_W // 2, 46)
SLIP = (146, 28, 152, 164)                    # the part of the naming picture that is the Rename window: x, y, width, height
blob, index = [], {}
def put(name, g):
    index[name] = [len(blob) * 4, len(g[0]), len(g)]
    blob.extend((*(int(k[i:i + 2], 16) for i in (1, 3, 5)), 255) if k else (0, 0, 0, 0) for r in g for k in r)

if __name__ == '__main__':
    check(); out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../Sources/LittleCompanion/Resources')
    ball = thing('ball'); rgb = lambda h: [int(h[i:i + 2], 16) for i in (1, 3, 5)]; done = button('Done', True)
    for name, dusk in (('day', False), ('dusk', True)):
        img = garden(dusk, dog=None, ball=False); title(img, ["Who's coming", 'home with you?'], dusk); buttons(img, 'Show me others', 'Skip')
        put(name, img); put('ball-' + name, [[k and (dim(k) if dusk else k) for k in r] for r in ball])
        img = garden(dusk, dog=None, ball=False)
        for y in range(28, 48): img[y][221] = '#3B2418'; img[y][222] = '#C9B48E'      # the tag's cord
        x, y, w, h = SLIP; slip = [r[x:x + w] for r in img[y:y + h]]; paste(slip, done, (w - len(done[0])) // 2, h - 24); put('rename-' + name, slip)
        img = garden(dusk, dog=None, ball=False); title(img, ['What will you', 'call them?'], dusk); buttons(img, 'Choose again', 'Bring them home', True, x=62)
        for y in range(38, 48): img[y][221] = '#3B2418'; img[y][222] = '#C9B48E'
        put('naming-' + name, img)
        img = garden(dusk, dog=None); title(img, ['They do their', 'own thing.', 'Just let them', 'settle in.'], dusk); put('leaving-' + name, img)
    hang = {}
    for s in SPOTS:
        put('tag-' + s, large(s)); cord = 3 if s == 'lizard' else 0     # over the rock's slab it needs a longer cord
        g = [[BRASS['o'] if x == 7 else None for x in range(15)] for _ in range(cord)] + tiny(s)
        put('hang-' + s, g); hang[s] = [HANG[s][0], HANG[s][1] - cord]
    for i in range(3): put(f'fly{i}', firefly(i))
    put('note', note()); put('note-ticked', note(True)); put('note-windows', note(windows=True)); put('note-windows-ticked', note(True, True))
    pets = {}
    for n, s in SPECIES.items():
        happy = HAPPY['crested' if n in ('mango', 'pearl') else s]
        for k in sorted({IDLE[s], *(k for a in WAIT[s].values() for fs, *_ in a for k in fs), *(k for part in happy for k, _ in part), *MOVE[s][0], MOVE[s][4], *WAY_OUT[s], *([24] if s == 'cat' else []), *([26] if s == 'lizard' else []), *(WAY_OUT['clumsy'] if n == 'mochi' else []), *([83] if s == 'dog' else [])}, key=str): put(f'{n}/{k}', get(n, k))
        pets[n] = dict(species=s, intro=[[str(k), t] for k, t in happy[0]], loop=[[str(k), t] for k, t in happy[1]])
    a, b, c, d = button('Show me others'), button('Skip'), button('Choose again'), button('Bring them home', True)
    json.dump(dict(images=index, pets=pets, quiet=QUIET, flies=FIREFLIES, ball=BALL, spots={s: [*SPOTS[s], FEET[s]] for s in SPOTS}, idle={s: str(k) for s, k in IDLE.items()},
                   wait={s: {n: [dict(frames=[str(f) for f in fs], each=e, n=c, to=to) for fs, e, c, to in st] for n, st in acts.items()} for s, acts in WAIT.items()},
                   plain=[[rgb(p['g']), rgb(LIT['g'])] for p in (DAY, DUSK)], shade=[rgb(DAY['z']), rgb(DUSK['z'])],
                   others=[(W - len(a[0])) // 2, 168, len(a[0]), len(a)], skip=[W - 12 - len(b[0]), 168, len(b[0]), len(b)],
                   again=[62, 168, len(c[0]), len(c)], bring=[W - 12 - len(d[0]), 168, len(d[0]), len(d)],
                   done=[(SLIP[2] - len(done[0])) // 2, SLIP[3] - 24, len(done[0]), len(done)], renameTag=[TAG[0] - SLIP[0], TAG[1] - SLIP[1]], hang=hang,
                   tick=[10, 42, 98, 13], notePoint=len(note()[0]) - 20, tickWindows=[10, 48, 116, 13], notePointWindows=len(note(windows=True)[0]) - 20, glyphs=GLYPHS, tag=TAG, front=FRONT,
                   move={s: dict(frames=[str(f) for f in fs], each=e, speed=v, out=out_, land=str(land)) for s, (fs, e, v, out_, land) in MOVE.items()}), open(out + '/garden.json', 'w'), sort_keys=True)
    blob += [(0, 0, 0, 0)] * (-len(blob) % W)
    write_png(out + '/garden.png', [blob[i:i + W] for i in range(0, len(blob), W)], W, len(blob) // W)
