"""Prototipo del arte del modo historia (NO es parte del addon todavia).

Dibuja con el Canvas de build-assets.py, asi que lo aprobado pasa tal cual a
scripts/zones.py (guarida de Onyxia) y a un script de personajes (Pepe).

    python Images/mockups/story-art.py          # PNG en Images/mockups/story/
"""
import importlib.util
import math
import os
import random
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(HERE, "story")


def load(name, file):
    spec = importlib.util.spec_from_file_location(name, os.path.join(ROOT, "scripts", file))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


zones, mounts = load("zones", "zones.py"), load("mounts", "mounts.py")
ba = zones.ba
Canvas, Ellipse, Capsule, Poly, mix = zones.Canvas, zones.Ellipse, zones.Capsule, zones.Poly, zones.mix
jagged, fill_below, haze, surface = zones.jagged, zones.fill_below, zones.haze, zones.surface


def pts(d, x=0.0, y=0.0, k=1.0, flip=False):
    """Trazado SVG -> puntos, escalado k y movido a (x, y)."""
    s = -1 if flip else 1
    return [(x + s * px * k, y + (py - mounts.DY) * k) for px, py in mounts.path(d)]


# ---------------------------------------------------------------- Onyxia

def onyxia(cv, x, y, k):
    """La madre de la nidada, de frente, con las alas abiertas; se funde con la cueva."""
    out, scale, light = (16, 10, 18), (50, 36, 56), (86, 62, 92)
    membrane, bone = (74, 26, 36), (34, 22, 38)
    rim = (226, 104, 44)
    wing = "M10 -4 L42 -60 L60 -86 Q112 -92 156 -58 Q126 -44 134 -6 Q106 -10 102 28 Q76 14 62 46 Q44 26 14 32 Z"
    for f in (False, True):
        w = Poly(pts(wing, x, y, k, f))
        cv.fill(w, rim, expand=1.6 * k * 0.6, alpha=0.55)
        cv.fill(w, lambda px, py: mix(membrane, (128, 44, 36), (py - (y - 86 * k)) / (140 * k)))
        for tip in ((156, -58), (134, -6), (102, 28), (62, 46)):
            (ax, ay), (bx, by) = pts("M60 -86 L%d %d" % tip, x, y, k, f)
            cv.fill(Capsule(ax, ay, bx, by, 1.5 * k), bone)
        arm = pts("M8 0 L42 -60 L60 -86", x, y, k, f)
        for a, b in zip(arm, arm[1:]):
            cv.fill(Capsule(a[0], a[1], b[0], b[1], 4 * k), out)
            cv.fill(Capsule(a[0], a[1], b[0], b[1], 2.8 * k), scale)
        cv.fill(Poly(pts("M57 -84 L62 -102 L66 -84 Z", x, y, k, f)), (196, 180, 160))
    items = []
    for f in (False, True):                                    # patas
        items.append((Poly(pts("M14 22 Q36 26 34 52 L38 70 L14 70 L18 52 Z", x, y, k, f)), scale))
    items.append((Ellipse(x, y + 26 * k, 25 * k, 40 * k), scale))
    items.append((Poly(pts("M-17 6 Q-12 -20 -9 -44 L9 -44 Q12 -20 17 6 Z", x, y, k)), scale))
    cv.group(items, out, 1.8 * k)
    for i in range(9):                                         # placas del vientre y cuello
        t = i / 8.0
        w = (6 + 9 * math.sin(min(1, t * 1.2) * 1.7)) * k
        cv.fill(Ellipse(x, y + (-32 + 88 * t) * k, w, 6.4 * k), mix((150, 84, 62), (204, 112, 60), t))
        cv.fill(Ellipse(x, y + (-34 + 88 * t) * k, w * 0.92, 5.0 * k), mix((110, 66, 62), (156, 84, 58), t))
    for f in (False, True):                                    # garras
        for c in (16, 24, 32):
            cv.fill(Poly(pts("M%d 66 L%d 66 L%d 76 Z" % (c, c + 6, c + 3), x, y, k, f)), (206, 190, 168))
    for f in (False, True):                                    # cuernos y puas de la mandibula
        cv.fill(Poly(pts("M5 -68 Q20 -80 22 -104 Q34 -82 14 -58 Z", x, y, k, f)), out, expand=1.2 * k)
        cv.fill(Poly(pts("M5 -68 Q20 -80 22 -104 Q34 -82 14 -58 Z", x, y, k, f)), (176, 156, 140))
        for d in ("M12 -58 L27 -62 L13 -50 Z", "M11 -50 L23 -47 L10 -42 Z"):
            cv.fill(Poly(pts(d, x, y, k, f)), out, expand=k)
            cv.fill(Poly(pts(d, x, y, k, f)), light)
    head = Poly(pts("M-13 -68 Q-18 -54 -10 -42 L-7 -26 Q0 -20 7 -26 L10 -42 Q18 -54 13 -68 Q0 -78 -13 -68 Z", x, y, k))
    cv.fill(head, out, expand=1.6 * k)
    cv.fill(head, scale)
    cv.fill(Poly(pts("M-4 -72 L-3 -34 Q0 -30 3 -34 L4 -72 Z", x, y, k)), light)
    for f in (False, True):
        eye = pts("M3.5 -49 L12.5 -57 L12 -50 Q8 -46 3.5 -49 Z", x, y, k, f)
        ex, ey = pts("M8 -51", x, y, k, f)[0]
        cv.field(ex - 14 * k, ey - 14 * k, ex + 14 * k, ey + 14 * k, lambda px, py, ex=ex, ey=ey: (
            (255, 130, 30), max(0.0, 1 - math.hypot(px - ex, py - ey) / (14 * k)) ** 2 * 0.7))
        cv.fill(Poly(eye), (255, 206, 80))
        nx, ny = pts("M3 -28", x, y, k, f)[0]
        cv.fill(Ellipse(nx, ny, 1.3 * k, 1.0 * k), (255, 120, 40))


# ------------------------------------------------------- guarida: escenario

def egg(cv, x, y, h, rnd):
    a = rnd.uniform(-0.2, 0.2)
    cv.fill(Ellipse(x, y - h * 0.5, h * 0.36, h * 0.5, a), (30, 16, 20), expand=0.9)
    cv.fill(Ellipse(x, y - h * 0.5, h * 0.36, h * 0.5, a), (108, 52, 58))
    cv.fill(Ellipse(x - h * 0.08, y - h * 0.62, h * 0.2, h * 0.28, a), (164, 84, 74))
    for _ in range(4):
        cv.fill(Ellipse(x + rnd.uniform(-0.2, 0.2) * h, y - rnd.uniform(0.2, 0.75) * h, h * 0.045, h * 0.045), (250, 164, 84))


def lava_fall(cv, x, y0, y1, w):
    def f(px, py):
        c = x + 3 * math.sin(py / 23.0 + x)
        ww = w * (0.8 + 0.35 * (py - y0) / (y1 - y0) + 0.12 * math.sin(py / 7.0))
        d = abs(px - c) / ww
        if d < 1:
            return mix((255, 228, 130), (240, 92, 28), d ** 1.5), 1.0
        g = 1 - (d - 1) / 4.0
        return ((255, 100, 30), 0.38 * g * g) if g > 0 else None
    cv.field(x - w * 7, y0, x + w * 7, y1, f)


def hanging(cv, line, color):
    """Todo lo que esta por encima de line(x): el techo de la cueva."""
    cv.field(0, 0, 512, 512, lambda x, y: (color(x, y) if callable(color) else color, 1.0) if y < line(x) else None)


def spikes(x, seed, per, amp):
    """Estalactitas: puntas finas de largo variable."""
    c = math.floor(x / per)
    h = 0.35 + 0.65 * abs(math.sin(c * 12.9898 + seed) * 43.7585 % 1.0)
    d = abs((x / per - c) - 0.5) * 2
    return amp * h * (1 - d) ** 1.7


def onyxia_sky():
    rnd = random.Random(191)
    cv = Canvas(512, 512, ss=2)
    zones.sky_gradient(cv, (26, 15, 24), (120, 44, 28), 470, 1.5)

    def wall(x, y):                                            # vetas de roca de la pared del fondo
        v = math.sin(x / 13.0 + 2.2 * math.sin(y / 61.0)) + 0.6 * math.sin(x / 5.3 + y / 37.0)
        return ((14, 8, 14), 0.16 * v) if v > 0 else ((214, 104, 62), -0.045 * v)
    cv.field(0, 0, 512, 512, wall)

    def glow(x, y):                                            # resplandor detras de Onyxia
        d = math.hypot((x - 256) / 1.35, y - 330) / 190.0
        return ((255, 122, 44), (1 - d) ** 2 * 0.62) if d < 1 else None
    cv.field(0, 90, 512, 512, glow)
    for x, y0, w in ((70, 40, 5.5), (447, 40, 7), (404, 40, 2.6)):
        lava_fall(cv, x, y0, 476, w)
    hanging(cv, lambda x: 60 + 30 * abs(x - 256) / 256.0 + 6 * math.sin(x / 21.0) + spikes(x, 1.0, 29, 74),
            lambda x, y: mix((40, 23, 32), (78, 38, 38), y / 150.0))
    hanging(cv, lambda x: 20 + 50 * (abs(x - 256) / 256.0) ** 2 + 5 * math.sin(x / 17.0) + spikes(x + 11, 4.0, 43, 70),
            lambda x, y: mix((20, 12, 18), (38, 21, 27), y / 130.0))
    side = lambda x: 512 - 330 * (max(0.0, abs(x - 256) - 178) / 78.0) ** 1.6 + 9 * math.sin(x / 6.0)
    onyxia(cv, 256, 366, 1.12)
    fill_below(cv, 0, 512, lambda x: 452 + 2 * math.sin(x / 14.0),
               lambda x, y, s: mix((255, 196, 92), (226, 78, 24), (y - s) / 26.0))         # lago de lava
    haze(cv, 420, 480, (255, 120, 40), 0.35)
    fill_below(cv, 0, 512, side, lambda x, y, s: mix((62, 32, 34), (26, 15, 20), (y - s) / 60.0))
    near = lambda x: jagged(x, 486, 15, 2.4)
    fill_below(cv, 0, 512, near, lambda x, y, s: mix((50, 28, 32), (22, 13, 18), (y - s) / 26.0))
    for x, h in ((112, 24), (130, 19), (96, 18), (372, 20), (390, 26), (408, 18)):
        egg(cv, x, near(x) + 6, h, rnd)
    for _ in range(60):                                        # brasas
        r = rnd.uniform(0.6, 1.6)
        cv.fill(Ellipse(rnd.uniform(0, 512), rnd.uniform(110, 480), r, r), (255, 180, 84), alpha=rnd.uniform(0.35, 0.9))
    return cv


def onyxia_far():
    rnd = random.Random(193)
    cv = Canvas(512, 128, ss=2)
    x = -6
    while x < 520:                                             # estalagmitas
        edge = abs(x - 256) / 256.0
        h, w = rnd.uniform(16, 34) + 62 * edge ** 1.6, rnd.uniform(12, 22)
        cv.fill(Poly([(x - w, 126), (x - w * 0.2, 122 - h), (x + w * 0.15, 118 - h), (x + w, 126)]), (34, 20, 26))
        cv.fill(Poly([(x - w, 126), (x - w * 0.2, 122 - h), (x - w * 0.02, 119 - h), (x - w * 0.5, 126)]), (126, 56, 38), alpha=0.7)
        x += rnd.uniform(15, 27)
    zones.band(cv, (34, 20, 26))
    return cv


def onyxia_ground():
    rnd = random.Random(195)
    cv = Canvas(512, 128, ss=2)
    for x, h in ((26, 40), (52, 32), (78, 25), (436, 25), (462, 36), (490, 42)):
        egg(cv, x, surface(x) + 6, h, rnd)
    zones.soil(cv, (104, 62, 56), (58, 36, 40), (24, 15, 20))
    for _ in range(20):                                        # suelo agrietado que brilla por debajo
        x = rnd.uniform(0, 512)
        p = [(x, surface(x) + rnd.uniform(9, 32))]
        for _k in range(4):
            p.append((p[-1][0] + rnd.uniform(5, 11), p[-1][1] + rnd.uniform(-3, 3)))
        for (x1, y1), (x2, y2) in zip(p, p[1:]):
            cv.fill(Capsule(x1, y1, x2, y2, 2.6), (255, 100, 30), alpha=0.3)
            cv.fill(Capsule(x1, y1, x2, y2, 0.9), (255, 196, 96))
    for x in (150, 356):                                       # huesos
        y = surface(x) + 3
        cv.fill(Capsule(x - 8, y, x + 8, y - 3, 1.5), (206, 190, 164))
        for dx, dy in ((-8, -1.5), (-8, 1.5), (8, -4.5), (8, -1.5)):
            cv.fill(Ellipse(x + dx, y + dy, 1.9, 1.9), (206, 190, 164))
    return cv


# ------------------------------------------------------------------- Pepe

INK = (52, 22, 14)


def draw_pepe(cv, x=0.0, y=0.0, k=1.0, happy=False, sad=False):
    """Pajarito redondo naranja rojizo, cara y panza crema, copete, pico y patas azules."""
    P = lambda d: Poly(pts(d, x, y, k))
    E = lambda cx, cy, rx, ry, a=0.0: Ellipse(x + cx * k, y + cy * k, rx * k, ry * k, a)
    red, dark, cream = (232, 98, 38), (158, 52, 24), (255, 232, 200)
    for fx in (44, 58):                                        # patas
        for dx in (-5, 0, 5):
            cv.fill(Capsule(x + fx * k, y + 84 * k, x + (fx + dx) * k, y + 93 * k, 1.7 * k), INK, expand=1.3 * k)
        for dx in (-5, 0, 5):
            cv.fill(Capsule(x + fx * k, y + 84 * k, x + (fx + dx) * k, y + 93 * k, 1.7 * k), (72, 138, 190))
    cv.group([
        (P("M24 60 L4 44 L8 55 L0 58 L8 64 L3 72 L26 76 Z"), dark),
        (P("M44 20 Q40 8 50 0 Q51 8 60 4 Q58 12 66 20 Z"), dark),
        (E(48, 62, 29, 26), red),
        (E(55, 38, 26, 23), red),
    ], INK, 2.4 * k)
    cv.fill(E(56, 70, 19, 16), cream)
    cv.fill(E(64, 44, 17, 14), cream)
    cv.fill(E(50, 24, 11, 5, -0.3), (252, 142, 62), alpha=0.8)
    wing = "M20 48 Q36 42 43 56 Q42 74 22 82 L25 75 L15 76 L19 68 L12 66 Q12 54 20 48 Z"
    if happy:
        wing = "M34 62 Q24 62 14 48 Q8 38 2 22 L12 27 L12 17 L21 25 L24 17 Q38 34 42 52 Z"
    cv.fill(P(wing), INK, expand=2.0 * k)
    cv.fill(P(wing), dark)
    for ex, r in ((55, 7.4), (75, 6.2)):                       # ojos grandes
        if happy:
            cv.fill(ba.Arc(x + ex * k, y + 41 * k, 5 * k, 1.5 * k, 200, 340), INK)
            continue
        cv.fill(E(ex, 38, r, r * 1.08), INK)
        cv.fill(E(ex + 0.6, 39.5, r * 0.72, r * 0.72), (52, 66, 128))
        cv.fill(E(ex + 0.6, 38.4, r * 0.42, r * 0.5), (14, 12, 28))
        cv.fill(E(ex + 2.2, 35, r * 0.3, r * 0.3), (255, 255, 255))
        if sad:
            s = 1 if ex < 65 else -1
            cv.fill(Capsule(x + (ex - 6) * k, y + (29 + 2 * s) * k, x + (ex + 6) * k, y + (29 - 2 * s) * k, 1.4 * k), INK)
    beak = "M60 45 Q68 41 75 45 Q73 55 68 58 Q62 54 60 45 Z"
    cv.fill(P(beak), INK, expand=1.6 * k)
    cv.fill(P(beak), (66, 134, 186))
    cv.fill(P("M63 45 Q68 43 72 45 L70 48 L65 48 Z"), (136, 194, 228))


def pepe(happy=False):
    cv = Canvas(128, 128, 100, 100, ss=4)
    draw_pepe(cv, 6, 3, 0.95, happy=happy)
    return cv


def cage():
    """Jaula colgante con Pepe: es el ultimo objetivo de la guarida."""
    cv = Canvas(128, 128, 100, 100, ss=4)
    ink, iron, gold = (30, 18, 20), (112, 98, 100), (236, 176, 66)
    cv.fill(Ellipse(50, 56, 33, 36), (40, 20, 26), alpha=0.55)
    draw_pepe(cv, 19, 26, 0.62, sad=True)
    bars = [(-31, -12), (-17, -6), (17, 6), (31, 12)]        # sin barra central: tapaba la cara
    for w, col in ((2.9, ink), (1.5, iron)):
        for bx, tx in bars:
            cv.fill(Capsule(50 + bx, 84, 50 + bx, 48, w), col)
            for (ax, ay), (cx, cy) in zip(*(lambda q: (q, q[1:]))(pts("M%d 48 Q%d 24 %d 17" % (50 + bx, 50 + bx, 50 + tx)))):
                cv.fill(Capsule(ax, ay, cx, cy, w), col)
    for x0, y0, x1, y1, r in ((16, 86, 84, 86, 4.2), (18, 50, 82, 50, 2.0), (38, 16, 62, 16, 3.2)):
        cv.fill(Capsule(x0, y0, x1, y1, r + 1.5), ink)
        cv.fill(Capsule(x0, y0, x1, y1, r), gold)
    cv.fill(ba.Arc(50, 7, 4.6, 2.8, 0, 359), ink)
    cv.fill(ba.Arc(50, 7, 4.6, 1.5, 0, 359), gold)
    return cv


def feather():
    """La pluma de Pepe: el ultimo objetivo de cada capitulo."""
    cv = Canvas(64, 64, 100, 100, ss=4)
    vane = Poly(pts("M22 80 Q10 50 34 26 Q56 6 86 8 Q88 40 70 60 L62 60 L62 68 Q46 84 22 80 Z"))
    cv.fill(vane, INK, expand=4)
    cv.fill(vane, lambda x, y: mix((255, 156, 66), (206, 58, 28), (y - x + 60) / 130.0))
    cv.fill(Poly(pts("M22 80 Q34 46 86 8 Q88 40 70 60 L62 60 L62 68 Q46 84 22 80 Z")), (178, 50, 26), alpha=0.55)
    q = pts("M8 94 Q30 58 78 16")
    for a, b in zip(q, q[1:]):
        cv.fill(Capsule(a[0], a[1], b[0], b[1], 2.4), (255, 236, 206))
    return cv


# ------------------------------------------------------------------ salida

def read_tga(path):
    with open(path, "rb") as fh:
        data = fh.read()
    w, h = struct.unpack("<HH", data[12:16])
    rows = []
    for y in range(h):
        o = 18 + (h - 1 - y) * w * 4
        rows.append([(data[o + x * 4 + 2], data[o + x * 4 + 1], data[o + x * 4], data[o + x * 4 + 3]) for x in range(w)])
    return rows


ART = {"onyxia_sky": onyxia_sky, "onyxia_far": onyxia_far, "onyxia_ground": onyxia_ground,
       "pepe": pepe, "pepe_happy": lambda: pepe(True), "pepe_cage": cage, "feather": feather}


def main():
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:]
    for name, fn in ART.items():
        if not only or name in only:
            ba.write_png(os.path.join(OUT, name + ".png"), fn().pixels())
            print(" ->", name)


if __name__ == "__main__":
    main()
