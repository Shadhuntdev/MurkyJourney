--[[
  MurkyJourney - Core/Physics.lua

  Tiny physics helpers (no WoW API). Bodies are plain tables:
    { x, y, vx, vy, w, h, facing }
  where (x, y) is the center of the hitbox in world pixels.

  Integration is semi-implicit Euler run at a fixed step by the Engine,
  so the result does not depend on the client frame rate.
]]
local _, MJ = ...
local C = MJ.Config

local Physics = {}
MJ.Physics = Physics

local sqrt = math.sqrt

function Physics.NewBody(w, h)
  return { x = 0, y = 0, vx = 0, vy = 0, w = w, h = h, facing = 1 }
end

-- Gravity and vertical movement. Near the top of a jump (|vy| < APEX_HANG_V)
-- gravity is weaker, so Murky hangs in the air a moment before falling.
-- During a soft launch (see Impulse) the speed ramps up and gravity waits.
function Physics.ApplyGravity(body, dt)
  local vy = body.vy
  local launch = body.launchT
  if launch and launch > 0 then
    if dt > launch then dt = launch end   -- (the engine always uses STEP, a divisor)
    body.launchT = launch - dt
    vy = vy + body.launchA * dt
    body.vy = vy
    body.y = body.y + vy * dt
    return
  end
  local g = C.GRAVITY
  if vy < C.APEX_HANG_V and vy > -C.APEX_HANG_V then
    g = g * C.APEX_HANG_GRAVITY
  end
  vy = vy - g * dt
  if vy < -C.MAX_FALL_V then
    vy = -C.MAX_FALL_V
  end
  body.vy = vy
  body.y = body.y + vy * dt
end

-- Horizontal movement: the body chases targetX with an exponential-style
-- approach (speed proportional to the distance), capped at MAX_SPEED_X.
-- This gives the smooth "follow the mouse" feel without overshooting.
function Physics.FollowX(body, targetX, dt, minX, maxX)
  local vx = 0
  if targetX then
    if targetX < minX then targetX = minX elseif targetX > maxX then targetX = maxX end
    vx = (targetX - body.x) * C.FOLLOW_RATE
    if vx > C.MAX_SPEED_X then vx = C.MAX_SPEED_X elseif vx < -C.MAX_SPEED_X then vx = -C.MAX_SPEED_X end
    -- never step past the target in a single step
    local dx = vx * dt
    if (dx > 0 and body.x + dx > targetX) or (dx < 0 and body.x + dx < targetX) then
      dx = targetX - body.x
    end
    body.x = body.x + dx
  end
  if body.x < minX then body.x = minX elseif body.x > maxX then body.x = maxX end
  body.vx = vx
  if vx > 30 then
    body.facing = 1
  elseif vx < -30 then
    body.facing = -1
  end
end

-- Upward impulse with a soft launch: the vertical speed starts at
-- LAUNCH_START * v and ramps up to v over LAUNCH_TIME. Bounces set the speed
-- (they do not add to it), so every target gives the same lift.
function Physics.Impulse(body, v)
  local t = C.LAUNCH_TIME
  if t and t > 0 then
    body.vy = v * C.LAUNCH_START
    body.launchT = t
    body.launchA = (v - body.vy) / t
  else
    body.vy = v
    body.launchT = 0
  end
end

-- Cancels a launch in progress (landing, losing).
function Physics.StopLaunch(body)
  body.launchT = 0
end

-- The jump curve is simulated once per launch speed with the same fixed step
-- as the game (soft launch + gravity + hang time), so these answers match
-- exactly what Murky does. Heights relative to the launch point.
local curves = {}

local function Curve(v)
  local c = curves[v]
  if c then
    return c
  end
  local b = Physics.NewBody(1, 1)
  Physics.Impulse(b, v)
  local ys, apex, apexI = { 0 }, 0, 1
  local i = 1
  while true do
    Physics.ApplyGravity(b, C.STEP)
    i = i + 1
    ys[i] = b.y
    if b.y > apex then apex, apexI = b.y, i end
    if b.vy < 0 and b.y < -2000 then break end
  end
  c = { ys = ys, apex = apex, apexI = apexI }
  curves[v] = c
  return c
end

-- Highest point reached above the launch point with launch speed v.
function Physics.ApexHeight(v)
  return Curve(v).apex
end

-- Time to reach height h above the launch point with launch speed v.
-- descending = true returns the later crossing (on the way down).
-- Returns nil when h is above the apex.
function Physics.TimeToHeight(v, h, descending)
  local c = Curve(v)
  if h > c.apex then
    return nil
  end
  local ys, step = c.ys, C.STEP
  if not descending then
    for i = 2, c.apexI do
      if ys[i] >= h then
        local f = (h - ys[i - 1]) / (ys[i] - ys[i - 1])
        return (i - 2 + f) * step
      end
    end
    return (c.apexI - 1) * step
  end
  for i = c.apexI + 1, #ys do
    if ys[i] <= h then
      local f = (ys[i - 1] - h) / (ys[i - 1] - ys[i])
      return (i - 2 + f) * step
    end
  end
  return (#ys - 1) * step
end

-- Arbitrary launch speeds (adaptive bounces) -------------------------------
-- Simulated with a scratch body (no allocation) and the same fixed step.

local scratch = Physics.NewBody(1, 1)
local MAX_SIM_STEPS = 2400

-- Time to reach height h with launch speed v (nil if h is above the apex).
function Physics.SimTimeToHeight(v, h, descending)
  local b = scratch
  b.y, b.vx = 0, 0
  Physics.Impulse(b, v)
  local step = C.STEP
  local prevY, t = 0, 0
  local passedApex = false
  for _ = 1, MAX_SIM_STEPS do
    Physics.ApplyGravity(b, step)
    t = t + step
    local y = b.y
    if not descending then
      if y >= h then
        return t - step * (y - h) / (y - prevY)
      end
      if b.vy <= 0 then return nil end
    else
      if b.vy <= 0 then passedApex = true end
      if passedApex and y <= h then
        if prevY < h then return nil end          -- the apex was below h
        return t - step * (h - y) / (prevY - y)
      end
    end
    prevY = y
  end
  return nil
end

-- Launch speed whose apex is h px above the launch point (table + interpolation).
local speeds, apexes
local SPEED_MIN, SPEED_MAX, SPEED_STEP = 60, 1000, 10

local function BuildSpeedTable()
  speeds, apexes = {}, {}
  local b = scratch
  for v = SPEED_MIN, SPEED_MAX, SPEED_STEP do
    b.y, b.vx = 0, 0
    Physics.Impulse(b, v)
    local top = 0
    for _ = 1, MAX_SIM_STEPS do
      Physics.ApplyGravity(b, C.STEP)
      if b.y > top then top = b.y end
      if b.vy < 0 and (b.launchT or 0) <= 0 then break end
    end
    speeds[#speeds + 1] = v
    apexes[#apexes + 1] = top
  end
end

function Physics.SpeedForApex(h)
  if not speeds then BuildSpeedTable() end
  if h <= apexes[1] then return speeds[1] end
  local n = #apexes
  if h >= apexes[n] then return speeds[n] end
  local lo, hi = 1, n
  while hi - lo > 1 do
    local mid = math.floor((lo + hi) / 2)
    if apexes[mid] < h then lo = mid else hi = mid end
  end
  local f = (h - apexes[lo]) / (apexes[hi] - apexes[lo])
  return speeds[lo] + (speeds[hi] - speeds[lo]) * f
end
