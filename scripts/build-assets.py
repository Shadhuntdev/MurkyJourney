#!/usr/bin/env python3
"""
MurkyJourney - generador de sprites originales.

Dibuja todos los recursos graficos del addon con primitivas vectoriales
(elipses, capsulas, poligonos, arcos) y supersampling, y los guarda como
TGA de 32 bits (BGRA, sin compresion, origen abajo-izquierda), que todos
los clientes de WoW cargan con Texture:SetTexture().

No necesita dependencias externas (ni PIL): solo la biblioteca estandar.

Uso:
    python scripts/build-assets.py            # genera Assets/*.tga
    python scripts/build-assets.py --preview  # ademas Images/assets_preview.png (no se empaqueta)
    python scripts/build-assets.py --only skin_   # solo los archivos cuyo nombre empieza asi
"""
import math
import os
import random
import struct
import sys
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Assets")


# ---------------------------------------------------------------------------
# Rasterizador
# ---------------------------------------------------------------------------

def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else hi if v > hi else v


def mix(c1, c2, t):
    t = clamp(t)
    return (c1[0] + (c2[0] - c1[0]) * t,
            c1[1] + (c2[1] - c1[1]) * t,
            c1[2] + (c2[2] - c1[2]) * t)


class Canvas:
    """Lienzo RGBA premultiplicado con supersampling.

    Las coordenadas de dibujo van en "unidades" (uw x uh, y hacia abajo);
    el lienzo real mide pw x ph pixeles, cada uno con ss x ss submuestras.
    """

    def __init__(self, pw, ph, uw=None, uh=None, ss=4):
        self.pw, self.ph, self.ss = pw, ph, ss
        uw = uw or pw
        self.k = pw / float(uw)          # pixeles por unidad
        self.W, self.H = pw * ss, ph * ss
        n = self.W * self.H
        self.r = [0.0] * n
        self.g = [0.0] * n
        self.b = [0.0] * n
        self.a = [0.0] * n
        # transformacion de dibujo: unidades = (tx, ty) + coordenadas * ts
        self.tx, self.ty, self.ts = 0.0, 0.0, 1.0

    def transform(self, tx=0.0, ty=0.0, ts=1.0):
        self.tx, self.ty, self.ts = float(tx), float(ty), float(ts)

    def _span(self, x0, y0, x1, y1):
        tx, ty, ts = self.tx, self.ty, self.ts
        x0, y0, x1, y1 = tx + x0 * ts, ty + y0 * ts, tx + x1 * ts, ty + y1 * ts
        f = self.ss * self.k
        return (max(0, int(x0 * f)), max(0, int(y0 * f)),
                min(self.W, int(math.ceil(x1 * f)) + 1),
                min(self.H, int(math.ceil(y1 * f)) + 1), f)

    def fill(self, shape, color, expand=0.0, alpha=1.0):
        px0, py0, px1, py1, f = self._span(*shape.bbox(expand))
        inside = shape.inside
        ccol = callable(color)
        calpha = callable(alpha)
        R, G, B, A, W = self.r, self.g, self.b, self.a, self.W
        tx, ty, its = self.tx, self.ty, 1.0 / self.ts
        for py in range(py0, py1):
            y = ((py + 0.5) / f - ty) * its
            row = py * W
            for px in range(px0, px1):
                x = ((px + 0.5) / f - tx) * its
                if not inside(x, y, expand):
                    continue
                col = color(x, y) if ccol else color
                al = alpha(x, y) if calpha else alpha
                if al <= 0:
                    continue
                i = row + px
                ia = 1.0 - al
                R[i] = col[0] * al + R[i] * ia
                G[i] = col[1] * al + G[i] * ia
                B[i] = col[2] * al + B[i] * ia
                A[i] = al + A[i] * ia

    def field(self, x0, y0, x1, y1, fn):
        """Pinta usando fn(x, y) -> (color, alpha) o None, sin forma."""
        px0, py0, px1, py1, f = self._span(x0, y0, x1, y1)
        R, G, B, A, W = self.r, self.g, self.b, self.a, self.W
        tx, ty, its = self.tx, self.ty, 1.0 / self.ts
        for py in range(py0, py1):
            y = ((py + 0.5) / f - ty) * its
            row = py * W
            for px in range(px0, px1):
                x = ((px + 0.5) / f - tx) * its
                res = fn(x, y)
                if not res:
                    continue
                col, al = res
                if al <= 0:
                    continue
                al = clamp(al)
                i = row + px
                ia = 1.0 - al
                R[i] = col[0] * al + R[i] * ia
                G[i] = col[1] * al + G[i] * ia
                B[i] = col[2] * al + B[i] * ia
                A[i] = al + A[i] * ia

    def group(self, items, outline, width):
        """Dibuja un grupo de formas con un unico contorno exterior."""
        for shape, _ in items:
            self.fill(shape, outline, expand=width)
        for shape, color in items:
            self.fill(shape, color)

    def pixels(self):
        """Reduce las submuestras y devuelve filas (arriba -> abajo) RGBA 0..255."""
        ss, W = self.ss, self.W
        n = float(ss * ss)
        rows = []
        for y in range(self.ph):
            row = []
            for x in range(self.pw):
                r = g = b = a = 0.0
                for sy in range(ss):
                    base = (y * ss + sy) * W + x * ss
                    for sx in range(ss):
                        i = base + sx
                        r += self.r[i]
                        g += self.g[i]
                        b += self.b[i]
                        a += self.a[i]
                if a > 0:
                    row.append([r / a, g / a, b / a, a / n * 255.0])
                else:
                    row.append([0.0, 0.0, 0.0, 0.0])
            rows.append(row)
        bleed(rows)
        return [[(int(clamp(p[0], 0, 255) + 0.5), int(clamp(p[1], 0, 255) + 0.5),
                  int(clamp(p[2], 0, 255) + 0.5), int(clamp(p[3], 0, 255) + 0.5))
                 for p in row] for row in rows]


def bleed(rows, passes=6):
    """Extiende el color de los pixeles opacos a los transparentes vecinos.

    Evita halos oscuros cuando WoW filtra la textura bilinealmente.
    """
    h, w = len(rows), len(rows[0])
    known = [[rows[y][x][3] > 0 for x in range(w)] for y in range(h)]
    for _ in range(passes):
        updates = []
        for y in range(h):
            for x in range(w):
                if known[y][x]:
                    continue
                r = g = b = 0.0
                c = 0
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        yy, xx = y + dy, x + dx
                        if 0 <= yy < h and 0 <= xx < w and known[yy][xx]:
                            p = rows[yy][xx]
                            r += p[0]
                            g += p[1]
                            b += p[2]
                            c += 1
                if c:
                    updates.append((y, x, r / c, g / c, b / c))
        if not updates:
            break
        for y, x, r, g, b in updates:
            rows[y][x][0], rows[y][x][1], rows[y][x][2] = r, g, b
            known[y][x] = True


# ---------------------------------------------------------------------------
# Formas
# ---------------------------------------------------------------------------

class Ellipse:
    def __init__(self, cx, cy, rx, ry, ang=0.0):
        self.cx, self.cy, self.rx, self.ry = cx, cy, rx, ry
        self.c, self.s = math.cos(ang), math.sin(ang)

    def bbox(self, e):
        m = max(self.rx, self.ry) + e
        return self.cx - m, self.cy - m, self.cx + m, self.cy + m

    def inside(self, x, y, e):
        dx, dy = x - self.cx, y - self.cy
        u = dx * self.c + dy * self.s
        v = -dx * self.s + dy * self.c
        rx, ry = self.rx + e, self.ry + e
        return (u * u) / (rx * rx) + (v * v) / (ry * ry) <= 1.0


class Capsule:
    def __init__(self, x1, y1, x2, y2, r):
        self.x1, self.y1, self.x2, self.y2, self.r = x1, y1, x2, y2, r
        self.dx, self.dy = x2 - x1, y2 - y1
        self.l2 = self.dx * self.dx + self.dy * self.dy or 1e-9

    def bbox(self, e):
        m = self.r + e
        return (min(self.x1, self.x2) - m, min(self.y1, self.y2) - m,
                max(self.x1, self.x2) + m, max(self.y1, self.y2) + m)

    def inside(self, x, y, e):
        t = clamp(((x - self.x1) * self.dx + (y - self.y1) * self.dy) / self.l2)
        px, py = self.x1 + self.dx * t - x, self.y1 + self.dy * t - y
        m = self.r + e
        return px * px + py * py <= m * m


def seg_dist2(x, y, x1, y1, x2, y2):
    dx, dy = x2 - x1, y2 - y1
    l2 = dx * dx + dy * dy or 1e-9
    t = clamp(((x - x1) * dx + (y - y1) * dy) / l2)
    px, py = x1 + dx * t - x, y1 + dy * t - y
    return px * px + py * py


class Poly:
    def __init__(self, pts):
        self.pts = pts

    def bbox(self, e):
        xs = [p[0] for p in self.pts]
        ys = [p[1] for p in self.pts]
        return min(xs) - e, min(ys) - e, max(xs) + e, max(ys) + e

    def inside(self, x, y, e):
        pts = self.pts
        n = len(pts)
        c = False
        j = n - 1
        for i in range(n):
            xi, yi = pts[i]
            xj, yj = pts[j]
            if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
                c = not c
            j = i
        if c:
            return True
        if e > 0:
            e2 = e * e
            j = n - 1
            for i in range(n):
                if seg_dist2(x, y, pts[j][0], pts[j][1], pts[i][0], pts[i][1]) <= e2:
                    return True
                j = i
        return False


class Arc:
    """Trazo grueso a lo largo de un arco (angulos en grados, y hacia abajo)."""

    def __init__(self, cx, cy, r, w, a0, a1):
        self.cx, self.cy, self.r, self.w = cx, cy, r, w
        self.a0, self.a1 = math.radians(a0), math.radians(a1)
        self.p0 = (cx + r * math.cos(self.a0), cy + r * math.sin(self.a0))
        self.p1 = (cx + r * math.cos(self.a1), cy + r * math.sin(self.a1))

    def bbox(self, e):
        m = self.r + self.w + e
        return self.cx - m, self.cy - m, self.cx + m, self.cy + m

    def inside(self, x, y, e):
        dx, dy = x - self.cx, y - self.cy
        w = self.w + e
        a = math.atan2(dy, dx)
        while a < self.a0:
            a += 2 * math.pi
        while a > self.a0 + 2 * math.pi:
            a -= 2 * math.pi
        if a <= self.a1 and abs(math.hypot(dx, dy) - self.r) <= w:
            return True
        # extremos redondeados
        for px, py in (self.p0, self.p1):
            if (x - px) ** 2 + (y - py) ** 2 <= w * w:
                return True
        return False


class Clip:
    """Interseccion de una forma con una condicion o con otra forma."""

    def __init__(self, shape, cond):
        self.shape, self.cond = shape, cond

    def bbox(self, e):
        return self.shape.bbox(e)

    def inside(self, x, y, e):
        if not self.shape.inside(x, y, e):
            return False
        if callable(self.cond):
            return self.cond(x, y)
        return self.cond.inside(x, y, 0.0)


# ---------------------------------------------------------------------------
# Escritura de archivos
# ---------------------------------------------------------------------------

def write_tga(path, rows):
    h, w = len(rows), len(rows[0])
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8)
    data = bytearray()
    for row in reversed(rows):          # origen abajo-izquierda
        for r, g, b, a in row:
            data += bytes((b, g, r, a))
    with open(path, "wb") as fh:
        fh.write(header)
        fh.write(data)
        # pie TGA 2.0
        fh.write(struct.pack("<II", 0, 0) + b"TRUEVISION-XFILE.\x00")


def write_png(path, rows):
    h, w = len(rows), len(rows[0])
    raw = bytearray()
    for row in rows:
        raw.append(0)
        for p in row:
            raw += bytes(p)

    def chunk(tag, data):
        c = tag + data
        return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c) & 0xffffffff)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as fh:
        fh.write(png)


# ---------------------------------------------------------------------------
# Murky bebe (vista lateral 3/4, mirando a la derecha)
#
# Diseno original inspirado en los rasgos generales de un murky bebe:
# cabeza muy grande, ojos enormes, cuerpo pequeno y regordete, cresta corta.
# El juego voltea los sprites con SetTexCoord cuando se mueve a la izquierda.
# ---------------------------------------------------------------------------

OUTLINE = (16, 38, 50)
BODY_LIGHT = (126, 218, 178)
BODY_DARK = (38, 136, 124)
FAR_LIMB = (44, 128, 116)
BELLY = (206, 240, 212)
FIN = (246, 140, 72)
FIN_DARK = (204, 82, 54)
EYE_W = (252, 252, 246)
PUPIL = (14, 20, 30)
MOUTH = (98, 22, 38)
TONGUE = (220, 92, 104)
TOOTH = (252, 250, 238)
SPOT = (52, 140, 124)
BLUSH = (248, 136, 146)

# Murky se dibuja en scripts/murky-profile.py (sprites) y scripts/murky-concepts.py (logo).

# ---------------------------------------------------------------------------
# Objetivo provisional: circulo blanco
# ---------------------------------------------------------------------------

def target():
    cv = Canvas(64, 64, ss=4)

    def halo(x, y):
        d = math.hypot(x - 32, y - 32)
        if d > 31:
            return None
        return ((220, 236, 255), (1 - d / 31.0) ** 2 * 0.35)

    cv.field(0, 0, 64, 64, halo)
    # sombra suave y borde azul oscuro: el circulo se ve igual sobre un cielo
    # de noche que sobre uno de dia (Elwynn, Tanaris...)
    cv.fill(Ellipse(32, 33.5, 23.5, 23.5), (16, 24, 48), alpha=0.35)
    disc = Ellipse(32, 32, 20, 20)
    cv.group([(disc, lambda x, y: mix((255, 255, 255), (206, 222, 244), (y - 14) / 36.0))],
             (26, 38, 74), 2.8)
    cv.fill(Ellipse(26, 25, 7, 4, -0.6), (255, 255, 255), alpha=0.8)
    return cv


def ring():
    cv = Canvas(64, 64, ss=2)

    def fn(x, y):
        d = math.hypot(x - 32, y - 32)
        a = math.exp(-((d - 24) / 3.2) ** 2) * 0.9 + math.exp(-((d - 24) / 8.0) ** 2) * 0.25
        return ((255, 248, 210), a)

    cv.field(0, 0, 64, 64, fn)
    for ang in range(0, 360, 45):
        a = math.radians(ang + 22.5)
        cx, cy = 32 + 24 * math.cos(a), 32 + 24 * math.sin(a)
        cv.fill(Poly([(cx, cy - 5), (cx + 1.3, cy), (cx, cy + 5), (cx - 1.3, cy)]), (255, 255, 255))
        cv.fill(Poly([(cx - 5, cy), (cx, cy - 1.3), (cx + 5, cy), (cx, cy + 1.3)]), (255, 255, 255))
    return cv


def glow():
    cv = Canvas(64, 64, ss=2)

    def fn(x, y):
        d = math.hypot(x - 32, y - 32) / 31.0
        if d >= 1:
            return None
        return ((255, 255, 255), (1 - d) ** 2)

    cv.field(0, 0, 64, 64, fn)
    return cv


# ---------------------------------------------------------------------------
# Pajaro
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Dragoncito (whelp): diseno original, mismo estilo caricaturesco que Murky
# ---------------------------------------------------------------------------

WHELP_LIGHT, WHELP_DARK = (240, 112, 66), (158, 40, 46)
WHELP_BELLY, WHELP_BELLY_DK = (255, 222, 150), (226, 168, 92)
WHELP_WING, WHELP_WING_DK = (255, 168, 96), (206, 86, 62)
WHELP_HORN = (250, 236, 200)
WHELP_OUT = (58, 14, 26)

# Aleteo en 4 cuadros: angulo de las alas (grados, + hacia abajo), rebote del
# cuerpo (sube con el golpe de ala) y vaiven de la cola.
WHELP_FRAMES = {
    "fly1": dict(wing=-20, far=-14, bob=2, tail=0),     # alas arriba
    "fly2": dict(wing=14, far=10, bob=0, tail=3),       # bajando
    "fly3": dict(wing=50, far=40, bob=-3, tail=5),      # alas abajo (golpe)
    "fly4": dict(wing=16, far=20, bob=-1, tail=2),      # subiendo
}


def rot(px, py, ox, oy, deg):
    a = math.radians(deg)
    dx, dy = px - ox, py - oy
    return (ox + dx * math.cos(a) - dy * math.sin(a), oy + dx * math.sin(a) + dy * math.cos(a))


def whelp(frame, size=128):
    p = WHELP_FRAMES[frame]
    b = p["bob"]
    cv = Canvas(size, size, 128, 128, ss=4 if size <= 128 else 3)
    ow = 2.6

    def scale_col(x, y):
        return mix(WHELP_LIGHT, WHELP_DARK, ((y - 40 - b) / 70.0) + (70 - x) / 160.0)

    def wing(root, ang, col, bone_col):
        # ala de murcielago: hombro -> muneca -> 3 dedos con membrana festoneada
        rx, ry = root
        wrist = (rx - 10, ry - 28)
        tips = [(rx - 44, ry - 34), (rx - 50, ry - 14), (rx - 38, ry + 1)]
        dips = [(rx - 34, ry - 20), (rx - 34, ry - 6), (rx - 20, ry + 4)]
        pts = [wrist, tips[0], dips[0], tips[1], dips[1], tips[2], dips[2], (rx + 2, ry + 4)]
        ang = -ang                      # + = alas hacia abajo (y crece hacia abajo)
        pts = [rot(x, y, rx, ry, ang) for x, y in pts]
        w = rot(wrist[0], wrist[1], rx, ry, ang)
        membrane = Poly([(rx + 4, ry - 2)] + pts)
        bones = [(Capsule(rx, ry, w[0], w[1], 2.0), bone_col)]
        for t in tips:
            tx, ty = rot(t[0], t[1], rx, ry, ang)
            bones.append((Capsule(w[0], w[1], tx, ty, 1.1), bone_col))
        cv.group([(membrane, col)], WHELP_OUT, 2.0)
        for shape, c in bones:
            cv.fill(shape, WHELP_OUT, expand=0.8)
        for shape, c in bones:
            cv.fill(shape, c)
        # garrita en la muneca
        cv.fill(Poly([(w[0] - 1, w[1] - 1), (w[0] + 3, w[1] - 7), (w[0] + 3, w[1] + 1)]), WHELP_HORN)

    # 1. ala lejana (detras, mas oscura)
    wing((60, 62 + b), p["far"], WHELP_WING_DK, (150, 46, 50))

    # 2. cola: segmentos que se afinan y punta de flecha
    tw = p["tail"]
    tail_pts = [(42, 82 + b), (28, 86 + b + tw * 0.3), (16, 82 + b + tw * 0.7), (8, 72 + b + tw)]
    tail = []
    for i in range(len(tail_pts) - 1):
        (x0, y0), (x1, y1) = tail_pts[i], tail_pts[i + 1]
        tail.append((Capsule(x0, y0, x1, y1, 6.5 - i * 1.8), scale_col))
    ex, ey = tail_pts[-1]
    tail.append((Poly([(ex + 3, ey + 4), (ex - 6, ey - 3), (ex + 1, ey - 12), (ex + 6, ey - 2)]), WHELP_DARK))

    # 3. silueta: cola, pata trasera, cuerpo, cuello, cabeza, hocico, cuernos
    body = Ellipse(56, 78 + b, 21, 17, -0.25)
    head = Ellipse(82, 48 + b, 21, 18)
    snout = Ellipse(101, 57 + b, 13, 9.5, 0.1)
    neck = Capsule(64, 70 + b, 78, 56 + b, 10)
    leg = Ellipse(50, 94 + b, 8, 6.5, 0.3)
    horn1 = Poly([(70, 36 + b), (52, 22 + b), (60, 34 + b), (66, 41 + b)])
    horn2 = Poly([(80, 31 + b), (70, 14 + b), (74, 28 + b), (76, 35 + b)])
    spikes = [Poly([(x - 4, y + b), (x - 1, y - 7 + b), (x + 3, y + b)])
              for x, y in ((62, 33), (52, 60), (42, 66), (32, 72))]
    sil = [(h, WHELP_HORN) for h in (horn1, horn2)] + [(sp, WHELP_DARK) for sp in spikes]
    sil += tail + [(leg, scale_col), (body, scale_col), (neck, scale_col), (head, scale_col),
                   (snout, scale_col)]
    cv.group(sil, WHELP_OUT, ow)

    # barriga con placas
    belly = Clip(Ellipse(64, 84 + b, 13, 12, -0.3), body)
    cv.fill(belly, WHELP_BELLY)
    for yy in (78, 84, 90):
        cv.fill(Clip(Capsule(54, yy + b, 76, yy - 4 + b, 0.7), belly), WHELP_BELLY_DK)
    cv.fill(Clip(Capsule(70, 68 + b, 84, 62 + b, 5), neck), WHELP_BELLY)
    # brillo y mejilla
    cv.fill(Ellipse(76, 37 + b, 8, 3.5, -0.4), (255, 255, 255), alpha=0.3)
    cv.fill(Ellipse(92, 62 + b, 4.5, 2.6), (255, 150, 150), alpha=0.55)

    # 4. ojo grande, ceja y fosa nasal
    cv.group([(Ellipse(88, 45 + b, 8.5, 10), (255, 255, 255))], WHELP_OUT, 2.2)
    cv.fill(Ellipse(91, 46 + b, 4.6, 6.0), (44, 22, 18))
    cv.fill(Ellipse(91, 46 + b, 2.4, 4.0), (230, 150, 30))
    cv.fill(Ellipse(91, 46 + b, 1.2, 3.2), (20, 10, 8))
    cv.fill(Ellipse(89, 42 + b, 1.8, 1.8), (255, 255, 255))
    cv.fill(Ellipse(108, 52 + b, 1.8, 1.3, 0.4), WHELP_OUT)

    # 5. sonrisa con colmillito
    cv.fill(Arc(97, 54 + b, 10, 1.1, 40, 115), WHELP_OUT)
    cv.fill(Poly([(101, 63.5 + b), (104, 63 + b), (102.5, 67 + b)]), (255, 255, 250))

    # 6. bracito delantero (recogido)
    paw = Ellipse(73, 87 + b, 4.6, 3.6, 0.5)
    cv.group([(paw, WHELP_LIGHT)], WHELP_OUT, 1.6)
    for dx in (-1.5, 1.5):
        cv.fill(Capsule(75 + dx, 88.5 + b, 77 + dx, 90.5 + b, 0.6), WHELP_OUT)

    # 7. ala cercana (delante)
    wing((55, 66 + b), p["wing"], WHELP_WING, (176, 60, 52))
    return cv


# ---------------------------------------------------------------------------
# Logo: cara de Murky sobre una insignia nocturna y el nombre en una cinta
# ---------------------------------------------------------------------------

class RoundRect:
    def __init__(self, x0, y0, x1, y1, r):
        self.x0, self.y0, self.x1, self.y1, self.r = x0, y0, x1, y1, r

    def bbox(self, e):
        return self.x0 - e, self.y0 - e, self.x1 + e, self.y1 + e

    def inside(self, x, y, e):
        r = self.r + e
        cx = min(max(x, self.x0 + self.r), self.x1 - self.r)
        cy = min(max(y, self.y0 + self.r), self.y1 - self.r)
        return (x - cx) ** 2 + (y - cy) ** 2 <= r * r


def _arc(cx, cy, r, a0, a1, n=14, sx=1.0):
    """Puntos de un arco (grados, y hacia arriba) de a0 a a1."""
    pts = []
    for i in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * i / float(n))
        pts.append((cx + r * sx * math.cos(a), cy + r * math.sin(a)))
    return pts


# Letras trazadas a mano (y hacia arriba, base en 0, altura de minuscula 1).
# Cada letra: (ancho, [trazos]); cada trazo es una lista de puntos.
GLYPHS = {
    "M": (1.12, [[(0, 0), (0, 1.42), (0.56, 0.62), (1.12, 1.42), (1.12, 0)]]),
    "u": (0.8, [[(0, 1)] + _arc(0.4, 0.38, 0.4, 180, 360) + [(0.8, 1)], [(0.8, 1), (0.8, 0)]]),
    "r": (0.62, [[(0, 0), (0, 1)], _arc(0.42, 0.56, 0.42, 180, 70, 10)]),
    "k": (0.74, [[(0, 0), (0, 1.42)], [(0.68, 1), (0.04, 0.42)], [(0.24, 0.6), (0.72, 0)]]),
    "y": (0.8, [[(0, 1), (0.4, 0.12)], [(0.8, 1), (0.36, -0.2), (0.12, -0.46)]]),
    "'": (0.22, [[(0.1, 1.42), (0.06, 1.08)]]),
    "s": (0.68, [_arc(0.34, 0.74, 0.26, 20, 270, 12) + _arc(0.34, 0.26, 0.26, 90, -160, 12)]),
    " ": (0.36, []),
    "J": (0.78, [[(0.74, 1.42), (0.74, 0.36)] + _arc(0.39, 0.36, 0.35, 0, -180, 12) + [(0.04, 0.52)]]),
    "o": (0.84, [_arc(0.42, 0.5, 0.5, 0, 360, 28, sx=0.84)]),
    "n": (0.78, [[(0, 0), (0, 1)], [(0, 0.6)] + _arc(0.39, 0.6, 0.39, 180, 0, 12) + [(0.78, 0)]]),
    "e": (0.84, [[(0.06, 0.5), (0.8, 0.5)] + _arc(0.43, 0.5, 0.48, 0, 318, 26, sx=0.8)]),
}


def lettering(cv, text, x, base, size, outline, fill, shadow=None, spacing=0.17, bounce=0.07):
    """Dibuja texto con las letras de GLYPHS: trazos gruesos con contorno."""
    rad = 0.15 * size
    items = []
    cx = x
    for i, ch in enumerate(text):
        w, strokes = GLYPHS[ch]
        dy = bounce * size * (1 if i % 2 else -1)     # letras saltarinas
        for st in strokes:
            pts = [(cx + px * size, base - py * size + dy) for px, py in st]
            for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
                items.append(Capsule(x0, y0, x1, y1, rad))
        cx += (w + spacing) * size
    if shadow:
        for c in items:
            cv.fill(Capsule(c.x1 + 3, c.y1 + 5, c.x2 + 3, c.y2 + 5, c.r), shadow, expand=size * 0.12, alpha=0.55)
    cv.group([(c, fill) for c in items], outline, size * 0.12)
    return cx


def text_width(text, size, spacing=0.17):
    return sum((GLYPHS[ch][0] + spacing) * size for ch in text) - spacing * size


_SCRIPTS = {}

# sprite del juego -> pose de scripts/murky-profile.py
MURKY_SPRITES = [("run1", "run1"), ("run2", "run2"), ("run3", "run3"), ("run4", "run4"),
                 ("rise", "rise"), ("apex", "apex"), ("fall", "fall"),
                 ("idle1", "idle"), ("idle2", "idle2"), ("idle_blink", "idle_blink")]


def load_script(name, file):
    """Carga otro script de scripts/ (el diseno de Murky vive en murky-concepts.py y murky-profile.py)."""
    if name not in _SCRIPTS:
        import importlib.util
        spec = importlib.util.spec_from_file_location(name, os.path.join(ROOT, "scripts", file))
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        _SCRIPTS[name] = mod
    return _SCRIPTS[name]


def logo_murky(cv):
    """Busto de Murky con el diseno nuevo (scripts/murky-concepts.py), cabeza en (70, 48)."""
    mc = load_script("murky_concepts", "murky-concepts.py")
    lc = mc.limb_col(72, 108)
    torso = Ellipse(68, 86, 20, 19)
    body = [(torso, mc.grad(mc.GREEN_L, mc.GREEN_D, 66, 106))]
    body += mc.hose((50, 78), (38, 92), (40, 106), 5.2, 4.4, lc)
    body += mc.hose((86, 78), (100, 90), (98, 106), 5.2, 4.4, lc)
    cv.group(body, mc.INK, 2.4)
    cv.fill(Clip(Ellipse(70, 92, 12, 13), torso), mc.grad(mc.BELLY_L, mc.BELLY_D, 80, 104))
    mc.murky_head(cv, 70, 48, 32, 22, open_=0.7, eye_s=1.15, look=(0.6, 0.5))


def logo(size=512, text=True):
    """Logo completo (text=True) o solo la cara, para iconos pequenos."""
    U = 512.0
    cv = Canvas(size, size, U, U, ss=3 if size <= 512 else 2)
    out = (18, 26, 52)

    # 1. insignia: borde helado y cielo nocturno
    cv.fill(RoundRect(6, 6, 506, 506, 92), out)
    cv.fill(RoundRect(12, 12, 500, 500, 86), lambda x, y: mix((176, 222, 255), (92, 150, 220), y / 512.0))
    sky_box = RoundRect(26, 26, 486, 486, 72)

    def sky_col(x, y):
        return mix((10, 18, 52), (44, 86, 160), (y - 26) / 460.0)

    cv.fill(sky_box, sky_col)

    def moon_glow(x, y):
        if not sky_box.inside(x, y, 0):
            return None
        d = math.hypot(x - 400, y - 112) / 170.0
        if d >= 1:
            return None
        return ((190, 220, 255), (1 - d) ** 2 * 0.55)

    cv.field(26, 26, 486, 486, moon_glow)
    cv.fill(Ellipse(400, 112, 38, 38), (244, 246, 236))
    for cx, cy, r in ((388, 102, 7), (412, 124, 5), (404, 96, 3.5)):
        cv.fill(Ellipse(cx, cy, r, r), (214, 218, 214))
    rnd = random.Random(7)
    for _ in range(46):
        x, y = rnd.uniform(40, 472), rnd.uniform(40, 340)
        if math.hypot(x - 400, y - 112) < 50:
            continue
        r = rnd.uniform(1.2, 3.0)
        cv.fill(Ellipse(x, y, r, r), (255, 255, 255), alpha=rnd.uniform(0.5, 0.95))

    # 2. la cara de Murky, grande y centrada (cabeza en (70, 48) de su dibujo)
    if text:
        cv.transform(256 - 72 * 4.5, 222 - 48 * 4.5, 4.5)
    else:
        cv.transform(270 - 70 * 4.6, 262 - 50 * 4.6, 4.6)   # sin cinta: mas grande
    logo_murky(cv)
    cv.transform()

    # nieve delante del cuerpo y el marco por encima de todo
    snow = Clip(Ellipse(256, 560, 330, 160 if text else 120), sky_box)
    cv.fill(snow, out, expand=3)
    cv.fill(snow, lambda x, y: mix((240, 246, 255), (180, 204, 240), (y - 400) / 100.0))
    outer = RoundRect(6, 6, 506, 506, 92)
    inner = RoundRect(26, 26, 486, 486, 72)
    cv.fill(Clip(outer, lambda x, y: not inner.inside(x, y, 0)), out)
    cv.fill(Clip(RoundRect(12, 12, 500, 500, 86), lambda x, y: not inner.inside(x, y, 3)),
            lambda x, y: mix((176, 222, 255), (92, 150, 220), y / 512.0))

    if not text:
        return _clip_badge(cv, outer, size, U)

    # 3. cinta con el nombre
    band_col = lambda x, y: mix(FIN, FIN_DARK, (y - 372) / 92.0)
    tail_col = FIN_DARK
    tails = [Poly([(52, 398), (6, 398), (26, 436), (6, 474), (52, 474)]),
             Poly([(460, 398), (506, 398), (486, 436), (506, 474), (460, 474)])]
    cv.group([(t, tail_col) for t in tails], out, 5)
    band = Poly([(36, 380), (256, 368), (476, 380), (476, 462), (256, 452), (36, 462)])
    cv.group([(band, band_col)], out, 5)
    cv.fill(Poly([(44, 386), (256, 375), (468, 386), (468, 394), (256, 383), (44, 394)]), (255, 214, 160), alpha=0.45)

    text = "Murky's Journey"
    tsize = 30.5
    tx = 256 - text_width(text, tsize) / 2.0
    lettering(cv, text, tx, 438, tsize, out, lambda x, y: mix((255, 250, 226), (255, 214, 120), (y - 400) / 46.0),
              shadow=(60, 14, 10))

    return _clip_badge(cv, outer, size, U)


def _clip_badge(cv, outer, size, U):
    """Pixeles del lienzo sin nada fuera de la insignia (cobertura 4x4 en el borde)."""
    rows = cv.pixels()
    k = size / U
    for y in range(size):
        for x in range(size):
            hits = 0
            for sy in range(4):
                for sx in range(4):
                    if outer.inside((x + (sx + 0.5) / 4) / k, (y + (sy + 0.5) / 4) / k, 0):
                        hits += 1
            if hits < 16:
                r, g, b_, a_ = rows[y][x]
                rows[y][x] = (r, g, b_, int(a_ * hits / 16.0 + 0.5))
    return rows


def downsample(rows, f):
    """Reduce una imagen RGBA por un factor entero (promedio premultiplicado)."""
    h, w = len(rows) // f, len(rows[0]) // f
    out = []
    for y in range(h):
        row = []
        for x in range(w):
            r = g = b = a = 0.0
            for yy in range(y * f, y * f + f):
                for xx in range(x * f, x * f + f):
                    pr, pg, pb, pa = rows[yy][xx]
                    r += pr * pa
                    g += pg * pa
                    b += pb * pa
                    a += pa
            if a > 0:
                row.append((int(r / a + 0.5), int(g / a + 0.5), int(b / a + 0.5), int(a / (f * f) + 0.5)))
            else:
                row.append((0, 0, 0, 0))
        out.append(row)
    return out


# ---------------------------------------------------------------------------
# Escenario
# ---------------------------------------------------------------------------

def sky():
    rnd = random.Random(7)
    cv = Canvas(512, 512, ss=1)
    top, mid, bot = (6, 10, 32), (16, 30, 72), (40, 74, 128)

    def grad(x, y):
        t = y / 512.0
        col = mix(top, mid, t / 0.6) if t < 0.6 else mix(mid, bot, (t - 0.6) / 0.4)
        # aurora tenue
        band = 150 + 40 * math.sin(x / 70.0) + 18 * math.sin(x / 23.0 + 1.3)
        a = math.exp(-((y - band) / 26.0) ** 2) * 0.10 * (0.6 + 0.4 * math.sin(x / 41.0))
        col = mix(col, (90, 230, 190), a)
        return (col, 1.0)

    cv.field(0, 0, 512, 512, grad)
    cv2 = Canvas(512, 512, ss=2)
    cv2.r, cv2.g, cv2.b, cv2.a = upsample(cv, 2)
    for _ in range(140):
        x, y = rnd.uniform(0, 512), rnd.uniform(0, 400) ** 1.0
        r = rnd.choice((0.6, 0.7, 0.8, 1.1))
        al = rnd.uniform(0.35, 0.95) * (1 - y / 520.0)
        cv2.fill(Ellipse(x, y, r, r), (235, 240, 255), alpha=al)
    for _ in range(6):
        x, y = rnd.uniform(20, 490), rnd.uniform(20, 300)
        cv2.fill(Poly([(x, y - 4), (x + 0.8, y), (x, y + 4), (x - 0.8, y)]), (255, 255, 255), alpha=0.8)
        cv2.fill(Poly([(x - 4, y), (x, y - 0.8), (x + 4, y), (x, y + 0.8)]), (255, 255, 255), alpha=0.8)
    # luna
    mx, my = 400, 92

    def moon_glow(x, y):
        d = math.hypot(x - mx, y - my)
        if d > 110:
            return None
        return ((200, 220, 255), (1 - d / 110.0) ** 2 * 0.35)

    cv2.field(mx - 110, my - 110, mx + 110, my + 110, moon_glow)
    cv2.fill(Ellipse(mx, my, 30, 30), lambda x, y: mix((250, 250, 238), (214, 220, 232), (x - mx + 30) / 60.0))
    for cx, cy, r in ((-8, -6, 6), (9, 8, 4.5), (6, -12, 3), (-10, 12, 3.5)):
        cv2.fill(Ellipse(mx + cx, my + cy, r, r), (196, 202, 218), alpha=0.6)
    return cv2


def upsample(cv, f):
    W, H = cv.pw * f, cv.ph * f
    r, g, b, a = [0.0] * (W * H), [0.0] * (W * H), [0.0] * (W * H), [0.0] * (W * H)
    for y in range(H):
        sy = (y // f) * cv.W
        for x in range(W):
            i = sy + x // f
            j = y * W + x
            r[j], g[j], b[j], a[j] = cv.r[i], cv.g[i], cv.b[i], cv.a[i]
    return r, g, b, a


def pine(cv, x, base, h, w, col, snow):
    tiers = 4
    for t in range(tiers):
        ty = base - h * (t / float(tiers)) * 0.78
        top = base - h if t == tiers - 1 else ty - h * 0.42
        hw = w * (1.0 - t / float(tiers + 1)) / 2.0
        tri = Poly([(x - hw, ty), (x, top), (x + hw, ty)])
        cv.fill(tri, col)
        # nieve en el borde superior del nivel
        sh = min(h * 0.14, 8)
        cv.fill(Clip(tri, lambda xx, yy, top=top, ty=ty, x=x, hw=hw:
                     yy - top <= (sh + (abs(xx - x) / hw) * (ty - top) * 0.55)), snow)
    cv.fill(Poly([(x - w * 0.06, base), (x + w * 0.06, base), (x + w * 0.05, base - h * 0.15),
                  (x - w * 0.05, base - h * 0.15)]), col)


def trees_far():
    rnd = random.Random(11)
    cv = Canvas(512, 128, ss=2)
    col, snow = (30, 54, 92), (150, 172, 210)
    items = []
    x = 0
    while x < 512:
        items.append((x, rnd.uniform(46, 100), rnd.uniform(26, 40)))
        x += rnd.uniform(18, 34)
    for x, h, w in items:
        for off in (-512, 0, 512):   # se repite en horizontal sin costuras
            if -40 < x + off < 552:
                pine(cv, x + off, 124, h, w, col, snow)
    cv.fill(Poly([(0, 118), (512, 118), (512, 128), (0, 128)]), col)
    return cv


def ground():
    rnd = random.Random(23)
    cv = Canvas(512, 128, ss=2)
    snow_top, snow_bot = (232, 240, 252), (150, 176, 220)

    def surface(x):
        # colina: mas alta en los bordes, llana en el centro (donde arranca el murky)
        e = abs(x - 256) / 256.0
        return 88 - 26 * e ** 2.2 + 2.5 * math.sin(x / 19.0)

    col, snow = (14, 34, 56), (214, 226, 246)
    for x, h, w in ((22, 78, 40), (58, 58, 32), (96, 40, 24), (420, 44, 26), (458, 70, 36), (494, 86, 42)):
        pine(cv, x, surface(x) + 4, h, w, col, snow)

    def fill_ground(x, y):
        s = surface(x)
        if y < s:
            return None
        t = (y - s) / (128 - s + 1e-6)
        c = mix(snow_top, snow_bot, t)
        if y - s < 2.0:
            c = mix((255, 255, 255), c, (y - s) / 2.0)
        return (c, 1.0)

    cv.field(0, 0, 512, 128, fill_ground)
    for _ in range(40):
        x = rnd.uniform(0, 512)
        y = surface(x) + rnd.uniform(6, 34)
        cv.fill(Ellipse(x, y, rnd.uniform(6, 16), rnd.uniform(1, 2)), (255, 255, 255), alpha=0.35)
    return cv


# ---------------------------------------------------------------------------

def main():
    os.makedirs(OUT, exist_ok=True)
    # Murky de perfil (scripts/murky-profile.py): mismo nombre de archivo para cada pose del juego
    mp = load_script("murky_profile", "murky-profile.py")
    jobs = [("murky_" + name, (lambda pose=pose: mp.sprite(pose))) for name, pose in MURKY_SPRITES]
    jobs += [
        ("murky_title", lambda: mp.sprite("apex", 256)),
        ("icon", lambda: mp.sprite("rise", 64)),
        ("target", target),
        ("target_ring", ring),
        ("glow", glow),
        ("whelp_fly1", lambda: whelp("fly1", 64)),
        ("whelp_fly2", lambda: whelp("fly2", 64)),
        ("whelp_fly3", lambda: whelp("fly3", 64)),
        ("whelp_fly4", lambda: whelp("fly4", 64)),
        ("bg_sky", sky),
        ("trees_far", trees_far),
        ("ground", ground),
    ]
    # zonas dibujadas (scripts/zones.py): <zona>_sky, <zona>_far, <zona>_ground
    zones = load_script("zones", "zones.py")
    for zone, (fsky, ffar, fground) in zones.ZONES.items():
        jobs += [(zone + "_sky", fsky), (zone + "_far", ffar), (zone + "_ground", fground)]
    # marcos de la interfaz de cada skin (scripts/ui-skins.py): skin_<id>_<pieza>
    jobs += load_script("ui_skins", "ui-skins.py").jobs()
    # monturas de la barra de vuelo (scripts/mounts.py): mount_gryphon, mount_windrider
    jobs += load_script("mounts", "mounts.py").jobs()
    # modo historia (scripts/story.py): Pepe, la jaula y la pluma
    jobs += load_script("story", "story.py").jobs()
    # el salto y la caida al perder (scripts/fall.py): Murky encogido, estirado, girando, aplastado, colgado de Pepe; polvo y estrellas
    jobs += load_script("fall", "fall.py").jobs()
    # --only <prefijo>: genera solo los archivos que empiezan asi (p. ej. --only skin_)
    only = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None
    if only:
        jobs = [(n, f) for n, f in jobs if n.startswith(only)]
    results = {}
    for name, fn in jobs:
        rows = fn().pixels()
        if name.startswith("murky_"):   # borde transparente: al girar el sprite, el juego estira ese pixel
            for y, row in enumerate(rows):
                for x in range(len(row)) if y in (0, len(rows) - 1) else (0, -1):
                    row[x] = row[x][:3] + (0,)
        write_tga(os.path.join(OUT, name + ".tga"), rows)
        results[name] = rows
        print("  %-14s %dx%d" % (name + ".tga", len(rows[0]), len(rows)))

    if only:
        return
    # logo: PNG 512 para CurseForge y TGA 256 para el icono del addon en el juego
    logo_rows = logo(512)
    os.makedirs(os.path.join(ROOT, "Images"), exist_ok=True)
    write_png(os.path.join(ROOT, "Images", "logo.png"), logo_rows)
    print("  Images/logo.png 512x512 (CurseForge)")
    # icono de la lista de addons: solo la cara (el texto no se lee a 16-20 px)
    write_tga(os.path.join(OUT, "logo_icon.tga"), downsample(logo(512, text=False), 4))
    print("  %-14s %dx%d" % ("logo_icon.tga", 128, 128))

    if "--preview" in sys.argv:
        preview(results)


def preview(results):
    """Hoja de contacto sobre fondo nocturno, solo para revisar los sprites."""
    order = ["murky_run1", "murky_run2", "murky_run3", "murky_run4", "murky_rise", "murky_apex",
             "murky_fall", "murky_idle1", "murky_idle2", "murky_idle_blink", "target", "target_ring", "whelp_fly1", "whelp_fly3", "icon"]
    W, H = 1500, 820
    canvas = [[(20, 34, 70, 255)] * W for _ in range(H)]
    canvas = [list(r) for r in canvas]

    def blit(rows, ox, oy, scale=1):
        for y, row in enumerate(rows):
            for x, (r, g, b, a) in enumerate(row):
                if a == 0:
                    continue
                for sy in range(scale):
                    for sx in range(scale):
                        X, Y = ox + x * scale + sx, oy + y * scale + sy
                        if 0 <= X < W and 0 <= Y < H:
                            br, bg, bb, _ = canvas[Y][X]
                            al = a / 255.0
                            canvas[Y][X] = (int(r * al + br * (1 - al)), int(g * al + bg * (1 - al)),
                                            int(b * al + bb * (1 - al)), 255)

    x = 10
    for name in order:
        rows = results[name]
        blit(rows, x, 10, 1)
        x += len(rows[0]) + 6
    blit(results["bg_sky"], 10, 160)
    blit(results["trees_far"], 10, 160 + 512 - 140)
    blit(results["ground"], 10, 160 + 512 - 128)
    blit(results["murky_title"], 540, 160)
    blit(results["trees_far"], 540, 430)
    blit(results["ground"], 540, 560)
    path = os.path.join(ROOT, "Images", "assets_preview.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    write_png(path, canvas)
    print("  preview ->", path)


def whelp_preview():
    """Vista previa del dragoncito: cuadros PNG y una pagina HTML animada."""
    import base64
    out = os.path.join(ROOT, "Images", "whelp")
    os.makedirs(out, exist_ok=True)
    frames = {}
    for name in WHELP_FRAMES:
        rows = whelp(name).pixels()
        path = os.path.join(out, "whelp_%s.png" % name)
        write_png(path, rows)
        frames[name] = base64.b64encode(open(path, "rb").read()).decode()
        print("  ", path)
    murky_rows = load_script("murky_profile", "murky-profile.py").render("idle", 128)
    mpath = os.path.join(out, "murky_idle1.png")
    write_png(mpath, murky_rows)
    mb64 = base64.b64encode(open(mpath, "rb").read()).decode()
    # hoja de contacto
    W, H = 4 * 134 + 6, 140
    sheet = [[(20, 34, 70, 255)] * W for _ in range(H)]
    sheet = [list(r) for r in sheet]
    for k, name in enumerate(WHELP_FRAMES):
        rows = whelp(name).pixels()
        for y, row in enumerate(rows):
            for x, (r, g, b_, a) in enumerate(row):
                if a:
                    X, Y = 6 + k * 134 + x, 6 + y
                    br, bg, bb, _ = sheet[Y][X]
                    al = a / 255.0
                    sheet[Y][X] = (int(r * al + br * (1 - al)), int(g * al + bg * (1 - al)),
                                   int(b_ * al + bb * (1 - al)), 255)
    write_png(os.path.join(out, "whelp_sheet.png"), sheet)
    html = WHELP_HTML.replace("%FRAMES%", ",".join('"data:image/png;base64,%s"' % frames[n] for n in WHELP_FRAMES))
    html = html.replace("%MURKY%", "data:image/png;base64," + mb64)
    with open(os.path.join(out, "whelp_preview.html"), "w", encoding="utf-8") as fh:
        fh.write(html)
    print("   preview ->", os.path.join(out, "whelp_preview.html"))


WHELP_HTML = """<!DOCTYPE html>
<html lang="es"><head><meta charset="utf-8"><title>MurkyJourney - Dragoncito</title>
<style>
body{margin:0;font-family:Segoe UI,Arial,sans-serif;background:#0d1530;color:#dfe8ff}
h1{font-size:20px;margin:18px 24px 4px} p{margin:4px 24px 14px;color:#9fb2dd;font-size:14px}
.row{display:flex;gap:24px;margin:0 24px;flex-wrap:wrap}
.card{background:linear-gradient(#0b1230,#1f3a78);border:1px solid #3a5ba0;border-radius:8px;padding:12px;position:relative}
.card h2{font-size:13px;margin:0 0 8px;color:#b9c9f0;font-weight:600}
#big{width:384px;height:384px;image-rendering:auto}
.frames img{width:128px;height:128px;margin-right:6px;background:#16244d;border-radius:4px}
#field{width:580px;height:300px;overflow:hidden}
#mini{position:absolute;width:40px;height:40px}
#mur{position:absolute;width:39px;height:39px;left:270px;bottom:20px}
.snow{position:absolute;left:0;right:0;bottom:0;height:22px;background:linear-gradient(#e8f0ff,#b9cbef)}
label{font-size:13px;color:#b9c9f0}
</style></head><body>
<h1>Dragoncito (whelp) - propuesta</h1>
<p>Dise&ntilde;o original, del mismo estilo que Murky. 4 cuadros de aleteo: alas arriba, bajando, golpe abajo y subiendo; el cuerpo sube un poco con cada golpe de ala y la cola se balancea.</p>
<div class="row">
 <div class="card"><h2>Animaci&oacute;n (x3)</h2><img id="big"><br>
  <label>Velocidad <input id="fps" type="range" min="2" max="16" value="9"> <span id="fpsv">9</span> cuadros/s</label></div>
 <div class="card"><h2>Cuadros</h2><div class="frames" id="frames"></div></div>
</div>
<div class="row" style="margin-top:24px">
 <div class="card"><h2>Tama&ntilde;o real en el juego (40 px, junto a Murky de 39 px)</h2>
  <div id="field"><img id="mini"><img id="mur" src="%MURKY%"><div class="snow"></div></div></div>
</div>
<script>
const F=[%FRAMES%];
const big=document.getElementById('big'),mini=document.getElementById('mini');
const fr=document.getElementById('frames');F.forEach(s=>{const i=new Image();i.src=s;fr.appendChild(i)});
let fps=9;document.getElementById('fps').oninput=e=>{fps=+e.target.value;document.getElementById('fpsv').textContent=fps};
let t0=performance.now(),x=-40,dir=1;
function tick(now){const t=(now-t0)/1000;const k=Math.floor(t*fps)%4;big.src=F[k];mini.src=F[k];
 x+=dir*1.6;if(x>600){dir=-1}if(x<-60){dir=1}
 mini.style.left=x+'px';mini.style.top=(120+Math.sin(t*2.2)*14)+'px';
 mini.style.transform=dir<0?'scaleX(-1)':'none';requestAnimationFrame(tick)}
requestAnimationFrame(tick);
</script></body></html>
"""


if __name__ == "__main__":
    if "--whelp-preview" in sys.argv:
        whelp_preview()
    else:
        main()
