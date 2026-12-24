"""Mockup: poses y efectos de la caida de Murky (no toca Assets/).

    python Images/mockups/fall-art.py    -> Images/mockups/fall/*.png
"""
import importlib.util
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
_s = importlib.util.spec_from_file_location("mp", os.path.join(ROOT, "scripts", "murky-profile.py"))
mp = importlib.util.module_from_spec(_s)
_s.loader.exec_module(mp)
ba = mp.ba
Canvas, Ellipse, Capsule, Poly, mix = ba.Canvas, ba.Ellipse, ba.Capsule, ba.Poly, ba.mix
INK = mp.INK


def dizzy(cv, cx, cy, rx, ry):
    """Ojo cercano en espiral (mareado), sobre el ojo de head_profile."""
    ex, ey, r = cx + rx * 0.38, cy - ry * 0.74, 9.6
    cv.fill(Ellipse(ex, ey, r * 0.86, r * 0.9), (255, 244, 170))
    q = []
    for i in range(34):
        a = i * 0.42
        d = 0.8 + i * 0.19
        q.append((ex + math.cos(a) * d, ey + math.sin(a) * d))
    for a, b in zip(q, q[1:]):
        cv.fill(Capsule(a[0], a[1], b[0], b[1], 0.95), INK)


def canvas():
    cv = Canvas(128, 128, 128, 128, ss=4)
    cv.transform(64 - 66 * 1.11, -10.2, 1.11)
    return cv


def posed(eye=True, **p):
    mp.POSES["_x"] = dict(p)
    cv = canvas()
    mp.murky_profile(cv, "_x")
    if eye:
        dizzy(cv, 68, 48 + p["bob"], 29, 21)
    cv.transform()
    return cv


def tumble1():
    return posed(bob=4, near_leg=((86, 100), (98, 106)), far_leg=((46, 104), (32, 106)),
                 near_arm=((94, 74), (112, 64)), far_arm=((48, 72), (26, 72)), arm_behind=True, open_=0.9)


def tumble2():
    return posed(bob=4, near_leg=((72, 108), (84, 112)), far_leg=((56, 106), (44, 113)),
                 near_arm=((96, 84), (112, 90)), far_arm=((46, 66), (30, 52)), arm_behind=True, open_=0.7)


def splat():
    """Aplastado boca abajo: cabeza achatada, brazos y piernas abiertos."""
    cv = canvas()
    col = lambda x, y: mix(mp.GREEN_D, mp.BLUE_L, max(0, min(1, (abs(x - 62) - 22) / 30.0)))
    cv.group(mp.hose((48, 104), (36, 99), (27, 109), 6, 5, col) + mp.foot(25, 111, -1, 8, col), INK, 2.2)
    cv.group(mp.hose((86, 106), (100, 100), (109, 110), 5, 4, col) + mp.paw(110, 111, 8, 5.4, col), INK, 2.2)
    cv.group([(Ellipse(48, 105, 25, 11), mp.grad(mp.GREEN_L, mp.GREEN_D, 94, 116))], INK, 2.4)
    mp.head_profile(cv, 70, 100, rx=34, ry=13.5)
    dizzy(cv, 70, 100, 34, 13.5)
    cv.group(mp.hose((62, 111), (70, 116), (82, 114.5), 4.2, 3.8, col) + mp.paw(84, 114.5, 0, 4.6, col), INK, 2.0)
    cv.transform()
    return cv


def push():
    """Se incorpora: agachado, con las manos en el suelo."""
    return posed(bob=17, near_leg=((82, 104), (74, 114)), far_leg=((44, 104), (50, 114)),
                 near_arm=((98, 100), (94, 112)), far_arm=((50, 100), (42, 111)))


def stand():
    """De pie y mareado, sujetandose."""
    return posed(bob=4, near_leg=((78, 105), (76, 114)), far_leg=((50, 105), (52, 114)),
                 near_arm=((88, 88), (96, 96)), far_arm=((52, 88), (46, 97)))


WATER, FOAM, DEEP = (96, 190, 250), (232, 248, 255), (28, 84, 168)


def crown(k):
    """Corona de agua, 3 cuadros: sube, se abre, cae."""
    cv = Canvas(192, 96, 192, 96, ss=4)
    h, w, thin = ((44, 46, 9), (70, 66, 7), (40, 84, 5))[k]
    n = 7
    items, drops = [], []
    for i in range(n):
        t = i / (n - 1) * 2 - 1                       # -1..1
        bx, tx = 96 + t * w * 0.62, 96 + t * w
        ty = 84 - h * (1 - 0.45 * abs(t)) * (1 if i % 2 == 0 else 0.68)
        for a, b in zip(*(lambda q: (q, q[1:]))(mp.bez((bx, 84), (bx + t * 4, ty + 14), (tx, ty), 10))):
            r = thin * (1 - 0.6 * (84 - a[1]) / (89 - ty))
            items.append((Capsule(a[0], a[1], b[0], b[1], r), lambda x, y: mix(FOAM, WATER, (y - 84 + h) / h)))
        drops.append((Ellipse(tx, ty, 4.6, 5), FOAM))
        if k:
            drops.append((Ellipse(tx + t * 8, ty - 11, 2.8, 3.2), WATER))
    items.append((Ellipse(96, 84, w * 0.8, 6), WATER))
    cv.group(items + drops, DEEP, 2.2)
    cv.fill(Ellipse(96, 83, w * 0.62, 2.6), FOAM)
    return cv


def drop():
    cv = Canvas(32, 32, 32, 32, ss=4)
    cv.group([(Ellipse(16, 18, 8, 8), WATER), (Poly([(9, 14), (16, 3), (23, 14)]), WATER)], DEEP, 2)
    cv.fill(Ellipse(13, 17, 2.4, 3.2), FOAM)
    return cv


def puff():
    """Nube de polvo blanca: el juego la tine con el color del suelo."""
    cv = Canvas(64, 64, 64, 64, ss=4)
    c = lambda x, y: mix((255, 255, 255), (196, 196, 196), (y - 12) / 40.0)
    cv.group([(Ellipse(20, 38, 13, 12), c), (Ellipse(34, 28, 16, 16), c), (Ellipse(46, 39, 12, 11), c),
              (Ellipse(33, 42, 18, 10), c)], (120, 120, 120), 2)
    return cv


def clod():
    cv = Canvas(32, 32, 32, 32, ss=4)
    cv.group([(Poly([(7, 18), (11, 8), (20, 7), (26, 15), (22, 25), (12, 25)]), (235, 235, 235))], (90, 90, 90), 2)
    return cv


def star():
    cv = Canvas(48, 48, 48, 48, ss=4)
    p = [(24 + math.sin(i * math.pi / 5) * (19 if i % 2 == 0 else 8.5),
          25 - math.cos(i * math.pi / 5) * (19 if i % 2 == 0 else 8.5)) for i in range(10)]
    cv.group([(Poly(p), lambda x, y: mix((255, 244, 140), (255, 178, 40), (y - 8) / 34.0))], (120, 62, 10), 2)
    return cv


_s2 = importlib.util.spec_from_file_location("story", os.path.join(ROOT, "scripts", "story.py"))
st = importlib.util.module_from_spec(_s2)
_s2.loader.exec_module(st)
_pts = st.pts
WINGS = {"up": "M40 66 Q26 64 14 48 Q4 32 0 10 L12 18 L14 6 L25 17 L30 8 Q44 30 46 54 Z",
         "down": "M44 50 Q28 46 14 58 Q4 72 2 96 L13 88 L17 99 L26 88 L33 95 Q48 78 47 58 Z"}


def pepe_fly(wing):
    """Pepe volando con los ojos abiertos: el ala plegada se cambia por la abierta."""
    st.pts = lambda d, *a, **k: _pts(WINGS[wing] if d.startswith("M20 48 Q36") else d, *a, **k)
    try:
        return st.pepe()
    finally:
        st.pts = _pts


def hang():
    """Colgado de las patas de Pepe: brazos arriba, piernas sueltas."""
    return posed(eye=False, bob=4, near_leg=((76, 106), (72, 114)), far_leg=((56, 106), (52, 114)),
                 near_arm=((98, 50), (76, 20)), far_arm=((36, 50), (55, 20)), arm_behind=True, open_=0.35,
                 look=(0.2, -1.0))


ART = {"pepe_up": lambda: pepe_fly("up"), "pepe_down": lambda: pepe_fly("down"), "hang": hang,
       "tumble1": tumble1, "tumble2": tumble2, "splat": splat, "push": push, "stand": stand,
       "crown1": lambda: crown(0), "crown2": lambda: crown(1), "crown3": lambda: crown(2),
       "drop": drop, "puff": puff, "clod": clod, "star": star}

if __name__ == "__main__":
    out = os.path.join(HERE, "fall")
    os.makedirs(out, exist_ok=True)
    rows = {}
    for n, f in ART.items():
        rows[n] = f().pixels()
        ba.write_png(os.path.join(out, n + ".png"), rows[n])
    # hoja de contacto, solo para revisar
    sheet = [[(40, 58, 92, 255)] * (5 * 132 + 192) for _ in range(300)]
    for i, n in enumerate(("tumble1", "tumble2", "splat", "push", "stand")):
        mp.blit(sheet, rows[n], i * 132, 4)
    for i, n in enumerate(("crown1", "crown2", "crown3")):
        mp.blit(sheet, rows[n], i * 196, 140)
    for i, n in enumerate(("puff", "star")):
        mp.blit(sheet, rows[n], 600 + i * 64, 150)
    for i, n in enumerate(("pepe_up", "pepe_down", "hang")):
        mp.blit(sheet, rows[n], 380 + i * 130, 160 if n != "hang" else 4)
    import sys
    if len(sys.argv) > 1:
        ba.write_png(sys.argv[1], sheet)
