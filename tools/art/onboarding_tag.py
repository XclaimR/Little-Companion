# The brass name tag (large, to type on; tiny, hung on each home), the buttons, and the note beside the paw.
# python3 onboarding_tag.py tools/art -> onboarding-tags.png (large tags with the three marks, then the five homes wearing the tiny one)
#                                        onboarding-note.png (the note on a Mac and on Windows, unticked and ticked)
# In the app the letters are typed, in any language: draw them with a real font where pixel_font has no glyph, stamped the same way (STAMP).
import math, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0] or '.')
from cat_sheet import save_png
from onboarding_garden import thing, paste, text, flip
from pixel_font import GLYPHS, width

BRASS = dict(o='#4A2E18', L='#F2DCA0', b='#E8C24A', B='#F2C14E', s='#C99A2E', d='#A8743F', w='#F4F7E6', k='#6B4A30', h='#2A1810', c='#C9B48E', C='#8A6A4A')
STAMP = ('#5A3420', '#F2DCA0')          # a dark letter with a light edge below and to the right: pressed in, lit from the top left
MARKS = {
    'paw': ['.....##..##.....', '....####.####...', '....####.####...', '.##..###.###.##.', '####..#...#.####', '####...###..####', '.##..#######.##.',
            '....#########...', '...###########..', '...###########..', '...###########..', '....####.####...'],
    'feather': ['..............##.', '............####.', '..........######.', '.........####.##.', '.......#####.###.', '......#####.###..', '.....##.##.####..',
                '....####.#.##....', '....###.####.....', '...###.###.......', '...##.##.........', '....#............', '...#.............', '..#..............', '.#...............'],
    'leaf': ['......#......', '.....###.....', '....#####....', '...###.###...', '..####.####..', '.####...####.', '.#####.#####.', '.###.#.#.###.', '.####...####.',
             '..####.####..', '...###.###...', '....##.##....', '......#......', '......#......'],
}
TINY = {'paw': ['..##.##..', '..##.##..', '##.....##', '##.###.##', '..#####..', '.#######.', '.###.###.', '.........'],
        'feather': ['.......##', '.....####', '....####.', '..#.####.', '..#####..', '..###....', '.#.......', '#........'],
        'leaf': ['....#....', '...###...', '..##.##..', '.###.###.', '.###.###.', '..##.##..', '...#.#...', '....#....']}
MARK_OF = {'dog': 'paw', 'cat': 'paw', 'bird': 'feather', 'owl': 'feather', 'lizard': 'leaf'}

def stamp(img, pts):
    pts = set(pts)
    for x, y in pts:
        if (x + 1, y + 1) not in pts: img[y + 1][x + 1] = STAMP[1]
    for x, y in pts: img[y][x] = STAMP[0]

def letters(s, x, y):
    pts = []
    for ch in s:
        for i, bits in enumerate(GLYPHS[ch]): pts += [(x + i, y + j) for j in range(9) if bits >> j & 1]
        x += len(GLYPHS[ch]) + 1
    return pts, x

def disc(size, rim, rows):
    """A round brass plate: a raised rim lit from the top left, a flat field, a slim shadow where the rim meets it."""
    g = [[None] * size for _ in range(rows)]; c = size / 2
    for y in range(size):
        for x in range(size):
            dx, dy = x + .5 - c, y + .5 - c; r = math.hypot(dx, dy); lit = (dx + dy) / max(r, .1) / 1.414
            if r > c: continue
            k = 'b'
            if r > c - 1.05: k = 'o'
            elif r > c - 1 - rim: k = 'L' if lit < -.45 else 'd' if lit > .75 else 's' if lit > .25 else 'b'
            elif rim > 1 and r > c - 2.1 - rim: k = 's' if lit < -.2 else 'L' if lit > .5 else 's'
            elif rim > 1 and c - 8 < r < c - 5.5 and lit < -.86 or rim > 1 and c - 8 < r < c - 5.5 and -.8 < lit < -.76: k = 'L'   # a glint, top left
            g[y][x] = k
    return g

TAG_W, TAG_H, TOP = 104, 114, 10        # the plate starts TOP rows down; above it, the ring it hangs by
NAME_Y = TOP + 66                        # the letters' baseline: the line to type on is just under it
def large(species, name='', caret=False):
    g = [[None] * TAG_W for _ in range(TOP)] + disc(TAG_W, 4, TAG_W)
    cx = TAG_W // 2
    for y in range(-3, 4):
        for x in range(-3, 4):
            if x * x + y * y <= 10: g[TOP + 8 + y][cx + x] = 'h' if x * x + y * y <= 5 else 'd'      # the hole
    for y in range(TOP + 13):                                               # the ring through it: in front on the left, behind the plate on the right
        for x in range(cx - 8, cx + 9):
            d = math.hypot(x - cx, y - 11)
            if 6.4 < d <= 9.4 and y <= TOP + 8 and not (x > cx and g[y][x]): g[y][x] = 'o' if d > 8.5 or d < 7.2 else 'L' if x < cx else 's'
    img = [[k and BRASS[k] for k in r] for r in g]
    m = MARKS[MARK_OF[species]]
    stamp(img, [(cx - 8 + x, TOP + 28 + y) for y, r in enumerate(m) for x, k in enumerate(r) if k == '#'])
    big = 2 if width(name) * 2 <= 76 else 1                                 # a short name is stamped large, a long one small: always one line
    pts, x1 = letters(name, 0, 0); x0, y0 = cx - x1 * big // 2, NAME_Y - 7 * big; x1 = x0 + x1 * big
    stamp(img, [(x0 + x * big + i, y0 + y * big + j) for x, y in pts for i in range(big) for j in range(big)])
    for x in range(cx - 40, cx + 41): img[NAME_Y + 7][x] = BRASS['s']; img[NAME_Y + 8][x] = BRASS['L']   # the line to type on
    if caret:
        for y in range(y0 - 1, NAME_Y + 2): img[y][min(x1 + 1, cx + 43)] = STAMP[0]
    return img

def tiny(species):
    """15x19: a loop of cord and the plate, with the same mark. Too small for the name: it's a sign that someone lives here."""
    g = [[None] * 15 for _ in range(4)] + disc(15, 1, 15)
    for x, y in ((7, 0), (6, 1), (8, 1), (6, 2), (8, 2), (7, 3), (7, 4)): g[y][x] = 'o'
    img = [[k and BRASS[k] for k in r] for r in g]
    m = TINY[MARK_OF[species]]
    for y, r in enumerate(m):
        for x, k in enumerate(r):
            if k == '#': img[8 + y][3 + x] = STAMP[0]
    return img
# where the loop's top goes, in the home's own pixels
HANG = {'dog': (34, 18), 'cat': (27, 23), 'bird': (42, 54), 'owl': (7, 53), 'lizard': (47, 8)}
def home(species):
    """A home wearing its tag, as one picture."""
    if species == 'dog': g = thing('kennelBack'); paste(g, thing('kennelFront'), 0, 0)
    else: g = thing({'cat': 'catTree', 'bird': 'tree', 'owl': 'oak', 'lizard': 'lizRockWarm'}[species])
    if species == 'lizard':                                                 # nothing to hang it from: a cord looped over the slab
        x, y = HANG[species]
        for yy in range(5, y + 1): g[yy][x + 7] = BRASS['o']
    paste(g, tiny(species), *HANG[species])
    return g

# ---------------------------------------------------------------- buttons and the note
INK, PAPER, EDGE, FOLD = '#3B2418', '#F4ECDD', '#C9B48E', '#D6C7AE'
def button(label, primary=False, pad=9):
    w, h = width(label) + 2 * pad, 18
    face, lit, dark, ink = ('#A8443B', '#C9564B', '#7A3A22', '#F4ECDD') if primary else ('#F4ECDD', '#FFFFFF', '#C9B48E', INK)
    g = [[None if (x in (0, w - 1)) and (y in (0, h - 1)) else INK if x in (0, w - 1) or y in (0, h - 1) else lit if y == 1 else dark if y >= h - 3 else face
          for x in range(w)] for y in range(h)]
    text(g, label, pad, 5, ink)
    return g

PAW = ['..##.##..', '..##.##..', '##.....##', '##.###.##', '..#####..', '.#######.', '.#######.', '..##.##..']
def paw(colour): return [[colour if k == '#' else None for k in r] for r in PAW]
def tick_box(on):
    g = [[INK if x in (0, 10) or y in (0, 10) else '#FFFFFF' for x in range(11)] for y in range(11)]
    if on:
        for x, y in ((2, 5), (3, 6), (4, 7), (5, 6), (6, 5), (7, 4), (8, 3)):
            for d in (0, 1): g[y + d][x] = '#357544'
    return g
NOTE_LINES = ['Change, hide or', 'say goodbye here.']
def note(ticked=False, windows=False):
    """A slip of paper with a little pointer to the paw: up to the menu bar on a Mac, down to the taskbar on Windows."""
    lines = NOTE_LINES + (['No    ? Look under'] if windows else [])
    w, body = (136 if windows else 118), 14 + 12 * len(lines) + 19; tip = 6; h = body + tip
    top = 0 if windows else tip; at = w - 20
    g = [[None] * w for _ in range(h)]
    for y in range(body):
        for x in range(w):
            if x in (0, w - 1) and y in (0, body - 1): continue
            g[top + y][x] = INK if x in (0, w - 1) or y in (0, body - 1) else EDGE if y == body - 2 or x == w - 2 else PAPER
    for i in range(tip + 1):                                                # the pointer
        y = (body - 1 + i) if windows else (tip - i); half = tip - i
        for x in range(-half, half + 1):
            if 0 <= y < h: g[y][at + x] = INK if abs(x) == half else PAPER
    for i, l in enumerate(lines): text(g, l, 10, top + 9 + 12 * i, INK)
    if windows:
        paste(g, paw(INK), 25, top + 32)
        x = 10 + width(lines[-1]) + 5
        for i in range(4):                                                  # Windows' own ^, as big as it is on the taskbar
            for dx in (0, 1): g[top + 38 - i][x + i + dx] = g[top + 38 - i][x + 7 - i - dx] = INK
    y = top + 9 + 12 * len(lines) + 3
    for x in range(10, w - 10): g[y - 3][x] = FOLD
    paste(g, tick_box(ticked), 10, y + 1); text(g, 'Open at login', 26, y + 3, INK)
    return g

if __name__ == '__main__':
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    bg = '#E7E1D6'
    img = [[bg] * 430 for _ in range(236)]
    for i, (s, n, caret) in enumerate((('dog', 'Ollie', True), ('bird', 'Mango', False), ('lizard', 'Duchess', False), ('cat', 'Marmalade Moon', False))): paste(img, large(s, n, caret), 4 + i * 107, 4)
    x = 6
    for s in ('dog', 'cat', 'bird', 'owl', 'lizard'):
        g = home(s); paste(img, g, x, 230 - len(g)); x += len(g[0]) + 20
    save_png(root + '/onboarding-tags.png', img, scale=3)
    img = [[bg] * 270 for _ in range(152)]
    paste(img, note(), 6, 6); paste(img, note(True), 136, 6); paste(img, note(windows=True), 6, 74)
    save_png(root + '/onboarding-note.png', img, scale=4)
