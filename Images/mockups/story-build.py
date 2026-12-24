"""Arma Images/mockups/story.html (un solo archivo, con las imagenes incrustadas).

Reutiliza las skins de flight.html y las texturas reales de Assets/.

    python Images/mockups/story-art.py && python Images/mockups/story-build.py
"""
import base64
import importlib.util
import os
import re
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("art", os.path.join(HERE, "story-art.py"))
art = importlib.util.module_from_spec(spec)
spec.loader.exec_module(art)
ROOT, ba = art.ROOT, art.ba


def uri(raw):
    return "data:image/png;base64," + base64.b64encode(raw).decode()


def png_file(path):
    with open(path, "rb") as fh:
        return uri(fh.read())


def tga(name, shrink=1):
    rows = art.read_tga(os.path.join(ROOT, "Assets", name + ".tga"))
    if shrink > 1:
        rows = ba.downsample(rows, shrink)
        rows = [[tuple(int(c + 0.5) for c in p) for p in row] for row in rows]
    tmp = os.path.join(tempfile.gettempdir(), "mj_tmp.png")
    ba.write_png(tmp, rows)
    try:
        return png_file(tmp)
    finally:
        os.remove(tmp)


def story(name):
    return png_file(os.path.join(HERE, "story", name + ".png"))


ZONES = ["elwynn", "durotar", "westfall", "barrens", "duskwood", "thousandneedles", "stranglethorn",
         "tanaris", "ungoro", "burningsteppes", "winterspring", "plaguelands"]
img = {"t_" + z: tga(z + "_sky", 4) for z in ZONES}
for z in ("elwynn", "durotar", "ungoro"):
    img["sky_" + z] = tga(z + "_sky")
for z in ("elwynn", "durotar"):
    img["far_" + z], img["ground_" + z] = tga(z + "_far"), tga(z + "_ground")
for n in ("sky", "far", "ground"):
    img[n + "_onyxia"] = story("onyxia_" + n)
img["t_onyxia"] = img["sky_onyxia"]
for n in ("murky_idle1", "murky_rise", "murky_apex", "murky_fall", "murky_run2", "murky_title", "target", "glow"):
    img[n] = tga(n)
img["whelp"] = png_file(os.path.join(ROOT, "Images", "whelp", "whelp_fly1.png"))
for n in ("pepe", "pepe_happy", "pepe_cage", "feather"):
    img[n] = story(n)

with open(os.path.join(HERE, "flight.html"), encoding="utf-8") as fh:
    css = re.search(r"<style>(.*?)</style>", fh.read(), re.S).group(1)
css = re.sub(r"url\(data:image/png[^)]*\)", "none", css)       # la foto de fondo del mockup de vuelo
css += "\n:root{" + "".join("--i-%s:url(%s);" % kv for kv in img.items()) + "}"

with open(os.path.join(HERE, "story.template.txt"), encoding="utf-8") as fh:
    page = fh.read()
page = page.replace("/*BASE_CSS*/", css)
page = re.sub(r'src="@(\w+)"', lambda m: 'src="%s"' % img[m.group(1)], page)
with open(os.path.join(HERE, "story.html"), "w", encoding="utf-8", newline="\n") as fh:
    fh.write(page)
print("story.html", len(page) // 1024, "KB")
