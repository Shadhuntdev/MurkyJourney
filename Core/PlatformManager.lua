--[[
  MurkyJourney - Core/PlatformManager.lua

  Generates, animates and recycles the targets (no WoW API).

  Targets are plain tables reused through a free list, so a long game does not
  allocate new tables. Each target:
    x        base horizontal position
    cx       current horizontal position (x + sway), used for collisions/drawing
    y        height (world)
    scale    size factor (1 = easy, smaller with difficulty)
    w, h     hitbox
    swayAmp, swayFreq, phase
    state    "idle" (can be hit) | "hit" (playing the hit animation)
    t        time in the hit animation
    index    1-based order of creation in this game
    fork     true for an optional extra target beside the main path

  Placement uses short random "patterns" so the path never looks like a line:
    scatter  anywhere in the field (with a minimum sideways offset)
    zigzag   alternating left / right, wide swings
    stairs   short steps drifting one way, turning at the edges
    wide     one low target on the far side of the field: a full-width arc
  A pattern lasts a few targets (Config.PATTERNS), then another one is picked
  at random, weighted by the difficulty. Sometimes an optional extra target
  appears beside the main one (fork), giving a choice of route.

  Generation rules (always reachable):
    - Each bounce aims two targets up (Engine:BounceSpeed), so the gap is never
      more than PM.MaxGap(): the strongest bounce still reaches two of them.
    - The sideways offset is never more than PM.HorizontalReach(gap, nextGap):
      how far Murky can travel while it bounces up and comes back down to
      the target height, with the lowest apex that bounce can have.
]]
local _, MJ = ...
local C = MJ.Config
local Physics = MJ.Physics

local PM = {}
MJ.PlatformManager = PM

local sin, abs, min, max = math.sin, math.abs, math.min, math.max

local PATTERN_ORDER = { "scatter", "zigzag", "stairs", "wide" }

local function Lerp(a, b, t)
  return a + (b - a) * t
end

function PM.New(rng)
  return { active = {}, free = {}, rng = rng or math.random, lastX = 0, lastY = 0, spawned = 0, path = 0, lead = 0,
    pattern = "scatter", left = 0, dir = 1 }
end

-- 0 (easy) .. 1 (hardest) for a given height above the ground.
function PM.Difficulty(height)
  local d = height / C.DIFFICULTY_HEIGHT
  if d < 0 then return 0 end
  if d > 1 then return 1 end
  return d
end

-- Murky center height when standing on / just touching a target of the given scale.
local function ContactOffset(scale)
  return (C.MURKY_H + C.TARGET_H * (scale or 1)) * 0.5
end

local SMALLEST = C.TARGET_SCALE_HARD * 0.92   -- smallest target scale (see Spawn)

-- Largest vertical gap we allow between consecutive targets: the strongest
-- bounce must still reach two of them (JUMP_TARGETS) in a row.
function PM.MaxGap()
  local need = Physics.ApexHeight(C.TARGET_BOUNCE_V) - C.JUMP_MARGIN - 2 * ContactOffset(1)
  return need / C.JUMP_TARGETS
end

-- How far sideways Murky can travel to land on a target `gap` px above
-- the one it bounced from, when the target after it will be at least
-- `nextGap` px higher. The bounce aims JUMP_TARGETS targets up (see
-- Engine:BounceSpeed), so its apex is at least gap + nextGap (+ margins).
-- Conservative: lowest possible apex, highest launch point, REACH_SAFETY of
-- the distance, minus the time the mouse-follow needs to reach full speed.
function PM.HorizontalReach(gap, nextGap)
  nextGap = nextGap or C.TARGET_GAP_MIN
  local offLo, offHi = ContactOffset(SMALLEST), ContactOffset(1.08)
  -- above the target after next, the bounce stops short of touching it
  local extra = min(offLo + C.JUMP_MARGIN, C.TARGET_GAP_MIN - offHi - C.JUMP_CAP_MARGIN)
  local apex = gap + nextGap + extra - (offHi - offLo)
  local maxApex = Physics.ApexHeight(C.TARGET_BOUNCE_V)
  if apex > maxApex then apex = maxApex end
  local v = Physics.SpeedForApex(apex)
  local t = Physics.SimTimeToHeight(v, gap + (offHi - offLo), true)
  if not t then
    return 0
  end
  return C.MAX_SPEED_X * max(0, t - 1 / C.FOLLOW_RATE) * C.REACH_SAFETY
end

local function Release(pm, i)
  local active = pm.active
  local n = #active
  local target = active[i]
  active[i] = active[n]
  active[n] = nil
  pm.free[#pm.free + 1] = target
end

-- goal: story mode, the path ends at its goal-th target (nil: endless).
-- lead: extra height (px) the difficulty counts from (nil: 0).
function PM.Reset(pm, startX, firstY, goal, lead)
  local active = pm.active
  for i = #active, 1, -1 do
    Release(pm, i)
  end
  pm.lastX = startX
  pm.lastY = nil
  pm.firstY = firstY
  pm.spawned = 0
  pm.path = 0              -- targets of the main path so far (forks not counted)
  pm.goal = goal
  pm.goalY = nil           -- set when the goal is spawned
  pm.lead = lead or 0
  pm.pattern = "scatter"
  pm.left = 0
  pm.dir = 1
  pm.nextGapMin = 0
end

-- Picks the next pattern at random, weighted by the difficulty.
local function PickPattern(pm, d)
  local rng = pm.rng
  local total = 0
  for _, name in ipairs(PATTERN_ORDER) do
    local p = C.PATTERNS[name]
    total = total + Lerp(p[1], p[2], d)
  end
  local r = rng() * total
  local chosen = PATTERN_ORDER[1]
  for _, name in ipairs(PATTERN_ORDER) do
    local p = C.PATTERNS[name]
    r = r - Lerp(p[1], p[2], d)
    if r <= 0 then
      chosen = name
      break
    end
  end
  -- two full-width jumps in a row feel random rather than designed
  if chosen == "wide" and pm.pattern == "wide" then
    chosen = "scatter"
  end
  local p = C.PATTERNS[chosen]
  pm.pattern = chosen
  pm.left = p[3] + math.floor(rng() * (p[4] - p[3] + 1))
  -- drift toward the side with more room
  pm.dir = pm.lastX < C.FIELD_W * 0.5 and 1 or -1
end

-- Field bounds for a target of the given size and sway.
local function Bounds(scale, swayAmp)
  local margin = C.TARGET_SPRITE * scale * 0.5 + swayAmp + 6
  return margin, C.FIELD_W - margin
end

local function Reflect(x, lo, hi)
  if x < lo then
    x = lo + (lo - x)
  elseif x > hi then
    x = hi - (x - hi)
  end
  return max(lo, min(hi, x))
end

local function NewTarget(pm, x, y, scale, swayAmp)
  local rng = pm.rng
  local target = table.remove(pm.free) or {}
  target.x = x
  target.cx = x
  target.y = y
  target.scale = scale
  target.w = C.TARGET_W * scale
  target.h = C.TARGET_H * scale
  target.swayAmp = swayAmp
  target.swayFreq = 1.2 + rng() * 0.8
  target.phase = rng() * 6.283
  target.state = "idle"
  target.t = 0
  target.fork = false
  target.goal = false
  target.path = pm.path
  pm.spawned = pm.spawned + 1
  target.index = pm.spawned
  pm.active[#pm.active + 1] = target
  return target
end

-- Creates the next target of the main path (and sometimes a fork beside it).
function PM.Spawn(pm)
  local rng = pm.rng
  local W = C.FIELD_W
  local lastX = pm.lastX

  local d, y, gap
  local pattern
  if not pm.lastY then
    d = 0
    y = pm.firstY
  else
    d = PM.Difficulty(pm.lastY - C.GROUND_Y + pm.lead)
    if pm.left <= 0 then
      PickPattern(pm, d)
    end
    pm.left = pm.left - 1
    pattern = pm.pattern

    if pattern == "wide" then
      gap = Lerp(C.WIDE_GAP_MIN, C.WIDE_GAP_MAX, rng())
    elseif pattern == "stairs" then
      gap = C.TARGET_GAP_MIN + rng() * 45
    else
      local gapMax = Lerp(C.TARGET_GAP_EASY, C.TARGET_GAP_HARD, d)
      gap = C.TARGET_GAP_MIN + (gapMax - C.TARGET_GAP_MIN) * rng() ^ 0.85
    end
    if gap < pm.nextGapMin then gap = pm.nextGapMin end
    gap = min(gap, PM.MaxGap())
    y = pm.lastY + gap
  end

  local scale = Lerp(C.TARGET_SCALE_EASY, C.TARGET_SCALE_HARD, d) * (0.9 + 0.2 * rng())
  scale = max(C.TARGET_SCALE_HARD * 0.92, min(1.08, scale))
  local swayAmp = Lerp(C.TARGET_SWAY_EASY, C.TARGET_SWAY_HARD, d) * (0.6 + 0.4 * rng())
  local lo, hi = Bounds(scale, swayAmp)

  local x
  if not pattern then
    -- first target: low and close to the start so the first hop can reach it
    x = max(lo, min(hi, lastX + (rng() * 2 - 1) * 80))
  else
    local minDx = Lerp(C.TARGET_DX_MIN_EASY, C.TARGET_DX_MIN_HARD, d)
    local tx
    if pattern == "wide" then
      -- the far side of the field
      if lastX < W * 0.5 then
        tx = hi - rng() * 50
      else
        tx = lo + rng() * 50
      end
    elseif pattern == "zigzag" then
      pm.dir = -pm.dir
      tx = lastX + pm.dir * Lerp(150, 320, d) * (0.75 + 0.5 * rng())
    elseif pattern == "stairs" then
      local step = Lerp(70, 120, d) * (0.8 + 0.4 * rng())
      if (pm.dir > 0 and lastX + step > hi) or (pm.dir < 0 and lastX - step < lo) then
        pm.dir = -pm.dir
      end
      tx = lastX + pm.dir * step
    else -- scatter
      tx = lo + (hi - lo) * rng()
    end
    tx = Reflect(tx, lo, hi)

    -- you always have to steer a little
    if abs(tx - lastX) < minDx then
      local away = (tx >= lastX) and 1 or -1
      if lastX + away * minDx > hi or lastX + away * minDx < lo then
        away = -away
      end
      tx = max(lo, min(hi, lastX + away * minDx))
    end

    -- never farther than Murky can travel during the bounce (the target
    -- after a wide one is high, which makes the bounce toward it long)
    local nextGap = pattern == "wide" and C.WIDE_NEXT_GAP_MIN or C.TARGET_GAP_MIN
    local reach = PM.HorizontalReach(gap, nextGap)
    if tx - lastX > reach then
      tx = lastX + reach
    elseif lastX - tx > reach then
      tx = lastX - reach
    end
    x = max(lo, min(hi, tx))
  end

  pm.path = pm.path + 1
  local isGoal = pm.path == pm.goal
  local target = NewTarget(pm, x, y, scale, isGoal and 0 or swayAmp)
  if isGoal then
    target.goal = true
    target.w, target.h = C.GOAL_W, C.GOAL_H
    pm.goalY = y
  end
  pm.lastX = x
  pm.lastY = y
  pm.nextGapMin = pattern == "wide" and C.WIDE_NEXT_GAP_MIN or 0

  -- optional fork: another target at about the same height, a bit to the side
  if pattern and pattern ~= "wide" and not isGoal and rng() < C.TARGET_FORK_CHANCE then
    local side = (x < W * 0.5) and 1 or -1
    local fx = x + side * (120 + rng() * 100)
    local fy = y + (rng() * 2 - 1) * 25
    if fx > lo and fx < hi and fy - (y - gap) > 0
      and abs(fx - lastX) <= PM.HorizontalReach(fy - (y - gap)) then
      local fork = NewTarget(pm, fx, fy, scale, swayAmp)
      fork.fork = true
    end
  end

  return target
end

-- Spawns targets up to SPAWN_AHEAD above the visible top, or up to the goal.
function PM.Fill(pm, camY)
  local limit = camY + C.FIELD_H + C.SPAWN_AHEAD
  local guard = 0
  while (not pm.lastY or pm.lastY < limit) and pm.path ~= pm.goal and guard < 64 do
    PM.Spawn(pm)
    guard = guard + 1
  end
end

-- Sway, hit animations, recycling and spawning.
function PM.Update(pm, dt, time, camY)
  local active = pm.active
  local below = camY - C.DESPAWN_BELOW
  for i = #active, 1, -1 do
    local b = active[i]
    if b.state == "hit" then
      b.t = b.t + dt
      if b.t >= C.TARGET_HIT_TIME then
        Release(pm, i)
      end
    elseif b.y < below then
      Release(pm, i)
    else
      b.cx = b.x + sin(time * b.swayFreq + b.phase) * b.swayAmp
    end
  end
  PM.Fill(pm, camY)
end
