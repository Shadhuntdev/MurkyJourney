"""Arma Images/mockups/video.html (prueba del trailer) con el arte de video-art/.

    python Images/mockups/video-build.py
"""
import base64
import glob
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))


def uri(path):
    with open(path, "rb") as fh:
        return "data:image/png;base64," + base64.b64encode(fh.read()).decode()


src = {os.path.basename(p)[:-4]: uri(p) for p in glob.glob(os.path.join(HERE, "video-art", "*.png"))}
src["logo"] = uri(os.path.join(HERE, "..", "logo.png"))
with open(os.path.join(HERE, "video.template.txt"), encoding="utf-8") as fh:
    html = fh.read()
with open(os.path.join(HERE, "video-music.js"), encoding="utf-8") as fh:
    html = html.replace("%MUSIC%", fh.read()).replace("%IMG%", json.dumps(src))
with open(os.path.join(HERE, "video.html"), "w", encoding="utf-8") as fh:
    fh.write(html)
print("-> video.html", len(html) // 1024, "KB,", len(src), "imagenes")
