"""Tres propuestas de estilo cartoon para Murky (diseños originales).

Genera Images/murky_concepts/: un PNG grande por propuesta, uno a tamaño de
juego y una página HTML para compararlas. No toca Assets/.

    python scripts/murky-concepts.py
"""
import base64
import importlib.util
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_spec = importlib.util.spec_from_file_location("ba", os.path.join(ROOT, "scripts", "build-assets.py"))
ba = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(ba)
Canvas, Ellipse, Capsule, Poly, Clip, mix = ba.Canvas, ba.Ellipse, ba.Capsule, ba.Poly, ba.Clip, ba.mix

OUT = os.path.join(ROOT, "Images", "murky_concepts")


# ---------------------------------------------------------------------------
# Ayudas: curvas, extremidades de goma, puas, manos y aletas
# ---------------------------------------------------------------------------

def bez(p0, c, p1, n=10):
    pts = []
    for i in range(n + 1):
        t = i / float(n)
        u = 1 - t
        pts.append((u * u * p0[0] + 2 * u * t * c[0] + t * t * p1[0],
                    u * u * p0[1] + 2 * u * t * c[1] + t * t * p1[1]))
    return pts


def hose(p0, c, p1, r0, r1, col):
    """Extremidad de goma: curva con grosor que va de r0 a r1."""
    pts = bez(p0, c, p1, 12)
    items = []
    for i in range(len(pts) - 1):
        r = r0 + (r1 - r0) * i / float(len(pts) - 1)
        items.append((Capsule(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], r), col))
    return items


def spike(p0, c, tip, w, col):
    """Pua afilada y curva: base de ancho w en p0, punta en tip."""
    pts = bez(p0, c, tip, 12)
    left, right = [], []
    for i, (x, y) in enumerate(pts):
        j = min(i + 1, len(pts) - 1)
        k = max(i - 1, 0)
        dx, dy = pts[j][0] - pts[k][0], pts[j][1] - pts[k][1]
        l = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / l, dx / l
        hw = w * 0.5 * (1 - i / float(len(pts) - 1)) ** 0.9
        left.append((x + nx * hw, y + ny * hw))
        right.append((x - nx * hw, y - ny * hw))
    return (Poly(left + right[::-1]), col)


def hand(cx, cy, ang, size, col, fist=False):
    """Mano de 3 dedos (o puno) orientada segun ang (grados, 0 = derecha)."""
    if fist:
        return [(Ellipse(cx, cy, size * 1.05, size * 0.95, math.radians(ang)), col)]
    items = [(Ellipse(cx, cy, size * 0.8, size * 0.7), col)]
    for spread in (-38, 0, 38):
        a = math.radians(ang + spread)
        ex, ey = cx + math.cos(a) * size * 1.6, cy + math.sin(a) * size * 1.6
        items.append((Capsule(cx, cy, ex, ey, size * 0.36), col))
    return items


def flipper(hx, hy, ang, length, col):
    """Pie de aleta: abanico con tres dedos palmeados."""
    a = math.radians(ang)
    pts = [(hx, hy)]
    for spread in (-30, -10, 10, 30):
        b = a + math.radians(spread)
        pts.append((hx + math.cos(b) * length, hy + math.sin(b) * length))
    return [(Poly(pts), col), (Ellipse(hx, hy, length * 0.32, length * 0.26), col)]


def eye(cv, x, y, rx, ry, px, py, pr, out, iris=None, ow=2.2):
    cv.group([(Ellipse(x, y, rx, ry), (255, 255, 255))], out, ow)
    if iris:
        cv.fill(Ellipse(x + px, y + py, pr * 1.55, pr * 1.6), iris)
    cv.fill(Ellipse(x + px, y + py, pr, pr * 1.1), (16, 18, 30))
    cv.fill(Ellipse(x + px - pr * 0.4, y + py - pr * 0.55, pr * 0.38, pr * 0.38), (255, 255, 255))


# ---------------------------------------------------------------------------
# Rasgos de Murky (de las referencias): cabeza ancha de rana, ojos saltones
# arriba con iris amarillo y borde naranja, boca ancha de labios naranjas con
# dos dientes de conejo, aletas naranjas en la cabeza y aletas laterales con
# membrana azul, piel verde que pasa a azul en manos y pies, panza crema,
# brazos largos y pies grandes palmeados.
# ---------------------------------------------------------------------------

INK = (16, 34, 30)
GREEN_L, GREEN_D = (150, 230, 96), (30, 134, 76)
BLUE_L, BLUE_D = (110, 190, 255), (34, 92, 206)
FIN_L, FIN_D = (255, 222, 70), (240, 118, 28)
BELLY_L, BELLY_D = (246, 242, 210), (206, 206, 160)


def grad(c0, c1, y0, y1):
    return lambda x, y: mix(c0, c1, (y - y0) / float(y1 - y0))


def limb_col(y0, y1):
    """Verde arriba, azul en la punta (como las manos y pies de Murky)."""
    return grad(GREEN_D, BLUE_L, y0, y1)


def paw(cx, cy, ang, s, col, toes=3):
    """Mano o pie: palma redonda y dedos gordos con yemas."""
    a = math.radians(ang)
    items = [(Ellipse(cx, cy, s * 0.85, s * 0.62, a), col)]
    for k in range(toes):
        spread = (k - (toes - 1) / 2.0) * 30
        b = a + math.radians(spread)
        ex, ey = cx + math.cos(b) * s * 1.25, cy + math.sin(b) * s * 1.25
        items.append((Capsule(cx, cy, ex, ey, s * 0.27), col))
        items.append((Ellipse(ex, ey, s * 0.36, s * 0.36), col))
    return items


def foot(cx, cy, facing, s, col):
    """Pie grande palmeado apoyado en el suelo (facing 1 = derecha)."""
    pts = [(cx - s * 0.6 * facing, cy - s * 0.5)]
    tips = []
    for k, dy in enumerate((-0.15, 0.2, 0.5)):
        tips.append((cx + s * (1.25 + 0.1 * k) * facing, cy + s * dy))
    pts += tips + [(cx - s * 0.7 * facing, cy + s * 0.5)]
    items = [(Poly(pts), col), (Ellipse(cx, cy, s * 0.8, s * 0.55), col)]
    for tx, ty in tips:
        items.append((Ellipse(tx, ty, s * 0.3, s * 0.27), col))
    return items


def murky_head(cv, cx, cy, rx, ry, open_=0.3, eye_s=1.0, look=(1.2, 0.6)):
    """Cabeza simplificada: silueta, dos aletas, boca de una linea, dos dientes y ojos limpios."""
    skin = lambda x, y: mix(GREEN_L, GREEN_D, ((x - cx + rx) * 0.35 + (y - cy + ry)) / (ry * 2.6))
    fin = grad(FIN_L, FIN_D, cy - ry - 14, cy - ry + 10)
    lobes = [(Ellipse(cx - 4, cy - ry - 3, 4.6, 9.5, -0.35), fin),
             (Ellipse(cx + 5, cy - ry - 2, 3.8, 7.5, 0.15), fin)]
    bx = cx - rx * 0.82
    side = Poly([(bx + 6, cy - 9), (bx - 18, cy - 20), (bx - 14, cy - 2), (bx - 20, cy + 6), (bx + 6, cy + 8)])
    cv.group(lobes + [(side, lambda x, y: mix(FIN_L, FIN_D, (bx + 6 - x) / 26.0))], INK, 2.0)
    head = Ellipse(cx, cy, rx, ry)
    snout = Ellipse(cx + rx * 0.32, cy + ry * 0.18, rx * 0.72, ry * 0.82)
    cv.group([(head, skin), (snout, skin)], INK, 2.4)
    # boca: una sola curva
    p0 = (cx - rx * 0.22, cy + ry * 0.26)
    c = (cx + rx * 0.38, cy + ry * 0.62)
    p1 = (cx + rx * 0.98, cy + ry * 0.06)
    top = bez(p0, c, p1, 14)
    if open_ > 0.5:
        d = ry * 0.95 * open_
        bot = bez((p0[0] + 3, p0[1] + 1), (c[0], c[1] + d * 2.0), (p1[0] - 2, p1[1] + 1), 14)
        cv.group([(Poly(top + bot[::-1]), (96, 22, 38))], INK, 1.6)
    lip = [(Capsule(top[i][0], top[i][1], top[i + 1][0], top[i + 1][1], 1.9), FIN_D) for i in range(len(top) - 1)]
    cv.group(lip, INK, 1.3)
    # dos dientes de conejo
    tx, ty = top[8]
    cv.group([(Poly([(tx - 4, ty + 1.2), (tx + 4, ty + 0.6), (tx + 3.8, ty + 6.4), (tx - 3.8, ty + 6.8)]), (255, 252, 236))], INK, 1.2)
    cv.fill(Capsule(tx, ty + 1.5, tx, ty + 6.3, 0.45), INK)
    # ojos: borde naranja fino, iris amarillo, pupila y un brillo
    for ex, ey, r in ((cx - rx * 0.22, cy - ry * 0.78, 7.5 * eye_s), (cx + rx * 0.45, cy - ry * 0.72, 9.8 * eye_s)):
        cv.group([(Ellipse(ex, ey, r, r * 1.04), FIN_D)], INK, 2.0)
        cv.fill(Ellipse(ex, ey, r * 0.84, r * 0.88), (255, 232, 96))
        px, py = ex + look[0] * r * 0.18, ey + look[1] * r * 0.15
        cv.fill(Ellipse(px, py, r * 0.42, r * 0.5), (14, 16, 24))
        cv.fill(Ellipse(px - r * 0.16, py - r * 0.2, r * 0.15, r * 0.15), (255, 255, 255))


# A. Clasico: la postura de la referencia, agazapado con brazos largos al suelo
def concept_a(cv):
    lc = limb_col(84, 116)
    back = []
    back += hose((52, 92), (40, 100), (44, 112), 6.5, 5, lc) + foot(42, 116, -1, 11.2, lc)
    back += hose((48, 72), (32, 90), (36, 106), 5, 4, lc) + paw(36, 110, 100, 5.4, lc)
    cv.group(back, INK, 2.2)
    torso = Ellipse(64, 84, 19, 18)
    body = grad(GREEN_L, GREEN_D, 64, 104)
    front = [(torso, body)] + hose((72, 94), (86, 100), (82, 112), 7, 5.4, lc) + foot(84, 116, 1, 12.5, lc)
    cv.group(front, INK, 2.4)
    cv.fill(Clip(Ellipse(68, 88, 12, 13), torso), grad(BELLY_L, BELLY_D, 76, 100))
    murky_head(cv, 66, 48, 30, 21, open_=0.35)
    arm = hose((80, 72), (98, 84), (94, 104), 5.4, 4.4, lc) + paw(94, 109, 85, 5.8, lc)
    cv.group(arm, INK, 2.2)


# B. Bebe chibi: cabeza enorme, cuerpo pequeno, saluda
def concept_b(cv):
    lc = limb_col(92, 118)
    back = hose((56, 104), (50, 110), (50, 114), 6, 5.4, lc) + foot(48, 117, -1, 10.6, lc)
    back += hose((52, 92), (38, 98), (36, 108), 4.6, 4, lc) + paw(36, 111, 100, 5, lc)
    cv.group(back, INK, 2.2)
    torso = Ellipse(64, 98, 15, 14)
    front = [(torso, grad(GREEN_L, GREEN_D, 86, 112))] + hose((70, 106), (76, 112), (78, 114), 6.4, 5.8, lc)
    front += foot(80, 117, 1, 11.2, lc)
    cv.group(front, INK, 2.4)
    cv.fill(Clip(Ellipse(67, 102, 10, 10), torso), grad(BELLY_L, BELLY_D, 94, 112))
    murky_head(cv, 64, 56, 36, 27, open_=0.25, eye_s=1.3, look=(1.4, 0.8))
    arm = hose((74, 92), (92, 96), (100, 82), 4.8, 4.2, limb_col(84, 70)) + paw(101, 77, -75, 5.2, BLUE_L)
    cv.group(arm, INK, 2.2)


# C. Cartoon en accion: corriendo y gritando, extremidades elasticas
def concept_c(cv):
    lc = limb_col(80, 118)
    back = hose((54, 90), (36, 96), (24, 104), 6, 5, lc) + foot(20, 106, -1, 10.6, lc)
    back += hose((52, 70), (34, 72), (26, 60), 4.6, 4, limb_col(70, 56)) + paw(24, 55, -120, 5, BLUE_L)
    cv.group(back, INK, 2.2)
    torso = Ellipse(64, 80, 15, 19, 0.35)
    front = [(torso, grad(GREEN_L, GREEN_D, 62, 100))]
    front += hose((68, 94), (84, 100), (82, 114), 6.4, 5.2, lc) + foot(86, 117, 1, 11.9, lc)
    cv.group(front, INK, 2.4)
    cv.fill(Clip(Ellipse(69, 84, 9, 13, 0.35), torso), grad(BELLY_L, BELLY_D, 70, 98))
    murky_head(cv, 72, 44, 29, 20, open_=0.9, look=(1.6, 0.2))
    arm = hose((76, 68), (98, 70), (106, 48), 5, 4.2, limb_col(70, 46)) + paw(107, 43, -80, 5.6, BLUE_L, toes=3)
    cv.group(arm, INK, 2.2)


CONCEPTS = [
    ("A", "Clásico", "La postura de la referencia: agazapado, brazos largos hasta el suelo, pies grandes "
     "palmeados. Cabeza ancha de rana, ojos saltones, labios naranjas y dientes de conejo.", concept_a),
    ("B", "Bebé chibi", "Los mismos rasgos en versión bebé: cabeza enorme, ojos más grandes, cuerpo pequeño "
     "y patitas cortas. Saluda con la mano. Es la que más se lee a tamaño de juego.", concept_b),
    ("C", "Cartoon en acción", "Más caricatura, como el boceto: corriendo con el brazo en alto y la boca "
     "abierta gritando, brazos y piernas elásticos.", concept_c),
]


def render(fn, size):
    cv = Canvas(size, size, 128, 128, ss=4 if size <= 128 else 3)
    cv.transform(64 * 0.08, 64 * 0.08 + 5, 0.92)        # margen para que nada se corte
    fn(cv)
    return cv.pixels()


def main():
    os.makedirs(OUT, exist_ok=True)
    cards = []
    for key, name, desc, fn in CONCEPTS:
        big = os.path.join(OUT, "murky_%s.png" % key)
        small = os.path.join(OUT, "murky_%s_game.png" % key)
        ba.write_png(big, render(fn, 384))
        ba.write_png(small, render(fn, 39))
        b64 = lambda p: base64.b64encode(open(p, "rb").read()).decode()
        cards.append((key, name, desc, b64(big), b64(small)))
        print("  ", big)
    html = ['<!DOCTYPE html><html lang="es"><head><meta charset="utf-8"><title>Murky - propuestas</title><style>',
            "body{margin:0;background:#0d1530;color:#dfe8ff;font-family:Segoe UI,Arial,sans-serif}",
            "h1{font-size:20px;margin:18px 24px 6px}p.lead{margin:0 24px 16px;color:#9fb2dd;font-size:14px}",
            ".row{display:flex;gap:18px;margin:0 24px 24px;flex-wrap:wrap}",
            ".card{width:300px;background:linear-gradient(#0b1230,#1f3a78);border:1px solid #3a5ba0;border-radius:10px;padding:14px}",
            ".card h2{margin:0 0 4px;font-size:17px}.card p{font-size:13px;color:#b9c9f0;line-height:1.4}",
            ".big{width:280px;height:280px;display:block;margin:4px auto 8px}",
            ".game{position:relative;height:86px;border-radius:6px;overflow:hidden;background:linear-gradient(#152a5a,#2c4f94)}",
            ".game img{position:absolute;width:39px;height:39px;left:50px;bottom:16px}",
            ".game img.flip{left:200px;transform:scaleX(-1)}",
            ".snow{position:absolute;left:0;right:0;bottom:0;height:18px;background:linear-gradient(#e8f0ff,#b9cbef)}",
            ".lbl{font-size:12px;color:#9fb2dd;margin:8px 0 4px}</style></head><body>",
            "<h1>Murky: tres propuestas cartoon</h1>",
            '<p class="lead">Dibujos originales con los rasgos de Murky en tres estilos. Abajo de cada una, a tamaño real en el juego (39 px), '
            "mirando a cada lado.</p><div class=\"row\">"]
    for key, name, desc, big, small in cards:
        html.append('<div class="card"><h2>%s. %s</h2><img class="big" src="data:image/png;base64,%s"><p>%s</p>'
                    '<div class="lbl">En el juego</div><div class="game"><img src="data:image/png;base64,%s">'
                    '<img class="flip" src="data:image/png;base64,%s"><div class="snow"></div></div></div>'
                    % (key, name, big, desc, small, small))
    html.append("</div></body></html>")
    path = os.path.join(OUT, "murky_concepts.html")
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("".join(html))
    print("   ->", path)


if __name__ == "__main__":
    main()
