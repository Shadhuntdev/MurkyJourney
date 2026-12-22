"""Escenarios de las zonas (arte original inspirado en el ambiente de cada zona de WoW Classic).

Cada zona tiene tres capas, con los mismos tamanos que el escenario de invierno:
  <zona>_sky     512x512  cielo y paisaje lejano: es lo que se ve durante toda la subida
  <zona>_far     512x128  arboles / siluetas cercanas (parallax, solo al inicio)
  <zona>_ground  512x128  suelo donde arranca Murky (solo al inicio)

    python scripts/zones.py            # vista previa en Images/zones/
    python scripts/zones.py tanaris    # solo algunas zonas
"""
import importlib.util
import math
import os
import random
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_spec = importlib.util.spec_from_file_location("ba", os.path.join(ROOT, "scripts", "build-assets.py"))
ba = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(ba)
mounts = ba.load_script("mounts", "mounts.py")   # trazados SVG (path) para Onyxia
Canvas, Ellipse, Capsule, Poly, Clip, mix, clamp = ba.Canvas, ba.Ellipse, ba.Capsule, ba.Poly, ba.Clip, ba.mix, ba.clamp


# ---------------------------------------------------------------------------
# Ayudas
# ---------------------------------------------------------------------------

def ridge(x, base, waves, seed=0.0):
    """Altura de una linea de colinas: base + suma de senos (amplitud, periodo)."""
    y = base
    for k, (amp, per) in enumerate(waves):
        y += amp * math.sin(x / per + seed * (k + 1) * 1.7)
    return y


def fill_below(cv, x0, x1, line, color, alpha=1.0):
    """Rellena todo lo que esta debajo de line(x)."""
    def f(x, y):
        s = line(x)
        if y < s:
            return None
        return (color(x, y, s) if callable(color) else color, alpha)
    cv.field(x0, 0, x1, cv.ph / cv.k, f)


def surface(x):
    """Perfil del suelo: llano en el centro (donde arranca Murky), mas alto en los bordes."""
    e = abs(x - 256) / 256.0
    return 88 - 26 * e ** 2.2 + 2.5 * math.sin(x / 19.0)


def cloud(cv, x, y, s, col=(255, 255, 255), shade=(214, 228, 244), alpha=1.0):
    puffs = [(-1.0, 0.25, 0.75), (-0.35, -0.2, 1.0), (0.45, -0.05, 0.85), (1.05, 0.3, 0.6), (0.1, 0.35, 0.9)]
    for dx, dy, r in puffs:
        cv.fill(Ellipse(x + dx * s, y + dy * s + s * 0.12, r * s, r * s * 0.8), shade, alpha=alpha)
    for dx, dy, r in puffs:
        cv.fill(Ellipse(x + dx * s, y + dy * s, r * s * 0.95, r * s * 0.72), col, alpha=alpha)


def sun(cv, x, y, r, core, glow, glow_r):
    def g(px, py):
        d = math.hypot(px - x, py - y)
        if d > glow_r:
            return None
        return (glow, (1 - d / glow_r) ** 2 * 0.55)
    cv.field(x - glow_r, y - glow_r, x + glow_r, y + glow_r, g)
    cv.fill(Ellipse(x, y, r, r), core)


def oak(cv, x, base, h, dark, light, trunk=(92, 64, 44)):
    """Roble redondo: tronco y copa de varias bolas, con luz arriba a la izquierda."""
    w = h * 0.75
    cv.fill(Poly([(x - w * 0.07, base), (x + w * 0.07, base), (x + w * 0.05, base - h * 0.45), (x - w * 0.05, base - h * 0.45)]), trunk)
    balls = [(-0.28, 0.58, 0.32), (0.28, 0.6, 0.3), (0.0, 0.78, 0.36), (-0.12, 0.5, 0.3), (0.16, 0.46, 0.28)]
    for dx, dy, r in balls:
        cv.fill(Ellipse(x + dx * w, base - dy * h, r * w, r * w * 0.9), dark)
    for dx, dy, r in balls:
        cv.fill(Ellipse(x + dx * w - r * w * 0.18, base - dy * h - r * w * 0.2, r * w * 0.62, r * w * 0.5), light, alpha=0.55)


# ---------------------------------------------------------------------------
# Elwynn Forest (Alianza, 1-10): prados verdes, robles, dia azul
# ---------------------------------------------------------------------------

def elwynn_sky():
    rnd = random.Random(31)
    cv = Canvas(512, 512, ss=2)
    top, hor = (66, 138, 222), (196, 226, 250)
    cv.field(0, 0, 512, 512, lambda x, y: (mix(top, hor, (y / 430.0) ** 1.3), 1.0))
    sun(cv, 118, 96, 22, (255, 250, 220), (255, 244, 200), 120)
    for x, y, s in ((330, 70, 22), (450, 150, 16), (190, 190, 14), (60, 260, 12), (400, 270, 13), (270, 120, 10)):
        cloud(cv, x, y, s)
    # castillo lejano sobre la colina (silueta azulada, original)
    far_hill = lambda x: ridge(x, 392, [(10, 60), (6, 23)], 0.3)
    castle = (120, 150, 186)
    cx, by = 372, far_hill(372) + 4
    cv.fill(Poly([(cx - 44, by), (cx - 44, by - 26), (cx + 44, by - 26), (cx + 44, by)]), castle)
    for tx, th, tw in ((-40, 50, 9), (-14, 70, 11), (14, 60, 10), (40, 46, 9)):
        cv.fill(Poly([(cx + tx - tw / 2, by - 20), (cx + tx - tw / 2, by - th), (cx + tx + tw / 2, by - th), (cx + tx + tw / 2, by - 20)]), castle)
        cv.fill(Poly([(cx + tx - tw * 0.7, by - th), (cx + tx, by - th - tw * 1.6), (cx + tx + tw * 0.7, by - th)]), (70, 104, 170))
    for k in range(-4, 5):
        cv.fill(Poly([(cx + k * 9 - 3, by - 26), (cx + k * 9 - 3, by - 31), (cx + k * 9 + 3, by - 31), (cx + k * 9 + 3, by - 26)]), castle)
    # colinas: lejanas azul-verdosas, medias verdes con robles, cercanas mas oscuras
    fill_below(cv, 0, 512, far_hill, lambda x, y, s: mix((150, 190, 176), (128, 172, 150), (y - s) / 60.0))
    mid = lambda x: ridge(x, 436, [(14, 48), (7, 17)], 1.1)
    for _ in range(26):
        x = rnd.uniform(0, 512)
        oak(cv, x, mid(x) + 6, rnd.uniform(16, 26), (82, 140, 92), (130, 186, 120), trunk=(96, 110, 96))
    fill_below(cv, 0, 512, mid, lambda x, y, s: mix((112, 176, 92), (86, 150, 74), (y - s) / 50.0))
    near = lambda x: ridge(x, 478, [(10, 40), (5, 13)], 2.0)
    for _ in range(18):
        x = rnd.uniform(0, 512)
        oak(cv, x, near(x) + 6, rnd.uniform(24, 36), (52, 116, 58), (104, 170, 88))
    fill_below(cv, 0, 512, near, lambda x, y, s: mix((84, 156, 66), (62, 128, 54), (y - s) / 40.0))
    return cv


def elwynn_far():
    rnd = random.Random(41)
    cv = Canvas(512, 128, ss=2)
    items, x = [], -10
    while x < 530:
        items.append((x, rnd.uniform(56, 96)))
        x += rnd.uniform(26, 44)
    for x, h in items:
        oak(cv, x, 124, h, (40, 96, 52), (78, 140, 70), trunk=(64, 52, 40))
    cv.fill(Poly([(0, 116), (512, 116), (512, 128), (0, 128)]), (40, 96, 52))
    return cv


def elwynn_ground():
    rnd = random.Random(43)
    cv = Canvas(512, 128, ss=2)
    for x, h in ((24, 80), (64, 62), (452, 66), (492, 84)):
        oak(cv, x, surface(x) + 6, h, (44, 104, 52), (92, 160, 78), trunk=(80, 58, 40))
    # cerca de madera a la izquierda
    for k in range(4):
        px = 108 + k * 22
        cv.fill(Poly([(px - 2.5, surface(px) + 4), (px - 2.5, surface(px) - 18), (px, surface(px) - 21), (px + 2.5, surface(px) - 18), (px + 2.5, surface(px) + 4)]), (122, 86, 54))
    for dy in (12, 5):
        cv.fill(Capsule(106, surface(106) - dy, 178, surface(178) - dy, 1.6), (140, 100, 62))

    def grass(x, y):
        s = surface(x)
        if y < s:
            return None
        t = (y - s) / (128 - s + 1e-6)
        c = mix((124, 196, 84), (70, 136, 56), t)
        if y - s < 2.0:
            c = mix((168, 222, 112), c, (y - s) / 2.0)
        return (c, 1.0)

    cv.field(0, 0, 512, 128, grass)
    for _ in range(70):   # matas de pasto y flores
        x = rnd.uniform(0, 512)
        y = surface(x) + rnd.uniform(4, 36)
        if rnd.random() < 0.35:
            cv.fill(Ellipse(x, y, 1.6, 1.6), rnd.choice(((255, 244, 160), (255, 255, 255), (240, 150, 190))))
        else:
            for d in (-2, 0, 2):
                cv.fill(Capsule(x, y, x + d, y - 4, 0.6), (82, 150, 60))
    return cv


# ---------------------------------------------------------------------------
# Durotar (Horda, 1-10): rocas rojas, tierra naranja, empalizadas con puas
# ---------------------------------------------------------------------------

def mesa(cv, x, base, w, h, col, top_col):
    """Meseta de cima plana con paredes en talud."""
    cv.fill(Poly([(x - w / 2, base), (x - w * 0.36, base - h), (x + w * 0.36, base - h), (x + w / 2, base)]), col)
    cv.fill(Poly([(x - w * 0.36, base - h), (x + w * 0.36, base - h), (x + w * 0.33, base - h + 4), (x - w * 0.33, base - h + 4)]), top_col)


def stake_wall(cv, x0, x1, base, h, col, light):
    """Empalizada de troncos afilados."""
    x = x0
    k = 0
    while x < x1:
        hh = h * (0.85 + 0.15 * math.sin(k * 2.3))
        cv.fill(Poly([(x - 3.4, base), (x - 3.4, base - hh), (x, base - hh - 7), (x + 3.4, base - hh), (x + 3.4, base)]), col)
        cv.fill(Poly([(x - 3.4, base), (x - 3.4, base - hh), (x - 1, base - hh - 4), (x - 1, base)]), light, alpha=0.6)
        x += 7.2
        k += 1
    cv.fill(Capsule(x0, base - h * 0.45, x1, base - h * 0.45, 1.6), (70, 44, 30))


def durotar_sky():
    rnd = random.Random(51)
    cv = Canvas(512, 512, ss=2)
    top, hor = (92, 150, 210), (255, 206, 150)
    cv.field(0, 0, 512, 512, lambda x, y: (mix(top, hor, (y / 420.0) ** 1.2), 1.0))
    sun(cv, 390, 110, 24, (255, 246, 210), (255, 220, 160), 140)
    for x, y, s in ((120, 80, 14), (260, 160, 10), (460, 230, 9)):
        cloud(cv, x, y, s, col=(255, 236, 214), shade=(236, 196, 170), alpha=0.85)
    # mesetas lejanas
    for x, w, h in ((40, 120, 62), (170, 90, 44), (300, 140, 76), (440, 110, 54), (530, 90, 40)):
        mesa(cv, x, 420, w, h, (206, 136, 104), (226, 160, 122))
    fill_below(cv, 0, 512, lambda x: 412 + 4 * math.sin(x / 30.0), (206, 136, 104))
    # agujas de roca medias
    for x, h in ((70, 70), (96, 46), (236, 58), (380, 84), (404, 50), (486, 62)):
        cv.fill(Poly([(x - 14, 470), (x - 6, 470 - h), (x + 2, 470 - h - 6), (x + 9, 470 - h + 4), (x + 15, 470)]), (170, 92, 66))
        cv.fill(Poly([(x - 6, 470 - h), (x + 2, 470 - h - 6), (x + 2, 470), (x - 14, 470)]), (196, 116, 84), alpha=0.6)
    mid = lambda x: ridge(x, 452, [(10, 44), (5, 15)], 0.7)
    fill_below(cv, 0, 512, mid, lambda x, y, s: mix((184, 104, 70), (160, 86, 56), (y - s) / 40.0))
    # empalizada y torre lejanas sobre la colina cercana
    near = lambda x: ridge(x, 486, [(8, 36), (4, 12)], 1.9)
    stake_wall(cv, 300, 470, near(385) + 2, 16, (104, 66, 42), (150, 104, 66))
    tx, tb = 330, near(330)
    cv.fill(Poly([(tx - 12, tb), (tx - 9, tb - 46), (tx + 9, tb - 46), (tx + 12, tb)]), (96, 60, 40))
    cv.fill(Poly([(tx - 18, tb - 44), (tx, tb - 62), (tx + 18, tb - 44)]), (150, 50, 40))
    for d in (-16, 16):
        cv.fill(Capsule(tx + d * 0.6, tb - 50, tx + d * 1.2, tb - 60, 1.2), (226, 214, 190))
    fill_below(cv, 0, 512, near, lambda x, y, s: mix((158, 80, 50), (130, 62, 40), (y - s) / 30.0))
    return cv


def durotar_far():
    rnd = random.Random(61)
    cv = Canvas(512, 128, ss=2)
    # rocas y matorrales secos detras, empalizada delante
    for x, w, h in ((20, 70, 64), (140, 60, 48), (250, 90, 70), (380, 70, 56), (490, 80, 66)):
        cv.fill(Poly([(x - w / 2, 128), (x - w * 0.3, 128 - h), (x - w * 0.05, 128 - h - 8), (x + w * 0.3, 128 - h + 2), (x + w / 2, 128)]), (126, 62, 42))
    for _ in range(14):
        x = rnd.uniform(0, 512)
        for a in range(-3, 4):
            cv.fill(Capsule(x, 122, x + a * 4, 122 - rnd.uniform(10, 18), 0.9), (92, 56, 34))
    stake_wall(cv, -6, 518, 126, 44, (88, 54, 34), (132, 90, 56))
    cv.fill(Poly([(0, 118), (512, 118), (512, 128), (0, 128)]), (88, 54, 34))
    return cv


def durotar_ground():
    rnd = random.Random(63)
    cv = Canvas(512, 128, ss=2)
    # rocas en los bordes
    for x, w, h in ((26, 54, 46), (70, 34, 26), (446, 36, 28), (488, 58, 50)):
        b = surface(x) + 6
        cv.fill(Poly([(x - w / 2, b), (x - w * 0.36, b - h), (x + w * 0.1, b - h - 6), (x + w * 0.38, b - h * 0.8), (x + w / 2, b)]), (150, 76, 50))
        cv.fill(Poly([(x - w * 0.36, b - h), (x + w * 0.1, b - h - 6), (x + w * 0.02, b), (x - w / 2, b)]), (186, 104, 70), alpha=0.7)
    # cactus de Durotar
    for x in (120, 392):
        b = surface(x) + 2
        cv.fill(Capsule(x, b, x, b - 26, 3.2), (96, 130, 70))
        cv.fill(Capsule(x, b - 14, x - 8, b - 18, 2.2), (96, 130, 70))
        cv.fill(Capsule(x - 8, b - 18, x - 8, b - 26, 2.2), (96, 130, 70))
        cv.fill(Capsule(x, b - 10, x + 7, b - 13, 2.0), (96, 130, 70))
        cv.fill(Capsule(x + 7, b - 13, x + 7, b - 20, 2.0), (96, 130, 70))

    def dirt(x, y):
        s = surface(x)
        if y < s:
            return None
        t = (y - s) / (128 - s + 1e-6)
        c = mix((222, 136, 86), (156, 76, 48), t)
        if y - s < 2.0:
            c = mix((240, 170, 112), c, (y - s) / 2.0)
        return (c, 1.0)

    cv.field(0, 0, 512, 128, dirt)
    for _ in range(26):   # grietas
        x = rnd.uniform(0, 512)
        y = surface(x) + rnd.uniform(8, 34)
        a = rnd.uniform(-0.5, 0.5)
        L = rnd.uniform(6, 14)
        cv.fill(Capsule(x, y, x + L * math.cos(a), y + L * math.sin(a) * 0.4, 0.6), (140, 66, 40), alpha=0.7)
    for _ in range(40):   # piedritas
        x = rnd.uniform(0, 512)
        y = surface(x) + rnd.uniform(3, 36)
        cv.fill(Ellipse(x, y, rnd.uniform(1, 2.4), rnd.uniform(0.8, 1.6)), (170, 96, 64))
    return cv


# ---------------------------------------------------------------------------
# Ayudas compartidas por el resto de zonas
# ---------------------------------------------------------------------------

def sky_gradient(cv, top, hor, span=430.0, power=1.2):
    cv.field(0, 0, 512, 512, lambda x, y: (mix(top, hor, min(1.0, y / span) ** power), 1.0))


def stars(cv, rnd, n, y_max, col=(255, 255, 236)):
    for _ in range(n):
        r = rnd.uniform(0.6, 1.5)
        cv.fill(Ellipse(rnd.uniform(0, 512), rnd.uniform(0, y_max), r, r), col, alpha=rnd.uniform(0.4, 1.0))


def haze(cv, y0, y1, col, alpha):
    """Banda de niebla: mas densa en el centro de la banda."""
    mid, half = (y0 + y1) / 2.0, (y1 - y0) / 2.0

    def f(x, y):
        a = 1 - abs(y - mid) / half
        if a <= 0:
            return None
        return (col, a * a * alpha)
    cv.field(0, y0, 512, y1, f)


def soil(cv, rim, top, bottom, line=None):
    """Suelo de la capa ground: un borde claro arriba y degradado hacia abajo."""
    line = line or surface

    def f(x, y):
        s = line(x)
        if y < s:
            return None
        c = mix(top, bottom, (y - s) / (128 - s + 1e-6))
        if y - s < 2.0:
            c = mix(rim, c, (y - s) / 2.0)
        return (c, 1.0)
    cv.field(0, 0, 512, 128, f)


def band(cv, col, y=116):
    """Franja inferior de la capa far, para que no quede hueco sobre el suelo."""
    cv.fill(Poly([(0, y), (512, y), (512, 128), (0, 128)]), col)


def branch(cv, x, y, ang, length, w, col, depth, rnd):
    x2, y2 = x + length * math.sin(ang), y - length * math.cos(ang)
    cv.fill(Capsule(x, y, x2, y2, w), col)
    if depth > 0:
        for side in (-1, 1):
            branch(cv, x2, y2, ang + side * rnd.uniform(0.35, 0.75), length * rnd.uniform(0.6, 0.75),
                   w * 0.65, col, depth - 1, rnd)


def dead_tree(cv, rnd, x, base, h, col, depth=3):
    """Arbol seco y retorcido."""
    lean = rnd.uniform(-0.12, 0.12)
    trunk = h * 0.42
    tx, ty = x + trunk * math.sin(lean), base - trunk * math.cos(lean)
    cv.fill(Poly([(x - h * 0.06, base), (x + h * 0.06, base), (tx + h * 0.025, ty), (tx - h * 0.025, ty)]), col)
    for a in (-0.5, 0.05, 0.55):
        branch(cv, tx, ty, lean + a + rnd.uniform(-0.15, 0.15), h * rnd.uniform(0.26, 0.34), h * 0.022, col, depth, rnd)


def leaf(cv, x, y, ang, length, width, droop, col, alpha=1.0):
    """Hoja curva (para palmeras y helechos): ang 0 = derecha, pi/2 = arriba."""
    pts_l, pts_r = [], []
    n = 10
    for i in range(n + 1):
        t = i / float(n)
        px = x + math.cos(ang) * length * t
        py = y - math.sin(ang) * length * t + droop * length * t * t
        dx = math.cos(ang)
        dy = -math.sin(ang) + 2 * droop * t
        d = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / d, dx / d
        w = width * math.sin(math.pi * min(1.0, t * 1.05))
        pts_l.append((px + nx * w, py + ny * w))
        pts_r.append((px - nx * w, py - ny * w))
    cv.fill(Poly(pts_l + pts_r[::-1]), col, alpha=alpha)


def palm(cv, x, base, h, lean, trunk, dark, light):
    """Palmera de tronco curvo y hojas caidas."""
    seg = 8
    prev = (x, base)
    for i in range(1, seg + 1):
        t = i / float(seg)
        p = (x + lean * t * t, base - h * t)
        cv.fill(Capsule(prev[0], prev[1], p[0], p[1], h * (0.045 - 0.02 * t)), trunk)
        prev = p
    top = prev
    L = h * 0.5
    for a in (0.15, 0.75, 1.35, 1.85, 2.45, 3.0):
        leaf(cv, top[0], top[1], a, L, L * 0.13, 0.55, dark)
    for a in (0.45, 1.6, 2.7):
        leaf(cv, top[0], top[1] - 1, a, L * 0.85, L * 0.08, 0.5, light, alpha=0.8)
    cv.fill(Ellipse(top[0], top[1], h * 0.05, h * 0.05), trunk)


def acacia(cv, x, base, h, trunk, dark, light):
    """Arbol de sabana: tronco en Y y copa ancha y plana."""
    top = base - h * 0.62
    cv.fill(Poly([(x - h * 0.04, base), (x + h * 0.04, base), (x + h * 0.02, top), (x - h * 0.02, top)]), trunk)
    cv.fill(Capsule(x, base - h * 0.35, x - h * 0.3, top - h * 0.05, h * 0.025), trunk)
    cv.fill(Capsule(x, base - h * 0.4, x + h * 0.32, top - h * 0.02, h * 0.025), trunk)
    cv.fill(Ellipse(x - h * 0.05, top - h * 0.1, h * 0.62, h * 0.16), dark)
    cv.fill(Ellipse(x - h * 0.15, top - h * 0.15, h * 0.4, h * 0.08), light, alpha=0.6)


def needle(cv, x, base, w, h, col, light, rnd):
    """Aguja de roca alta y estrecha, con el lado iluminado."""
    pts_l, pts_r = [], []
    n = 7
    for i in range(n + 1):
        t = i / float(n)
        ww = w * (1 - t * 0.75) * (1 + rnd.uniform(-0.12, 0.12))
        yy = base - h * t
        pts_l.append((x - ww / 2, yy))
        pts_r.append((x + ww / 2, yy))
    tip = (x + rnd.uniform(-w * 0.1, w * 0.1), base - h - w * 0.3)
    cv.fill(Poly(pts_l + [tip] + pts_r[::-1]), col)
    cv.fill(Poly(pts_l + [tip, (x, base - h), (x, base)]), light, alpha=0.5)


def grass_tuft(cv, x, y, h, col, spread=2.5, n=3):
    for k in range(n):
        d = (k - (n - 1) / 2.0) * spread
        cv.fill(Capsule(x, y, x + d, y - h, 0.6), col)


def scatter(rnd, n, y0, y1):
    for _ in range(n):
        x = rnd.uniform(0, 512)
        yield x, surface(x) + rnd.uniform(y0, y1)


# ---------------------------------------------------------------------------
# Westfall (Alianza, 10-20): campos dorados, molinos y tarde calida
# ---------------------------------------------------------------------------

def windmill(cv, x, base, h, body, roof, blade):
    cv.fill(Poly([(x - h * 0.16, base), (x + h * 0.16, base), (x + h * 0.1, base - h * 0.7), (x - h * 0.1, base - h * 0.7)]), body)
    cv.fill(Poly([(x - h * 0.13, base - h * 0.68), (x, base - h * 0.86), (x + h * 0.13, base - h * 0.68)]), roof)
    hx, hy = x, base - h * 0.66
    for k in range(4):
        a = 0.4 + k * math.pi / 2
        ex, ey = hx + math.cos(a) * h * 0.55, hy + math.sin(a) * h * 0.55
        cv.fill(Capsule(hx, hy, ex, ey, h * 0.012), blade)
        px, py = -math.sin(a) * h * 0.07, math.cos(a) * h * 0.07
        cv.fill(Poly([(hx + (ex - hx) * 0.3, hy + (ey - hy) * 0.3), (ex, ey), (ex + px, ey + py),
                      (hx + (ex - hx) * 0.3 + px, hy + (ey - hy) * 0.3 + py)]), blade, alpha=0.75)
    cv.fill(Ellipse(hx, hy, h * 0.03, h * 0.03), roof)


def farmhouse(cv, x, base, w, wall, roof):
    cv.fill(Poly([(x - w / 2, base), (x + w / 2, base), (x + w / 2, base - w * 0.45), (x - w / 2, base - w * 0.45)]), wall)
    cv.fill(Poly([(x - w * 0.6, base - w * 0.42), (x, base - w * 0.85), (x + w * 0.6, base - w * 0.42)]), roof)


def westfall_sky():
    rnd = random.Random(71)
    cv = Canvas(512, 512, ss=2)
    sky_gradient(cv, (84, 146, 212), (252, 220, 164), 420)
    sun(cv, 96, 150, 22, (255, 246, 214), (255, 220, 150), 130)
    for x, y, s in ((300, 80, 20), (440, 170, 14), (200, 220, 11), (60, 300, 10)):
        cloud(cv, x, y, s, col=(255, 248, 236), shade=(240, 214, 190))
    far_hill = lambda x: ridge(x, 398, [(8, 70), (4, 25)], 0.9)
    farmhouse(cv, 150, far_hill(150) + 2, 30, (180, 150, 120), (150, 96, 80))
    windmill(cv, 186, far_hill(186) + 2, 52, (196, 168, 132), (150, 96, 80), (170, 140, 110))
    windmill(cv, 410, far_hill(410) + 2, 40, (196, 168, 132), (150, 96, 80), (170, 140, 110))
    fill_below(cv, 0, 512, far_hill, lambda x, y, s: mix((206, 182, 120), (190, 164, 104), (y - s) / 50.0))
    mid = lambda x: ridge(x, 440, [(12, 52), (6, 19)], 1.6)
    # campos en franjas (hileras de cultivo)
    fill_below(cv, 0, 512, mid, lambda x, y, s: mix((222, 186, 90), (196, 150, 64), (y - s) / 45.0 + 0.18 * math.sin((x + (y - s) * 3.0) / 6.0)))
    near = lambda x: ridge(x, 482, [(9, 42), (4, 14)], 2.4)
    for k in range(7):
        px = 40 + k * 22
        cv.fill(Capsule(px, near(px) + 2, px, near(px) - 12, 1.6), (120, 84, 50))
    cv.fill(Capsule(36, near(36) - 8, 178, near(178) - 8, 1.2), (138, 98, 60))
    fill_below(cv, 0, 512, near, lambda x, y, s: mix((214, 170, 76), (176, 128, 52), (y - s) / 30.0))
    return cv


def westfall_far():
    rnd = random.Random(73)
    cv = Canvas(512, 128, ss=2)
    farmhouse(cv, 380, 118, 70, (164, 120, 84), (126, 64, 52))
    windmill(cv, 450, 118, 100, (176, 140, 100), (126, 64, 52), (150, 116, 84))
    # trigo alto
    for _ in range(420):
        x = rnd.uniform(-4, 516)
        h = rnd.uniform(16, 34)
        c = mix((214, 168, 70), (170, 120, 44), rnd.random())
        cv.fill(Capsule(x, 126, x + rnd.uniform(-2, 2), 126 - h, 0.9), c)
        cv.fill(Ellipse(x, 126 - h, 1.3, 3.0), (236, 196, 100))
    # espantapajaros
    sx = 120
    cv.fill(Capsule(sx, 120, sx, 66, 1.6), (100, 70, 44))
    cv.fill(Capsule(sx - 18, 80, sx + 18, 80, 1.4), (100, 70, 44))
    cv.fill(Poly([(sx - 10, 78), (sx + 10, 78), (sx + 8, 100), (sx - 8, 100)]), (110, 90, 140))
    cv.fill(Ellipse(sx, 70, 6, 6), (220, 196, 140))
    cv.fill(Poly([(sx - 10, 66), (sx + 10, 66), (sx + 4, 56), (sx - 4, 56)]), (120, 90, 50))
    band(cv, (170, 120, 44), 120)
    return cv


def westfall_ground():
    rnd = random.Random(75)
    cv = Canvas(512, 128, ss=2)
    # fardo de heno y calabazas
    for x in (40, 470):
        b = surface(x) + 4
        cv.fill(Ellipse(x, b - 14, 24, 16), (220, 180, 90))
        for k in range(4):
            cv.fill(Capsule(x - 20, b - 22 + k * 5, x + 20, b - 22 + k * 5, 0.7), (190, 146, 64))
    for x in (96, 112, 410, 426):
        b = surface(x) + 6
        cv.fill(Ellipse(x, b - 6, 8, 6.5), (230, 130, 40))
        cv.fill(Ellipse(x - 2, b - 8, 3, 2.5), (250, 170, 80), alpha=0.7)
        cv.fill(Capsule(x, b - 12, x + 2, b - 15, 1.0), (90, 110, 50))
    soil(cv, (236, 206, 136), (206, 166, 100), (150, 110, 64))
    for x, y in scatter(rnd, 60, 4, 34):
        grass_tuft(cv, x, y, rnd.uniform(4, 8), (214, 170, 70))
    for x, y in scatter(rnd, 30, 6, 36):
        cv.fill(Ellipse(x, y, rnd.uniform(1, 2), 1.0), (170, 126, 76))
    return cv


# ---------------------------------------------------------------------------
# Duskwood (Alianza, 20-30): noche eterna, luna llena, arboles secos y lapidas
# ---------------------------------------------------------------------------

def duskwood_sky():
    rnd = random.Random(81)
    cv = Canvas(512, 512, ss=2)
    sky_gradient(cv, (18, 20, 48), (92, 78, 126), 440, 1.4)
    stars(cv, rnd, 90, 330)
    sun(cv, 372, 104, 26, (236, 236, 214), (200, 210, 236), 120)
    for dx, dy, r in ((-8, -6, 5), (7, 4, 4), (-3, 10, 3)):
        cv.fill(Ellipse(372 + dx, 104 + dy, r, r), (210, 210, 196))
    far = lambda x: ridge(x, 402, [(12, 54), (6, 18)], 0.4)
    # torre en ruinas sobre la colina
    tx, tb = 130, far(130) + 2
    cv.fill(Poly([(tx - 11, tb), (tx + 11, tb), (tx + 8, tb - 70), (tx + 3, tb - 76), (tx - 2, tb - 70), (tx - 8, tb - 72)]), (54, 50, 86))
    cv.fill(Poly([(tx - 2, tb - 50), (tx + 2, tb - 50), (tx + 2, tb - 42), (tx - 2, tb - 42)]), (250, 210, 120), alpha=0.8)
    fill_below(cv, 0, 512, far, (54, 50, 86))
    haze(cv, 380, 440, (150, 140, 180), 0.35)
    mid = lambda x: ridge(x, 444, [(10, 44), (5, 15)], 1.3)
    for _ in range(16):
        x = rnd.uniform(0, 512)
        dead_tree(cv, rnd, x, mid(x) + 4, rnd.uniform(40, 60), (38, 34, 62), 3)
    fill_below(cv, 0, 512, mid, (38, 34, 62))
    near = lambda x: ridge(x, 484, [(8, 36), (4, 12)], 2.2)
    for _ in range(10):
        x = rnd.uniform(0, 512)
        dead_tree(cv, rnd, x, near(x) + 4, rnd.uniform(56, 80), (24, 22, 40), 3)
    fill_below(cv, 0, 512, near, (24, 22, 40))
    haze(cv, 460, 512, (120, 116, 160), 0.3)
    return cv


def duskwood_far():
    rnd = random.Random(83)
    cv = Canvas(512, 128, ss=2)
    x = -10
    while x < 530:
        dead_tree(cv, rnd, x, 126, rnd.uniform(70, 110), (26, 26, 44), 3)
        x += rnd.uniform(38, 60)
    band(cv, (26, 26, 44), 118)
    haze(cv, 96, 128, (110, 110, 150), 0.35)
    return cv


def duskwood_ground():
    rnd = random.Random(85)
    cv = Canvas(512, 128, ss=2)
    # lapidas
    for x, h in ((70, 22), (100, 16), (130, 20), (390, 18), (424, 24), (458, 16)):
        b = surface(x) + 6
        cv.fill(Ellipse(x, b - h + 6, 7, 7), (120, 122, 136))
        cv.fill(Poly([(x - 7, b), (x + 7, b), (x + 7, b - h + 6), (x - 7, b - h + 6)]), (120, 122, 136))
        cv.fill(Poly([(x - 7, b), (x - 3, b), (x - 3, b - h + 4), (x - 7, b - h + 6)]), (150, 152, 166), alpha=0.6)
        cv.fill(Capsule(x - 3, b - h + 8, x + 3, b - h + 8, 0.6), (80, 80, 96))
    # farol
    lx = 20
    b = surface(lx) + 4
    cv.fill(Capsule(lx, b, lx, b - 46, 1.6), (40, 36, 44))
    cv.fill(Ellipse(lx, b - 50, 14, 14), (250, 200, 110), alpha=0.25)
    cv.fill(Poly([(lx - 4, b - 54), (lx + 4, b - 54), (lx + 4, b - 46), (lx - 4, b - 46)]), (255, 214, 120))
    soil(cv, (90, 110, 100), (56, 74, 66), (24, 32, 34))
    for x, y in scatter(rnd, 50, 4, 34):
        grass_tuft(cv, x, y, rnd.uniform(4, 7), (44, 62, 56))
    return cv


# ---------------------------------------------------------------------------
# The Barrens (Horda, 10-25): sabana amarilla, acacias y termiteros
# ---------------------------------------------------------------------------

def barrens_sky():
    rnd = random.Random(91)
    cv = Canvas(512, 512, ss=2)
    sky_gradient(cv, (104, 160, 214), (246, 228, 182), 430)
    sun(cv, 400, 90, 22, (255, 250, 224), (255, 236, 180), 130)
    for x, y, s in ((120, 110, 16), (280, 60, 12), (220, 230, 10), (470, 260, 9)):
        cloud(cv, x, y, s, col=(255, 252, 240), shade=(236, 224, 200))
    far = lambda x: 410 + 3 * math.sin(x / 40.0)
    for x, w, h in ((80, 160, 26), (360, 200, 20)):
        mesa(cv, x, far(x) + 2, w, h, (196, 176, 140), (210, 190, 154))
    fill_below(cv, 0, 512, far, (196, 176, 140))
    mid = lambda x: ridge(x, 446, [(6, 60), (3, 20)], 0.8)
    for _ in range(9):
        x = rnd.uniform(0, 512)
        acacia(cv, x, mid(x) + 3, rnd.uniform(30, 44), (110, 90, 60), (130, 140, 70), (170, 176, 96))
    for x in (60, 300, 460):   # termiteros
        b = mid(x) + 2
        cv.fill(Poly([(x - 8, b), (x - 3, b - 30), (x + 1, b - 36), (x + 4, b - 26), (x + 9, b)]), (180, 130, 90))
    fill_below(cv, 0, 512, mid, lambda x, y, s: mix((222, 196, 120), (200, 170, 96), (y - s) / 40.0))
    near = lambda x: ridge(x, 484, [(6, 40), (3, 13)], 1.7)
    for _ in range(5):
        x = rnd.uniform(0, 512)
        acacia(cv, x, near(x) + 3, rnd.uniform(50, 66), (92, 72, 48), (110, 124, 56), (150, 160, 80))
    fill_below(cv, 0, 512, near, lambda x, y, s: mix((204, 170, 92), (176, 140, 72), (y - s) / 30.0))
    return cv


def barrens_far():
    rnd = random.Random(93)
    cv = Canvas(512, 128, ss=2)
    for x, h in ((60, 100), (250, 86), (430, 110)):
        acacia(cv, x, 126, h, (84, 64, 42), (96, 112, 50), (136, 150, 74))
    for x in (160, 340):
        cv.fill(Poly([(x - 12, 126), (x - 5, 74), (x + 1, 64), (x + 6, 80), (x + 13, 126)]), (170, 116, 76))
        cv.fill(Poly([(x - 5, 74), (x + 1, 64), (x + 1, 126), (x - 12, 126)]), (196, 144, 100), alpha=0.6)
    for _ in range(160):
        x = rnd.uniform(-4, 516)
        grass_tuft(cv, x, 126, rnd.uniform(8, 20), mix((206, 178, 96), (160, 132, 64), rnd.random()), 3.0)
    band(cv, (170, 140, 72), 120)
    return cv


def barrens_ground():
    rnd = random.Random(95)
    cv = Canvas(512, 128, ss=2)
    for x, w, h in ((30, 46, 30), (480, 50, 36)):
        b = surface(x) + 6
        cv.fill(Poly([(x - w / 2, b), (x - w * 0.3, b - h), (x + w * 0.2, b - h - 4), (x + w / 2, b)]), (176, 140, 100))
        cv.fill(Poly([(x - w * 0.3, b - h), (x + w * 0.2, b - h - 4), (x, b), (x - w / 2, b)]), (200, 168, 124), alpha=0.6)
    # matorrales espinosos
    for x in (100, 420):
        b = surface(x) + 3
        for a in range(-4, 5):
            cv.fill(Capsule(x, b, x + a * 3.5, b - 12 - (4 - abs(a)) * 2, 0.8), (130, 100, 60))
    soil(cv, (236, 214, 150), (214, 184, 118), (162, 124, 74))
    for x, y in scatter(rnd, 70, 4, 34):
        grass_tuft(cv, x, y, rnd.uniform(4, 9), (196, 166, 84))
    for x, y in scatter(rnd, 30, 6, 36):
        cv.fill(Ellipse(x, y, rnd.uniform(1, 2.2), 1.0), (176, 140, 96))
    return cv


# ---------------------------------------------------------------------------
# Thousand Needles (Horda, 25-35): agujas de roca altisimas sobre un canon
# ---------------------------------------------------------------------------

def thousandneedles_sky():
    rnd = random.Random(101)
    cv = Canvas(512, 512, ss=2)
    sky_gradient(cv, (96, 150, 210), (250, 204, 156), 420)
    sun(cv, 110, 100, 20, (255, 246, 220), (255, 222, 170), 110)
    for x, y, s in ((330, 70, 16), (460, 150, 11), (220, 170, 10)):
        cloud(cv, x, y, s, col=(255, 244, 232), shade=(238, 210, 190))
    for _ in range(14):   # agujas lejanas (palidas)
        x = rnd.uniform(-10, 522)
        needle(cv, x, 430, rnd.uniform(12, 20), rnd.uniform(120, 220), (214, 176, 146), (230, 196, 168), rnd)
    fill_below(cv, 0, 512, lambda x: 424 + 3 * math.sin(x / 26.0), (214, 176, 146))
    for _ in range(9):    # agujas medias
        x = rnd.uniform(-10, 522)
        needle(cv, x, 460, rnd.uniform(18, 28), rnd.uniform(140, 260), (188, 126, 92), (212, 152, 112), rnd)
    fill_below(cv, 0, 512, lambda x: ridge(x, 454, [(6, 40)], 0.5), (188, 126, 92))
    # dos agujas cercanas unidas por un puente de cuerda
    a, b = 90, 420
    needle(cv, a, 500, 36, 300, (150, 90, 62), (178, 112, 78), rnd)
    needle(cv, b, 500, 40, 280, (150, 90, 62), (178, 112, 78), rnd)
    y0 = 260
    pts = [(a + (b - a) * t / 20.0, y0 + 30 * math.sin(math.pi * t / 20.0)) for t in range(21)]
    for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
        cv.fill(Capsule(x1, y1, x2, y2, 1.0), (110, 80, 50))
    for x, y in pts[1:-1]:
        cv.fill(Capsule(x, y, x, y - 8, 0.7), (110, 80, 50))
        cv.fill(Poly([(x - 4, y), (x + 4, y), (x + 4, y + 2), (x - 4, y + 2)]), (140, 100, 62))
    fill_below(cv, 0, 512, lambda x: ridge(x, 488, [(6, 34), (3, 11)], 1.4), lambda x, y, s: mix((170, 104, 70), (140, 82, 54), (y - s) / 30.0))
    return cv


def thousandneedles_far():
    rnd = random.Random(103)
    cv = Canvas(512, 128, ss=2)
    for x in (30, 150, 260, 380, 490):
        w = rnd.uniform(34, 52)
        needle(cv, x, 130, w, rnd.uniform(110, 150), (140, 84, 58), (168, 106, 74), rnd)
    for _ in range(10):
        x = rnd.uniform(0, 512)
        cv.fill(Ellipse(x, 124, rnd.uniform(10, 20), rnd.uniform(6, 10)), (124, 74, 52))
    band(cv, (124, 74, 52), 120)
    return cv


def thousandneedles_ground():
    rnd = random.Random(105)
    cv = Canvas(512, 128, ss=2)
    for x, w, h in ((24, 50, 54), (72, 30, 24), (440, 34, 30), (490, 54, 60)):
        b = surface(x) + 6
        cv.fill(Poly([(x - w / 2, b), (x - w * 0.3, b - h), (x + w * 0.15, b - h - 6), (x + w * 0.4, b - h * 0.7), (x + w / 2, b)]), (168, 100, 66))
        cv.fill(Poly([(x - w * 0.3, b - h), (x + w * 0.15, b - h - 6), (x, b), (x - w / 2, b)]), (196, 128, 88), alpha=0.65)
    soil(cv, (240, 196, 144), (222, 168, 112), (166, 104, 66))
    for x, y in scatter(rnd, 40, 4, 36):
        cv.fill(Ellipse(x, y, rnd.uniform(1, 2.6), rnd.uniform(0.8, 1.6)), (184, 124, 82))
    for x, y in scatter(rnd, 18, 4, 30):
        grass_tuft(cv, x, y, rnd.uniform(4, 7), (150, 140, 80))
    return cv


# ---------------------------------------------------------------------------
# Stranglethorn Vale (ambas, 30-45): selva humeda, palmeras y ruinas trol
# ---------------------------------------------------------------------------

def ziggurat(cv, x, base, w, h, col, light, steps=5):
    for k in range(steps):
        ww = w * (1 - k / float(steps + 1))
        y1 = base - h * k / float(steps)
        y2 = base - h * (k + 1) / float(steps)
        cv.fill(Poly([(x - ww / 2, y1), (x + ww / 2, y1), (x + ww / 2, y2), (x - ww / 2, y2)]), col)
        cv.fill(Poly([(x - ww / 2, y2), (x + ww / 2, y2), (x + ww / 2, y2 + 2), (x - ww / 2, y2 + 2)]), light, alpha=0.7)
    cv.fill(Poly([(x - 4, base - h), (x + 4, base - h), (x + 4, base - h - 10), (x - 4, base - h - 10)]), col)


def stranglethorn_sky():
    rnd = random.Random(111)
    cv = Canvas(512, 512, ss=2)
    sky_gradient(cv, (70, 160, 186), (214, 240, 214), 430)
    sun(cv, 420, 120, 20, (255, 252, 230), (240, 250, 210), 120)
    for x, y, s in ((110, 70, 20), (290, 130, 15), (60, 220, 12), (420, 250, 12), (240, 290, 10)):
        cloud(cv, x, y, s, shade=(206, 230, 226))
    far = lambda x: ridge(x, 400, [(16, 60), (6, 20)], 0.2)
    ziggurat(cv, 330, far(330) + 4, 90, 56, (110, 150, 140), (140, 176, 160))
    fill_below(cv, 0, 512, far, lambda x, y, s: mix((110, 156, 128), (90, 138, 108), (y - s) / 50.0))
    haze(cv, 390, 440, (210, 240, 220), 0.3)
    mid = lambda x: ridge(x, 444, [(12, 40), (6, 14)], 1.1)
    for _ in range(40):   # copas de la selva
        x = rnd.uniform(0, 512)
        r = rnd.uniform(10, 20)
        cv.fill(Ellipse(x, mid(x) - r * 0.3, r, r * 0.8), (52, 120, 76))
        cv.fill(Ellipse(x - r * 0.3, mid(x) - r * 0.6, r * 0.5, r * 0.35), (96, 166, 96), alpha=0.6)
    for _ in range(8):
        x = rnd.uniform(0, 512)
        palm(cv, x, mid(x) + 4, rnd.uniform(40, 60), rnd.uniform(-12, 12), (90, 90, 60), (50, 120, 64), (100, 170, 90))
    fill_below(cv, 0, 512, mid, (46, 108, 66))
    near = lambda x: ridge(x, 484, [(8, 36), (4, 12)], 2.6)
    for _ in range(7):
        x = rnd.uniform(0, 512)
        palm(cv, x, near(x) + 4, rnd.uniform(70, 96), rnd.uniform(-20, 20), (70, 64, 42), (30, 92, 48), (76, 146, 70))
    fill_below(cv, 0, 512, near, lambda x, y, s: mix((40, 98, 52), (28, 74, 40), (y - s) / 30.0))
    return cv


def stranglethorn_far():
    rnd = random.Random(113)
    cv = Canvas(512, 128, ss=2)
    for _ in range(30):   # helechos
        x = rnd.uniform(-10, 522)
        for a in (0.4, 0.9, 1.5, 2.1, 2.7):
            leaf(cv, x, 126, a, rnd.uniform(20, 34), 3.5, 0.45, (30, 90, 46))
    x = -10
    while x < 530:
        palm(cv, x, 126, rnd.uniform(60, 80), rnd.uniform(-16, 16), (64, 56, 38), (26, 84, 42), (66, 136, 62))
        x += rnd.uniform(48, 74)
    band(cv, (26, 80, 42), 120)
    return cv


def stranglethorn_ground():
    rnd = random.Random(115)
    cv = Canvas(512, 128, ss=2)
    # piedras de ruina trol a los lados
    for x, w, h in ((30, 40, 34), (482, 44, 40)):
        b = surface(x) + 6
        cv.fill(Poly([(x - w / 2, b), (x + w / 2, b), (x + w / 2 - 3, b - h), (x - w / 2 + 3, b - h)]), (120, 140, 128))
        cv.fill(Poly([(x - w / 2 + 6, b - h + 8), (x + w / 2 - 6, b - h + 8), (x + w / 2 - 6, b - h + 12), (x - w / 2 + 6, b - h + 12)]), (80, 100, 92))
        cv.fill(Poly([(x - w / 2 + 3, b - h), (x + w / 2 - 3, b - h), (x + w / 2 - 3, b - h + 3), (x - w / 2 + 3, b - h + 3)]), (60, 130, 70), alpha=0.8)
    for x in (90, 120, 400, 430):
        b = surface(x) + 4
        for a in (0.3, 0.8, 1.4, 2.0, 2.6):
            leaf(cv, x, b, a, 22, 3.2, 0.45, (40, 110, 54))
    soil(cv, (110, 170, 80), (72, 126, 56), (34, 70, 34))
    for x, y in scatter(rnd, 60, 4, 34):
        if rnd.random() < 0.25:
            cv.fill(Ellipse(x, y, 1.6, 1.6), rnd.choice(((230, 70, 80), (250, 180, 60), (220, 90, 200))))
        else:
            grass_tuft(cv, x, y, rnd.uniform(4, 8), (52, 110, 48))
    return cv


# ---------------------------------------------------------------------------
# Tanaris (ambas, 40-50): dunas doradas y ruinas enterradas en la arena
# ---------------------------------------------------------------------------

def tanaris_sky():
    rnd = random.Random(121)
    cv = Canvas(512, 512, ss=2)
    sky_gradient(cv, (110, 166, 224), (255, 234, 190), 420)
    sun(cv, 256, 130, 28, (255, 252, 230), (255, 236, 180), 170)
    for x, y, s in ((90, 70, 12), (430, 90, 10)):
        cloud(cv, x, y, s, col=(255, 252, 244), shade=(246, 232, 210), alpha=0.8)
    d1 = lambda x: ridge(x, 404, [(12, 70), (5, 22)], 0.4)
    # obelisco y arco en ruinas
    ox, ob = 120, d1(120) + 3
    cv.fill(Poly([(ox - 6, ob), (ox + 6, ob), (ox + 3, ob - 56), (ox, ob - 62), (ox - 3, ob - 56)]), (196, 160, 118))
    ax, ab = 400, d1(400) + 3
    cv.fill(Poly([(ax - 22, ab), (ax - 14, ab), (ax - 14, ab - 30), (ax - 22, ab - 30)]), (196, 160, 118))
    cv.fill(Poly([(ax + 14, ab), (ax + 22, ab), (ax + 22, ab - 22), (ax + 14, ab - 26)]), (196, 160, 118))
    cv.fill(Poly([(ax - 24, ab - 30), (ax + 4, ab - 30), (ax + 2, ab - 36), (ax - 24, ab - 36)]), (196, 160, 118))
    fill_below(cv, 0, 512, d1, lambda x, y, s: mix((236, 206, 150), (224, 190, 132), (y - s) / 30.0))
    d2 = lambda x: ridge(x, 440, [(16, 56), (6, 18)], 1.5)
    # lado iluminado de cada duna: mas claro donde la cresta sube
    fill_below(cv, 0, 512, d2, lambda x, y, s: mix(mix((226, 180, 110), (248, 208, 136), 0.5 + 0.5 * math.cos(x / 56.0 + 5.1)), (222, 172, 100), (y - s) / 30.0))
    d3 = lambda x: ridge(x, 480, [(14, 46), (5, 15)], 2.7)
    fill_below(cv, 0, 512, d3, lambda x, y, s: mix((240, 190, 110), (210, 152, 84), (y - s) / 30.0))
    return cv


def tanaris_far():
    rnd = random.Random(123)
    cv = Canvas(512, 128, ss=2)
    line = lambda x: ridge(x, 84, [(14, 50), (6, 17)], 0.9)
    # palmera de oasis y piedras enterradas
    palm(cv, 80, line(80) + 6, 58, 8, (130, 100, 64), (70, 130, 70), (120, 176, 96))
    palm(cv, 104, line(104) + 6, 44, -6, (130, 100, 64), (70, 130, 70), (120, 176, 96))
    cv.fill(Poly([(360, line(360) + 4), (366, line(360) - 30), (382, line(360) - 34), (388, line(360) + 4)]), (190, 150, 104))
    fill_below(cv, 0, 512, line, lambda x, y, s: mix((230, 184, 112), (204, 150, 86), (y - s) / 40.0))
    return cv


def tanaris_ground():
    rnd = random.Random(125)
    cv = Canvas(512, 128, ss=2)
    # craneo de bestia semienterrado y rocas
    sx = 60
    b = surface(sx) + 6
    cv.fill(Ellipse(sx, b - 6, 16, 10), (236, 226, 200))
    cv.fill(Ellipse(sx - 6, b - 8, 3, 3), (120, 96, 70))
    cv.fill(Capsule(sx + 10, b - 10, sx + 24, b - 22, 2.0), (236, 226, 200))
    for x, w, h in ((470, 44, 30),):
        b = surface(x) + 6
        cv.fill(Poly([(x - w / 2, b), (x - w * 0.3, b - h), (x + w * 0.2, b - h - 4), (x + w / 2, b)]), (190, 146, 100))

    def sand(x, y):
        s = surface(x)
        if y < s:
            return None
        c = mix((246, 214, 150), (214, 164, 98), (y - s) / (128 - s + 1e-6))
        c = mix(c, (200, 150, 90), 0.25 * max(0.0, math.sin((y + 6 * math.sin(x / 30.0)) / 2.4)))
        if y - s < 2.0:
            c = mix((252, 232, 186), c, (y - s) / 2.0)
        return (c, 1.0)
    cv.field(0, 0, 512, 128, sand)
    return cv


# ---------------------------------------------------------------------------
# Un'Goro Crater (ambas, 48-55): crater selvatico, volcan humeante y cristales
# ---------------------------------------------------------------------------

def crystal(cv, x, base, h, col, light):
    cv.fill(Poly([(x - h * 0.18, base), (x - h * 0.12, base - h * 0.8), (x, base - h), (x + h * 0.12, base - h * 0.8), (x + h * 0.18, base)]), col)
    cv.fill(Poly([(x - h * 0.12, base - h * 0.8), (x, base - h), (x, base), (x - h * 0.18, base)]), light, alpha=0.7)


def tree_fern(cv, x, base, h, trunk, dark, light):
    cv.fill(Capsule(x, base, x + h * 0.05, base - h, h * 0.035), trunk)
    tx, ty = x + h * 0.05, base - h
    for a in (0.1, 0.6, 1.1, 1.6, 2.1, 2.6, 3.05):
        leaf(cv, tx, ty, a, h * 0.5, h * 0.06, 0.7, dark)
    for a in (0.8, 1.6, 2.4):
        leaf(cv, tx, ty - 1, a, h * 0.4, h * 0.035, 0.6, light, alpha=0.8)


def ungoro_sky():
    rnd = random.Random(131)
    cv = Canvas(512, 512, ss=2)
    sky_gradient(cv, (96, 150, 176), (238, 228, 176), 430)
    sun(cv, 110, 110, 18, (255, 250, 220), (250, 240, 190), 110)
    # paredes del crater
    wall = lambda x: 380 - 40 * (abs(x - 256) / 256.0) ** 2 + ridge(x, 0, [(6, 30), (3, 11)], 0.3)
    fill_below(cv, 0, 512, wall, lambda x, y, s: mix((140, 150, 130), (120, 134, 112), (y - s) / 60.0))
    # volcan con humo y brillo de lava
    vx, vb = 340, 420
    cv.fill(Poly([(vx - 110, vb), (vx - 18, vb - 100), (vx + 18, vb - 100), (vx + 110, vb)]), (100, 96, 90))
    cv.fill(Poly([(vx - 18, vb - 100), (vx + 18, vb - 100), (vx + 10, vb - 92), (vx - 10, vb - 92)]), (250, 150, 60))
    cv.fill(Poly([(vx - 4, vb - 94), (vx + 4, vb - 94), (vx + 14, vb - 40), (vx + 6, vb - 40)]), (240, 120, 50), alpha=0.8)
    for k, (dx, dy, s) in enumerate(((0, -116, 14), (8, -140, 18), (-4, -170, 22), (12, -206, 26), (0, -246, 28))):
        cloud(cv, vx + dx, vb + dy, s, col=(170, 166, 160), shade=(130, 126, 124), alpha=0.85 - k * 0.1)
    haze(cv, 370, 440, (220, 230, 190), 0.35)
    mid = lambda x: ridge(x, 446, [(12, 44), (6, 15)], 1.0)
    for _ in range(14):
        x = rnd.uniform(0, 512)
        tree_fern(cv, x, mid(x) + 4, rnd.uniform(36, 56), (90, 80, 50), (60, 130, 60), (120, 190, 90))
    fill_below(cv, 0, 512, mid, lambda x, y, s: mix((80, 144, 70), (60, 118, 56), (y - s) / 40.0))
    near = lambda x: ridge(x, 484, [(8, 36), (4, 12)], 2.3)
    for _ in range(8):
        x = rnd.uniform(0, 512)
        tree_fern(cv, x, near(x) + 4, rnd.uniform(60, 84), (76, 62, 40), (40, 108, 48), (96, 170, 76))
    fill_below(cv, 0, 512, near, lambda x, y, s: mix((56, 120, 52), (40, 92, 40), (y - s) / 30.0))
    return cv


def ungoro_far():
    rnd = random.Random(133)
    cv = Canvas(512, 128, ss=2)
    x = -10
    while x < 530:
        tree_fern(cv, x, 126, rnd.uniform(70, 104), (70, 58, 38), (36, 100, 44), (88, 160, 70))
        x += rnd.uniform(40, 62)
    for _ in range(20):
        x = rnd.uniform(-10, 522)
        for a in (0.4, 1.0, 1.6, 2.2, 2.8):
            leaf(cv, x, 126, a, rnd.uniform(18, 30), 4, 0.4, (44, 110, 50))
    band(cv, (40, 100, 44), 120)
    return cv


def ungoro_ground():
    rnd = random.Random(135)
    cv = Canvas(512, 128, ss=2)
    for x, h, col, light in ((40, 34, (80, 200, 220), (180, 240, 250)), (58, 22, (150, 110, 230), (210, 190, 250)),
                             (454, 26, (90, 220, 150), (190, 250, 210)), (476, 38, (80, 200, 220), (180, 240, 250))):
        b = surface(x) + 6
        cv.fill(Ellipse(x, b - h * 0.5, h * 0.6, h * 0.6), light, alpha=0.18)
        crystal(cv, x, b, h, col, light)
    for x in (110, 400):
        b = surface(x) + 4
        for a in (0.3, 0.8, 1.4, 2.0, 2.6):
            leaf(cv, x, b, a, 24, 3.6, 0.45, (60, 140, 60))
    soil(cv, (130, 200, 96), (90, 154, 66), (44, 88, 40))
    for x, y in scatter(rnd, 60, 4, 34):
        grass_tuft(cv, x, y, rnd.uniform(4, 8), (64, 130, 54))
    return cv


# ---------------------------------------------------------------------------
# Burning Steppes (ambas, 50-58): cielo rojo, roca negra y rios de lava
# ---------------------------------------------------------------------------

def jagged(x, base, amp, seed):
    return base - amp * abs(math.sin(x / 23.0 + seed)) - amp * 0.6 * abs(math.sin(x / 9.0 + seed * 2.1))


def burningsteppes_sky():
    rnd = random.Random(141)
    cv = Canvas(512, 512, ss=2)
    sky_gradient(cv, (52, 22, 30), (236, 116, 54), 440, 1.3)
    sun(cv, 150, 220, 26, (255, 210, 130), (255, 140, 60), 150)
    for x, y, s in ((300, 80, 24), (90, 120, 18), (450, 180, 20), (240, 260, 14)):
        cloud(cv, x, y, s, col=(80, 50, 54), shade=(50, 30, 36), alpha=0.9)
    far = lambda x: jagged(x, 410, 34, 0.5)
    fill_below(cv, 0, 512, far, lambda x, y, s: mix((96, 52, 50), (80, 44, 44), (y - s) / 60.0))
    haze(cv, 390, 440, (250, 130, 60), 0.3)
    mid = lambda x: jagged(x, 452, 30, 2.0)
    fill_below(cv, 0, 512, mid, (52, 34, 36))
    # resplandor de lava entre las montanas y brasas en el aire
    haze(cv, 452, 500, (255, 120, 40), 0.5)
    for _ in range(40):
        r = rnd.uniform(0.7, 1.6)
        cv.fill(Ellipse(rnd.uniform(0, 512), rnd.uniform(200, 470), r, r), (255, 180, 80), alpha=rnd.uniform(0.4, 0.9))
    near = lambda x: jagged(x, 492, 22, 3.3)
    fill_below(cv, 0, 512, near, lambda x, y, s: mix((40, 28, 30), (28, 20, 22), (y - s) / 30.0))
    return cv


def burningsteppes_far():
    rnd = random.Random(143)
    cv = Canvas(512, 128, ss=2)
    x = -6
    while x < 520:   # agujas de roca calcinada con borde incandescente
        w, h = rnd.uniform(14, 26), rnd.uniform(40, 96)
        tip = x + rnd.uniform(-4, 4)
        cv.fill(Poly([(x - w / 2 - 2, 128), (tip, 128 - h - 2), (x + w / 2 + 2, 128)]), (230, 100, 40), alpha=0.5)
        cv.fill(Poly([(x - w / 2, 128), (tip, 128 - h), (x + w / 2, 128)]), (38, 26, 28))
        x += rnd.uniform(22, 40)
    band(cv, (38, 26, 28), 118)
    return cv


def burningsteppes_ground():
    rnd = random.Random(145)
    cv = Canvas(512, 128, ss=2)
    for x, w, h in ((28, 50, 44), (484, 56, 52)):
        b = surface(x) + 6
        cv.fill(Poly([(x - w / 2, b), (x - w * 0.25, b - h), (x + w * 0.1, b - h - 8), (x + w / 2, b)]), (52, 36, 38))
        cv.fill(Poly([(x - w * 0.25, b - h), (x + w * 0.1, b - h - 8), (x + w * 0.12, b - h + 2)]), (240, 110, 40), alpha=0.6)
    soil(cv, (110, 70, 60), (64, 46, 46), (30, 22, 24))
    for _ in range(18):   # grietas de lava
        x = rnd.uniform(0, 512)
        y = surface(x) + rnd.uniform(8, 34)
        pts = [(x, y)]
        for _k in range(3):
            px, py = pts[-1]
            pts.append((px + rnd.uniform(4, 10), py + rnd.uniform(-2, 2)))
        for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
            cv.fill(Capsule(x1, y1, x2, y2, 2.2), (255, 120, 40), alpha=0.3)
            cv.fill(Capsule(x1, y1, x2, y2, 0.8), (255, 190, 90))
    for x, y in scatter(rnd, 30, 4, 36):
        cv.fill(Ellipse(x, y, rnd.uniform(1, 2.4), 1.0), (90, 64, 60))
    return cv


# ---------------------------------------------------------------------------
# Eastern Plaguelands (ambas, 55-60): cielo enfermizo, ruinas y arboles muertos
# ---------------------------------------------------------------------------

def ruin(cv, x, base, w, h, col, rnd):
    """Muro en ruinas: rectangulo con el borde superior roto y ventanas."""
    n = 8
    top = [(x - w / 2 + w * i / n, base - h * rnd.uniform(0.55, 1.0)) for i in range(n + 1)]
    cv.fill(Poly([(x - w / 2, base)] + top + [(x + w / 2, base)]), col)


def plaguelands_sky():
    rnd = random.Random(151)
    cv = Canvas(512, 512, ss=2)
    sky_gradient(cv, (66, 74, 70), (180, 192, 140), 440, 1.3)
    sun(cv, 330, 130, 20, (230, 236, 190), (200, 220, 150), 120)
    for x, y, s in ((120, 80, 22), (420, 70, 18), (250, 200, 16), (60, 250, 14), (460, 260, 14)):
        cloud(cv, x, y, s, col=(140, 150, 130), shade=(100, 108, 96), alpha=0.85)
    far = lambda x: ridge(x, 404, [(10, 58), (5, 19)], 0.6)
    ruin(cv, 180, far(180) + 3, 70, 46, (96, 100, 92), rnd)
    ruin(cv, 230, far(230) + 3, 26, 64, (96, 100, 92), rnd)
    fill_below(cv, 0, 512, far, (96, 100, 92))
    haze(cv, 384, 436, (170, 200, 120), 0.35)
    mid = lambda x: ridge(x, 446, [(10, 44), (5, 15)], 1.8)
    for _ in range(12):
        x = rnd.uniform(0, 512)
        dead_tree(cv, rnd, x, mid(x) + 4, rnd.uniform(36, 56), (72, 70, 62), 3)
    fill_below(cv, 0, 512, mid, lambda x, y, s: mix((104, 102, 82), (86, 84, 68), (y - s) / 40.0))
    near = lambda x: ridge(x, 486, [(8, 36), (4, 12)], 2.9)
    for _ in range(7):
        x = rnd.uniform(0, 512)
        dead_tree(cv, rnd, x, near(x) + 4, rnd.uniform(56, 80), (50, 46, 42), 3)
    fill_below(cv, 0, 512, near, lambda x, y, s: mix((80, 74, 60), (60, 56, 46), (y - s) / 30.0))
    return cv


def plaguelands_far():
    rnd = random.Random(153)
    cv = Canvas(512, 128, ss=2)
    ruin(cv, 300, 126, 90, 70, (70, 72, 66), rnd)
    x = -10
    while x < 530:
        dead_tree(cv, rnd, x, 126, rnd.uniform(64, 100), (52, 50, 46), 3)
        x += rnd.uniform(44, 70)
    band(cv, (52, 50, 46), 118)
    haze(cv, 96, 128, (150, 190, 110), 0.35)
    return cv


def plaguelands_ground():
    rnd = random.Random(155)
    cv = Canvas(512, 128, ss=2)
    # suelo, charcos de plaga y hongos
    soil(cv, (150, 140, 110), (116, 106, 84), (64, 58, 48))
    for x in (130, 380):
        y = surface(x) + 14
        cv.fill(Ellipse(x, y, 22, 5), (150, 210, 70), alpha=0.85)
        cv.fill(Ellipse(x - 6, y - 1, 8, 1.6), (210, 250, 140), alpha=0.8)
    for x in (40, 58, 460, 478):
        b = surface(x) + 6
        h = rnd.uniform(8, 14)
        cv.fill(Capsule(x, b, x, b - h, 1.4), (210, 200, 180))
        cv.fill(Ellipse(x, b - h, 6, 3.6), (150, 80, 170))
        cv.fill(Ellipse(x - 2, b - h - 1, 1.2, 1.0), (230, 200, 240))
    # lapida rota
    tx = 96
    b = surface(tx) + 6
    cv.fill(Poly([(tx - 7, b), (tx + 7, b), (tx + 7, b - 12), (tx + 1, b - 16), (tx - 7, b - 18)]), (110, 110, 112))
    for x, y in scatter(rnd, 40, 4, 34):
        grass_tuft(cv, x, y, rnd.uniform(3, 6), (100, 96, 70))
    return cv


# ---------------------------------------------------------------------------
# Winterspring (ambas, 55-60): de dia, montanas nevadas, el lago Kel'Theril helado
# con columnas que asoman y pinos nevados. La ventisca son los copos del juego.
# ---------------------------------------------------------------------------

def peaks_line(peaks, base):
    """Linea de cumbres: picos (x, altura, ancho) sobre una base, con dientes pequenos."""
    def f(x):
        y = base
        for px, h, w in peaks:
            d = abs(x - px) / w
            if d < 1:
                y = min(y, base - h * (1 - d) ** 1.25)
        return y + 2.2 * math.sin(x / 5.3) + 1.4 * math.sin(x / 2.1 + 1.0)
    return f


def snow_peaks(cv, peaks, base, lit, shade, foot, depth=90.0):
    """Montanas nevadas: cara iluminada a la izquierda, sombra azul a la derecha."""
    line = peaks_line(peaks, base)

    def col(x, y, s):
        slope = line(x + 1.5) - line(x - 1.5)      # > 0: baja hacia la derecha (cara en sombra)
        streak = 0.5 + 0.5 * math.sin(x / 6.0 + (y - s) / 14.0) * math.sin(x / 17.0)
        c = shade if slope > 0.4 else lit
        if 0 < abs(slope) <= 0.4:
            c = mix(lit, shade, 0.5)
        c = mix(c, shade, 0.18 * streak)
        return mix(c, foot, clamp((y - s) / depth) ** 1.4)
    fill_below(cv, 0, 512, line, col)


def pillar(cv, x, base, h, w, col, light, broken=0.0):
    top = base - h
    cv.fill(Poly([(x - w, base), (x + w, base), (x + w * 0.9, top + broken), (x - w * 0.9, top)]), col)
    cv.fill(Poly([(x - w, base), (x - w * 0.3, base), (x - w * 0.25, top), (x - w * 0.9, top)]), light)
    cv.fill(Ellipse(x, top + broken * 0.5, w * 1.05, 1.6), (246, 250, 255))   # nieve encima


def ice(cv, y0, y1, rnd):
    """Lago helado: azul palido con reflejos y grietas."""
    def f(x, y):
        t = (y - y0) / float(y1 - y0)
        c = mix((176, 214, 236), (204, 230, 246), t)
        c = mix(c, (236, 248, 255), 0.35 * max(0, math.sin(x / 23.0 + y / 9.0)) ** 6)
        return (c, 1.0)
    cv.field(0, y0, 512, y1, f)
    for _ in range(18):
        x, y = rnd.uniform(0, 512), rnd.uniform(y0 + 2, y1 - 2)
        for _ in range(3):
            a = rnd.uniform(-0.5, 0.5)
            l = rnd.uniform(6, 18)
            x2, y2 = x + math.cos(a) * l, y + math.sin(a) * l * 0.35
            cv.fill(Capsule(x, y, x2, y2, 0.45), (140, 180, 210), alpha=0.6)
            x, y = x2, y2


WS_PINE, WS_SNOW = (52, 92, 110), (236, 244, 252)


def pine_row(cv, rnd, base, h0, h1, col, snow, step=(18, 34)):
    x = rnd.uniform(-20, 0)
    while x < 530:
        ba.pine(cv, x, base, rnd.uniform(h0, h1), rnd.uniform(22, 36), col, snow)
        x += rnd.uniform(*step)


def winterspring_sky():
    rnd = random.Random(201)
    cv = Canvas(512, 512, ss=2)
    sky_gradient(cv, (74, 122, 182), (214, 228, 244), 440, 1.05)
    sun(cv, 150, 120, 16, (255, 255, 244), (240, 246, 255), 120)
    for x, y, s in ((380, 70, 26), (90, 200, 18), (300, 230, 22), (470, 300, 16)):
        cloud(cv, x, y, s, col=(246, 250, 255), shade=(206, 222, 240), alpha=0.9)
    snow_peaks(cv, [(60, 150, 110), (190, 110, 90), (330, 170, 120), (470, 130, 100)], 420,
               (232, 240, 250), (170, 194, 226), (214, 226, 242), 120)
    haze(cv, 340, 430, (236, 242, 250), 0.55)
    snow_peaks(cv, [(0, 70, 80), (130, 96, 90), (260, 60, 70), (400, 104, 96), (512, 70, 80)], 456,
               (246, 250, 255), (150, 178, 214), (226, 236, 248), 60)
    haze(cv, 432, 462, (240, 246, 252), 0.5)
    # lago Kel'Theril helado, con columnas que asoman, y pinos nevados en la orilla
    ice(cv, 452, 490, rnd)
    for x, h, b in ((170, 24, 4), (188, 14, 6), (210, 30, 0), (322, 20, 5), (344, 28, 2)):
        pillar(cv, x, 474 + rnd.uniform(-2, 3), h, 3.6, (176, 196, 222), (214, 228, 244), b)
    pine_row(cv, rnd, 500, 26, 46, mix(WS_PINE, (200, 218, 236), 0.45), WS_SNOW)
    pine_row(cv, rnd, 514, 34, 60, WS_PINE, WS_SNOW, (22, 40))
    cv.fill(Poly([(0, 506), (512, 506), (512, 512), (0, 512)]), (232, 240, 250))
    return cv


def winterspring_far():
    rnd = random.Random(203)
    cv = Canvas(512, 128, ss=2)
    items, x = [], 0
    while x < 512:
        items.append((x, rnd.uniform(46, 98), rnd.uniform(26, 38)))
        x += rnd.uniform(18, 34)
    for x, h, w in items:
        for off in (-512, 0, 512):   # se repite en horizontal sin costuras
            if -40 < x + off < 552:
                ba.pine(cv, x + off, 124, h, w, WS_PINE, WS_SNOW)
    cv.fill(Poly([(0, 118), (512, 118), (512, 128), (0, 128)]), (220, 232, 246))
    haze(cv, 90, 128, (236, 242, 250), 0.45)
    return cv


def winterspring_ground():
    rnd = random.Random(205)
    cv = Canvas(512, 128, ss=2)
    col = (40, 78, 96)
    for x, h, w in ((22, 78, 40), (58, 58, 32), (458, 70, 36), (494, 86, 42)):
        ba.pine(cv, x, surface(x) + 4, h, w, col, WS_SNOW)

    def fill_ground(x, y):
        s = surface(x)
        if y < s:
            return None
        if y - s < 2.0:
            return ((255, 255, 255), 1.0)
        return (mix((252, 254, 255), (186, 208, 232), (y - s) / (128 - s + 1e-6)), 1.0)
    cv.field(0, 0, 512, 128, fill_ground)
    # charcas heladas a los lados del claro
    for x, w in ((130, 34), (382, 30)):
        y = surface(x) + 18
        cv.fill(Ellipse(x, y, w, 6), (170, 210, 234))
        cv.fill(Ellipse(x - w * 0.3, y - 1.5, w * 0.4, 1.2), (236, 248, 255), alpha=0.9)
    for _ in range(40):
        x = rnd.uniform(0, 512)
        y = surface(x) + rnd.uniform(6, 34)
        cv.fill(Ellipse(x, y, rnd.uniform(6, 16), rnd.uniform(1, 2)), (200, 220, 240), alpha=0.35)
    return cv


# ---------------------------------------------------------------------------
# Guarida de Onyxia (ambas, la ultima): cueva con cascadas de lava, huevos y Onyxia al fondo
# ---------------------------------------------------------------------------

def pts(d, x=0.0, y=0.0, k=1.0, flip=False):
    """Trazado SVG -> puntos, escalado k y movido a (x, y) (sobre mounts.path)."""
    s = -1 if flip else 1
    return [(x + s * px * k, y + (py - mounts.DY) * k) for px, py in mounts.path(d)]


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
    sky_gradient(cv, (26, 15, 24), (120, 44, 28), 470, 1.5)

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
    band(cv, (34, 20, 26))
    return cv


def onyxia_ground():
    rnd = random.Random(195)
    cv = Canvas(512, 128, ss=2)
    for x, h in ((26, 40), (52, 32), (78, 25), (436, 25), (462, 36), (490, 42)):
        egg(cv, x, surface(x) + 6, h, rnd)
    soil(cv, (104, 62, 56), (58, 36, 40), (24, 15, 20))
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


ZONES = {
    "elwynn": (elwynn_sky, elwynn_far, elwynn_ground),
    "durotar": (durotar_sky, durotar_far, durotar_ground),
    "westfall": (westfall_sky, westfall_far, westfall_ground),
    "duskwood": (duskwood_sky, duskwood_far, duskwood_ground),
    "barrens": (barrens_sky, barrens_far, barrens_ground),
    "thousandneedles": (thousandneedles_sky, thousandneedles_far, thousandneedles_ground),
    "stranglethorn": (stranglethorn_sky, stranglethorn_far, stranglethorn_ground),
    "tanaris": (tanaris_sky, tanaris_far, tanaris_ground),
    "ungoro": (ungoro_sky, ungoro_far, ungoro_ground),
    "burningsteppes": (burningsteppes_sky, burningsteppes_far, burningsteppes_ground),
    "winterspring": (winterspring_sky, winterspring_far, winterspring_ground),
    "plaguelands": (plaguelands_sky, plaguelands_far, plaguelands_ground),
    "onyxia": (onyxia_sky, onyxia_far, onyxia_ground),
}


# ---------------------------------------------------------------------------
# Vista previa: el campo del juego (580x628) al inicio y en plena subida
# ---------------------------------------------------------------------------

FIELD_W, FIELD_H, GROUND_H = 580, 628, 145


def sample(rows, u, v):
    h, w = len(rows), len(rows[0])
    x, y = clamp(u, 0, 1) * (w - 1), clamp(v, 0, 1) * (h - 1)
    x0, y0 = int(x), int(y)
    x1, y1 = min(x0 + 1, w - 1), min(y0 + 1, h - 1)
    fx, fy = x - x0, y - y0
    out = []
    for c in range(4):
        a = rows[y0][x0][c] * (1 - fx) + rows[y0][x1][c] * fx
        b = rows[y1][x0][c] * (1 - fx) + rows[y1][x1][c] * fx
        out.append(a * (1 - fy) + b * fy)
    return out


def draw(frame, rows, cx, cy, w, h, u0=0.0, u1=1.0, v0=0.0, v1=1.0, flip=False):
    """Pega una textura escalada (centro cx, cy en coordenadas de pantalla, y hacia abajo)."""
    x0, y0 = int(cx - w / 2), int(cy - h / 2)
    for y in range(max(0, y0), min(FIELD_H, y0 + int(h))):
        v = v0 + (v1 - v0) * (y - y0 + 0.5) / h
        for x in range(max(0, x0), min(FIELD_W, x0 + int(w))):
            u = u0 + (u1 - u0) * (x - x0 + 0.5) / w
            if flip:
                u = u0 + u1 - u
            r, g, b, a = sample(rows, u, v)
            if a <= 0:
                continue
            al = a / 255.0
            p = frame[y][x]
            frame[y][x] = [p[0] * (1 - al) + r * al, p[1] * (1 - al) + g * al, p[2] * (1 - al) + b * al]


def frames_for(zone, murky_rows, target_rows, glow_rows):
    sky, far, ground = (fn().pixels() for fn in ZONES[zone])
    aspect = FIELD_W / float(FIELD_H)
    out = []
    for climbing in (False, True):
        frame = [[[0, 0, 0] for _ in range(FIELD_W)] for _ in range(FIELD_H)]
        draw(frame, sky, FIELD_W / 2, FIELD_H / 2, FIELD_W, FIELD_H, 0.5 - aspect / 2, 0.5 + aspect / 2)
        if not climbing:
            draw(frame, far, FIELD_W / 2, FIELD_H - (GROUND_H * 0.5 + 34), FIELD_W, GROUND_H)
            draw(frame, ground, FIELD_W / 2, FIELD_H - GROUND_H * 0.5, FIELD_W, GROUND_H)
            draw(frame, murky_rows, FIELD_W / 2, FIELD_H - 62, 39, 39)
            spots = [(220, 470), (380, 400), (300, 320), (170, 250), (330, 170), (460, 110)]
        else:
            draw(frame, murky_rows, 250, 380, 39, 39, flip=True)
            spots = [(300, 520), (200, 450), (330, 300), (150, 230), (420, 170), (260, 90)]
        for x, y in spots:
            draw(frame, glow_rows, x, y, 40, 40)
            draw(frame, target_rows, x, y, 23, 23)
        out.append([[tuple(int(c) for c in p) + (255,) for p in row] for row in frame])
    return out


def main():
    out = os.path.join(ROOT, "Images", "zones")
    os.makedirs(out, exist_ok=True)
    mp = ba.load_script("murky_profile", "murky-profile.py")
    murky = mp.render("idle", 128)
    target, glow = ba.target().pixels(), ba.glow().pixels()
    only = sys.argv[1:]
    for zone in ZONES:
        if only and zone not in only:
            continue
        start, climb = frames_for(zone, murky, target, glow)
        sheet = [list(a) + [(20, 20, 24, 255)] * 12 + list(b) for a, b in zip(start, climb)]
        path = os.path.join(out, "zone_%s.png" % zone)
        ba.write_png(path, sheet)
        print("  ->", path)


if __name__ == "__main__":
    main()
