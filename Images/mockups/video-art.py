"""Arte del video: los mismos dibujos vectoriales de scripts/, a mas resolucion.

    python Images/mockups/video-art.py      -> Images/mockups/video-art/*.png
"""
import importlib.util
import os
import sys
import types
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "video-art")
s = importlib.util.spec_from_file_location("build_assets", os.path.join(HERE, "..", "..", "scripts", "build-assets.py"))
ba = importlib.util.module_from_spec(s)
s.loader.exec_module(ba)
MODS = {n: ba.load_script(n.replace("-", "_"), n + ".py") for n in ("murky-profile", "zones", "mounts", "story", "fall")}

ZONES = ("elwynn", "westfall", "duskwood", "stranglethorn", "ungoro", "winterspring", "burningsteppes", "onyxia")


def scale(k):
    """Cada modulo carga su propia copia de build-assets: cambia el Canvas en todas."""
    seen = set()

    def walk(m):
        if id(m) in seen:
            return
        seen.add(id(m))
        C = getattr(m, "Canvas", None)
        if C:
            class Big(C):
                def __init__(self, pw, ph, uw=None, uh=None, ss=4):
                    C.__init__(self, pw * k, ph * k, uw or pw, uh or ph, ss=2)
            m.Canvas = Big
        for v in list(vars(m).values()):
            if isinstance(v, types.ModuleType) and hasattr(v, "Canvas"):
                walk(v)

    for m in [ba] + list(MODS.values()):
        walk(m)


def jobs():
    mp = MODS["murky-profile"]
    j = {"murky_" + n: (3, lambda p=p: mp.sprite(p)) for n, p in ba.MURKY_SPRITES}
    j.update({"target": (2, ba.target), "target_ring": (2, ba.ring), "glow": (2, ba.glow),
              "bg_sky": (2, ba.sky), "ground": (3, ba.ground), "trees_far": (3, ba.trees_far)})
    j.update({"whelp_fly%d" % i: (4, lambda i=i: ba.whelp("fly%d" % i)) for i in range(1, 5)})
    j["big_murky"] = (7, lambda: mp.sprite("fall"))      # miniatura
    j["big_cage"] = (5, MODS["story"].cage)
    for m in ("story", "fall", "mounts"):
        j.update({n: (4 if n.startswith("pepe") else 3, f) for n, f in MODS[m].jobs()})
    for z in ZONES:
        sky, far, ground = MODS["zones"].ZONES[z]
        j[z + "_sky"] = (2, sky)
        if z in ("elwynn", "onyxia"):
            j[z + "_far"], j[z + "_ground"] = (3, far), (3, ground)
    return j


def run(name):
    k, fn = jobs()[name]
    scale(k)
    ba.write_png(os.path.join(OUT, name + ".png"), fn().pixels())
    return name


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    names = [n for n in jobs() if not sys.argv[1:] or n in sys.argv[1:]]
    with ProcessPoolExecutor(6, max_tasks_per_child=1) as ex:
        for n in ex.map(run, names):
            print(n, flush=True)
