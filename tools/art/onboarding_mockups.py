# The onboarding put together, one picture per step, in the design's own words (docs/onboarding-design.md).
# python3 onboarding_mockups.py tools/art -> onboarding-1-garden-day.png, -2-garden-dusk.png, -3-naming.png, -4-leaving.png, -5-note.png
# 3 device pixels per art pixel: the size it has on a Retina screen (1.5 pt per art pixel).
import sys
sys.path.insert(0, __file__.rsplit('/', 1)[0] or '.')
from cat_sheet import save_png
from onboarding_garden import W, H, SPECIES, SPOTS, FEET, garden, fireflies, with_pets, pet, stand, paste, text, thing
from onboarding_frames import get
from onboarding_tag import INK, large, button, home, note, paw, TAG_W
from pixel_font import width

BAR = 18                                 # the title bar: 27 pt
def window(scene, dusk=False):
    """An ordinary titled window (so closing, moving and Esc work as people expect) round the scene."""
    bar, line = ('#33303A', '#121016') if dusk else ('#F4EDE0', '#8A7A68')
    g = [[line] * (W + 2)] + [[line] + [bar] * W + [line] for _ in range(BAR)] + [[line] + r + [line] for r in scene] + [[line] * (W + 2)]
    for y, n in ((0, 3), (1, 1), (2, 1)):                                    # rounded corners
        for x in range(n):
            for yy in (y, len(g) - 1 - y): g[yy][x] = g[yy][W + 1 - x] = None
    for x, y in ((1, 1), (2, 1), (1, 2)):
        for yy in (y, len(g) - 1 - y): g[yy][x] = g[yy][W + 1 - x] = line
    for i, c in enumerate(('#E05A4F', '#F2C14E', '#5FA05A')):
        for y, r in enumerate(('.###.', '#####', '#####', '#####', '.###.')):
            for x, k in enumerate(r):
                if k == '#': g[7 + y][9 + 12 * i + x] = c
    return g

ARROW = ['#.........', '##........', '#o#.......', '#oo#......', '#ooo#.....', '#oooo#....', '#ooooo#...', '#oooooo#..', '#ooo####..', '#o#oo#....', '##.#oo#...', '#...#oo#..', '.....##...']
def cursor(img, x, y): paste(img, [[{'#': '#1D1922', 'o': '#FFFFFF'}.get(k) for k in r] for r in ARROW], x, y)
def title(img, lines, dusk=False):
    for i, l in enumerate(lines): text(img, l, 14, 10 + 20 * i, '#F4ECDD' if dusk else INK, 2)
def buttons(img, left, right, primary=False, x=None):
    a, b = button(left), button(right, primary)
    paste(img, a, (W - len(a[0])) // 2 if x is None else x, 168); paste(img, b, W - 12 - len(b[0]), 168)

def desktop(w, h, floor):
    """A plain warm wallpaper with the Dock's top edge as the floor."""
    img = [['#DCD3C4'] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if y > h * .42 + 26 * ((x - w * .3) / (w * .7)) ** 2: img[y][x] = '#D3C4AC'
            if y >= floor: img[y][x] = '#4C4856' if y == floor else '#33303A'
    return img
def fade(img, g, x, y, t):
    """Paste at strength t: something fading in, or a moment just gone."""
    for j, r in enumerate(g):
        for i, k in enumerate(r):
            if k and 0 <= y + j < len(img) and 0 <= x + i < len(img[0]):
                a = img[y + j][x + i]; img[y + j][x + i] = '#' + ''.join(f'{round(int(a[n:n + 2], 16) * (1 - t) + int(k[n:n + 2], 16) * t):02X}' for n in (1, 3, 5))
def on_desk(g, w, h, x, y):
    img = desktop(w, h, h + 9); paste(img, g, x, y); return img

DW, DH, FLOOR, WX, WY = 440, 296, 280, 16, 10
def garden_step(dusk, names, happy):
    img = garden(dusk); with_pets(img, names, happy)
    if dusk: fireflies(img)
    title(img, ["Who's coming", 'home with you?'], dusk); buttons(img, 'Show me others', 'Skip')
    return img
def day():
    img = garden_step(False, ('ollie', 'miso', 'mango', 'moth', 'zest'), {'ollie': get('ollie', 60)})
    cursor(img, 154, 146); return on_desk(window(img), 346, 235, 12, 12)
def dusk():
    img = garden_step(True, ('biscuit', 'clover', 'kiwi', 'bramble', 'rumble'), {'clover': get('clover', 'tailUpShut')})
    cursor(img, 112, 86); return on_desk(window(img, True), 346, 235, 12, 12)
def naming():
    img = garden(dog=124, ball=False); stand(img, pet('ollie', 11), 'dog', 124, 158)
    title(img, ['What will you', 'call them?']); buttons(img, 'Choose again', 'Bring them home', True, x=62)
    tx = 222
    for y in range(38, 48): img[y][tx - 1] = '#3B2418'; img[y][tx] = '#C9B48E'      # the cord it hangs by, out of the leaves
    paste(img, large('dog', 'Ollie', True), tx - TAG_W // 2, 46)
    d = desktop(DW, DH, FLOOR); paste(d, window(img), WX, WY)
    k = home('dog'); bare = thing('kennelBack'); paste(bare, thing('kennelFront'), 0, 0); fade(d, bare, 362, FLOOR - len(k), .5)
    return d
def leaving():
    img = garden(dog=None)
    title(img, ['They do their', 'own thing.', 'Just let them', 'settle in.'])
    d = desktop(DW, DH, FLOOR); paste(d, window(img), WX, WY)
    k = thing('kennelBack'); paste(k, thing('kennelFront'), 0, 0); paste(d, k, 362, FLOOR - len(k))   # its tag goes up once the window has closed
    for x, y in ((150, 186), (161, 186), (172, 186), (183, 186), (194, 186), (206, 184), (217, 180), (228, 178), (240, 178), (252, 181), (264, 187), (322, 240), (327, 250), (330, 260), (331, 270)):
        paste(d, [['#F4ECDD', '#F4ECDD'], ['#A8875A', '#A8875A']], x, y)               # the way it goes: for this picture only
    paste(d, get('ollie', 73), 268, 200)
    return d
def paw_note():
    w, h, floor = 300, 200, 184
    d = desktop(w, h, floor)
    for y in range(16):
        for x in range(w): d[y][x] = '#F4EDE0' if y < 15 else '#D3C4AC'
    n = note(); at = 214
    paste(d, paw(INK), at - 4, 4); text(d, '10:24', 262, 4, INK)
    paste(d, n, at - (len(n[0]) - 20), 17)
    k = home('dog'); paste(d, k, 24, floor - len(k)); stand(d, pet('ollie', 3), 'dog', 124, floor)
    return d

if __name__ == '__main__':
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    for name, f in (('1-garden-day', day), ('2-garden-dusk', dusk), ('3-naming', naming), ('4-leaving', leaving), ('5-note', paw_note)):
        save_png(f'{root}/onboarding-{name}.png', f(), scale=3)
