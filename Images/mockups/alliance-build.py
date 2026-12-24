"""Arma Images/mockups/<skin>.html: antes y despues de una skin de faccion (la de la Alianza,
ademas, con la skin del dragon bloqueada).

    python Images/mockups/alliance-build.py [horde]      (necesita lupa; no toca el addon)
"""
import base64
import importlib.util
import json
import os
import re
import sys
import tempfile

import lupa.lua51 as lupa

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
os.chdir(ROOT)


def load(name, path):
    s = importlib.util.spec_from_file_location(name, path)
    m = importlib.util.module_from_spec(s)
    s.loader.exec_module(m)
    return m


art = load("story_art", os.path.join(HERE, "story-art.py"))
ui = load("ui_skins", os.path.join("scripts", "ui-skins.py"))

SKIN = sys.argv[1] if len(sys.argv) > 1 else "alliance"
NAVY, GOLD = (8, 18, 48), (201, 158, 62)
SOOT, IRON = (18, 11, 9), (142, 130, 120)
PROPOSALS = {
    "alliance": dict(
        title="Skin de la Alianza: azul y oro",
        intro="Los tonos salen del emblema de la Alianza (león dorado sobre escudo azul real), medidos en la imagen de Warcraft Wiki.",
        tones="0a1a49 253f6d 4f639a 473308 8f7739 ccb97e efe5b2",
        art=dict(
            outline=NAVY, bevel=((246, 222, 142), (150, 106, 32)), line=(255, 240, 190, 170), inner=NAVY,
            btn1=((250, 224, 138), (219, 172, 66), (160, 114, 36)), btn1_out=NAVY,
            btn2=((86, 128, 216), (38, 74, 158), (20, 44, 108)), btn2_out=GOLD,
            ribbon=((62, 100, 190), (32, 62, 142), (18, 38, 98)), ribbon_out=GOLD, tail=(16, 32, 82)),
        colors="""AFTER = {
  ground = { 0.04, 0.07, 0.19, 0.97 }, side = { 0.06, 0.12, 0.31, 1 }, card = { 0.07, 0.14, 0.35, 0.98 },
  slot = { 0.03, 0.06, 0.17, 0.85 }, tabOff = { 0.15, 0.28, 0.6, 1 }, dim = { 0.02, 0.05, 0.16 },
  rowMe = { 1, 0.8, 0.3, 0.4 }, title = { 1, 0.86, 0.45 }, muted = { 0.62, 0.69, 0.86 },
}
"""),
    "horde": dict(
        title="Skin de la Horda: rojo sangre, hierro y hueso",
        intro="Los tonos salen del emblema de la Horda (escudo rojo con marco de hierro, colmillos y plumas), medidos en la imagen de Warcraft Wiki.",
        tones="551b10 943324 cd5548 18100c 372b25 b4a8a0 b8ab9d ece3d6",
        art=dict(
            outline=SOOT, bevel=((186, 174, 164), (66, 55, 48)), line=(196, 52, 34, 255), inner=SOOT,
            btn1=((224, 84, 62), (172, 36, 22), (112, 18, 10)), btn1_out=SOOT,
            btn2=((122, 108, 98), (72, 60, 52), (42, 33, 28)), btn2_out=SOOT,
            ribbon=((196, 58, 40), (146, 28, 17), (96, 15, 8)), ribbon_out=IRON, tail=(78, 13, 8)),
        colors="""AFTER = {
  ground = { 0.075, 0.045, 0.035, 0.97 }, side = { 0.15, 0.1, 0.08, 1 }, card = { 0.17, 0.11, 0.09, 0.98 },
  slot = { 0.06, 0.035, 0.03, 0.85 }, tabOff = { 0.42, 0.1, 0.06, 1 }, dim = { 0.09, 0.03, 0.02 },
  plaque = { 0.91, 0.86, 0.78, 1 }, sheet = { 0.89, 0.84, 0.76, 1 }, tabOn = { 0.91, 0.86, 0.78, 1 },
  sheetText = { 0.16, 0.07, 0.05 }, plaqueText = { 0.45, 0.08, 0.04 }, tabOnText = { 0.16, 0.07, 0.05 },
  sheetMuted = { 0.42, 0.3, 0.24 }, plaqueMuted = { 0.42, 0.3, 0.24 },
  rowMe = { 0.8, 0.2, 0.12, 0.3 }, title = { 0.97, 0.92, 0.84 }, btnText = { 0.98, 0.94, 0.87 },
  muted = { 0.72, 0.65, 0.59 }, tabOffText = { 0.97, 0.9, 0.82 },
}
"""),
}
P = PROPOSALS[SKIN]
ui.SKINS[SKIN].update(P["art"])


def uri(rows):
    tmp = os.path.join(tempfile.gettempdir(), "mj_%s_tmp.png" % SKIN)
    art.ba.write_png(tmp, rows)
    with open(tmp, "rb") as fh:
        data = fh.read()
    os.remove(tmp)
    return "data:image/png;base64," + base64.b64encode(data).decode()


head = open("tests/addon_test.lua", encoding="utf-8").read().split("\nlocal MJ = LoadAddon(120107)")[0]
dump = open(os.path.join(HERE, "alliance-dump.lua"), encoding="utf-8").read()
data = lupa.LuaRuntime(unpack_returned_tuples=True).execute(head + "\nSKIN = \"%s\"\n" % SKIN + P["colors"] + dump)
names = set(re.findall(r'"tex":"(\w+)"', data))
img = {n: uri(art.read_tga(os.path.join("Assets", n + ".tga"))) for n in names}
new = {n: uri(fn().pixels()) for n, fn in ui.jobs() if n.startswith("skin_" + SKIN + "_") and n in names}
with open(os.path.join(HERE, "alliance.template.txt"), encoding="utf-8") as fh:
    html = fh.read()
    if SKIN != "alliance":
        html = re.sub(r"<!--lock-->.*?<!--/lock-->", "", html, flags=re.S)
    html = html.replace("%TITLE%", P["title"]).replace("%INTRO%", P["intro"]).replace("%TONES%", P["tones"])
    html = html.replace("%IMG%", json.dumps(img)).replace("%NEW%", json.dumps(new)).replace("%DATA%", data)
with open(os.path.join(HERE, SKIN + ".html"), "w", encoding="utf-8") as fh:
    fh.write(html)
print("->", SKIN + ".html", len(html) // 1024, "KB")
