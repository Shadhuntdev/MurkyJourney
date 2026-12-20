"""MurkyJourney - monturas de la barra de vuelo (arte original, estilo Murky).

  mount_gryphon    128x128  Alianza: grifo (cabeza de aguila blanca, cuerpo de leon, gualdrapa azul)
  mount_windrider  128x128  Horda: jinete del viento (leon con alas de murcielago y cola de escorpion)

Miran a la derecha (hacia el destino). Las formas son las del boceto aprobado
(Images/mockups/flight.html), escritas como trazados SVG absolutos (M L C Q Z)
en unidades 0..100 y rasterizadas con el Canvas de build-assets.py.
Lo carga scripts/build-assets.py (no se ejecuta solo).
"""
import importlib.util
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_spec = importlib.util.spec_from_file_location("ba", os.path.join(ROOT, "scripts", "build-assets.py"))
ba = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(ba)
Canvas, Ellipse, Capsule, Poly = ba.Canvas, ba.Ellipse, ba.Capsule, ba.Poly

DY = 20          # el boceto va de y=-10 a 70: lo centramos en el lienzo de 100x100
OUT = 1.0        # grosor del contorno (la mitad del stroke-width 2 del boceto)


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def path(d, scale=None, n=8):
    """Puntos de un trazado SVG absoluto (M L C Q Z). scale: (x, y, k) escala alrededor de (x, y)."""
    toks = re.findall(r"[MLCQZ]|-?\d+(?:\.\d+)?", d)
    pts, i, cmd = [], 0, None
    while i < len(toks):
        if toks[i] in "MLCQZ":
            cmd = toks[i]
            i += 1
            if cmd == "Z":
                continue
        nums = {"M": 2, "L": 2, "Q": 4, "C": 6}[cmd]
        v = [float(t) for t in toks[i:i + nums]]
        i += nums
        if cmd in "ML":
            pts.append((v[0], v[1]))
        else:
            p0 = pts[-1]
            for s in range(1, n + 1):
                t, u = s / float(n), 1 - s / float(n)
                if cmd == "Q":
                    pts.append((u * u * p0[0] + 2 * u * t * v[0] + t * t * v[2],
                                u * u * p0[1] + 2 * u * t * v[1] + t * t * v[3]))
                else:
                    pts.append((u ** 3 * p0[0] + 3 * u * u * t * v[0] + 3 * u * t * t * v[2] + t ** 3 * v[4],
                                u ** 3 * p0[1] + 3 * u * u * t * v[1] + 3 * u * t * t * v[3] + t ** 3 * v[5]))
    if scale:
        x0, y0, k = scale
        pts = [(x0 + (x - x0) * k, y0 + (y - y0) * k) for x, y in pts]
    return [(x, y + DY) for x, y in pts]


class Drawing:
    def __init__(self, outline):
        self.cv = Canvas(128, 128, 100, 100, ss=4)
        self.out = hexc(outline)

    def shape(self, s, color, ow=OUT):
        if ow:
            self.cv.fill(s, self.out, expand=ow)
        self.cv.fill(s, hexc(color))

    def poly(self, d, color, scale=None, ow=OUT):
        self.shape(Poly(path(d, scale)), color, ow)

    def ellipse(self, cx, cy, rx, ry, color, ow=OUT):
        self.shape(Ellipse(cx, cy + DY, rx, ry), color, ow)

    def stroke(self, d, width, color, scale=None, ow=OUT):
        pts = path(d, scale)
        caps = [Capsule(a[0], a[1], b[0], b[1], width / 2.0) for a, b in zip(pts, pts[1:])]
        if ow:
            for c in caps:
                self.cv.fill(c, self.out, expand=ow)
        for c in caps:
            self.cv.fill(c, hexc(color))


def gryphon():
    g = Drawing("#2a1a0c")
    g.poly("M52 37 L42 12 L40 20 L34 15 L37 24 L30 22 L40 33 Z", "#6b4420")          # ala lejana
    g.stroke("M27 42 C16 41 9 35 8 26", 3, "#d8a63c", ow=1.5)                       # cola de leon
    g.poly("M8 27 C2 23 2 16 7 13 C10 17 13 20 11 25 Z", "#f2ead8")                  # mechon
    g.poly("M31 46 C27 52 23 55 16 57 L18 61 L24 59 L22 62 C30 60 36 55 39 49 Z", "#b5822a")  # pata trasera
    g.ellipse(46, 42, 22, 10, "#d8a63c")                                             # cuerpo
    g.poly("M61 47 C62 53 64 56 66 59 L64 62 L68 60 L69 63 L71 59 L74 61 L72 56 C69 53 68 50 68 46 Z",
           "#f2c94c")                                                                # garras de aguila
    g.poly("M36 33 C44 31 54 31 60 34 L58 50 C50 53 42 53 36 50 Z", "#2b5fb4")       # gualdrapa azul
    g.stroke("M37 48.5 C44 51.5 52 51.5 57.5 48.5", 2.5, "#f2c94c", ow=0)            # ribete dorado
    g.ellipse(47, 40.5, 3.6, 3.6, "#f2c94c")                                         # disco dorado
    g.poly("M59 37 C62 28 67 21 74 19 C82 17 88 22 87 30 C86 37 78 42 69 47 C64 46 60 42 59 37 Z",
           "#f6f3ec")                                                                # cabeza y pecho blancos
    g.stroke("M69 47 L67 41 L72 43 L71 38 L75 40", 1.3, "#b9b2a2", ow=0)              # plumas del pecho
    g.poly("M84 24 C90 23 96 27 95 34 C93 31 90 30.5 86.5 31.5 Z", "#f2b81c")         # pico ganchudo
    g.ellipse(80, 24.5, 1.9, 1.9, "#111111", ow=0)                                   # ojo
    g.stroke("M76.5 21.5 L83 23", 1.6, "#2a1a0c", ow=0)                               # ceja
    wing = (58, 36, 1.25)
    g.poly("M58 36 C60 22 49 8 30 2 L36 10 L29 11 L38 17 L30 19 L40 24 L33 27 L44 30 L42 37 Z",
           "#9a6a34", wing)                                                          # ala cercana
    g.poly("M30 2 L36 10 L29 11 L38 17 L30 19 L40 24 C45 17 40 8 30 2 Z", "#5a3818", wing, ow=0)  # remeras
    return g.cv


def windrider():
    w = Drawing("#2a140a")
    w.poly("M52 36 L44 10 L38 14 L40 22 L32 20 L42 32 Z", "#a8501e")                  # ala lejana
    w.stroke("M27 42 C15 44 6 37 8 25 C9 17 15 12 21 13", 4, "#a3301c", ow=1.5)      # cola de escorpion
    for cx, cy, r in ((11, 35, 3.4), (8, 27, 3.2), (12, 18, 3.0)):                    # segmentos
        w.ellipse(cx, cy, r, r, "#a3301c")
    w.poly("M19 10 C26 7 32 10 33 17 C29 14 25 14 21 17 Z", "#3a0e08")               # aguijon
    w.poly("M31 46 C27 52 23 55 16 57 L18 61 L23 59 L22 62 C30 60 36 55 39 49 Z", "#c2843a")  # pata trasera
    w.ellipse(46, 43, 22, 10, "#dca456")                                             # cuerpo
    w.poly("M61 47 C62 53 64 56 66 59 L65 62 L70 61 L74 62 L72 56 C69 53 68 50 68 46 Z", "#dca456")  # zarpa
    w.poly("M37 34 C45 32 53 33 58 36 L56 43 C48 44 42 43 37 40 Z", "#a51c1c")        # silla roja
    w.stroke("M58 37 L63 49", 3, "#4a0e0e", ow=0)                                     # correa
    w.ellipse(60.3, 43, 2.2, 2.2, "#5a5a5a", ow=0)                                   # anilla
    w.ellipse(60.3, 43, 1.1, 1.1, "#4a0e0e", ow=0)
    w.poly("M58 31 L55 22 L62 25 L61 15 L67 21 L70 12 L73 20 L79 15 L78 24 L84 25 L77 32 L75 45 L66 47 L59 41 Z",
           "#7a3a16")                                                                # melena
    w.poly("M71 25 C76 20 84 21 88 25 L95 29 C96 33 92 35 88 35 C86 39 80 42 75 40 C71 36 69 30 71 25 Z",
           "#e6b066")                                                                # cabeza felina
    w.poly("M74 22 L72 13 L79 20 Z", "#e6b066")                                       # oreja
    w.stroke("M86 35 L94 34", 1.6, "#2a140a", ow=0)                                   # boca
    w.poly("M88 35 L89 38.5 L90.5 35 Z", "#ffffff", ow=0.5)                           # colmillo
    w.ellipse(81, 27, 2.2, 2.2, "#ffd23f", ow=0.6)                                    # ojo
    w.stroke("M78 24 L84 25.5", 1.6, "#2a140a", ow=0)                                 # ceja
    wing = (57, 35, 1.4)
    w.poly("M57 35 L50 6 L36 2 Q38 9 33 11 L24 8 Q28 15 24 19 L22 21 Q30 24 31 29 L41 34 Z",
           "#e2772e", wing)                                                          # ala de murcielago
    for bone in ("M50 6 L36 2", "M50 6 L24 8", "M50 6 L22 21"):                       # dedos
        w.stroke(bone, 1.6, "#7a3412", wing, ow=0)
    w.stroke("M57 35 L50 6", 2.6, "#7a3412", wing, ow=0.6)                            # brazo
    w.poly("M50 6 L51 0 L53.5 5 Z", "#f2ead8", wing, ow=0.6)                          # garra
    return w.cv


def jobs():
    return [("mount_gryphon", gryphon), ("mount_windrider", windrider)]
