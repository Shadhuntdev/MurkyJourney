"""MurkyJourney - el salto de Murky y la caida al perder (arte original).

  murky_crouch, murky_leap      128x128  se encoge sobre el objetivo / sale estirado
  murky_tuck                    128x128  hecho una bola: la voltereta

  murky_tumble1, murky_tumble2  128x128  girando sin control
  murky_splat, murky_push, murky_dizzy   aplastado / se incorpora / de pie, mareado
  murky_hang                    128x128  colgado de las patas de Pepe
  puff, clod, star              nube y terron (el juego los tine con el color del suelo), estrella

Las poses de Murky van reducidas a PAD en el lienzo para que las esquinas no se
corten al girarlas; UI/GameRenderer.lua las dibuja 1/PAD mas grandes.
Lo carga scripts/build-assets.py (no se ejecuta solo).
"""
import importlib.util
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_spec = importlib.util.spec_from_file_location("murky_profile", os.path.join(ROOT, "scripts", "murky-profile.py"))
mp = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(mp)
ba = mp.ba
Canvas, Ellipse, Capsule, Poly, mix = ba.Canvas, ba.Ellipse, ba.Capsule, ba.Poly, ba.mix
INK = mp.INK
PAD = 0.72

POSES = {
    "tumble1": dict(bob=4, near_leg=((86, 100), (98, 106)), far_leg=((46, 104), (32, 106)),
                    near_arm=((94, 74), (112, 64)), far_arm=((48, 72), (26, 72)), arm_behind=True, open_=0.9),
    "tumble2": dict(bob=4, near_leg=((72, 108), (84, 112)), far_leg=((56, 106), (44, 113)),
                    near_arm=((96, 84), (112, 90)), far_arm=((46, 66), (30, 52)), arm_behind=True, open_=0.7),
    "push": dict(bob=17, near_leg=((82, 104), (74, 114)), far_leg=((44, 104), (50, 114)),
                 near_arm=((98, 100), (94, 112)), far_arm=((50, 100), (42, 111))),
    "dizzy": dict(bob=4, near_leg=((78, 105), (76, 114)), far_leg=((50, 105), (52, 114)),
                  near_arm=((88, 88), (96, 96)), far_arm=((52, 88), (46, 97))),
    "hang": dict(bob=4, near_leg=((76, 106), (72, 114)), far_leg=((56, 106), (52, 114)),
                 near_arm=((98, 50), (76, 20)), far_arm=((36, 50), (55, 20)), arm_behind=True, open_=0.35,
                 look=(0.2, -1.0)),
    "crouch": dict(bob=16, near_leg=((86, 104), (76, 114)), far_leg=((44, 104), (52, 114)),
                   near_arm=((58, 98), (42, 98)), far_arm=((50, 92), (36, 88)), look=(0.5, -0.9)),
    "leap": dict(bob=-2, near_leg=((66, 106), (56, 117)), far_leg=((54, 104), (42, 113)),
                 near_arm=((94, 66), (106, 46)), far_arm=((52, 56), (42, 36)), arm_behind=True,
                 open_=0.5, look=(0.6, -0.8)),
    "tuck": dict(bob=12, near_leg=((94, 94), (88, 107)), far_leg=((84, 92), (78, 106)),
                 near_arm=((84, 98), (96, 96)), far_arm=((60, 96), (74, 100)), look=(0.8, 0.2)),
}
DIZZY = ("tumble1", "tumble2", "push", "dizzy")


def spiral_eye(cv, cx, cy, rx, ry):
    """Ojo cercano en espiral, sobre el de head_profile."""
    ex, ey, r = cx + rx * 0.38, cy - ry * 0.74, 9.6
    cv.fill(Ellipse(ex, ey, r * 0.86, r * 0.9), (255, 244, 170))
    q = [(ex + math.cos(i * 0.42) * (0.8 + i * 0.19), ey + math.sin(i * 0.42) * (0.8 + i * 0.19)) for i in range(34)]
    for a, b in zip(q, q[1:]):
        cv.fill(Capsule(a[0], a[1], b[0], b[1], 0.95), INK)


def canvas():
    """El encuadre de mp.sprite, reducido a PAD desde el centro."""
    cv = Canvas(128, 128, 128, 128, ss=4)
    cv.transform(64 - PAD * 66 * 1.11, 64 - PAD * 74.2, PAD * 1.11)
    return cv


def pose(name):
    mp.POSES[name] = POSES[name]
    cv = canvas()
    mp.murky_profile(cv, name)
    if name in DIZZY:
        spiral_eye(cv, 68, 48 + POSES[name]["bob"], 29, 21)
    cv.transform()
    return cv


def splat():
    """Aplastado boca abajo: cabeza achatada, brazos y piernas abiertos."""
    cv = canvas()
    col = lambda x, y: mix(mp.GREEN_D, mp.BLUE_L, ba.clamp((abs(x - 62) - 22) / 30.0))
    cv.group(mp.hose((48, 104), (36, 99), (27, 109), 6, 5, col) + mp.foot(25, 111, -1, 8, col), INK, 2.2)
    cv.group(mp.hose((86, 106), (100, 100), (109, 110), 5, 4, col) + mp.paw(110, 111, 8, 5.4, col), INK, 2.2)
    cv.group([(Ellipse(48, 105, 25, 11), mp.grad(mp.GREEN_L, mp.GREEN_D, 94, 116))], INK, 2.4)
    mp.head_profile(cv, 70, 100, rx=34, ry=13.5)
    spiral_eye(cv, 70, 100, 34, 13.5)
    cv.group(mp.hose((62, 111), (70, 116), (82, 114.5), 4.2, 3.8, col) + mp.paw(84, 114.5, 0, 4.6, col), INK, 2.0)
    cv.transform()
    return cv


def puff():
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
    cv = Canvas(64, 64, 48, 48, ss=4)
    p = [(24 + math.sin(i * math.pi / 5) * (19 if i % 2 == 0 else 8.5),
          25 - math.cos(i * math.pi / 5) * (19 if i % 2 == 0 else 8.5)) for i in range(10)]
    cv.group([(Poly(p), lambda x, y: mix((255, 244, 140), (255, 178, 40), (y - 8) / 34.0))], (120, 62, 10), 2)
    return cv


def jobs():
    return [("murky_" + n, lambda n=n: pose(n)) for n in POSES] + [
        ("murky_splat", splat), ("puff", puff), ("clod", clod), ("star", star)]
