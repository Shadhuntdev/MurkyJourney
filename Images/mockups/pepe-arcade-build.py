"""Arma Images/mockups/pepe-arcade.html: una partida grabada con el motor real (Core/)
y las reglas nuevas (pluma, salto extra, rescate) puestas encima solo aqui.

    python Images/mockups/pepe-arcade-build.py      (necesita lupa)
"""
import base64
import importlib.util
import json
import os
import tempfile

import lupa.lua51 as lupa

HERE = os.path.dirname(os.path.abspath(__file__))
s = importlib.util.spec_from_file_location("story_art", os.path.join(HERE, "story-art.py"))
art = importlib.util.module_from_spec(s)
s.loader.exec_module(art)
os.chdir(os.path.join(HERE, "..", ".."))

RECORD = r"""
local seed = ...
local MJ = {}
for _, f in ipairs({ "Config", "Physics", "Collision", "Camera", "PlatformManager", "WhelpManager", "ScoreManager", "Leaderboard", "Engine" }) do
  assert(loadfile("Core/" .. f .. ".lua"))("MurkyJourney", MJ)
end
MJ.WhelpManager.Update = function() end           -- sin dragoncitos
local C, E = MJ.Config, MJ.Engine
local s = seed
local e = E.New(function() s = (s * 1103515245 + 12345) % 2147483648; return s / 2147483648 end)
e:Start()
e.rescue = true
local n, rec, hits, events, bounds = 0, false, {}, {}, {}
local feather, feathers, carry, used, miss
local function mark(k) events[#events + 1] = string.format('["%s",%d,%.1f,%.1f]', k, n, e.murky.x, e.murky.y) end
local function above(y)            -- objetivos del camino sin tocar por encima de y, en orden
  local l = {}
  for _, b in ipairs(e.targets.active) do if b.state == "idle" and not b.fork and b.y > y then l[#l + 1] = b end end
  table.sort(l, function(a, b) return a.y < b.y end)
  return l
end
feathers = 0
e:SetListener(function(ev, b, p)
  if ev ~= "target" then return end
  local t = e.score.targets
  if t % 50 == 0 then bounds[#bounds + 1] = e.murky.y end
  if rec then hits[#hits + 1] = string.format("[%d,%.1f,%.1f,%d]", n, b.cx, b.y, p) end
  if t == 200 then
    local l = above(b.y)
    feather = { x = (l[2].cx + l[3].cx) / 2, y = (l[2].y + l[3].y) / 2 }
    mark("sale")
  end
end)
-- Primera caida: Pepe lo atrapa y lo sube
e.StartFall = function(self, ground)
  if used then mark("cae") return E.StartFall(self, ground) end
  used = true
  local l = above(self.lastTargetY)
  carry = { t = 0, to = l[2], x0 = self.murky.x }
  mark("rescate")
end
local FALL, DIP, RISE = 0.45, 0.2, 1.15
local function ease(q) return q * q * (3 - 2 * q) end
local function StepCarry(dt)
  local c, m = carry, e.murky
  c.t = c.t + dt
  local rest = c.to.y - C.FIELD_H * C.CAMERA_BASE
  if c.t < FALL then
    m.vy = math.max(m.vy - C.GRAVITY * dt, -420)
    m.y = m.y + m.vy * dt
    c.y0 = m.y
  elseif c.t < FALL + DIP then
    m.y = c.y0 - 24 * math.sin((c.t - FALL) / DIP * math.pi / 2)
  elseif c.t < FALL + DIP + RISE then
    local q = ease((c.t - FALL - DIP) / RISE)
    m.y = c.y0 - 24 + (c.to.y + 34 - c.y0 + 24) * q
    m.x = c.x0 + (c.to.cx - c.x0) * q
    m.vx = 0
  else
    carry = nil
    e.lastTargetY = c.to.y
    e.camera.highest = math.max(e.camera.highest, e.camera.y)
    e:Bounce(e:BounceSpeed(m.y, c.to.y + 1), false)
    mark("suelta")
    return
  end
  local want = c.t < FALL + DIP and m.y - C.FIELD_H * 0.3 or math.min(rest, m.y - C.FIELD_H * 0.3)
  e.camera.y = e.camera.y + (want - e.camera.y) * (1 - math.exp(-9 * dt))
end
e.Step = function(self, dt)
  if carry then self.time = self.time + dt StepCarry(dt) return end
  E.Step(self, dt)
  local m = self.murky
  if feather and not self.falling and (m.x - feather.x) ^ 2 + (m.y - feather.y) ^ 2 < 32 ^ 2 then
    mark("recoge")
    feather, feathers = nil, feathers + 1
    self:Bounce(self:BounceSpeed(m.y, m.y), false)
  end
end
local frames, after, script = {}, 0, { { 204, "extra" }, { 209, "rescate" }, { 215, "final" } }
while n < 60 * 900 do
  local m, t = e.murky, e.score.targets
  if script[1] and t >= script[1][1] and not miss and not carry then miss = table.remove(script, 1)[2] end
  local l = above((e.lastTargetY or -1e9) + 1)
  local aim = l[1] and l[1].cx or m.x
  if feather and m.y > feather.y - 160 and l[1] and l[1].y > feather.y then aim = feather.x end
  if miss then                       -- falla a proposito: se va al lado contrario
    aim = (l[1] and l[1].cx or 290) > 290 and 30 or 550
    if miss == "extra" and m.vy < -200 and m.y - e.camera.y < 95 then
      if feathers < 1 then return nil, "sin pluma" end
      feathers, miss = feathers - 1, nil
      mark("extra")
      e:Bounce(C.GROUND_HOP_V, false)
    elseif carry or e.falling or e.landing then miss = nil end
  end
  if e:IsWaitingForJump() then e:Jump() end
  e:Update(1 / 60, aim)
  if e.state == "playing" and t >= 197 then rec = true end
  if rec then
    n = n + 1
    local list = {}
    if not e.falling and not e.landing then
      for _, b in ipairs(e.targets.active) do
        if b.state == "idle" and b.y > e.camera.y - 20 and b.y < e.camera.y + 650 then list[#list + 1] = string.format("[%.0f,%.0f,%.2f]", b.cx, b.y, b.scale) end
      end
    end
    local mode = carry and "carry" or e.falling and "fall" or e.landing and "land" or e.state ~= "playing" and "over" or "play"
    local mt = carry and carry.t or e.falling and e.fallTime or e.landing or 0
    frames[n] = string.format('[%.1f,%.1f,%.0f,%.0f,%.1f,%d,"%s",%.3f,"%s",%.3f,%d,%s,%d,[%s]]', m.x, m.y, m.vx, m.vy, e.camera.y, m.facing,
      e:GetMurkyAnim(), e.bounceTime or 9, mode, mt, feathers, feather and string.format("[%.1f,%.1f]", feather.x, feather.y) or "0", e.score.targets, table.concat(list, ","))
    if e.state == "gameover" then after = after + 1 if after > 110 then break end end
  end
  if e.state == "gameover" and not rec then return nil, "perdio antes: " .. t end
end
if #events ~= 6 then return nil, "eventos " .. table.concat(events, " ") end
return "[" .. table.concat(frames, ",") .. "]", "[" .. table.concat(hits, ",") .. "]", "[" .. table.concat(events, ",") .. "]", "[" .. table.concat(bounds, ",") .. "]", string.format("%.3f", e.fallTotal)
"""
for seed in range(1, 60):
    out = lupa.LuaRuntime(unpack_returned_tuples=True).execute(RECORD, seed)
    if out[0]:
        break
    print(seed, out[1][:110])
frames, hits, events, bounds, fall = out


def uri(name):
    tmp = os.path.join(tempfile.gettempdir(), "mj_pepearcade_tmp.png")
    art.ba.write_png(tmp, art.read_tga(os.path.join("Assets", name + ".tga")))
    with open(tmp, "rb") as fh:
        data = fh.read()
    os.remove(tmp)
    return "data:image/png;base64," + base64.b64encode(data).decode()


ZONES = ("elwynn", "westfall", "duskwood", "stranglethorn", "tanaris")
NAMES = ["murky_" + p for p in ("crouch", "leap", "rise", "apex", "fall", "tumble1", "tumble2", "hang", "idle1", "idle2",
                                "run1", "run2", "run3", "run4")]
NAMES += ["target", "target_ring", "puff", "feather", "glow", "pepe", "pepe_up", "pepe_down", "elwynn_far", "elwynn_ground"]
NAMES += [z + "_sky" for z in ZONES]
with open(os.path.join(HERE, "pepe-arcade.template.txt"), encoding="utf-8") as fh:
    html = fh.read()
for k, v in (("IMG", json.dumps({n: uri(n) for n in NAMES})), ("FRAMES", frames), ("HITS", hits), ("EVENTS", events),
             ("BOUNDS", bounds), ("FALLT", fall)):
    html = html.replace("%" + k + "%", v)
with open(os.path.join(HERE, "pepe-arcade.html"), "w", encoding="utf-8") as fh:
    fh.write(html)
print("-> pepe-arcade.html", len(html) // 1024, "KB, semilla", seed, events, bounds, "caida", fall)
