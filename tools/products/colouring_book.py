"""Makes the Shiba Colouring & Activity Book (30 A4 pages, PDF).

Run from the repo root:  python3 tools/products/colouring_book.py OUT_DIR
Writes OUT_DIR/golden-paw-colouring-book.pdf and a shop preview JPEG.
The PDF itself is sold through Stripe, so it is not kept in this public repo.
"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else '.')
OUT.mkdir(parents=True, exist_ok=True)
ROOT = Path(__file__).resolve().parents[2]
A = ROOT / 'assets'
FONT = str(A / 'fonts' / 'Outfit-Variable.ttf')
DPI = 200
W, H = int(8.27 * DPI), int(11.69 * DPI)  # A4
M = 120  # page margin
GOLD = (201, 162, 39)
INK = (30, 30, 30)
GREY = (120, 120, 120)
rng = random.Random(7)

STAGES = [
    ('Baby', 'shiba_baby', 'Puppies are born with their eyes closed. They open them at about two weeks old.'),
    ('Toddler', 'shiba_toddler', 'Young puppies sleep for up to 20 hours a day. Growing is hard work!'),
    ('Puppy', 'shiba_puppy', 'Puppies have 28 baby teeth. Adult dogs have 42.'),
    ('Child', 'shiba_child', "A dog's nose print is unique, just like a human fingerprint."),
    ('Teen', 'shiba_teen', 'Dogs can hear sounds that are far too high for people to hear.'),
    ('Young adult', 'shiba_young_adult', 'A wagging tail held high usually means a happy, confident dog.'),
    ('Adult', 'shiba_adult', 'Dogs sweat through the pads of their paws.'),
    ('Old dog', 'old_dog', 'Older dogs love soft beds, gentle walks and lots of cuddles.'),
]


def font(size, weight=500):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_axes([weight])
    except Exception:
        pass
    return f


def new_page():
    return Image.new('RGB', (W, H), 'white')


def footer(img, n):
    d = ImageDraw.Draw(img)
    d.text((W / 2, H - 70), f'Golden Paw · goldenpaw.dog · {n}', font=font(26, 400), fill=GREY, anchor='mm')


def title(img, text, sub=None, y=150):
    d = ImageDraw.Draw(img)
    d.text((W / 2, y), text, font=font(78, 800), fill=INK, anchor='mm')
    if sub:
        wrap_center(d, sub, y + 85, font(36, 400), GREY, W - 2 * M)


def wrap_center(d, text, y, f, fill, width, gap=10):
    words, lines, line = text.split(), [], ''
    for w in words:
        t = (line + ' ' + w).strip()
        if d.textlength(t, font=f) > width and line:
            lines.append(line)
            line = w
        else:
            line = t
    lines.append(line)
    for ln in lines:
        d.text((W / 2, y), ln, font=f, fill=fill, anchor='mt')
        y += f.size + gap
    return y


def load_rgba(path):
    return Image.open(path).convert('RGBA')


def line_art(rgba, dark_lines=True, step=48, min_edge=400):
    """Turns coloured art into clean black outlines on white."""
    a = np.array(rgba).astype(float)
    alpha = a[..., 3] / 255
    flat = a[..., :3] * alpha[..., None] + 255 * (1 - alpha[..., None])
    g = np.array(Image.fromarray(flat.astype(np.uint8)).convert('L')).astype(float)
    sil = alpha > 0.5
    dark = ((g < 90) & sil) if dark_lines else np.zeros_like(sil)
    if dark_lines:
        # Small dark bits (pupils, nose) stay solid; big dark patches become
        # outlines so they can be coloured in.
        lab, n = ndimage.label(dark)
        if n:
            sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
            big = np.isin(lab, np.where(sizes > 2500)[0] + 1)
            dark = (dark & ~big) | (big ^ ndimage.binary_erosion(big, iterations=3))
    siledge = sil ^ ndimage.binary_erosion(sil, iterations=4)
    q = (flat // step).astype(int)
    key = q[..., 0] * 100 + q[..., 1] * 10 + q[..., 2]
    edge = ((key != np.roll(key, 1, 0)) | (key != np.roll(key, 1, 1))) & sil
    lab, n = ndimage.label(edge)
    if n:
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        edge = np.isin(lab, np.where(sizes > min_edge)[0] + 1)
    lines = dark | siledge | edge
    lines = ndimage.binary_closing(lines, iterations=1)
    lab, n = ndimage.label(lines)
    if n:
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        lines = np.isin(lab, np.where(sizes > 80)[0] + 1)
    im = Image.fromarray(np.where(lines, 0, 255).astype(np.uint8))
    im = im.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1.6))
    im = im.point(lambda v: 0 if v < 150 else 255)
    bbox = Image.fromarray((~np.array(im, dtype=bool)).astype(np.uint8) * 255).getbbox()
    return im.crop(bbox) if bbox else im


def kennel_outline(size=1400):
    """A clean outline of the Golden Paw kennel, drawn for colouring."""
    img = Image.new('L', (size, int(size * 0.9)), 255)
    d = ImageDraw.Draw(img)
    s = size / 1000
    lw = int(9 * s)

    def P(*pts):
        return [(x * s, y * s) for x, y in pts]
    # walls and roof
    d.polygon(P((180, 420), (820, 420), (820, 820), (180, 820)), outline=0, width=lw)
    d.polygon(P((120, 440), (500, 130), (880, 440), (840, 470), (500, 190), (160, 470)), outline=0, width=lw)
    # roof planks
    for i in range(1, 6):
        t = i / 6
        x0, y0 = 120 + (500 - 120) * t, 440 + (130 - 440) * t
        x1, y1 = 160 + (500 - 160) * t, 470 + (190 - 470) * t
        d.line(P((x0, y0), (x1, y1)), fill=0, width=int(5 * s))
        x0, y0 = 880 - (880 - 500) * t, 440 - (440 - 130) * t
        x1, y1 = 840 - (840 - 500) * t, 470 - (470 - 190) * t
        d.line(P((x0, y0), (x1, y1)), fill=0, width=int(5 * s))
    # wall planks
    for y in range(480, 820, 68):
        d.line(P((180, y), (330, y)), fill=0, width=int(4 * s))
        d.line(P((670, y), (820, y)), fill=0, width=int(4 * s))
    # arched door
    d.rectangle(P((370, 560), (630, 820)), outline=0, width=lw)
    d.pieslice(P((370, 430), (630, 690)), 180, 360, fill=255, outline=0, width=lw)
    d.rectangle(P((370 + 5, 555), (630 - 5, 570)), fill=255)
    d.line(P((370, 560), (370, 820)), fill=0, width=lw)
    d.line(P((630, 560), (630, 820)), fill=0, width=lw)
    # bed inside
    d.rounded_rectangle(P((400, 740), (600, 805)), radius=int(25 * s), outline=0, width=int(6 * s))
    # name plate
    d.rounded_rectangle(P((380, 310), (620, 380)), radius=int(12 * s), outline=0, width=int(6 * s))
    d.text((500 * s, 345 * s), 'GOLDEN PAW', font=font(int(26 * s), 700), fill=0, anchor='mm')
    # paw weather vane
    d.line(P((500, 130), (500, 60)), fill=0, width=int(6 * s))
    for cx, cy, r in [(500, 40, 22), (470, 12, 10), (490, 0, 10), (512, 0, 10), (532, 12, 10)]:
        d.ellipse(P((cx - r, cy - r), (cx + r, cy + r)), outline=0, width=int(5 * s))
    # ground, bowl and bone
    d.line(P((60, 822), (960, 822)), fill=0, width=lw)
    d.chord(P((840, 760), (960, 860)), 180, 360, outline=0, width=int(6 * s))
    d.line(P((840, 810), (960, 810)), fill=0, width=int(6 * s))
    d.rounded_rectangle(P((70, 790), (150, 806)), radius=int(8 * s), outline=0, width=int(5 * s))
    for cx, cy in [(68, 788), (68, 808), (152, 788), (152, 808)]:
        d.ellipse(P((cx - 12, cy - 12), (cx + 12, cy + 12)), fill=255, outline=0, width=int(5 * s))
    return img.crop(Image.eval(img, lambda v: 255 - v).getbbox())


def paste_fit(page, art, box):
    x0, y0, x1, y1 = (int(v) for v in box)
    k = min((x1 - x0) / art.width, (y1 - y0) / art.height)
    art = art.resize((max(1, int(art.width * k)), max(1, int(art.height * k))), Image.LANCZOS)
    if art.mode == 'L':
        art = art.point(lambda v: 0 if v < 140 else 255)
    pos = (x0 + (x1 - x0 - art.width) // 2, y0 + (y1 - y0 - art.height) // 2)
    if art.mode == 'RGBA':
        page.paste(art, pos, art)
    else:
        page.paste(art.convert('RGB'), pos)
    return pos, art.size


# ---------------------------------------------------------------- pages
pages = []


def add(img):
    pages.append(img)
    footer(img, len(pages))


def cover():
    img = Image.new('RGB', (W, H), (28, 28, 28))
    d = ImageDraw.Draw(img)
    glow = Image.new('L', (W, H), 0)
    ImageDraw.Draw(glow).ellipse((200, 900, W - 200, H - 300), fill=140)
    glow = glow.filter(ImageFilter.GaussianBlur(220))
    img = Image.composite(Image.new('RGB', (W, H), GOLD), img, glow.point(lambda v: int(v * 0.5)))
    d = ImageDraw.Draw(img)
    logo = load_rgba(A / 'paw_logo_gold.png')
    logo.thumbnail((150, 150))
    img.paste(logo, ((W - logo.width) // 2, 170), logo)
    d.text((W / 2, 400), 'Golden Paw', font=font(70, 700), fill=GOLD, anchor='mm')
    d.text((W / 2, 560), 'Shiba Colouring', font=font(120, 800), fill=(245, 245, 245), anchor='mm')
    d.text((W / 2, 700), '& Activity Book', font=font(120, 800), fill=(245, 245, 245), anchor='mm')
    d.text((W / 2, 830), 'Colouring · Mazes · Word searches · Dot-to-dots · Puzzles', font=font(40, 400), fill=(210, 210, 210), anchor='mm')
    xs = [W * 0.2, W * 0.5, W * 0.8]
    for x, name in zip(xs, ['shiba_baby', 'shiba_young_adult', 'old_dog']):
        art = load_rgba(A / f'{name}_v2.png')
        art.thumbnail((520, 620))
        img.paste(art, (int(x - art.width / 2), H - 330 - art.height), art)
    d.rounded_rectangle((W / 2 - 330, H - 250, W / 2 + 330, H - 150), radius=50, fill=GOLD)
    d.text((W / 2, H - 200), '30 printable pages for all ages', font=font(42, 700), fill=(20, 20, 20), anchor='mm')
    pages.append(img)  # no footer on the cover


def welcome():
    img = new_page()
    title(img, 'Hello, dog lover! 🐾'.replace(' 🐾', ''), 'Welcome to the Golden Paw Shiba Colouring & Activity Book.')
    d = ImageDraw.Draw(img)
    y = 360
    body = [
        'Inside you will find our Golden Paw Shiba at every stage of life, from a sleepy baby to a wise old dog, ready for you to colour in. There are mazes, word searches, dot-to-dots and puzzles too, plus pages to draw and write about your own dog.',
        'Print the whole book, or just the pages you like. Print them as many times as you want for your family.',
        'Stuck on a puzzle? The answers are near the back.',
    ]
    for p in body:
        y = wrap_center(d, p, y, font(38, 400), INK, W - 2 * M - 60) + 30
    d.text((W / 2, y + 30), "What's inside", font=font(52, 700), fill=GOLD, anchor='mm')
    y += 100
    contents = [
        ('3–10', 'Colour the 8 life stages'), ('11–13', 'Colour the kennel, a golden paw and a big scene'),
        ('14–16', 'Mazes: easy, medium and tricky'), ('17–18', 'Word searches'), ('19–20', 'Dot-to-dots'),
        ('21–23', 'Puzzles: order, odd one out and counting'), ('24–26', 'Draw your dog, dog profile, design a collar'),
        ('27–28', 'Dog quiz and word scramble'), ('29', 'Answers'), ('30', 'Your certificate'),
    ]
    for num, text in contents:
        d.text((M + 120, y), num, font=font(36, 700), fill=INK, anchor='lm')
        d.text((M + 330, y), text, font=font(36, 400), fill=INK, anchor='lm')
        y += 62
    add(img)


def stage_pages():
    for name, file, fact in STAGES:
        img = new_page()
        title(img, f'Colour me in: {name}')
        art = line_art(load_rgba(A / f'{file}_v2.png'))
        paste_fit(img, art, (M, 300, W - M, H - 420))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((M, H - 360, W - M, H - 150), radius=30, outline=GOLD, width=5)
        d.text((W / 2, H - 320), 'Did you know?', font=font(36, 700), fill=GOLD, anchor='mm')
        wrap_center(d, fact, H - 280, font(34, 400), INK, W - 2 * M - 80)
        add(img)


def kennel_page():
    img = new_page()
    title(img, 'Colour the kennel', 'This is where your Shiba curls up for a nap.')
    paste_fit(img, kennel_outline(), (M, 340, W - M, H - 220))
    add(img)


def paw_page():
    img = new_page()
    title(img, 'Colour a golden paw', 'Golden paws peek out around Golden Paw. Make this one shine!')
    paste_fit(img, line_art(load_rgba(A / 'gpaw.png')), (M + 100, 360, W - M - 100, H - 300))
    add(img)


def scene_page():
    img = new_page()
    title(img, 'Home sweet home', 'Colour the Shiba outside its kennel, then draw the garden around them.')
    k = kennel_outline()
    s = line_art(load_rgba(A / 'shiba_adult_v2.png'))
    paste_fit(img, k, (M, 900, W * 0.62, H - 300))
    paste_fit(img, s, (W * 0.5, 1150, W - M, H - 300))
    d = ImageDraw.Draw(img)
    d.line((M, H - 300, W - M, H - 300), fill=INK, width=6)
    # sun
    d.ellipse((W - M - 260, 340, W - M - 60, 540), outline=INK, width=6)
    for i in range(12):
        ang = i * math.pi / 6
        cx, cy = W - M - 160, 440
        d.line((cx + 125 * math.cos(ang), cy + 125 * math.sin(ang), cx + 170 * math.cos(ang), cy + 170 * math.sin(ang)), fill=INK, width=6)
    add(img)


# ---------- mazes
def make_maze(cols, rows, seed):
    r = random.Random(seed)
    walls = {(c, rr): {'N', 'S', 'E', 'W'} for c in range(cols) for rr in range(rows)}
    seen, stack = {(0, 0)}, [(0, 0)]
    moves = {'N': (0, -1, 'S'), 'S': (0, 1, 'N'), 'E': (1, 0, 'W'), 'W': (-1, 0, 'E')}
    while stack:
        c, rr = stack[-1]
        opts = [(k, c + dx, rr + dy, o) for k, (dx, dy, o) in moves.items()
                if 0 <= c + dx < cols and 0 <= rr + dy < rows and (c + dx, rr + dy) not in seen]
        if not opts:
            stack.pop()
            continue
        k, nc, nr, o = r.choice(opts)
        walls[(c, rr)].discard(k)
        walls[(nc, nr)].discard(o)
        seen.add((nc, nr))
        stack.append((nc, nr))
    # solve
    prev, q = {(0, 0): None}, [(0, 0)]
    while q:
        cur = q.pop(0)
        if cur == (cols - 1, rows - 1):
            break
        for k, (dx, dy, _) in moves.items():
            if k not in walls[cur]:
                n = (cur[0] + dx, cur[1] + dy)
                if n not in prev:
                    prev[n] = cur
                    q.append(n)
    path, cur = [], (cols - 1, rows - 1)
    while cur:
        path.append(cur)
        cur = prev[cur]
    return walls, path[::-1]


def draw_maze(d, walls, cols, rows, box, solution=None, lw=6):
    x0, y0, x1, y1 = box
    cs = min((x1 - x0) / cols, (y1 - y0) / rows)
    ox, oy = x0 + ((x1 - x0) - cs * cols) / 2, y0 + ((y1 - y0) - cs * rows) / 2
    if solution:
        pts = [(ox + (c + 0.5) * cs, oy + (r + 0.5) * cs) for c, r in solution]
        d.line(pts, fill=GOLD, width=max(4, int(cs * 0.3)), joint='curve')
    for (c, r), ws in walls.items():
        X, Y = ox + c * cs, oy + r * cs
        if 'N' in ws and not (c, r) == (0, 0):
            d.line((X, Y, X + cs, Y), fill=INK, width=lw)
        if 'W' in ws:
            d.line((X, Y, X, Y + cs), fill=INK, width=lw)
        if 'S' in ws and not (c, r) == (cols - 1, rows - 1):
            d.line((X, Y + cs, X + cs, Y + cs), fill=INK, width=lw)
        if 'E' in ws:
            d.line((X + cs, Y, X + cs, Y + cs), fill=INK, width=lw)
    return ox, oy, cs


MAZES = [('Easy', 9, 11, 11), ('Medium', 14, 17, 22), ('Tricky', 20, 25, 33)]
maze_data = []


def maze_pages():
    for level, cols, rows, seed in MAZES:
        img = new_page()
        title(img, f'Maze: {level}', 'Help the puppy find its way to the golden paw!')
        walls, path = make_maze(cols, rows, seed)
        maze_data.append((level, cols, rows, walls, path))
        d = ImageDraw.Draw(img)
        box = (M + 40, 420, W - M - 40, H - 330)
        ox, oy, cs = draw_maze(d, walls, cols, rows, box, lw=6 if cols < 15 else 5)
        pup = load_rgba(A / 'shiba_puppy_v2.png')
        pup.thumbnail((170, 170))
        img.paste(pup, (int(ox - 40), int(oy - 175)), pup)
        d.text((ox + 150, oy - 60), 'Start', font=font(36, 700), fill=INK, anchor='lm')
        paw = load_rgba(A / 'gpaw.png')
        paw.thumbnail((140, 140))
        ex, ey = ox + cols * cs, oy + rows * cs
        img.paste(paw, (int(ex - 100), int(ey + 15)), paw)
        d.text((ex - 120, ey + 80), 'Finish', font=font(36, 700), fill=INK, anchor='rm')
        add(img)


# ---------- word searches
WORDSEARCHES = [
    ('Word search: Puppy time', ['SHIBA', 'PUPPY', 'PAW', 'BONE', 'WALK', 'FETCH', 'BALL', 'KENNEL', 'COLLAR', 'TREAT'], 12, False, 4),
    ('Word search: Dog lovers', ['GOLDEN', 'WAGGING', 'BARK', 'SNIFF', 'CUDDLE', 'GROOMING', 'LEAD', 'PUPPIES', 'BISCUIT', 'TAIL', 'WHISKERS', 'ZOOMIES'], 14, True, 9),
]
ws_data = []


def make_wordsearch(words, n, hard, seed):
    r = random.Random(seed)
    grid = [[''] * n for _ in range(n)]
    dirs = [(1, 0), (0, 1), (1, 1)] + ([(-1, 0), (0, -1), (1, -1)] if hard else [])
    placed = {}
    for w in sorted(words, key=len, reverse=True):
        for _ in range(2000):
            dx, dy = r.choice(dirs)
            x, y = r.randrange(n), r.randrange(n)
            cells = [(x + dx * i, y + dy * i) for i in range(len(w))]
            if all(0 <= cx < n and 0 <= cy < n and grid[cy][cx] in ('', w[i]) for i, (cx, cy) in enumerate(cells)):
                for i, (cx, cy) in enumerate(cells):
                    grid[cy][cx] = w[i]
                placed[w] = cells
                break
        else:
            raise RuntimeError(f'Could not place {w}')
    for y in range(n):
        for x in range(n):
            if not grid[y][x]:
                grid[y][x] = r.choice('ABCDEFGHIKLMNOPRSTUWY')
    return grid, placed


def draw_wordsearch(d, grid, box, placed=None, letter_size=58):
    n = len(grid)
    x0, y0, x1, y1 = box
    cs = min((x1 - x0) / n, (y1 - y0) / n)
    ox = x0 + ((x1 - x0) - cs * n) / 2
    if placed:
        for cells in placed.values():
            (ax, ay), (bx, by) = cells[0], cells[-1]
            d.line((ox + (ax + .5) * cs, y0 + (ay + .5) * cs, ox + (bx + .5) * cs, y0 + (by + .5) * cs),
                   fill=(240, 220, 150), width=int(cs * 0.7))
    f = font(letter_size, 600)
    for y in range(n):
        for x in range(n):
            d.text((ox + (x + .5) * cs, y0 + (y + .5) * cs), grid[y][x], font=f, fill=INK, anchor='mm')
    d.rounded_rectangle((ox - 20, y0 - 20, ox + n * cs + 20, y0 + n * cs + 20), radius=30, outline=GOLD, width=5)
    return y0 + n * cs


def wordsearch_pages():
    for name, words, n, hard, seed in WORDSEARCHES:
        img = new_page()
        sub = 'Words go across, down and diagonally.' + (' Some go backwards too!' if hard else '')
        title(img, name, sub)
        grid, placed = make_wordsearch(words, n, hard, seed)
        ws_data.append((name, grid, placed))
        d = ImageDraw.Draw(img)
        bottom = draw_wordsearch(d, grid, (M + 40, 400, W - M - 40, 400 + W - 2 * M - 80), letter_size=62 if n == 12 else 54)
        cols = 3
        for i, w in enumerate(words):
            x = M + 80 + (i % cols) * ((W - 2 * M - 80) / cols)
            y = bottom + 90 + (i // cols) * 70
            d.rectangle((x, y - 18, x + 36, y + 18), outline=INK, width=4)
            d.text((x + 55, y), w.title(), font=font(40, 500), fill=INK, anchor='lm')
        add(img)


# ---------- dot to dot
def trace_outline(mask):
    """Moore-neighbour tracing of the largest shape's outer edge."""
    lab, n = ndimage.label(mask)
    sizes = ndimage.sum(mask, lab, range(1, n + 1))
    mask = lab == (np.argmax(sizes) + 1)
    mask = ndimage.binary_fill_holes(mask)
    mask = np.pad(mask, 1)
    ys, xs = np.nonzero(mask)
    start = (ys[0], xs[0])
    nbrs = [(-1, 0), (-1, 1), (0, 1), (1, 1), (1, 0), (1, -1), (0, -1), (-1, -1)]
    path, cur, back = [start], start, 6
    for _ in range(200000):
        found = False
        for i in range(8):
            k = (back + 1 + i) % 8
            ny, nx = cur[0] + nbrs[k][0], cur[1] + nbrs[k][1]
            if mask[ny, nx]:
                back = (k + 4) % 8
                cur = (ny, nx)
                found = True
                break
        if not found or cur == start:
            break
        path.append(cur)
    return [(x - 1, y - 1) for y, x in path]


def dot_page(file, label, count):
    img = new_page()
    title(img, f'Dot-to-dot: {label}', f'Join the dots from 1 to {count}, then colour in your Shiba.')
    rgba = load_rgba(A / f'{file}_v2.png')
    small = rgba.resize((256, 256))
    mask = np.array(small)[..., 3] > 128
    mask = ndimage.binary_opening(mask, iterations=2)
    outline = trace_outline(mask)
    step = len(outline) / count
    pts = [outline[int(i * step)] for i in range(count)]
    x0, y0, size = M + 60, 420, W - 2 * M - 120
    sc = size / 256
    d = ImageDraw.Draw(img)
    f = font(26, 600)
    for i, (x, y) in enumerate(pts):
        X, Y = x0 + x * sc, y0 + y * sc
        d.ellipse((X - 8, Y - 8, X + 8, Y + 8), fill=INK)
        cx, cy = x0 + 128 * sc, y0 + 128 * sc
        vx, vy = X - cx, Y - cy
        L = math.hypot(vx, vy) or 1
        d.text((X + vx / L * 30, Y + vy / L * 30), str(i + 1), font=f, fill=INK, anchor='mm')
    # Faint face and fur details inside the outline, so the finished
    # picture looks like the Shiba.
    full = np.array(rgba).astype(float)
    sil = full[..., 3] > 128
    inner = ndimage.binary_erosion(sil, iterations=28)
    g = full[..., :3].mean(axis=2)
    detail = (g < 90) & inner
    lab, n = ndimage.label(detail)
    if n:
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        detail = np.isin(lab, np.where(sizes > 40)[0] + 1)
    det = Image.fromarray(np.where(detail, 0, 255).astype(np.uint8)).resize((int(size), int(size)), Image.LANCZOS)
    faint = det.point(lambda v: 205 if v < 160 else 255)
    page_arr = np.array(img)
    fa = np.array(faint)
    region = page_arr[int(y0):int(y0) + fa.shape[0], int(x0):int(x0) + fa.shape[1]]
    mask = fa < 255
    region[mask] = np.minimum(region[mask], fa[mask][:, None])
    img.paste(Image.fromarray(page_arr))
    d = ImageDraw.Draw(img)
    for i, (x, y) in enumerate(pts):
        X, Y = x0 + x * sc, y0 + y * sc
        d.ellipse((X - 8, Y - 8, X + 8, Y + 8), fill=INK)
    add(img)


def puzzle_order():
    img = new_page()
    title(img, 'Put them in order', 'Write 1 to 8 in the boxes, from the youngest Shiba to the oldest.')
    order = list(range(8))
    random.Random(3).shuffle(order)
    d = ImageDraw.Draw(img)
    cw, chh = (W - 2 * M) / 2, (H - 700) / 4
    for slot, idx in enumerate(order):
        cx = M + (slot % 2) * cw
        cy = 380 + (slot // 2) * chh
        art = load_rgba(A / f'{STAGES[idx][1]}_v2.png')
        paste_fit(img, art, (int(cx + 40), int(cy + 10), int(cx + cw - 180), int(cy + chh - 20)))
        d.rounded_rectangle((cx + cw - 160, cy + chh / 2 - 55, cx + cw - 50, cy + chh / 2 + 55), radius=18, outline=GOLD, width=6)
    add(img)
    return order


def puzzle_odd_one_out():
    img = new_page()
    title(img, 'Odd one out', 'All of these puppies are the same, except one. Can you find it and circle it?')
    pup = load_rgba(A / 'shiba_puppy_v2.png')
    pup.thumbnail((300, 300))
    odd = pup.transpose(Image.FLIP_LEFT_RIGHT)
    cols, rows = 4, 5
    cw, chh = (W - 2 * M) / cols, (H - 650) / rows
    oddpos = (2, 3)
    for r in range(rows):
        for c in range(cols):
            im = odd if (c, r) == oddpos else pup
            paste_fit(img, im, (int(M + c * cw + 15), int(380 + r * chh + 10), int(M + (c + 1) * cw - 15), int(380 + (r + 1) * chh - 10)))
    add(img)
    return oddpos


def puzzle_count():
    img = new_page()
    title(img, 'Count the golden paws', 'How many golden paws can you spot? Write your answer in the box.')
    paw = load_rgba(A / 'gpaw.png')
    bone_like = load_rgba(A / 'shiba_baby_v2.png')
    r = random.Random(11)
    placed = []
    count = 0
    target = 17
    while count < target:
        s = r.randint(110, 190)
        x, y = r.randint(M, W - M - s), r.randint(380, H - 520 - s)
        if any(abs(x - px) < (s + ps) * 0.6 and abs(y - py) < (s + ps) * 0.6 for px, py, ps in placed):
            continue
        p = paw.resize((s, s)).rotate(r.randint(-40, 40), expand=True)
        img.paste(p, (x, y), p)
        placed.append((x, y, s))
        count += 1
    for _ in range(4):
        for _ in range(500):
            s = 200
            x, y = r.randint(M, W - M - s), r.randint(380, H - 520 - s)
            if not any(abs(x - px) < (s + ps) * 0.6 and abs(y - py) < (s + ps) * 0.6 for px, py, ps in placed):
                b = bone_like.copy()
                b.thumbnail((s, s))
                img.paste(b, (x, y), b)
                placed.append((x, y, s))
                break
    d = ImageDraw.Draw(img)
    d.text((W / 2 - 60, H - 380), 'I counted', font=font(44, 600), fill=INK, anchor='rm')
    d.rounded_rectangle((W / 2 - 30, H - 450, W / 2 + 150, H - 310), radius=20, outline=GOLD, width=6)
    d.text((W / 2 + 180, H - 380), 'golden paws', font=font(44, 600), fill=INK, anchor='lm')
    add(img)
    return target


def draw_your_dog():
    img = new_page()
    title(img, 'Draw your dog', 'Draw your own dog, a dog you love, or your dream dog!')
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((M, 380, W - M, H - 420), radius=40, outline=GOLD, width=10)
    d.text((M, H - 330), "My dog's name is", font=font(44, 500), fill=INK, anchor='lm')
    d.line((M + 400, H - 305, W - M, H - 305), fill=INK, width=4)
    add(img)


def profile_page():
    img = new_page()
    title(img, 'My dog profile', 'Fill in the facts about your dog, just like a Book Of Dog profile.')
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((W / 2 - 300, 360, W / 2 + 300, 900), radius=40, outline=GOLD, width=8)
    d.text((W / 2, 630), 'Stick a photo or draw your dog here', font=font(30, 400), fill=GREY, anchor='mm')
    fields = ['Name', 'Breed', 'Birthday or gotcha day', 'Favourite toy', 'Favourite treat', 'Best trick',
              'Favourite walk', 'Funniest habit', 'Three words about my dog']
    y = 1000
    for fld in fields:
        d.text((M, y), fld + ':', font=font(40, 600), fill=INK, anchor='lm')
        tw = d.textlength(fld + ':', font=font(40, 600))
        d.line((M + tw + 20, y + 25, W - M, y + 25), fill=GREY, width=3)
        y += 120
    add(img)


def collar_page():
    img = new_page()
    title(img, 'Design a collar', 'Give each collar its own pattern: stripes, spots, stars, bones... you choose!')
    d = ImageDraw.Draw(img)
    for i in range(4):
        y = 450 + i * 420
        d.rounded_rectangle((M + 40, y, W - M - 220, y + 150), radius=70, outline=INK, width=6)
        d.rounded_rectangle((W - M - 260, y + 25, W - M - 160, y + 125), radius=12, outline=INK, width=6)
        d.ellipse((W - M - 150, y + 150, W - M - 40, y + 260), outline=INK, width=6)
        d.line((W - M - 95, y + 150, W - M - 200, y + 120), fill=INK, width=6)
    add(img)


QUIZ = [
    ('Dogs can see some colours, mostly blues and yellows.', True),
    ('A Shiba Inu is a breed from Japan.', True),
    ('Chocolate is a safe treat for dogs.', False),
    ("A dog's nose print is unique.", True),
    ('Puppies are born able to see.', False),
    ('Dogs sweat through their paws.', True),
    ('All dogs love having a bath.', False),
    ('A wagging tail can mean lots of different feelings.', True),
]


def quiz_page():
    img = new_page()
    title(img, 'Doggy quiz', 'True or false? Tick one box for each.')
    d = ImageDraw.Draw(img)
    y = 420
    for i, (q, _) in enumerate(QUIZ):
        d.text((M, y), f'{i + 1}.', font=font(40, 700), fill=GOLD, anchor='lm')
        wrap_end = y
        words, line, lines = q.split(), '', []
        for w in words:
            t = (line + ' ' + w).strip()
            if d.textlength(t, font=font(38, 400)) > W - 2 * M - 560 and line:
                lines.append(line)
                line = w
            else:
                line = t
        lines.append(line)
        for j, ln in enumerate(lines):
            d.text((M + 70, y + j * 48), ln, font=font(38, 400), fill=INK, anchor='lm')
        for k, lbl in enumerate(['True', 'False']):
            bx = W - M - 420 + k * 220
            d.rectangle((bx, y - 25, bx + 50, y + 25), outline=INK, width=4)
            d.text((bx + 65, y), lbl, font=font(36, 500), fill=INK, anchor='lm')
        y += 90 + 48 * (len(lines) - 1) + 60
    add(img)


SCRAMBLE = ['PUPPY', 'KENNEL', 'COLLAR', 'BISCUIT', 'WALKIES', 'SHIBA', 'GOLDEN', 'FETCH']


def scramble_page():
    img = new_page()
    title(img, 'Word scramble', 'Unscramble the doggy words. The first letter is in gold to help you.')
    d = ImageDraw.Draw(img)
    r = random.Random(5)
    y = 450
    for i, w in enumerate(SCRAMBLE):
        letters = list(w)
        while ''.join(letters) == w:
            r.shuffle(letters)
        d.text((M, y), f'{i + 1}.', font=font(44, 700), fill=INK, anchor='lm')
        x = M + 90
        first_done = False
        for ch in letters:
            col = GOLD if (ch == w[0] and not first_done) else INK
            if ch == w[0] and not first_done:
                first_done = True
            d.text((x, y), ch, font=font(50, 700), fill=col, anchor='lm')
            x += 52
        d.line((W / 2 + 80, y + 25, W - M, y + 25), fill=GREY, width=3)
        y += 190
    add(img)


def answers_page(order, oddpos, paw_count):
    img = new_page()
    title(img, 'Answers', 'No peeking until you have had a go!')
    d = ImageDraw.Draw(img)
    # mazes in a row
    bw = (W - 2 * M - 80) / 3
    for i, (level, cols, rows, walls, path) in enumerate(maze_data):
        x0 = M + i * (bw + 40)
        d.text((x0 + bw / 2, 330), f'Maze: {level}', font=font(32, 700), fill=INK, anchor='mm')
        draw_maze(d, walls, cols, rows, (x0, 370, x0 + bw, 370 + bw * 1.2), solution=path, lw=2)
    # word searches
    y0 = 370 + bw * 1.2 + 70
    for i, (name, grid, placed) in enumerate(ws_data):
        x0 = M + i * ((W - 2 * M) / 2) + 20
        bw2 = (W - 2 * M) / 2 - 60
        d.text((x0 + bw2 / 2, y0), name.replace('Word search: ', ''), font=font(32, 700), fill=INK, anchor='mm')
        draw_wordsearch(d, grid, (x0, y0 + 50, x0 + bw2, y0 + 50 + bw2), placed=placed, letter_size=22 if len(grid) == 12 else 19)
    y = y0 + 50 + (W - 2 * M) / 2 - 60 + 80
    names = [STAGES[i][0] for i in order]
    ans = {
        'Put them in order': ' · '.join(
            f'Row {r + 1}: {order[2 * r] + 1} and {order[2 * r + 1] + 1}' for r in range(4)
        ) + ' (Baby 1, Toddler 2, Puppy 3, Child 4, Teen 5, Young adult 6, Adult 7, Old dog 8)',
        'Odd one out': f'Row {oddpos[1] + 1}, puppy {oddpos[0] + 1} (it faces the other way)',
        'Count the golden paws': f'{paw_count}',
        'Doggy quiz': ', '.join(f"{i + 1} {'True' if a else 'False'}" for i, (_, a) in enumerate(QUIZ)),
        'Word scramble': ', '.join(w.title() for w in SCRAMBLE),
    }
    for k, v in ans.items():
        d.text((M, y), k + ':', font=font(32, 700), fill=INK, anchor='lm')
        y = wrap_left(d, v, M + 20, y + 45, font(30, 400), W - 2 * M - 20) + 25
    add(img)


def wrap_left(d, text, x, y, f, width):
    words, line = text.split(), ''
    for w in words:
        t = (line + ' ' + w).strip()
        if d.textlength(t, font=f) > width and line:
            d.text((x, y), line, font=f, fill=INK, anchor='lm')
            y += f.size + 12
            line = w
        else:
            line = t
    d.text((x, y), line, font=f, fill=INK, anchor='lm')
    return y + f.size


def certificate():
    img = new_page()
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((70, 70, W - 70, H - 160), radius=50, outline=GOLD, width=14)
    d.rounded_rectangle((105, 105, W - 105, H - 195), radius=40, outline=GOLD, width=4)
    logo = load_rgba(A / 'paw_logo_gold.png')
    logo.thumbnail((180, 180))
    img.paste(logo, ((W - logo.width) // 2, 240), logo)
    d.text((W / 2, 560), 'Certificate', font=font(110, 800), fill=INK, anchor='mm')
    d.text((W / 2, 680), 'Golden Paw Super Colourer', font=font(64, 600), fill=GOLD, anchor='mm')
    d.text((W / 2, 860), 'This certificate is awarded to', font=font(42, 400), fill=INK, anchor='mm')
    d.line((M + 150, 1020, W - M - 150, 1020), fill=INK, width=4)
    d.text((W / 2, 1120), 'for finishing the Shiba Colouring & Activity Book.', font=font(40, 400), fill=INK, anchor='mm')
    art = load_rgba(A / 'shiba_adult_v2.png')
    art.thumbnail((560, 560))
    img.paste(art, ((W - art.width) // 2, 1220), art)
    d.text((W / 2 - 330, H - 340), 'Date', font=font(36, 500), fill=INK, anchor='mm')
    d.line((W / 2 - 480, H - 390, W / 2 - 180, H - 390), fill=INK, width=3)
    d.text((W / 2 + 330, H - 340), 'Signed', font=font(36, 500), fill=INK, anchor='mm')
    d.line((W / 2 + 180, H - 390, W / 2 + 480, H - 390), fill=INK, width=3)
    d.text((W / 2, H - 120), '© Golden Paw Studios · goldenpaw.dog · For printing at home for your own family. Please don’t resell or share the file.',
           font=font(22, 400), fill=GREY, anchor='mm')
    pages.append(img)


# ---------------------------------------------------------------- build
cover()
welcome()
stage_pages()
kennel_page()
paw_page()
scene_page()
maze_pages()
wordsearch_pages()
dot_page('shiba_puppy', 'Puppy', 45)
dot_page('shiba_young_adult', 'Young adult', 70)
order = puzzle_order()
oddpos = puzzle_odd_one_out()
paws = puzzle_count()
draw_your_dog()
profile_page()
collar_page()
quiz_page()
scramble_page()
answers_page(order, oddpos, paws)
certificate()
assert len(pages) == 30, len(pages)

pdf = OUT / 'golden-paw-colouring-book.pdf'
pages[0].save(pdf, save_all=True, append_images=pages[1:], resolution=DPI, quality=88)
for i, p in enumerate(pages):
    p.resize((W // 4, H // 4), Image.LANCZOS).save(OUT / f'page-{i + 1:02d}.png')

# Shop preview: cover plus three example pages.
tw, th = W // 4, H // 4
prev = Image.new('RGB', (tw * 4 + 100, th + 60), (245, 241, 230))
for k, i in enumerate([0, 4, 14, 18]):
    prev.paste(pages[i].resize((tw, th), Image.LANCZOS), (20 + k * (tw + 20), 30))
prev.save(OUT / 'colouring.jpg', quality=85)
print('Wrote', pdf, round(pdf.stat().st_size / 1e6, 1), 'MB')
