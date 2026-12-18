--[[
  MurkyJourney - Core/WhelpManager.lua

  Whelps that cross the field horizontally (no WoW API). Touching one doubles
  the score (x2, like the original) and bounces Murky.

  Whelps are reused through a free list. Each whelp:
    x, cx, y   position (cx == x, kept for Collision.BodyHits)
    baseY      flight height; y bobs around it
    dir        1 = flying right, -1 = flying left
    speed      px/s
    w, h       hitbox
    state      "fly" | "hit" (flies away and fades)
    t          time alive / in the hit animation
]]
local _, MJ = ...
local C = MJ.Config

local BM = {}
MJ.WhelpManager = BM

local sin = math.sin

function BM.New(rng)
  return { active = {}, free = {}, rng = rng or math.random, timer = 0 }
end

local function Release(bm, i)
  local active = bm.active
  local n = #active
  local whelp = active[i]
  active[i] = active[n]
  active[n] = nil
  bm.free[#bm.free + 1] = whelp
end

local function NextInterval(bm)
  return C.WHELP_INTERVAL_MIN + (C.WHELP_INTERVAL_MAX - C.WHELP_INTERVAL_MIN) * bm.rng()
end

function BM.Reset(bm)
  for i = #bm.active, 1, -1 do
    Release(bm, i)
  end
  bm.timer = NextInterval(bm)
end

function BM.Spawn(bm, camY, difficulty)
  local rng = bm.rng
  local whelp = table.remove(bm.free) or {}
  local dir = rng() < 0.5 and 1 or -1
  whelp.dir = dir
  whelp.x = dir > 0 and -C.WHELP_SPRITE or C.FIELD_W + C.WHELP_SPRITE
  whelp.cx = whelp.x
  -- upper half of the view: visible ahead of Murky
  whelp.baseY = camY + C.FIELD_H * (0.55 + 0.35 * rng())
  whelp.y = whelp.baseY
  whelp.speed = C.WHELP_SPEED_MIN + (C.WHELP_SPEED_MAX - C.WHELP_SPEED_MIN) * rng()
    + C.WHELP_SPEED_HARD_BONUS * difficulty
  whelp.phase = rng() * 6.283
  whelp.w = C.WHELP_W
  whelp.h = C.WHELP_H
  whelp.state = "fly"
  whelp.t = 0
  bm.active[#bm.active + 1] = whelp
  return whelp
end

function BM.Update(bm, dt, camY, canSpawn, difficulty)
  bm.timer = bm.timer - dt
  if canSpawn and bm.timer <= 0 then
    if #bm.active < C.WHELP_MAX_ACTIVE then
      BM.Spawn(bm, camY, difficulty)
    end
    bm.timer = NextInterval(bm)
  end

  local active = bm.active
  local W = C.FIELD_W
  for i = #active, 1, -1 do
    local b = active[i]
    b.t = b.t + dt
    if b.state == "hit" then
      b.x = b.x + b.dir * b.speed * 1.8 * dt
      b.y = b.y + 170 * dt
      if b.t > 0.8 then
        Release(bm, i)
      end
    else
      b.x = b.x + b.dir * b.speed * dt
      b.y = b.baseY + sin(b.t * 3.2 + b.phase) * 9
      if (b.dir > 0 and b.x > W + C.WHELP_SPRITE) or (b.dir < 0 and b.x < -C.WHELP_SPRITE)
        or b.y < camY - C.DESPAWN_BELOW then
        Release(bm, i)
      end
    end
    b.cx = b.x
  end
end
