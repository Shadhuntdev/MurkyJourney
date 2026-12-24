"""Arma Images/mockups/fall.html (un solo archivo, con las imagenes incrustadas).

    python Images/mockups/fall-art.py && python Images/mockups/fall-build.py
"""
import base64
import importlib.util
import json
import os
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
_s = importlib.util.spec_from_file_location("art", os.path.join(HERE, "story-art.py"))
art = importlib.util.module_from_spec(_s)
_s.loader.exec_module(art)


def uri(path):
    with open(path, "rb") as fh:
        return "data:image/png;base64," + base64.b64encode(fh.read()).decode()


def tga(name):
    tmp = os.path.join(tempfile.gettempdir(), "mj_fall_tmp.png")
    art.ba.write_png(tmp, art.read_tga(os.path.join(art.ROOT, "Assets", name + ".tga")))
    try:
        return uri(tmp)
    finally:
        os.remove(tmp)


img = {n[:-4]: uri(os.path.join(HERE, "fall", n)) for n in os.listdir(os.path.join(HERE, "fall")) if n.endswith(".png")}
for z in ("elwynn", "winterspring", "onyxia"):
    for part in ("sky", "far", "ground"):
        img[z + "_" + part] = tga(z + "_" + part)
for n in ("murky_idle1", "murky_idle2", "murky_fall", "murky_run1", "murky_run2", "murky_run3", "murky_run4",
          "target", "pepe", "feather"):
    img[n] = tga(n)
with open(os.path.join(HERE, "fall.template.txt"), encoding="utf-8") as fh:
    html = fh.read().replace("%IMG%", json.dumps(img))
with open(os.path.join(HERE, "fall.html"), "w", encoding="utf-8") as fh:
    fh.write(html)
print("-> fall.html", len(html) // 1024, "KB")
