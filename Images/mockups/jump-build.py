"""Arma Images/mockups/jump.html con una partida grabada del motor real (Core/).

    python Images/mockups/jump-build.py      (necesita lupa)
"""
import base64
import importlib.util
import json
import os
import tempfile

import lupa.lua51 as lupa

HERE = os.path.dirname(os.path.abspath(__file__))


def load(name, file):
    s = importlib.util.spec_from_file_location(name, os.path.join(HERE, file))
    m = importlib.util.module_from_spec(s)
    s.loader.exec_module(m)
    return m


jump, art = load("jump", "jump-art.py"), load("story_art", "story-art.py")
os.chdir(jump.ROOT)

RECORD = r"""
local MJ = {}
for _, f in ipairs({ "Config", "Physics", "Collision", "Camera", "PlatformManager", "WhelpManager", "ScoreManager", "Leaderboard", "Engine" }) do
  assert(loadfile("Core/" .. f .. ".lua"))("MurkyJourney", MJ)
end
local s = 12
local e = MJ.Engine.New(function() s = (s * 1103515245 + 12345) % 2147483648; return s / 2147483648 end)
MJ.WhelpManager.Update = function() end           -- sin dragoncitos: solo objetivos
e:Start()
local hits, frames, ts, seen, n = {}, {}, {}, {}, 0
e:SetListener(function(ev, b, p) if ev == "target" then hits[#hits + 1] = string.format("[%d,%.1f,%.1f,%d]", n, b.cx, b.y, p) end end)
while n < 60 * 14 do
  local best
  for _, b in ipairs(e.targets.active) do
    if b.state == "idle" and b.y > (e.lastTargetY or -1e9) and (not best or b.y < best.y) then best = b end
    if not seen[b] then seen[b] = true end
  end
  if n > 40 then e:Jump() end
  e:Update(1 / 60, best and best.cx or e.murky.x)
  n = n + 1
  local list = {}
  for _, b in ipairs(e.targets.active) do
    if b.state == "idle" and b.y > e.camera.y - 20 and b.y < e.camera.y + 650 then list[#list + 1] = string.format("[%.1f,%.1f,%.2f]", b.cx, b.y, b.scale) end
  end
  local m = e.murky
  frames[n] = string.format('[%.1f,%.1f,%.0f,%.0f,%.1f,%d,"%s",[%s]]', m.x, m.y, m.vx, m.vy, e.camera.y, m.facing, e:GetMurkyAnim(), table.concat(list, ","))
end
return "[" .. table.concat(frames, ",") .. "]", "[" .. table.concat(hits, ",") .. "]", e.state
"""
frames, hits, state = lupa.LuaRuntime(unpack_returned_tuples=True).execute(RECORD)
assert state == "playing", state


def uri(rows):
    tmp = os.path.join(tempfile.gettempdir(), "mj_jump_tmp.png")
    art.ba.write_png(tmp, rows)
    with open(tmp, "rb") as fh:
        data = fh.read()
    os.remove(tmp)
    return "data:image/png;base64," + base64.b64encode(data).decode()


img = {n: uri(jump.pose(n).pixels()) for n in jump.POSES}
for n in ("murky_rise", "murky_apex", "murky_fall", "murky_run1", "murky_run2", "murky_run3", "murky_run4", "murky_idle1",
          "murky_idle2", "target", "target_ring", "puff", "pepe", "elwynn_sky", "elwynn_far", "elwynn_ground"):
    img[n] = uri(art.read_tga(os.path.join("Assets", n + ".tga")))
with open(os.path.join(HERE, "jump.template.txt"), encoding="utf-8") as fh:
    html = fh.read().replace("%IMG%", json.dumps(img)).replace("%FRAMES%", frames).replace("%HITS%", hits)
with open(os.path.join(HERE, "jump.html"), "w", encoding="utf-8") as fh:
    fh.write(html)
print("-> jump.html", len(html) // 1024, "KB,", hits.count("[") - 1, "objetivos")
