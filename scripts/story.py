"""MurkyJourney - personajes y objetos del modo historia (arte original).

  pepe, pepe_happy  128x128  Pepe, el pajarito amigo de Murky (posado / libre)
  pepe_up, pepe_down 128x128 Pepe volando, ala arriba / abajo (reducido a PAD, ver scripts/fall.py)
  pepe_cage         128x128  la jaula con Pepe: la meta del ultimo capitulo
  feather            64x64   la pluma de Pepe: la meta de los demas capitulos
  pearl              64x64   la perla que se gana al juntar puntos

Lo carga scripts/build-assets.py (no se ejecuta solo).
"""
import importlib.util
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_spec = importlib.util.spec_from_file_location("zones", os.path.join(ROOT, "scripts", "zones.py"))
zones = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(zones)
ba, pts = zones.ba, zones.pts
Canvas, Ellipse, Capsule, Poly, mix = ba.Canvas, ba.Ellipse, ba.Capsule, ba.Poly, ba.mix

INK = (52, 22, 14)


def draw_pepe(cv, x=0.0, y=0.0, k=1.0, happy=False, sad=False, wing=None):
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
    folded = "M20 48 Q36 42 43 56 Q42 74 22 82 L25 75 L15 76 L19 68 L12 66 Q12 54 20 48 Z"
    if wing is None:
        wing = folded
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


WINGS = {"up": "M40 66 Q26 64 14 48 Q4 32 0 10 L12 18 L14 6 L25 17 L30 8 Q44 30 46 54 Z",
         "down": "M44 50 Q28 46 14 58 Q4 72 2 96 L13 88 L17 99 L26 88 L33 95 Q48 78 47 58 Z"}


def pepe_fly(wing, pad=0.72):
    """Volando; con margen, para que las esquinas no se corten al girarlo."""
    cv = Canvas(128, 128, 100, 100, ss=4)
    draw_pepe(cv, 50 - 44 * pad, 50 - 47 * pad, 0.95 * pad, wing=WINGS[wing])
    return cv


def cage():
    """Jaula colgante con Pepe: es el ultimo objetivo de la guarida."""
    cv = Canvas(128, 128, 100, 100, ss=4)
    ink, iron, gold = (30, 18, 20), (112, 98, 100), (236, 176, 66)
    cv.fill(Ellipse(50, 56, 33, 36), (40, 20, 26), alpha=0.55)
    draw_pepe(cv, 21, 26, 0.62, sad=True)
    bars = [(x, x * 0.39) for x in (-31, -20.7, -10.3, 0, 10.3, 20.7, 31)]   # pasan entre los ojos
    for w, col in ((1.5, ink), (0.8, iron)):
        for bx, tx in bars:
            cv.fill(Capsule(50 + bx, 84, 50 + bx, 48, w), col)
            for (ax, ay), (cx, cy) in zip(*(lambda q: (q, q[1:]))(pts("M%.1f 48 Q%.1f 24 %.1f 17" % (50 + bx, 50 + bx, 50 + tx)))):
                cv.fill(Capsule(ax, ay, cx, cy, w), col)
    for x0, y0, x1, y1, r in ((16, 86, 84, 86, 4.2), (20, 38, 80, 38, 2.0), (38, 16, 62, 16, 3.2)):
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


def pearl():
    """La perla de la puntuacion: se ve a 10-26 px, asi que contorno grueso y un solo brillo."""
    cv = Canvas(64, 64, 100, 100, ss=4)
    ball = Ellipse(50, 50, 40, 40)
    cv.fill(ball, (44, 36, 84), expand=7)
    cv.fill(ball, lambda x, y: mix((255, 250, 252), (150, 138, 214), min(1.0, math.hypot(x - 36, y - 32) / 66.0)))
    cv.fill(Ellipse(62, 68, 20, 13, -40), (255, 190, 222), alpha=0.45)      # reflejo rosado
    cv.fill(Ellipse(36, 32, 13, 9, -40), (255, 255, 255))
    return cv


def jobs():
    return [("pepe", pepe), ("pepe_happy", lambda: pepe(True)), ("pepe_cage", cage),
            ("pepe_up", lambda: pepe_fly("up")), ("pepe_down", lambda: pepe_fly("down")), ("feather", feather), ("pearl", pearl)]
