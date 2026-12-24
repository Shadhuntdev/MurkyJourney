#!/usr/bin/env python3
"""
MurkyJourney - marcos de la interfaz para cada skin.

Lo carga scripts/build-assets.py (no se ejecuta solo). Dibuja, para cada skin,
las piezas de una "nueve partes" (esquina y borde) de la ventana y de los
paneles, los extremos y el centro de los botones y la cinta del titulo. Todo
es arte original: contornos, biseles y degradados calculados pixel a pixel con
supersampling. UI/Skins.lua dice que archivo usa cada pieza.

Piezas (prefijo skin_<id>_):
    win_corner 32x32   esquina superior izquierda de la ventana
    win_edge    8x32   borde superior de la ventana (el exterior arriba)
    pan_corner 16x16   esquina de un panel (barra lateral, tarjetas, pestanas)
    pan_edge    4x16   borde superior de un panel
    btn1_cap / btn1_mid, btn2_cap / btn2_mid (32x64 / 4x64), y sus versiones *h (resaltadas)
    ribbon    256x64   la cinta del titulo
Compartidas: pan_mask 16x16 (relleno de la esquina de un panel, blanco, se tine),
badge 32x32 (medalla, blanca, se tine), icon_close e icon_fold 32x32 (los botones redondos de la
barra del titulo, blancos con contorno, se tinen) y rock 128x128 (piedra oscura para Classic y Black Dragon Scale).

Las otras orientaciones se obtienen en el juego con SetTexCoord.
"""
import math
import random

SS = 4  # submuestras por eje


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else hi if v > hi else v


def lerp(a, b, t):
    t = clamp(t)
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(len(a)))


def grad3(c1, c2, c3, t):
    return lerp(c1, c2, t * 2) if t < 0.5 else lerp(c2, c3, (t - 0.5) * 2)


class Img:
    """Imagen calculada con una funcion fn(x, y) -> (r, g, b, a) en [0,255] o None (transparente)."""

    def __init__(self, w, h, fn):
        self.w, self.h, self.fn = w, h, fn

    def pixels(self):
        rows = []
        n = SS * SS
        for py in range(self.h):
            row = []
            for px in range(self.w):
                r = g = b = a = 0.0
                for sy in range(SS):
                    for sx in range(SS):
                        c = self.fn(px + (sx + 0.5) / SS, py + (sy + 0.5) / SS)
                        if c is None:
                            continue
                        ca = c[3] / 255.0
                        r += c[0] * ca
                        g += c[1] * ca
                        b += c[2] * ca
                        a += ca
                if a > 0:
                    row.append((int(r / a + 0.5), int(g / a + 0.5), int(b / a + 0.5), int(a / n * 255 + 0.5)))
                else:
                    row.append((0, 0, 0, 0))
            rows.append(row)
        return rows


# ---------------------------------------------------------------------------
# Skins
# ---------------------------------------------------------------------------
# outline: contorno exterior; bevel: degradado del bisel (fuera -> dentro); line: filo de luz;
# inner: contorno interior; radius: radio exterior de la ventana; gem: color de las gemas de las
# esquinas (None: sin gemas); btn1 / btn2: (arriba, medio, abajo) y contorno; ribbon: cuerpo y colas.
SKINS = {
    "alliance": dict(
        # azul real y oro, como el emblema de la Alianza
        outline=(8, 18, 48), bevel=((246, 222, 142), (150, 106, 32)), line=(255, 240, 190, 170),
        inner=(8, 18, 48), radius=20, pradius=11, gem=None,
        btn1=((250, 224, 138), (219, 172, 66), (160, 114, 36)), btn1_out=(8, 18, 48),
        btn2=((86, 128, 216), (38, 74, 158), (20, 44, 108)), btn2_out=(201, 158, 62),
        btn_radius=32, ribbon=((62, 100, 190), (32, 62, 142), (18, 38, 98)), tail=(16, 32, 82),
        ribbon_out=(201, 158, 62), tails=True),
    "horde": dict(
        # rojo sangre, hierro y hueso, como el emblema de la Horda
        outline=(18, 11, 9), bevel=((186, 174, 164), (66, 55, 48)), line=(196, 52, 34, 255),
        inner=(18, 11, 9), radius=20, pradius=11, gem=None,
        btn1=((224, 84, 62), (172, 36, 22), (112, 18, 10)), btn1_out=(18, 11, 9),
        btn2=((122, 108, 98), (72, 60, 52), (42, 33, 28)), btn2_out=(18, 11, 9),
        btn_radius=32, ribbon=((196, 58, 40), (146, 28, 17), (96, 15, 8)), tail=(78, 13, 8),
        ribbon_out=(142, 130, 120), tails=True),
    "violet": dict(
        outline=(28, 15, 51), bevel=((199, 155, 242), (90, 44, 156)), line=(230, 205, 255, 150),
        inner=(28, 15, 51), radius=20, pradius=11, gem=None,
        btn1=((127, 240, 221), (63, 211, 189), (37, 165, 146)), btn1_out=(28, 15, 51),
        btn2=((199, 155, 242), (128, 72, 200), (90, 44, 156)), btn2_out=(28, 15, 51),
        btn_radius=32, ribbon=((127, 240, 221), (63, 211, 189), (37, 165, 146)), tail=(31, 138, 122),
        ribbon_out=(28, 15, 51), tails=True),
    "dragon": dict(
        outline=(11, 11, 11), bevel=((93, 93, 93), (40, 40, 40)), line=(201, 163, 74, 255),
        inner=(11, 11, 11), radius=6, pradius=4, gem=((233, 200, 106), (138, 106, 36)),
        btn1=((179, 26, 14), (122, 13, 6), (86, 9, 4)), btn1_out=(201, 163, 74),
        btn2=((179, 26, 14), (122, 13, 6), (86, 9, 4)), btn2_out=(201, 163, 74),
        btn_radius=8, ribbon=((70, 70, 70), (42, 42, 42), (29, 29, 29)), tail=(20, 20, 20),
        ribbon_out=(201, 163, 74), tails=False),
    "classic": dict(
        outline=(0, 0, 0), bevel=((88, 84, 80), (34, 32, 30)), line=(138, 109, 59, 255),
        inner=(0, 0, 0), radius=3, pradius=2, gem=((176, 138, 74), (39, 36, 33)),
        btn1=((181, 27, 14), (126, 12, 5), (90, 7, 2)), btn1_out=(200, 162, 74),
        btn2=((181, 27, 14), (126, 12, 5), (90, 7, 2)), btn2_out=(200, 162, 74),
        btn_radius=4, ribbon=((44, 42, 39), (30, 28, 26), (25, 24, 22)), tail=(20, 20, 20),
        ribbon_out=(0, 0, 0), tails=False),
}

WIN = 32        # lado de la esquina de la ventana
WIN_T = 16      # grosor del borde de la ventana
PAN = 16        # lado de la esquina de un panel
PAN_T = 5       # grosor del borde de un panel


def corner_dist(x, y, R, size):
    """Distancia hacia dentro desde el borde exterior de un rectangulo redondeado (esquina arriba-izquierda)."""
    if x < R and y < R:
        return R - math.hypot(R - x, R - y)
    return min(x, y)


def ring_color(s, d, thick):
    """Color del borde de la ventana a la profundidad d (0 = exterior)."""
    if d < 0 or d >= thick:
        return None
    if d < 3:
        return s["outline"] + (255,)
    if d < 10:
        c = lerp(s["bevel"][0], s["bevel"][1], (d - 3) / 7.0)
        return tuple(int(v) for v in c) + (255,)
    if d < 11.5:
        lc = s["line"]
        base = s["bevel"][1]
        return tuple(int(v) for v in lerp(base, lc[:3], lc[3] / 255.0)) + (255,)
    if d < 13:
        return s["bevel"][1] + (255,)
    return s["inner"] + (255,)


def gem_at(s, x, y, cx, cy, r):
    """Gema en rombo centrada en (cx, cy)."""
    if not s["gem"]:
        return None
    m = abs(x - cx) + abs(y - cy)
    if m > r:
        return None
    if m > r - 1.2:
        return (0, 0, 0, 255)
    light, dark = s["gem"]
    t = clamp((x - cx + y - cy) / (2.0 * r) + 0.5)
    return tuple(int(v) for v in lerp(light, dark, t)) + (255,)


def win_corner(s):
    R = s["radius"]

    def fn(x, y):
        g = gem_at(s, x, y, 9, 9, 8)
        if g:
            return g
        return ring_color(s, corner_dist(x, y, R, WIN), WIN_T)
    return Img(WIN, WIN, fn)


def win_edge(s):
    return Img(8, WIN, lambda x, y: ring_color(s, y, WIN_T))


def pan_color(s, d):
    if d < 0 or d >= PAN_T:
        return None
    if d < 2.5:
        return s["outline"] + (255,)
    if d < 4:
        lc = s["line"]
        return (lc[0], lc[1], lc[2], int(lc[3] * 0.8))
    return None


def pan_corner(s):
    R = s["pradius"]

    def fn(x, y):
        g = gem_at(s, x, y, 5, 5, 4.5) if s["gem"] else None
        if g:
            return g
        return pan_color(s, corner_dist(x, y, R, PAN))
    return Img(PAN, PAN, fn)


def pan_edge(s):
    return Img(4, PAN, lambda x, y: pan_color(s, y))


def pan_mask():
    """Relleno de una esquina de panel (radio medio de los skins redondeados), blanco: se tine en el juego."""
    def fn(x, y):
        return (255, 255, 255, 255) if corner_dist(x, y, 11, PAN) >= 1.5 else None
    return Img(PAN, PAN, fn)


def btn_color(s, which, lit, x, y, w, h, cap):
    stops = s[which]
    out = s[which + "_out"]
    R = min(s["btn_radius"], h / 2.0)
    # distancia al borde de un rectangulo redondeado de alto h (el extremo izquierdo es la tapa)
    if cap and x < R:
        dy = 0
        if y < R:
            dy = R - y
        elif y > h - R:
            dy = y - (h - R)
        d = R - math.hypot(R - x, dy) if dy > 0 else min(x, y, h - y)
    else:
        d = min(y, h - y)
    if d < 0:
        return None
    if d < 4.5:
        return out + (255,)
    t = clamp((y - 4.5) / (h - 9.0))
    c = grad3(stops[0], stops[1], stops[2], t)
    if y < 4.5 + 5 and d >= 4.5:              # brillo arriba
        c = lerp(c, (255, 255, 255), 0.3)
    if lit:
        c = lerp(c, (255, 255, 255), 0.18)
    return tuple(int(v) for v in c) + (255,)


def btn_cap(s, which, lit):
    return Img(32, 64, lambda x, y: btn_color(s, which, lit, x, y, 32, 64, True))


def btn_mid(s, which, lit):
    return Img(4, 64, lambda x, y: btn_color(s, which, lit, x, y, 4, 64, False))


def ribbon(s):
    W, H = 256, 64
    body = (30, 4, 226, 52)        # x0, y0, x1, y1
    R = 6

    def rr_dist(x, y, x0, y0, x1, y1, r):
        cx = clamp(x, x0 + r, x1 - r)
        cy = clamp(y, y0 + r, y1 - r)
        if (x < x0 + r or x > x1 - r) and (y < y0 + r or y > y1 - r):
            return r - math.hypot(x - cx, y - cy)
        return min(x - x0, x1 - x, y - y0, y1 - y)

    def tail(x, y, left):
        # cola en forma de cinta con muesca, detras del cuerpo y mas abajo
        if left:
            x = W - x
        x0, x1, y0, y1 = 196, 254, 18, 60
        if not (x0 <= x <= x1 and y0 <= y <= y1):
            return None
        notch = x1 - (y1 - y0) / 2.0 * 0.45 + abs(y - (y0 + y1) / 2.0) * 0.45
        if x > notch:
            return None
        d = min(y - y0, y1 - y, notch - x, x - x0 + 8)
        if d < 4:
            return s["ribbon_out"] + (255,)
        return s["tail"] + (255,)

    def fn(x, y):
        d = rr_dist(x, y, *body, R)
        if d >= 0:
            if d < 4.5:
                return s["ribbon_out"] + (255,)
            t = clamp((y - body[1]) / float(body[3] - body[1]))
            c = grad3(s["ribbon"][0], s["ribbon"][1], s["ribbon"][2], t)
            if y < body[1] + 12:
                c = lerp(c, (255, 255, 255), 0.18)
            return tuple(int(v) for v in c) + (255,)
        if s["tails"]:
            return tail(x, y, x < W / 2)
        return None
    return Img(W, H, fn)


def rock():
    """Piedra oscura con motas (ruido de valor en varias octavas), en mosaico sin costuras."""
    N = 128
    rnd = random.Random(1337)

    def lattice(n):
        return [[rnd.random() for _ in range(n)] for _ in range(n)]

    octaves = [(lattice(4), 4, 0.5), (lattice(8), 8, 0.25), (lattice(32), 32, 0.15), (lattice(64), 64, 0.1)]

    def smooth(t):
        return t * t * (3 - 2 * t)

    def noise(x, y, grid, n):
        fx, fy = x / N * n, y / N * n
        ix, iy = int(fx) % n, int(fy) % n
        tx, ty = smooth(fx - int(fx)), smooth(fy - int(fy))
        a, b = grid[iy][ix], grid[iy][(ix + 1) % n]
        c, d = grid[(iy + 1) % n][ix], grid[(iy + 1) % n][(ix + 1) % n]
        return (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty

    rows = []
    for y in range(N):
        row = []
        for x in range(N):
            v = sum(noise(x, y, g, n) * w for g, n, w in octaves)
            v = clamp((v - 0.25) / 0.75)
            speck = noise(x, y, octaves[3][0], 64)
            base = 18 + v * 26 + (14 if speck > 0.86 else 0)
            row.append((int(base + 3), int(base + 2), int(base), 255))
        rows.append(row)

    class Rows:
        def pixels(self):
            return rows
    return Rows()


def badge():
    """Disco blanco con contorno negro (medallas del ranking; se tine en el juego)."""
    def fn(x, y):
        d = 15.0 - math.hypot(x - 16, y - 16)
        if d < 0:
            return None
        if d < 2.2:
            return (0, 0, 0, 255)
        shade = 255 if y < 16 else int(255 - (y - 16) * 2.5)
        return (shade, shade, shade, 255)
    return Img(32, 32, fn)


def icon(segments):
    """Trazos blancos de punta redonda con contorno negro, centrados en 32x32."""
    def fn(x, y):
        d = 99.0
        for x1, y1, x2, y2 in segments:
            dx, dy = x2 - x1, y2 - y1
            t = clamp(((x - x1) * dx + (y - y1) * dy) / (dx * dx + dy * dy))
            d = min(d, math.hypot(x - x1 - t * dx, y - y1 - t * dy))
        if d < 2.3:
            return (255, 255, 255, 255)
        return (0, 0, 0, 255) if d < 4.3 else None
    return Img(32, 32, fn)


def icon_close():
    return icon([(9, 9, 23, 23), (23, 9, 9, 23)])


def icon_fold():
    """Dos flechas hacia la derecha; el juego las voltea con la barra abierta."""
    return icon([s for x in (7.5, 17.5) for s in ((x, 8.5, x + 7, 16), (x + 7, 16, x, 23.5))])


def jobs():
    """[(nombre de archivo sin extension, funcion que devuelve algo con .pixels())]"""
    out = [("skin_pan_mask", pan_mask), ("skin_rock", rock), ("skin_badge", badge),
           ("skin_icon_close", icon_close), ("skin_icon_fold", icon_fold)]
    for sid, s in SKINS.items():
        p = "skin_" + sid + "_"
        out += [
            (p + "win_corner", lambda s=s: win_corner(s)),
            (p + "win_edge", lambda s=s: win_edge(s)),
            (p + "pan_corner", lambda s=s: pan_corner(s)),
            (p + "pan_edge", lambda s=s: pan_edge(s)),
            (p + "ribbon", lambda s=s: ribbon(s)),
        ]
        for which in ("btn1", "btn2"):
            for lit in (False, True):
                suffix = which + ("h" if lit else "")
                out += [
                    (p + suffix + "_cap", lambda s=s, w=which, l=lit: btn_cap(s, w, l)),
                    (p + suffix + "_mid", lambda s=s, w=which, l=lit: btn_mid(s, w, l)),
                ]
    return out
