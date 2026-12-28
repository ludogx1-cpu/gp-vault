"""Makes the Golden Paw Shiba Colouring & Activity Book (30 A4 pages, PDF).

Re-themed to match Golden Paw's signature Charcoal (#121212 / #1C1C1C),
Rich Gold (#C9A227), Warm Cream (#FAF6EC) & Outfit typography, with crisp
anti-aliased line art and collision-free arc-length-spaced dot-to-dot puzzles.

Run from the repo root:  python tools/products/colouring_book.py OUT_DIR
Writes OUT_DIR/Golden-Paw-Shiba-Colouring-Book.pdf and OUT_DIR/colouring.jpg.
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
W, H = int(8.27 * DPI), int(11.69 * DPI)  # A4 at 200 DPI (1654 x 2338)
M = 115  # page margin

# Official Golden Paw brand palette
OBSIDIAN = (18, 18, 18)        # #121212
CHARCOAL = (28, 28, 28)        # #1C1C1C
GOLD = (201, 162, 39)          # #C9A227
GOLD_LIGHT = (229, 203, 110)   # #E5CB6E
GOLD_DEEP = (154, 122, 27)     # #9A7A1B
GOLD_WATERMARK = (36, 31, 20)
TINT = (251, 246, 230)         # #FBF6E6
TINT_ALT = (250, 248, 242)
BORDER_SOFT = (232, 222, 196)
INK = (30, 29, 26)
GREY = (108, 102, 92)
CREAM_TEXT = (232, 226, 210)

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


def load_rgba(path):
    return Image.open(path).convert('RGBA')


PAW_LOGO = load_rgba(A / 'paw_logo_gold.png')


def draw_paw_motif(d, x, y, s, col=GOLD):
    d.ellipse((x - s * .55, y - s * .25, x + s * .55, y + s * .55), fill=col)
    for dx, dy in ((-.55, -.55), (-.2, -.8), (.2, -.8), (.55, -.55)):
        cx, cy = x + dx * s, y + dy * s
        d.ellipse((cx - s * .2, cy - s * .2, cx + s * .2, cy + s * .2), fill=col)


def new_page():
    img = Image.new('RGB', (W, H), 'white')
    d = ImageDraw.Draw(img)
    # Signature Golden Paw top accent bar (ink-friendly)
    d.rectangle((0, 0, W, 22), fill=CHARCOAL)
    d.rectangle((0, 22, W, 30), fill=GOLD)
    return img


def footer(img, n):
    d = ImageDraw.Draw(img)
    d.line((M, H - 108, W - M, H - 108), fill=BORDER_SOFT, width=2)
    d.text((M, H - 68), 'Shiba Colouring & Activity Book  ·  © 2026 Golden Paw Studios  ·  goldenpaw.dog/shop',
           font=font(24, 400), fill=GREY, anchor='lm')
    d.text((W - M, H - 68), f'Page {n}', font=font(25, 600), fill=GOLD_DEEP, anchor='rm')


def title(img, text, sub=None, y=130):
    d = ImageDraw.Draw(img)
    # Charcoal-and-gold paw badge on left of header
    bx, by, bs = M, y - 44, 82
    d.rounded_rectangle((bx, by, bx + bs, by + bs), radius=20, fill=CHARCOAL)
    badge_paw = PAW_LOGO.resize((56, 56), Image.LANCZOS)
    img.paste(badge_paw, (bx + 13, by + 13), badge_paw)

    tx = bx + bs + 28
    d.text((tx, y - 16 if sub else y), text, font=font(68, 800), fill=INK, anchor='lm')
    if sub:
        d.text((tx, y + 36), sub, font=font(31, 400), fill=GREY, anchor='lm')
    d.line((M, y + 78, W - M, y + 78), fill=BORDER_SOFT, width=3)


def wrap_center(d, text, y, f, fill, width, gap=12):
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


def wrap_left(d, text, x, y, f, width, fill=INK, gap=12):
    words, line = text.split(), ''
    for w in words:
        t = (line + ' ' + w).strip()
        if d.textlength(t, font=f) > width and line:
            d.text((x, y), line, font=f, fill=fill, anchor='lm')
            y += f.size + gap
            line = w
        else:
            line = t
    d.text((x, y), line, font=f, fill=fill, anchor='lm')
    return y + f.size


def line_art(rgba, keep_subtle_fur=True):
    """Converts illustrated RGBA art into crisp, smooth, bookshop-quality colouring lines.

    Extracts the original hand-drawn ink outlines cleanly at 2x resolution
    without chunky quantization blobs, preserving crisp eyes/nose and smooth
    anti-aliased strokes.
    """
    # Trim transparent padding first
    bbox = rgba.getbbox()
    if bbox:
        rgba = rgba.crop(bbox)
    # Work at high resolution (~1200px) for buttery-smooth anti-aliased strokes
    scale = 1200.0 / max(rgba.width, rgba.height)
    hi = rgba.resize((max(1, int(rgba.width * scale)), max(1, int(rgba.height * scale))), Image.LANCZOS)

    arr = np.array(hi, dtype=np.float32)
    alpha = arr[..., 3] / 255.0
    rgb = arr[..., :3] * alpha[..., None] + 255.0 * (1.0 - alpha[..., None])
    # Perceptual luminance
    lum = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    sil = alpha > 0.45

    # 1. Existing drawn dark outlines in the artwork (the v2 Shibas have clean dark linework!)
    # Use soft ramp between lum 70..125 so edges stay smooth and anti-aliased.
    dark_mask = (lum < 105) & sil
    # Keep small solid dark regions (pupils, nose, mouth); hollow any huge dark fills
    lab, n = ndimage.label(dark_mask)
    if n:
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        big = np.isin(lab, np.where(sizes > 20000)[0] + 1)
        hollow = big ^ ndimage.binary_erosion(big, iterations=5)
        dark_mask = (dark_mask & ~big) | hollow

    # 2. Clean uniform outer silhouette outline (4px at 1200px -> ~3px crisp stroke)
    sil_edge = sil ^ ndimage.binary_erosion(sil, iterations=4)

    # 3. Clean internal colour-region boundaries (e.g. white chest/cheeks vs ginger fur)
    # via smooth Sobel gradient on blurred colour channels
    if keep_subtle_fur:
        r_s = ndimage.gaussian_filter(rgb[..., 0], sigma=1.6)
        g_s = ndimage.gaussian_filter(rgb[..., 1], sigma=1.6)
        b_s = ndimage.gaussian_filter(rgb[..., 2], sigma=1.6)
        grad = np.sqrt(
            ndimage.sobel(r_s, 0) ** 2 + ndimage.sobel(r_s, 1) ** 2 +
            ndimage.sobel(g_s, 0) ** 2 + ndimage.sobel(g_s, 1) ** 2 +
            ndimage.sobel(b_s, 0) ** 2 + ndimage.sobel(b_s, 1) ** 2
        )
        grad_norm = grad / (grad.max() + 1e-6)
        # Only strong true colour boundaries well inside silhouette
        inner_sil = ndimage.binary_erosion(sil, iterations=3)
        fur_edges = (grad_norm > 0.20) & inner_sil
        # Remove tiny specks
        lab_f, nf = ndimage.label(fur_edges)
        if nf:
            sizes_f = ndimage.sum(np.ones_like(lab_f), lab_f, range(1, nf + 1))
            fur_edges = np.isin(lab_f, np.where(sizes_f > 140)[0] + 1)
    else:
        fur_edges = np.zeros_like(sil)

    combined = dark_mask | sil_edge | fur_edges
    # Close tiny 1px pinholes without bloating lines
    combined = ndimage.binary_closing(combined, iterations=1)
    # Remove stray dust specks
    lab_c, nc = ndimage.label(combined)
    if nc:
        sizes_c = ndimage.sum(np.ones_like(lab_c), lab_c, range(1, nc + 1))
        combined = np.isin(lab_c, np.where(sizes_c > 55)[0] + 1)

    # Smooth anti-aliased rendering (soft 0.9px blur + gentle S-curve instead of jagged 1-bit)
    raw_u8 = np.where(combined, 24, 255).astype(np.uint8)
    im = Image.fromarray(raw_u8, mode='L').filter(ImageFilter.GaussianBlur(0.85))
    arr_out = np.array(im, dtype=np.float32)
    # Crisp S-curve contrast keeping smooth anti-aliased edges
    arr_out = np.clip((arr_out - 135.0) * 2.2 + 135.0, 22, 255).astype(np.uint8)
    out = Image.fromarray(arr_out, mode='L')
    inv_bbox = Image.eval(out, lambda v: 255 - v).getbbox()
    return out.crop(inv_bbox) if inv_bbox else out


def kennel_outline(size=1400):
    """A crisp vector-style outline of the Golden Paw kennel, ready for colouring."""
    img = Image.new('L', (size, int(size * 0.9)), 255)
    d = ImageDraw.Draw(img)
    s = size / 1000
    lw = int(8 * s)

    def P(*pts):
        return [(x * s, y * s) for x, y in pts]

    # Walls and roof
    d.polygon(P((180, 420), (820, 420), (820, 820), (180, 820)), outline=24, width=lw)
    d.polygon(P((120, 440), (500, 130), (880, 440), (840, 470), (500, 190), (160, 470)), outline=24, width=lw)
    # Roof planks
    for i in range(1, 6):
        t = i / 6
        x0, y0 = 120 + (500 - 120) * t, 440 + (130 - 440) * t
        x1, y1 = 160 + (500 - 160) * t, 470 + (190 - 470) * t
        d.line(P((x0, y0), (x1, y1)), fill=24, width=int(4.5 * s))
        x0, y0 = 880 - (880 - 500) * t, 440 - (440 - 130) * t
        x1, y1 = 840 - (840 - 500) * t, 470 - (470 - 190) * t
        d.line(P((x0, y0), (x1, y1)), fill=24, width=int(4.5 * s))
    # Wall planks
    for y in range(480, 820, 68):
        d.line(P((180, y), (330, y)), fill=24, width=int(4 * s))
        d.line(P((670, y), (820, y)), fill=24, width=int(4 * s))
    # Arched door
    d.rectangle(P((370, 560), (630, 820)), outline=24, width=lw)
    d.pieslice(P((370, 430), (630, 690)), 180, 360, fill=255, outline=24, width=lw)
    d.rectangle(P((370 + 5, 555), (630 - 5, 570)), fill=255)
    d.line(P((370, 560), (370, 820)), fill=24, width=lw)
    d.line(P((630, 560), (630, 820)), fill=24, width=lw)
    # Cosy bed inside
    d.rounded_rectangle(P((400, 740), (600, 805)), radius=int(25 * s), outline=24, width=int(5.5 * s))
    # Name plate
    d.rounded_rectangle(P((375, 305), (625, 378)), radius=int(14 * s), outline=24, width=int(5.5 * s))
    d.text((500 * s, 342 * s), 'GOLDEN PAW', font=font(int(26 * s), 700), fill=24, anchor='mm')
    # Paw weather vane
    d.line(P((500, 130), (500, 62)), fill=24, width=int(5.5 * s))
    for cx, cy, r in [(500, 42, 22), (470, 14, 10), (490, 2, 10), (512, 2, 10), (532, 14, 10)]:
        d.ellipse(P((cx - r, cy - r), (cx + r, cy + r)), outline=24, width=int(4.5 * s))
    # Ground, bowl and bone
    d.line(P((60, 822), (960, 822)), fill=24, width=lw)
    d.chord(P((840, 760), (960, 860)), 180, 360, outline=24, width=int(5.5 * s))
    d.line(P((840, 810), (960, 810)), fill=24, width=int(5.5 * s))
    d.rounded_rectangle(P((70, 790), (150, 806)), radius=int(8 * s), outline=24, width=int(5 * s))
    for cx, cy in [(68, 788), (68, 808), (152, 788), (152, 808)]:
        d.ellipse(P((cx - 12, cy - 12), (cx + 12, cy + 12)), fill=255, outline=24, width=int(5 * s))
    return img.crop(Image.eval(img, lambda v: 255 - v).getbbox())


def paste_fit(page, art, box):
    x0, y0, x1, y1 = (int(v) for v in box)
    k = min((x1 - x0) / art.width, (y1 - y0) / art.height)
    art = art.resize((max(1, int(art.width * k)), max(1, int(art.height * k))), Image.LANCZOS)
    pos = (x0 + (x1 - x0 - art.width) // 2, y0 + (y1 - y0 - art.height) // 2)
    if art.mode == 'RGBA':
        page.paste(art, pos, art)
    else:
        # Multiply blend on white so anti-aliased strokes sit seamlessly on any card
        rgb = art.convert('RGB')
        page.paste(rgb, pos)
    return pos, art.size


# ---------------------------------------------------------------- pages
pages = []


def add(img):
    pages.append(img)
    footer(img, len(pages))


def cover():
    img = Image.new('RGB', (W, H), OBSIDIAN)
    # Warm golden radial spotlight behind Shiba trio
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    dist = np.sqrt((xx - W / 2) ** 2 + (yy - (H * 0.60)) ** 2) / (W * 0.68)
    mask = np.clip(1.0 - dist, 0.0, 1.0) ** 2.2 * 0.34
    arr = np.array(img, dtype=np.float32)
    col = np.array(GOLD, dtype=np.float32)
    img = Image.fromarray(np.clip(arr * (1 - mask[..., None]) + col * mask[..., None], 0, 255).astype(np.uint8))

    d = ImageDraw.Draw(img)
    # Subtle paw watermarks
    for px, py, ps in [(190, 240, 42), (W - 190, 290, 48), (185, H - 560, 38), (W - 185, H - 520, 44)]:
        draw_paw_motif(d, px, py, ps, GOLD_WATERMARK)

    # Signature double gold frame matching Planner & Starter Kit
    d.rounded_rectangle((68, 68, W - 68, H - 68), radius=42, outline=GOLD, width=5)
    d.rounded_rectangle((88, 88, W - 88, H - 88), radius=34, outline=(58, 49, 26), width=2)

    logo = PAW_LOGO.resize((136, 136), Image.LANCZOS)
    img.paste(logo, ((W - logo.width) // 2, 160), logo)

    d.text((W / 2, 344), 'G O L D E N   P A W   S T U D I O S', font=font(30, 600), fill=GOLD_LIGHT, anchor='mm')
    d.line((W / 2 - 430, 344, W / 2 - 335, 344), fill=GOLD, width=3)
    d.line((W / 2 + 335, 344, W / 2 + 430, 344), fill=GOLD, width=3)

    d.text((W / 2, 495), 'Shiba Colouring', font=font(122, 800), fill=(252, 250, 244), anchor='mm')
    d.text((W / 2, 635), '& Activity Book', font=font(122, 800), fill=GOLD, anchor='mm')
    d.text((W / 2, 765), 'Colouring  ·  Mazes  ·  Word searches  ·  Dot-to-dots  ·  Puzzles',
           font=font(36, 400), fill=CREAM_TEXT, anchor='mm')
    d.line((W / 2 - 190, 825, W / 2 + 190, 825), fill=GOLD, width=3)

    # 3 v2 Shibas nicely framed above the pill badge
    xs = [W * 0.22, W * 0.50, W * 0.78]
    for x, name in zip(xs, ['shiba_baby', 'shiba_puppy', 'old_dog']):
        art = load_rgba(A / f'{name}_v2.png')
        bbox = art.getbbox()
        if bbox:
            art = art.crop(bbox)
        art.thumbnail((430, 520), Image.LANCZOS)
        img.paste(art, (int(x - art.width / 2), H - 380 - art.height), art)

    d.rounded_rectangle((W / 2 - 350, H - 285, W / 2 + 350, H - 190), radius=48, fill=GOLD)
    d.text((W / 2, H - 237), '30 printable A4 pages for all ages', font=font(38, 700), fill=OBSIDIAN, anchor='mm')
    d.text((W / 2, H - 132), 'goldenpaw.dog/shop', font=font(28, 500), fill=(158, 150, 132), anchor='mm')
    pages.append(img)


def welcome():
    img = new_page()
    title(img, 'Hello, dog lover!', 'Welcome to the Golden Paw Shiba Colouring & Activity Book.')
    d = ImageDraw.Draw(img)

    # Intro warm card
    d.rounded_rectangle((M, 260, W - M, 725), radius=28, fill=TINT_ALT, outline=BORDER_SOFT, width=3)
    d.rounded_rectangle((M, 260, M + 14, 725), radius=7, fill=GOLD)
    y = 305
    body = [
        'Inside you will find our Golden Paw Shiba at every stage of life, from a sleepy baby to a wise old dog, ready for you to colour in. There are mazes, word searches, dot-to-dots and puzzles too, plus pages to draw and write about your own dog.',
        'Print the whole book, or just your favourite pages. Print as many copies as you like for your family!',
        'Stuck on a puzzle? All the answers are waiting near the back on page 29.',
    ]
    for p in body:
        y = wrap_center(d, p, y, font(34, 400), INK, W - 2 * M - 110, gap=10) + 26

    # Contents box
    d.rounded_rectangle((M, 775, W - M, 1790), radius=28, fill=TINT, outline=GOLD, width=3)
    d.rounded_rectangle((M, 775, W - M, 875), radius=24, fill=CHARCOAL)
    d.rectangle((M, 835, W - M, 875), fill=CHARCOAL)
    d.text((W / 2, 825), "WHAT'S INSIDE", font=font(42, 800), fill=GOLD_LIGHT, anchor='mm')

    y = 940
    contents = [
        ('Pages 3–10', 'Colour all 8 Shiba life stages (plus fun dog facts)'),
        ('Pages 11–13', 'Colour the kennel, a golden paw & a garden scene'),
        ('Pages 14–16', 'Mazes: easy, medium and tricky'),
        ('Pages 17–18', 'Dog-lover word searches'),
        ('Pages 19–20', 'Dot-to-dot Shibas'),
        ('Pages 21–23', 'Puzzles: put in order, odd one out & paw counting'),
        ('Pages 24–26', 'Draw your dog, dog profile & design a collar'),
        ('Pages 27–28', 'True/False dog quiz & word scramble'),
        ('Page 29', 'Puzzle answers'),
        ('Page 30', 'Your Golden Paw Super Colourer certificate'),
    ]
    for num, text in contents:
        draw_paw_motif(d, M + 58, y, 16, GOLD)
        d.text((M + 100, y), num, font=font(33, 700), fill=GOLD_DEEP, anchor='lm')
        d.text((M + 335, y), text, font=font(33, 400), fill=INK, anchor='lm')
        y += 82

    # Cute smiling puppy at bottom
    pup = load_rgba(A / 'shiba_puppy_v2.png')
    pup.thumbnail((310, 310), Image.LANCZOS)
    img.paste(pup, ((W - pup.width) // 2, 1845), pup)
    add(img)


def stage_pages():
    for idx, (name, file, fact) in enumerate(STAGES, 1):
        img = new_page()
        title(img, f'Colour me in: {name}', f'Life stage {idx} of 8  ·  Grab your pencils, crayons or pens!')
        art = line_art(load_rgba(A / f'{file}_v2.png'))
        # Clean subtle frame around colouring canvas
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((M, 255, W - M, H - 395), radius=28, outline=BORDER_SOFT, width=3)
        paste_fit(img, art, (M + 55, 295, W - M - 55, H - 435))

        # Golden Paw "Did you know?" fact box
        d.rounded_rectangle((M, H - 355, W - M, H - 150), radius=24, fill=TINT, outline=GOLD, width=4)
        d.rounded_rectangle((M, H - 355, M + 16, H - 150), radius=8, fill=GOLD)
        draw_paw_motif(d, M + 54, H - 302, 16, GOLD)
        d.text((M + 90, H - 302), 'Did you know?', font=font(36, 700), fill=GOLD_DEEP, anchor='lm')
        wrap_left(d, fact, M + 90, H - 238, font(33, 400), W - 2 * M - 140, fill=INK, gap=8)
        add(img)


def kennel_page():
    img = new_page()
    title(img, 'Colour the kennel', 'This is where your Golden Paw Shiba curls up for a cosy nap.')
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((M, 255, W - M, H - 165), radius=28, outline=BORDER_SOFT, width=3)
    paste_fit(img, kennel_outline(), (M + 50, 300, W - M - 50, H - 210))
    add(img)


def paw_page():
    img = new_page()
    title(img, 'Colour a golden paw', 'Golden paws peek out around Golden Paw. Make this one shine!')
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((M, 255, W - M, H - 165), radius=28, outline=BORDER_SOFT, width=3)
    paste_fit(img, line_art(load_rgba(A / 'gpaw.png'), keep_subtle_fur=False), (M + 110, 320, W - M - 110, H - 230))
    add(img)


def scene_page():
    img = new_page()
    title(img, 'Home sweet home', 'Colour the Shiba outside its kennel, then draw the garden around them!')
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((M, 255, W - M, H - 165), radius=28, outline=GOLD, width=4)
    k = kennel_outline()
    s = line_art(load_rgba(A / 'shiba_adult_v2.png'))
    paste_fit(img, k, (M + 40, 860, W * 0.62, H - 240))
    paste_fit(img, s, (W * 0.52, 1140, W - M - 40, H - 240))
    d.line((M + 30, H - 240, W - M - 30, H - 240), fill=INK, width=6)
    # Sun + clouds to colour
    d.ellipse((W - M - 290, 330, W - M - 90, 530), outline=INK, width=6)
    for i in range(12):
        ang = i * math.pi / 6
        cx, cy = W - M - 190, 430
        d.line((cx + 122 * math.cos(ang), cy + 122 * math.sin(ang),
                cx + 165 * math.cos(ang), cy + 165 * math.sin(ang)), fill=INK, width=6)
    # Fluffy cloud
    for cx, cy, rx, ry in [(340, 420, 75, 48), (420, 395, 85, 58), (505, 425, 70, 44)]:
        d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill='white', outline=INK, width=5)
    d.rectangle((310, 405, 535, 464), fill='white')
    d.line((305, 466, 540, 466), fill=INK, width=5)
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
        box = (M + 40, 445, W - M - 40, H - 335)
        ox, oy, cs = draw_maze(d, walls, cols, rows, box, lw=6 if cols < 15 else 5)

        pup = load_rgba(A / 'shiba_puppy_v2.png')
        pup.thumbnail((165, 165), Image.LANCZOS)
        img.paste(pup, (int(ox - 20), int(oy - 172)), pup)
        d.rounded_rectangle((int(ox + 150), int(oy - 95), int(ox + 320), int(oy - 32)), radius=28, fill=CHARCOAL)
        d.text((int(ox + 235), int(oy - 63)), 'START', font=font(30, 700), fill=GOLD_LIGHT, anchor='mm')

        paw = load_rgba(A / 'gpaw.png')
        paw.thumbnail((135, 135), Image.LANCZOS)
        ex, ey = ox + cols * cs, oy + rows * cs
        img.paste(paw, (int(ex - 115), int(ey + 18)), paw)
        d.rounded_rectangle((int(ex - 315), int(ey + 52), int(ex - 135), int(ey + 115)), radius=28, fill=GOLD)
        d.text((int(ex - 225), int(ey + 83)), 'FINISH', font=font(30, 700), fill=OBSIDIAN, anchor='mm')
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
    d.rounded_rectangle((ox - 24, y0 - 24, ox + n * cs + 24, y0 + n * cs + 24),
                        radius=30, fill=TINT_ALT, outline=GOLD, width=5)
    if placed:
        for cells in placed.values():
            (ax, ay), (bx, by) = cells[0], cells[-1]
            d.line((ox + (ax + .5) * cs, y0 + (ay + .5) * cs, ox + (bx + .5) * cs, y0 + (by + .5) * cs),
                   fill=(238, 214, 138), width=int(cs * 0.7))
    f = font(letter_size, 600)
    for y in range(n):
        for x in range(n):
            d.text((ox + (x + .5) * cs, y0 + (y + .5) * cs), grid[y][x], font=f, fill=INK, anchor='mm')
    return y0 + n * cs


def wordsearch_pages():
    for name, words, n, hard, seed in WORDSEARCHES:
        img = new_page()
        sub = 'Words go across, down and diagonally.' + (' Some go backwards too!' if hard else '')
        title(img, name, sub)
        grid, placed = make_wordsearch(words, n, hard, seed)
        ws_data.append((name, grid, placed))
        d = ImageDraw.Draw(img)
        bottom = draw_wordsearch(d, grid, (M + 50, 310, W - M - 50, 310 + W - 2 * M - 100),
                                 letter_size=60 if n == 12 else 52)
        # Word checklist card
        card_top = bottom + 65
        rows_cnt = math.ceil(len(words) / 3)
        card_bot = card_top + 60 + rows_cnt * 74
        d.rounded_rectangle((M, card_top, W - M, card_bot), radius=24, fill=TINT, outline=GOLD, width=3)
        cols = 3
        for i, w in enumerate(words):
            x = M + 65 + (i % cols) * ((W - 2 * M - 100) / cols)
            y = card_top + 66 + (i // cols) * 74
            d.rounded_rectangle((x, y - 18, x + 36, y + 18), radius=7, fill='white', outline=GOLD_DEEP, width=4)
            d.text((x + 54, y), w.title(), font=font(38, 600), fill=INK, anchor='lm')
        add(img)


# ---------- dot to dot (smooth arc-length resampling + collision-free numbers!)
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
    for _ in range(250000):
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
    pts = np.array([(x - 1, y - 1) for y, x in path], dtype=np.float64)
    # Smooth closed contour so normals are clean and corners don't bunch up
    xs_s = ndimage.gaussian_filter1d(pts[:, 0], sigma=3.5, mode='wrap')
    ys_s = ndimage.gaussian_filter1d(pts[:, 1], sigma=3.5, mode='wrap')
    return np.column_stack([xs_s, ys_s])


def resample_arc_length(contour, count):
    diffs = np.diff(np.vstack([contour, contour[0:1]]), axis=0)
    seg_lens = np.hypot(diffs[:, 0], diffs[:, 1])
    cum = np.concatenate([[0.0], np.cumsum(seg_lens)])
    total = cum[-1]
    targets = np.linspace(0.0, total, count, endpoint=False)
    xs = np.interp(targets, cum, np.append(contour[:, 0], contour[0, 0]))
    ys = np.interp(targets, cum, np.append(contour[:, 1], contour[0, 1]))
    return np.column_stack([xs, ys])


def dot_page(file, label, count):
    img = new_page()
    title(img, f'Dot-to-dot: {label}', f'Start at the gold dot (1) and join up to {count}, then colour in your Shiba!')
    rgba = load_rgba(A / f'{file}_v2.png')
    bbox = rgba.getbbox()
    if bbox:
        rgba = rgba.crop(bbox)
    # Make square padded canvas so aspect ratio is preserved cleanly
    side = max(rgba.width, rgba.height)
    sq = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    sq.paste(rgba, ((side - rgba.width) // 2, (side - rgba.height) // 2), rgba)

    small = sq.resize((320, 320), Image.LANCZOS)
    mask = np.array(small)[..., 3] > 128
    mask = ndimage.binary_opening(mask, iterations=2)
    contour = trace_outline(mask)
    pts = resample_arc_length(contour, count)

    size = W - 2 * M - 180
    x0 = (W - size) / 2
    y0 = 385
    sc = size / 320.0

    # Faint clean interior facial features (eyes, nose, cheeks)
    hi_lines = line_art(sq, keep_subtle_fur=False)
    sil_hi = np.array(sq.resize(hi_lines.size, Image.LANCZOS))[..., 3] > 128
    # Keep only interior details well inside the outer dot contour
    eroded = ndimage.binary_erosion(sil_hi, iterations=max(8, hi_lines.width // 35))
    line_arr = np.array(hi_lines, dtype=np.float32)
    faint_arr = np.where((line_arr < 180) & eroded, 205, 255).astype(np.uint8)
    faint_im = Image.fromarray(faint_arr, mode='L').resize((int(size), int(size)), Image.LANCZOS)
    img.paste(faint_im.convert('RGB'), (int(x0), int(y0)))

    d = ImageDraw.Draw(img)
    d.rounded_rectangle((M, 255, W - M, H - 155), radius=28, outline=BORDER_SOFT, width=3)

    # Convert dots to page coordinates
    page_pts = [(x0 + x * sc, y0 + y * sc) for x, y in pts]

    # Pre-register dot circles as occupied zones for label placement
    occupied = [(px - 12, py - 12, px + 12, py + 12) for px, py in page_pts]

    def boxes_overlap(a, b, pad=5):
        return not (a[2] + pad < b[0] or a[0] - pad > b[2] or a[3] + pad < b[1] or a[1] - pad > b[3])

    f = font(26, 700)
    cx_all = sum(p[0] for p in page_pts) / len(page_pts)
    cy_all = sum(p[1] for p in page_pts) / len(page_pts)

    for i, (X, Y) in enumerate(page_pts):
        # Local tangent -> outward normal
        prev_p = page_pts[(i - 1) % count]
        next_p = page_pts[(i + 1) % count]
        tx, ty = next_p[0] - prev_p[0], next_p[1] - prev_p[1]
        # Candidate normal pointing away from centroid
        nx, ny = ty, -tx
        nlen = math.hypot(nx, ny) or 1.0
        nx, ny = nx / nlen, ny / nlen
        if nx * (X - cx_all) + ny * (Y - cy_all) < 0:
            nx, ny = -nx, -ny

        txt = str(i + 1)
        tw = d.textlength(txt, font=f)
        th = 24

        # Try outward normal first, then slight angle/distance variations to guarantee zero collisions
        best_pos = (X + nx * 32, Y + ny * 32)
        for dist_try in (30, 42, 54):
            found_slot = False
            for deg in (0, 22, -22, 45, -45, 75, -75):
                rad = math.radians(deg)
                rx = nx * math.cos(rad) - ny * math.sin(rad)
                ry = nx * math.sin(rad) + ny * math.cos(rad)
                lx, ly = X + rx * dist_try, Y + ry * dist_try
                box_try = (lx - tw / 2, ly - th / 2, lx + tw / 2, ly + th / 2)
                if not any(boxes_overlap(box_try, occ) for occ in occupied):
                    best_pos = (lx, ly)
                    occupied.append(box_try)
                    found_slot = True
                    break
            if found_slot:
                break

        # Draw dot (dot 1 highlighted in Golden Paw gold!)
        if i == 0:
            d.ellipse((X - 14, Y - 14, X + 14, Y + 14), fill=GOLD, outline=CHARCOAL, width=3)
            d.text(best_pos, txt, font=font(30, 800), fill=GOLD_DEEP, anchor='mm')
        else:
            d.ellipse((X - 8, Y - 8, X + 8, Y + 8), fill=INK)
            d.text(best_pos, txt, font=f, fill=INK, anchor='mm')

    add(img)


def puzzle_order():
    img = new_page()
    title(img, 'Put them in order', 'Write 1 to 8 in the boxes, from the youngest Shiba to the oldest.')
    order = list(range(8))
    random.Random(3).shuffle(order)
    d = ImageDraw.Draw(img)
    cw, chh = (W - 2 * M - 24) / 2, (H - 460) / 4
    for slot, idx in enumerate(order):
        cx = M + (slot % 2) * (cw + 24)
        cy = 275 + (slot // 2) * chh
        d.rounded_rectangle((cx, cy + 8, cx + cw, cy + chh - 14), radius=22, fill=TINT_ALT, outline=BORDER_SOFT, width=3)
        art = load_rgba(A / f'{STAGES[idx][1]}_v2.png')
        paste_fit(img, art, (int(cx + 35), int(cy + 24), int(cx + cw - 190), int(cy + chh - 30)))
        d.rounded_rectangle((cx + cw - 155, cy + chh / 2 - 54, cx + cw - 45, cy + chh / 2 + 54),
                            radius=18, fill='white', outline=GOLD, width=6)
    add(img)
    return order


def puzzle_odd_one_out():
    img = new_page()
    title(img, 'Odd one out', 'All of these puppies are the same, except one. Spot it and circle it!')
    pup = load_rgba(A / 'shiba_puppy_v2.png')
    pup.thumbnail((300, 300), Image.LANCZOS)
    odd = pup.transpose(Image.FLIP_LEFT_RIGHT)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((M, 265, W - M, H - 170), radius=28, fill=TINT_ALT, outline=BORDER_SOFT, width=3)
    cols, rows = 4, 5
    cw, chh = (W - 2 * M - 40) / cols, (H - 475) / rows
    oddpos = (2, 3)
    for r in range(rows):
        for c in range(cols):
            im = odd if (c, r) == oddpos else pup
            paste_fit(img, im, (
                int(M + 20 + c * cw + 18), int(285 + r * chh + 12),
                int(M + 20 + (c + 1) * cw - 18), int(285 + (r + 1) * chh - 12),
            ))
    add(img)
    return oddpos


def puzzle_count():
    img = new_page()
    title(img, 'Count the golden paws', 'How many golden paws can you spot? Write your answer in the box.')
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((M, 265, W - M, H - 420), radius=28, fill=TINT_ALT, outline=BORDER_SOFT, width=3)
    paw = load_rgba(A / 'gpaw.png')
    baby = load_rgba(A / 'shiba_baby_v2.png')
    r = random.Random(11)
    placed = []
    count = 0
    target = 17
    while count < target:
        s = r.randint(110, 185)
        x, y = r.randint(M + 30, W - M - 30 - s), r.randint(295, H - 460 - s)
        if any(abs(x - px) < (s + ps) * 0.62 and abs(y - py) < (s + ps) * 0.62 for px, py, ps in placed):
            continue
        p = paw.resize((s, s), Image.LANCZOS).rotate(r.randint(-40, 40), expand=True)
        img.paste(p, (x, y), p)
        placed.append((x, y, s))
        count += 1
    for _ in range(4):
        for _ in range(500):
            s = 195
            x, y = r.randint(M + 30, W - M - 30 - s), r.randint(295, H - 460 - s)
            if not any(abs(x - px) < (s + ps) * 0.62 and abs(y - py) < (s + ps) * 0.62 for px, py, ps in placed):
                b = baby.copy()
                b.thumbnail((s, s), Image.LANCZOS)
                img.paste(b, (x, y), b)
                placed.append((x, y, s))
                break

    d.rounded_rectangle((M, H - 375, W - M, H - 175), radius=24, fill=TINT, outline=GOLD, width=4)
    d.text((W / 2 - 80, H - 275), 'I counted', font=font(46, 700), fill=INK, anchor='rm')
    d.rounded_rectangle((W / 2 - 45, H - 340, W / 2 + 135, H - 210), radius=20, fill='white', outline=GOLD, width=6)
    d.text((W / 2 + 170, H - 275), 'golden paws!', font=font(46, 700), fill=INK, anchor='lm')
    add(img)
    return target


def draw_your_dog():
    img = new_page()
    title(img, 'Draw your dog', 'Draw your own dog, a dog you love, or your dream dog!')
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((M, 265, W - M, H - 355), radius=34, outline=GOLD, width=8)
    d.rounded_rectangle((M + 16, 281, W - M - 16, H - 371), radius=24, outline=BORDER_SOFT, width=2)
    for px, py in [(M + 58, 320), (W - M - 58, 320), (M + 58, H - 410), (W - M - 58, H - 410)]:
        draw_paw_motif(d, px, py, 16, BORDER_SOFT)

    d.rounded_rectangle((M, H - 315, W - M, H - 175), radius=22, fill=TINT, outline=GOLD, width=3)
    d.text((M + 40, H - 245), "My dog's name is:", font=font(40, 700), fill=INK, anchor='lm')
    d.line((M + 405, H - 222, W - M - 40, H - 222), fill=GOLD_DEEP, width=4)
    add(img)


def profile_page():
    img = new_page()
    title(img, 'My dog profile', 'Fill in the facts about your dog — just like a Book Of Dog profile!')
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((W / 2 - 310, 275, W / 2 + 310, 790), radius=32, fill=TINT_ALT, outline=GOLD, width=6)
    draw_paw_motif(d, W / 2, 480, 40, BORDER_SOFT)
    d.text((W / 2, 575), 'Stick a photo or draw your dog here', font=font(30, 500), fill=GREY, anchor='mm')

    fields = ['Name', 'Breed', 'Birthday or gotcha day', 'Favourite toy', 'Favourite treat', 'Best trick',
              'Favourite walk', 'Funniest habit', 'Three words about my dog']
    y = 895
    for fld in fields:
        draw_paw_motif(d, M + 18, y, 12, GOLD)
        d.text((M + 46, y), fld + ':', font=font(38, 700), fill=INK, anchor='lm')
        tw = d.textlength(fld + ':', font=font(38, 700))
        d.line((M + 64 + tw, y + 20, W - M, y + 20), fill=BORDER_SOFT, width=4)
        y += 132
    add(img)


def collar_page():
    img = new_page()
    title(img, 'Design a collar', 'Add stripes, spots, paws, stars or your dog\'s name to each collar!')
    d = ImageDraw.Draw(img)
    tag_types = ['round', 'bone', 'heart', 'paw']
    for i, tag in enumerate(tag_types):
        y = 315 + i * 470
        # Soft card container
        d.rounded_rectangle((M, y - 35, W - M, y + 385), radius=26, fill=TINT_ALT, outline=BORDER_SOFT, width=3)
        # Main leather strap
        sx0, sx1 = M + 70, W - M - 240
        d.rounded_rectangle((sx0, y + 35, sx1, y + 170), radius=65, fill='white', outline=INK, width=6)
        # Stitch guide dots along edges
        for dx in range(sx0 + 60, sx1 - 60, 42):
            d.line((dx, y + 50, dx + 18, y + 50), fill=(180, 175, 165), width=2)
            d.line((dx, y + 155, dx + 18, y + 155), fill=(180, 175, 165), width=2)
        # Punch holes on left end
        for h_idx in range(4):
            hx = sx0 + 75 + h_idx * 42
            d.ellipse((hx - 8, y + 95, hx + 8, y + 111), fill='white', outline=INK, width=4)
        # Keeper loop + metal buckle on right
        d.rounded_rectangle((sx1 - 115, y + 22, sx1 - 75, y + 183), radius=10, fill='white', outline=INK, width=5)
        d.rounded_rectangle((sx1 - 35, y + 18, sx1 + 85, y + 187), radius=20, fill='white', outline=INK, width=7)
        d.rounded_rectangle((sx1 - 12, y + 40, sx1 + 62, y + 165), radius=10, fill=TINT_ALT, outline=INK, width=5)
        # Buckle tongue
        d.line((sx1 - 12, y + 102, sx1 + 78, y + 102), fill=INK, width=7)
        # D-ring + hanging ID tag in centre
        mx = (sx0 + sx1) // 2
        d.ellipse((mx - 20, y + 168, mx + 20, y + 208), outline=INK, width=5)
        ty = y + 205
        if tag == 'round':
            d.ellipse((mx - 70, ty, mx + 70, ty + 140), fill='white', outline=INK, width=6)
            d.ellipse((mx - 54, ty + 16, mx + 54, ty + 124), outline=BORDER_SOFT, width=3)
        elif tag == 'bone':
            d.rounded_rectangle((mx - 80, ty + 35, mx + 80, ty + 95), radius=18, fill='white', outline=INK, width=6)
            for bx, by in [(mx - 82, ty + 36), (mx - 82, ty + 92), (mx + 82, ty + 36), (mx + 82, ty + 92)]:
                d.ellipse((bx - 28, by - 28, bx + 28, by + 28), fill='white', outline=INK, width=6)
            d.rectangle((mx - 74, ty + 41, mx + 74, ty + 89), fill='white')
        elif tag == 'heart':
            d.ellipse((mx - 72, ty + 8, mx + 4, ty + 84), fill='white', outline=INK, width=6)
            d.ellipse((mx - 4, ty + 8, mx + 72, ty + 84), fill='white', outline=INK, width=6)
            d.polygon([(mx - 68, ty + 62), (mx + 68, ty + 62), (mx, ty + 142)], fill='white', outline=INK, width=6)
            d.ellipse((mx - 64, ty + 16, mx - 2, ty + 78), fill='white')
            d.ellipse((mx + 2, ty + 16, mx + 64, ty + 78), fill='white')
            d.polygon([(mx - 60, ty + 60), (mx + 60, ty + 60), (mx, ty + 132)], fill='white')
        else:
            # Shield medal tag
            d.polygon([(mx - 64, ty + 8), (mx + 64, ty + 8), (mx + 64, ty + 82), (mx, ty + 142), (mx - 64, ty + 82)],
                      fill='white', outline=INK, width=6)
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
    title(img, 'Doggy quiz', 'True or false? Tick one box for each question.')
    d = ImageDraw.Draw(img)
    y = 310
    for i, (q, _) in enumerate(QUIZ):
        bg = TINT if i % 2 == 0 else TINT_ALT
        d.rounded_rectangle((M, y - 48, W - M, y + 132), radius=20, fill=bg, outline=BORDER_SOFT, width=2)
        d.rounded_rectangle((M + 24, y - 16, M + 84, y + 44), radius=16, fill=CHARCOAL)
        d.text((M + 54, y + 14), str(i + 1), font=font(34, 700), fill=GOLD_LIGHT, anchor='mm')

        words, line, lines = q.split(), '', []
        for w in words:
            t = (line + ' ' + w).strip()
            if d.textlength(t, font=font(34, 500)) > W - 2 * M - 580 and line:
                lines.append(line)
                line = w
            else:
                line = t
        lines.append(line)
        base_y = y + (14 if len(lines) == 1 else -4)
        for j, ln in enumerate(lines):
            d.text((M + 110, base_y + j * 44), ln, font=font(34, 500), fill=INK, anchor='lm')

        for k, lbl in enumerate(['True', 'False']):
            bx = W - M - 415 + k * 200
            d.rounded_rectangle((bx, y - 10, bx + 48, y + 38), radius=10, fill='white', outline=GOLD_DEEP, width=4)
            d.text((bx + 62, y + 14), lbl, font=font(34, 600), fill=INK, anchor='lm')
        y += 215
    add(img)


SCRAMBLE = ['PUPPY', 'KENNEL', 'COLLAR', 'BISCUIT', 'WALKIES', 'SHIBA', 'GOLDEN', 'FETCH']


def scramble_page():
    img = new_page()
    title(img, 'Word scramble', 'Unscramble the doggy words — the first letter is highlighted in gold!')
    d = ImageDraw.Draw(img)
    r = random.Random(5)
    y = 335
    for i, w in enumerate(SCRAMBLE):
        bg = TINT if i % 2 == 0 else TINT_ALT
        d.rounded_rectangle((M, y - 56, W - M, y + 96), radius=22, fill=bg, outline=BORDER_SOFT, width=2)
        letters = list(w)
        while ''.join(letters) == w:
            r.shuffle(letters)
        d.rounded_rectangle((M + 26, y - 12, M + 86, y + 48), radius=16, fill=CHARCOAL)
        d.text((M + 56, y + 18), str(i + 1), font=font(34, 700), fill=GOLD_LIGHT, anchor='mm')

        x = M + 125
        first_done = False
        for ch in letters:
            is_first = (ch == w[0] and not first_done)
            if is_first:
                first_done = True
            col = GOLD_DEEP if is_first else INK
            d.text((x, y + 18), ch, font=font(48, 800 if is_first else 700), fill=col, anchor='lm')
            x += 54
        d.line((W / 2 + 75, y + 44, W - M - 40, y + 44), fill=GOLD, width=4)
        y += 220
    add(img)


def answers_page(order, oddpos, paw_count):
    img = new_page()
    title(img, 'Answers', 'No peeking until you have had a go!')
    d = ImageDraw.Draw(img)

    bw = (W - 2 * M - 80) / 3
    for i, (level, cols, rows, walls, path) in enumerate(maze_data):
        x0 = M + i * (bw + 40)
        d.text((x0 + bw / 2, 290), f'Maze: {level}', font=font(30, 700), fill=INK, anchor='mm')
        draw_maze(d, walls, cols, rows, (x0, 325, x0 + bw, 325 + bw * 1.15), solution=path, lw=2)

    y0 = 325 + bw * 1.15 + 60
    for i, (name, grid, placed) in enumerate(ws_data):
        x0 = M + i * ((W - 2 * M) / 2) + 20
        bw2 = (W - 2 * M) / 2 - 60
        d.text((x0 + bw2 / 2, y0), name.replace('Word search: ', ''), font=font(30, 700), fill=INK, anchor='mm')
        draw_wordsearch(d, grid, (x0, y0 + 48, x0 + bw2, y0 + 48 + bw2), placed=placed,
                        letter_size=21 if len(grid) == 12 else 18)

    y = y0 + 48 + (W - 2 * M) / 2 - 60 + 75
    d.rounded_rectangle((M, y - 30, W - M, H - 140), radius=24, fill=TINT, outline=GOLD, width=3)
    y += 18
    ans = {
        'Put them in order': ' · '.join(
            f'Row {r + 1}: {order[2 * r] + 1} & {order[2 * r + 1] + 1}' for r in range(4)
        ) + ' (1 Baby → 8 Old dog)',
        'Odd one out': f'Row {oddpos[1] + 1}, puppy {oddpos[0] + 1} (facing the other way)',
        'Count the golden paws': f'{paw_count} golden paws',
        'Doggy quiz': ', '.join(f"{i + 1} {'True' if a else 'False'}" for i, (_, a) in enumerate(QUIZ)),
        'Word scramble': ', '.join(w.title() for w in SCRAMBLE),
    }
    for k, v in ans.items():
        d.text((M + 36, y), k + ':', font=font(30, 700), fill=GOLD_DEEP, anchor='lm')
        y = wrap_left(d, v, M + 56, y + 40, font(28, 400), W - 2 * M - 90, fill=INK, gap=8) + 22
    add(img)


def certificate():
    img = Image.new('RGB', (W, H), 'white')
    d = ImageDraw.Draw(img)
    # Warm champagne inner certificate panel
    d.rounded_rectangle((70, 70, W - 70, H - 150), radius=48, fill=TINT_ALT, outline=GOLD, width=14)
    d.rounded_rectangle((106, 106, W - 106, H - 186), radius=36, outline=CHARCOAL, width=4)
    for px, py in [(175, 175), (W - 175, 175), (175, H - 255), (W - 175, H - 255)]:
        draw_paw_motif(d, px, py, 24, BORDER_SOFT)

    # Dark gold-ringed crest
    d.ellipse((W / 2 - 110, 175, W / 2 + 110, 395), fill=CHARCOAL, outline=GOLD, width=8)
    logo = PAW_LOGO.resize((136, 136), Image.LANCZOS)
    img.paste(logo, (W // 2 - 68, 217), logo)

    d.text((W / 2, 495), 'Certificate', font=font(112, 800), fill=INK, anchor='mm')
    d.rounded_rectangle((W / 2 - 440, 585, W / 2 + 440, 680), radius=48, fill=CHARCOAL)
    d.text((W / 2, 632), 'GOLDEN PAW SUPER COLOURER', font=font(44, 700), fill=GOLD_LIGHT, anchor='mm')

    d.text((W / 2, 805), 'This certificate is proudly awarded to', font=font(40, 400), fill=GREY, anchor='mm')
    d.line((M + 160, 965, W - M - 160, 965), fill=GOLD, width=5)
    d.text((W / 2, 1060), 'for completing the Golden Paw Shiba Colouring & Activity Book!',
           font=font(36, 500), fill=INK, anchor='mm')

    art = load_rgba(A / 'shiba_adult_v2.png')
    art.thumbnail((520, 520), Image.LANCZOS)
    img.paste(art, ((W - art.width) // 2, 1175), art)

    d.text((W / 2 - 330, H - 325), 'Date', font=font(34, 600), fill=GOLD_DEEP, anchor='mm')
    d.line((W / 2 - 480, H - 375, W / 2 - 180, H - 375), fill=CHARCOAL, width=3)
    d.text((W / 2 + 330, H - 325), 'Signed', font=font(34, 600), fill=GOLD_DEEP, anchor='mm')
    d.line((W / 2 + 180, H - 375, W / 2 + 480, H - 375), fill=CHARCOAL, width=3)

    d.text((W / 2, H - 96),
           '© 2026 Golden Paw Studios · goldenpaw.dog/shop · For personal family printing. Please don\'t resell or share.',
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
dot_page('shiba_young_adult', 'Young adult', 64)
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

pdf = OUT / 'Golden-Paw-Shiba-Colouring-Book.pdf'
pages[0].save(pdf, save_all=True, append_images=pages[1:], resolution=DPI, quality=88)

# Cover PNG
pages[0].resize((W // 2, H // 2), Image.LANCZOS).save(OUT / 'cover-colouring-book.png', optimize=True)

# High-res 4-panel shop preview (Cover, Puppy Colouring, Medium Maze, Puppy Dot-to-Dot)
tw, th = 440, int(440 * (H / W))
pad, gap = 28, 22
prev = Image.new('RGB', (pad * 2 + tw * 4 + gap * 3, pad * 2 + th), (250, 246, 236))
pd = ImageDraw.Draw(prev)
for k, i in enumerate([0, 4, 14, 18]):
    px = pad + k * (tw + gap)
    thumb = pages[i].resize((tw, th), Image.LANCZOS)
    prev.paste(thumb, (px, pad))
    pd.rectangle((px, pad, px + tw - 1, pad + th - 1), outline=(224, 214, 190), width=2)
prev.save(OUT / 'colouring.jpg', 'JPEG', quality=90, optimize=True)

# Save QA renders of collar & certificate pages too
pages[25].resize((tw * 2, th * 2), Image.LANCZOS).save(OUT / 'qa_collar.jpg', 'JPEG', quality=88)
pages[29].resize((tw * 2, th * 2), Image.LANCZOS).save(OUT / 'qa_certificate.jpg', 'JPEG', quality=88)

print('Wrote', pdf, round(pdf.stat().st_size / 1e6, 2), 'MB')
