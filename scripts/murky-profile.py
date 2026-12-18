"""Propuesta de Murky de perfil (mirando a la derecha), como se ve en el juego.

Genera Images/murky_concepts/murky_profile.png: las poses en grande y una
franja a tamaño real (39 px) sobre el cielo y la nieve. No toca Assets/.

    python scripts/murky-profile.py
"""
import importlib.util
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def _load(name, file):
    spec = importlib.util.spec_from_file_location(name, os.path.join(ROOT, "scripts", file))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


mc = _load("mc", "murky-concepts.py")
ba = mc.ba
Canvas, Ellipse, Capsule, Poly, Clip, mix = ba.Canvas, ba.Ellipse, ba.Capsule, ba.Poly, ba.Clip, ba.mix
INK, GREEN_L, GREEN_D, BLUE_L = mc.INK, mc.GREEN_L, mc.GREEN_D, mc.BLUE_L
FIN_L, FIN_D, BELLY_L, BELLY_D = mc.FIN_L, mc.FIN_D, mc.BELLY_L, mc.BELLY_D
grad, limb_col, hose, paw, foot, bez = mc.grad, mc.limb_col, mc.hose, mc.paw, mc.foot, mc.bez


def head_profile(cv, cx, cy, rx=29, ry=21, open_=0.0, look=(1.0, 0.3), blink=False):
    skin = lambda x, y: mix(GREEN_L, GREEN_D, ((x - cx + rx) * 0.3 + (y - cy + ry)) / (ry * 2.6))
    fin = grad(FIN_L, FIN_D, cy - ry - 14, cy - ry + 10)
    # aletas: dos lobulos arriba (inclinados hacia atras) y la aleta de la nuca
    lobes = [(Ellipse(cx - 8, cy - ry - 2, 4.6, 9.5, -0.6), fin),
             (Ellipse(cx + 1, cy - ry - 4, 3.8, 8, -0.25), fin)]
    bx = cx - rx * 0.75
    side = Poly([(bx + 6, cy - 9), (bx - 18, cy - 19), (bx - 13, cy - 1), (bx - 19, cy + 8), (bx + 6, cy + 8)])
    # ojo lejano: asoma detras de la cabeza
    far_eye = Ellipse(cx + rx * 0.02, cy - ry * 0.86, 6.2, 6.6)
    cv.group(lobes + [(side, lambda x, y: mix(FIN_L, FIN_D, (bx + 6 - x) / 26.0)), (far_eye, FIN_D)], INK, 2.0)
    cv.fill(Ellipse(cx + rx * 0.02 + 1, cy - ry * 0.86, 5, 5.4), GREEN_L if blink else (255, 232, 96))
    # cabeza ancha de rana con el hocico hacia delante
    head = Ellipse(cx, cy, rx, ry)
    snout = Ellipse(cx + rx * 0.42, cy + ry * 0.22, rx * 0.68, ry * 0.72)
    items = [(head, skin), (snout, skin)]
    p0 = (cx - rx * 0.05, cy + ry * 0.38)
    c = (cx + rx * 0.55, cy + ry * 0.72)
    p1 = (cx + rx * 1.08, cy + ry * 0.28)
    top = bez(p0, c, p1, 14)
    bot = None
    if open_ > 0:
        d = ry * open_
        bot = bez((p0[0] + 2, p0[1]), (c[0] - 2, c[1] + d * 1.8), (p1[0] - 3, p1[1] + d * 0.7), 14)
        items.append((Poly(top + bot[::-1]), skin))          # la mandibula baja amplia la silueta
    cv.group(items, INK, 2.4)
    if bot:
        cv.group([(Poly(top + bot[::-1]), (96, 22, 38))], INK, 1.4)
    lip = [(Capsule(top[i][0], top[i][1], top[i + 1][0], top[i + 1][1], 1.9), FIN_D) for i in range(len(top) - 1)]
    cv.group(lip, INK, 1.3)
    # diente de conejo (de perfil se ve uno)
    tx, ty = top[11]
    cv.group([(Poly([(tx - 2.6, ty + 1.2), (tx + 2.8, ty + 0.4), (tx + 2.6, ty + 6.0), (tx - 2.4, ty + 6.4)]),
               (255, 252, 236))], INK, 1.2)
    # ojo cercano, saltón arriba
    ex, ey, r = cx + rx * 0.38, cy - ry * 0.74, 9.6
    cv.group([(Ellipse(ex, ey, r, r * 1.04), FIN_D)], INK, 2.0)
    if blink:                                   # parpadeo: parpado cerrado con una linea
        cv.fill(Ellipse(ex, ey, r * 0.84, r * 0.88), GREEN_L)
        cv.fill(Capsule(ex - r * 0.6, ey + r * 0.1, ex + r * 0.6, ey + r * 0.1, 1.1), INK)
        return
    cv.fill(Ellipse(ex, ey, r * 0.84, r * 0.88), (255, 232, 96))
    px, py = ex + look[0] * r * 0.22, ey + look[1] * r * 0.2
    cv.fill(Ellipse(px, py, r * 0.42, r * 0.5), (14, 16, 24))
    cv.fill(Ellipse(px - r * 0.16, py - r * 0.2, r * 0.15, r * 0.15), (255, 255, 255))


# Poses: (rodilla, pie) por pierna y (codo, mano) por brazo, en unidades de 128.
POSES = {
    "idle": dict(bob=0, near_leg=((74, 104), (72, 114)), far_leg=((54, 104), (56, 114)),
                 near_arm=((80, 88), (80, 100)), far_arm=((58, 88), (60, 98))),
    "idle2": dict(bob=1, near_leg=((74, 105), (72, 114)), far_leg=((54, 105), (56, 114)),
                  near_arm=((80, 89), (80, 101)), far_arm=((58, 89), (60, 99))),
    "idle_blink": dict(bob=0, near_leg=((74, 104), (72, 114)), far_leg=((54, 104), (56, 114)),
                       near_arm=((80, 88), (80, 100)), far_arm=((58, 88), (60, 98)), blink=True),
    # carrera en 4 cuadros: zancada A, paso, zancada B, paso
    "run1": dict(bob=-2, near_leg=((84, 98), (88, 110)), far_leg=((50, 106), (40, 108)),
                 near_arm=((60, 86), (52, 92)), far_arm=((80, 84), (88, 88))),
    "run2": dict(bob=-3, near_leg=((76, 98), (70, 106)), far_leg=((60, 104), (60, 114)),
                 near_arm=((70, 90), (66, 98)), far_arm=((70, 88), (74, 96))),
    "run3": dict(bob=0, near_leg=((52, 106), (42, 110)), far_leg=((80, 98), (86, 112)),
                 near_arm=((84, 84), (92, 88)), far_arm=((58, 86), (50, 92))),
    "run4": dict(bob=-3, near_leg=((68, 104), (68, 114)), far_leg=((66, 98), (58, 106)),
                 near_arm=((76, 90), (78, 98)), far_arm=((62, 88), (58, 96))),
    "apex": dict(bob=0, near_leg=((74, 104), (76, 112)), far_leg=((56, 104), (52, 112)),
                 near_arm=((92, 76), (104, 70)), far_arm=((54, 70), (42, 64)), arm_behind=True,
                 open_=0.5, look=(0.6, -0.7)),
    "rise": dict(bob=0, near_leg=((70, 104), (64, 114)), far_leg=((56, 102), (48, 111)),
                 near_arm=((90, 80), (104, 68)), far_arm=((58, 64), (48, 56)), arm_behind=True),
    "fall": dict(bob=0, near_leg=((80, 104), (86, 111)), far_leg=((50, 105), (44, 112)),
                 near_arm=((94, 78), (108, 62)), far_arm=((54, 62), (42, 52)), arm_behind=True,
                 open_=0.8, look=(0.8, -0.8)),
}


def murky_profile(cv, pose):
    p = POSES[pose]
    b = p["bob"]
    cx, cy = 68, 48 + b
    hip_n, hip_f = (66, 92 + b), (58, 92 + b)
    sh_n, sh_f = (72, 74 + b), (62, 74 + b)
    far_col = lambda x, y: mix(mix(GREEN_D, (20, 90, 60), 0.35), mix(BLUE_L, (40, 110, 210), 0.45), (y - 80) / 36.0)
    near_col = limb_col(80, 116)

    def leg(hip, kf, col):
        (k, f) = kf
        facing = 1 if f[0] >= hip[0] - 6 else -1
        return hose(hip, k, (f[0], f[1] - 3), 6.4, 5.2, col) + foot(f[0] + 3 * facing, f[1], 1, 9.6, col)

    def arm(sh, ef, col):
        (e, h) = ef
        import math
        ang = math.degrees(math.atan2(h[1] - e[1], h[0] - e[0]))
        return hose(sh, e, h, 4.8, 4.0, col) + paw(h[0], h[1], ang, 5.0, col)

    cv.group(leg(hip_f, p["far_leg"], far_col) + arm(sh_f, p["far_arm"], far_col), INK, 2.2)
    torso = Ellipse(64, 84 + b, 16, 17)
    cv.group([(torso, grad(GREEN_L, GREEN_D, 66 + b, 102 + b))] + leg(hip_n, p["near_leg"], near_col), INK, 2.4)
    cv.fill(Clip(Ellipse(72, 88 + b, 9, 12), torso), grad(BELLY_L, BELLY_D, 76 + b, 100 + b))
    if p.get("arm_behind"):                      # brazos arriba: por detras de la cabeza
        cv.group(arm(sh_n, p["near_arm"], near_col), INK, 2.2)
    head_profile(cv, cx, cy, open_=p.get("open_", 0.0), look=p.get("look", (1.0, 0.3)), blink=p.get("blink", False))
    if not p.get("arm_behind"):
        cv.group(arm(sh_n, p["near_arm"], near_col), INK, 2.2)


def sprite(pose, size=128):
    """Lienzo del sprite del juego: mismo encuadre que los anteriores (pies abajo, cabeza arriba)."""
    cv = Canvas(size, size, 128, 128, ss=4 if size <= 128 else 3)
    cv.transform(64 - 66 * 1.11, -10.2, 1.11)
    murky_profile(cv, pose)
    cv.transform()
    return cv


def render(pose, size):
    return sprite(pose, size).pixels()


def blit(sheet, rows, ox, oy, flip=False):
    for y, row in enumerate(rows):
        for x, (r, g, b, a) in enumerate(row[::-1] if flip else row):
            if a and 0 <= oy + y < len(sheet) and 0 <= ox + x < len(sheet[0]):
                al = a / 255.0
                br = sheet[oy + y][ox + x]
                sheet[oy + y][ox + x] = (int(r * al + br[0] * (1 - al)), int(g * al + br[1] * (1 - al)),
                                         int(b * al + br[2] * (1 - al)), 255)


def main():
    order = ["idle", "run1", "run3", "rise", "fall"]
    big, gap = 230, 8
    W = len(order) * (big + gap) + gap
    game_h = 150
    H = big + 2 * gap + 3 * game_h + gap
    sky = lambda y: mix((14, 24, 62), (44, 80, 150), y / float(H))
    sheet = [[tuple(int(v) for v in sky(y)) + (255,) for _ in range(W)] for y in range(H)]
    for i, pose in enumerate(order):
        blit(sheet, render(pose, big), gap + i * (big + gap), gap)
    # escena a tamano real (39 px) a la izquierda, y la misma escena ampliada x2 debajo
    small = {pose: render(pose, 39) for pose in order}
    y0 = big + 2 * gap
    half = W // 2
    snow_y = y0 + game_h - 22
    for y in range(snow_y, y0 + game_h):
        for x in range(half):
            sheet[y][x] = tuple(int(v) for v in mix((236, 244, 255), (184, 206, 240), (y - snow_y) / 22.0)) + (255,)
    ring = ba.Canvas(23, 23, 128, 128, ss=4)
    ring.fill(Ellipse(64, 64, 52, 52), (255, 255, 255))
    ring.fill(Ellipse(64, 64, 38, 38), (220, 232, 255))
    ring = ring.pixels()
    for x, y in ((300, y0 + 34), (420, y0 + 84), (540, y0 + 20)):
        blit(sheet, ring, x, y)
    for pose, x, y, flip in (("idle", 40, snow_y - 37, False), ("run1", 110, snow_y - 37, False),
                             ("run3", 170, snow_y - 37, True), ("rise", 255, y0 + 52, False),
                             ("fall", 370, y0 + 28, True), ("rise", 495, y0 + 50, True)):
        blit(sheet, small[pose], x, y, flip)
    y1 = y0 + game_h + gap
    for y in range(2 * game_h):
        for x in range(min(W, 2 * half)):
            sheet[y1 + y][x] = sheet[y0 + y // 2][x // 2]
    out = os.path.join(ROOT, "Images", "murky_concepts", "murky_profile.png")
    ba.write_png(out, sheet)
    print("  ->", out)


if __name__ == "__main__":
    main()
