--[[
  MurkyJourney - tests/core_test.lua

  Headless tests of the game core (Core/*.lua) with plain Lua 5.1.
  Run from the addon folder:   lua tests/core_test.lua
  (or with scripts/run-tests.py, which embeds Lua 5.1 through 'lupa').

  The core never touches the WoW API, so it runs as-is outside the game.
]]

local ADDON = "MurkyJourney"
local MJ = {}

local function load(path)
  local chunk = assert(loadfile(path))
  chunk(ADDON, MJ)
end

for _, f in ipairs({ "Core/Config.lua", "Core/Physics.lua", "Core/Collision.lua", "Core/Camera.lua",
  "Core/PlatformManager.lua", "Core/WhelpManager.lua", "Core/ScoreManager.lua", "Core/Leaderboard.lua", "Core/Engine.lua",
  "Core/Story.lua", "Core/Flight.lua" }) do
  load(f)
end

local C = MJ.Config
local passed, failed = 0, 0

local function check(cond, msg)
  if cond then
    passed = passed + 1
  else
    failed = failed + 1
    print("FAIL: " .. msg)
  end
end

-- Deterministic RNG (LCG) so the tests are reproducible.
local function MakeRng(seed)
  local s = seed
  return function()
    s = (s * 1103515245 + 12345) % 2147483648
    return s / 2147483648
  end
end

-- Bot: aims at the lowest idle target above the last target it rang, like a player would.
local function BotTarget(e)
  e:Jump()                          -- clicks when standing on the snow (no-op in the air)
  local m = e.murky
  local floorY = e.lastTargetY or -math.huge
  local best, bestY
  for _, b in ipairs(e.targets.active) do
    if b.state == "idle" and b.y > floorY and (not bestY or b.y < bestY) then
      best, bestY = b, b.y
    end
  end
  return best and best.cx or m.x
end

local function Run(e, seconds, fps, bot, fixedX)
  local dt = 1 / fps
  local t = 0
  while t < seconds and e.state == "playing" do
    local x = fixedX
    if bot then x = BotTarget(e) end
    e:Update(dt, x)
    t = t + dt
  end
  return t
end

-- 1. Physics sanity -----------------------------------------------------------
do
  local apex = MJ.Physics.ApexHeight(C.TARGET_BOUNCE_V)
  check(apex > 290 and apex < 420, "target bounce apex in range (" .. apex .. ")")
  -- rule: one bounce always clears two of the largest gaps (skip a target)
  local off = (C.MURKY_H + C.TARGET_H) / 2
  check(apex >= 2 * C.TARGET_GAP_HARD + 2 * off,
    string.format("a bounce clears two hard gaps (apex %.0f >= %.0f)", apex, 2 * C.TARGET_GAP_HARD + 2 * off))
  -- soft launch: the speed ramps up instead of jumping to the bounce speed
  do
    local b = MJ.Physics.NewBody(1, 1)
    MJ.Physics.Impulse(b, C.TARGET_BOUNCE_V)
    local first = b.vy
    local maxStep, prev, peak = 0, b.vy, b.vy
    for _ = 1, 120 do
      MJ.Physics.ApplyGravity(b, C.STEP)
      if b.vy - prev > maxStep then maxStep = b.vy - prev end
      if b.vy > peak then peak = b.vy end
      prev = b.vy
    end
    check(first < C.TARGET_BOUNCE_V * 0.5, "a bounce starts slow")
    check(math.abs(peak - C.TARGET_BOUNCE_V) < 1, "and ramps up to the bounce speed")
    check(maxStep <= C.TARGET_BOUNCE_V / C.LAUNCH_TIME * C.STEP + 1e-6, "smoothly")
  end
  check(C.DESPAWN_BELOW >= C.FIELD_H * C.CAMERA_MAX_DROP + C.TARGET_SPRITE,
    "targets are only recycled where the camera can no longer go back")
  check(MJ.PlatformManager.MaxGap() >= C.TARGET_GAP_HARD, "hard gap is reachable")
  check(MJ.Physics.TimeToHeight(C.TARGET_BOUNCE_V, apex + 1) == nil, "above apex unreachable")
  local PM = MJ.PlatformManager
  -- a bounce is high enough to skip a target and land on the one after it
  check(apex > C.TARGET_GAP_MIN + C.TARGET_GAP_EASY, "one bounce can skip a target (apex " .. apex .. ")")
  check(PM.MaxGap() >= C.TARGET_GAP_HARD, "hardest gap is reachable")
  -- a low target on the far side can be reached in one full-width arc
  local fullWidth = C.FIELD_W - 2 * (C.TARGET_SPRITE * 0.5 + C.TARGET_SWAY_HARD + 6)
  local wideReach = PM.HorizontalReach(C.WIDE_GAP_MAX, C.WIDE_NEXT_GAP_MIN)
  check(wideReach >= fullWidth, string.format("full-width arc possible (reach %.0f >= %.0f)", wideReach, fullWidth))
  check(C.TARGET_GAP_MIN <= C.TARGET_GAP_EASY and C.TARGET_GAP_EASY <= C.TARGET_GAP_HARD, "gap ranges ordered")
  -- the analytic jump math (with the hang time at the apex) matches the simulation
  for _, v in ipairs({ C.TARGET_BOUNCE_V, C.GROUND_HOP_V }) do
    local b = MJ.Physics.NewBody(1, 1)
    MJ.Physics.Impulse(b, v)
    local half = MJ.Physics.ApexHeight(v) * 0.5
    local t, top, tDown = 0, 0, nil
    while b.y > -1 do
      MJ.Physics.ApplyGravity(b, C.STEP)
      t = t + C.STEP
      if b.y > top then top = b.y end
      if b.vy < 0 and b.y <= half and not tDown then tDown = t end
    end
    local apexV = MJ.Physics.ApexHeight(v)
    check(math.abs(top - apexV) < apexV * 0.02, string.format("simulated apex %.0f ~ %.0f", top, apexV))
    check(math.abs(tDown - MJ.Physics.TimeToHeight(v, half, true)) < 0.03, "time to fall back matches")
  end
  -- hang time: Murky lingers near the apex longer than with constant gravity
  local hang = 2 * C.APEX_HANG_V / (C.GRAVITY * C.APEX_HANG_GRAVITY)
  check(hang > 2 * C.APEX_HANG_V / C.GRAVITY * 1.5, string.format("apex hang %.2f s", hang))
  check(MJ.Collision.Overlap(0, 0, 10, 10, 9, 0, 10, 10), "overlap")
  check(not MJ.Collision.Overlap(0, 0, 10, 10, 11, 0, 10, 10), "no overlap")
end

-- 2. Start state ---------------------------------------------------------------
do
  local e = MJ.Engine.New(MakeRng(1))
  check(e.state == "menu", "starts in menu")
  e:Start()
  check(e.state == "playing", "playing after Start")
  check(e.murky.vy == 0 and e:IsWaitingForJump(), "no automatic jump at the start")
  for _ = 1, 600 do e:Update(1 / 60, 100) end
  check(e.murky.y == e:GroundCenter() and e.murky.x > 99, "waits on the snow, can run around")
  check(e:Jump() and e.murky.vy > 0 and e.murky.launchT > 0, "a click jumps (soft launch)")
  check(not e:Jump(), "no jump in the air")
  e.testMode = true
  e.murky.vy = -50
  check(e:Jump() and e.murky.launchT > 0 and e.murky.vy > 0, "test mode: a click in the air bounces")
  e.testMode = nil
  check(#e.targets.active > 5, "targets generated (" .. #e.targets.active .. ")")
  local top = 0
  for _, b in ipairs(e.targets.active) do
    if b.y > top then top = b.y end
  end
  check(top >= C.FIELD_H, "targets fill above the view")
end

-- 3. Before the first target, landing on the snow waits for another click ------------
do
  local e = MJ.Engine.New(MakeRng(2))
  e:Start()
  local hops = 0
  e:SetListener(function(ev) if ev == "hop" then hops = hops + 1 end end)
  -- Stay at the left edge where (almost surely) no first target is
  e:Jump()
  for _ = 1, 600 do e:Update(1 / 60, 0) end
  if e.score.targets == 0 then
    check(e.state == "playing" and hops == 1 and e:IsWaitingForJump(), "back on the snow, waiting (" .. hops .. " hops)")
    check(e:Jump() and hops == 2, "can jump again from the snow")
  else
    check(true, "first target reached by chance")
  end
end

-- 4. A bot that follows the targets climbs a long way (generation is reachable) -----
do
  local worst = math.huge
  -- measure the gap between consecutively generated targets
  local PM = MJ.PlatformManager
  local Spawn = PM.Spawn
  local maxGap, prevY = 0, nil
  PM.Spawn = function(pm)
    local b = Spawn(pm)
    if b.index == 1 then prevY = nil end
    if prevY and b.y - prevY > maxGap then maxGap = b.y - prevY end
    prevY = b.y
    return b
  end
  for seed = 1, 30 do
    local e = MJ.Engine.New(MakeRng(seed * 7919))
    maxGap = 0
    e:Start()
    Run(e, 240, 60, true)
    if e.score.targets < worst then worst = e.score.targets end
    if e.state ~= "playing" then print("  seed " .. seed .. " bot fell after " .. e.score.targets .. " targets") end
    check(maxGap <= MJ.PlatformManager.MaxGap() + 1, "seed " .. seed .. " gap within reach")
    -- pools: active targets stay bounded
    check(#e.targets.active < 40, "seed " .. seed .. " target pool bounded (" .. #e.targets.active .. ")")
  end
  PM.Spawn = Spawn
  print(string.format("  bot: worst run rang %d targets in 240 s", worst))
  check(worst >= 90, "bot climbs at least 90 targets on every seed (worst " .. worst .. ")")
end

-- 4b. Placement is varied: patterns, wide jumps, forks, spread over the field
do
  local PM = MJ.PlatformManager
  local pm = PM.New(MakeRng(4242))
  PM.Reset(pm, C.FIELD_W / 2, 150)
  local seen, xs, dxs = {}, {}, {}
  local wide, forks, prevX = 0, 0, nil
  for i = 1, 600 do
    local t = PM.Spawn(pm)
    seen[pm.pattern] = true
    xs[#xs + 1] = t.x
    if prevX then
      local dx = math.abs(t.x - prevX)
      dxs[#dxs + 1] = dx
      if dx > C.FIELD_W * 0.6 then wide = wide + 1 end
    end
    prevX = t.x
  end
  for _, t in ipairs(pm.active) do if t.fork then forks = forks + 1 end end
  local mean, var = 0, 0
  for _, x in ipairs(xs) do mean = mean + x end
  mean = mean / #xs
  for _, x in ipairs(xs) do var = var + (x - mean) ^ 2 end
  local sd = math.sqrt(var / #xs)
  local small = 0
  for _, dx in ipairs(dxs) do if dx < C.TARGET_DX_MIN_EASY - 1 then small = small + 1 end end
  print(string.format("  placement: x spread sd %.0f px, %d wide jumps, patterns %s%s%s%s",
    sd, wide, seen.scatter and "scatter " or "", seen.zigzag and "zigzag " or "",
    seen.stairs and "stairs " or "", seen.wide and "wide" or ""))
  check(seen.scatter and seen.zigzag and seen.stairs and seen.wide, "all placement patterns used")
  check(sd > C.FIELD_W * 0.22, "targets spread across the field")
  check(wide >= 10, "full-width jumps happen (" .. wide .. ")")
  check(small == 0, "every target needs some sideways movement")
  local fpm = PM.New(MakeRng(7))
  PM.Reset(fpm, C.FIELD_W / 2, 150)
  local f = 0
  for _ = 1, 400 do
    PM.Spawn(fpm)
    for _, t in ipairs(fpm.active) do if t.fork and not t.counted then t.counted = true f = f + 1 end end
  end
  check(f > 10, "optional fork targets appear (" .. f .. ")")
end

-- 4c. Skipping: one bounce can reach the target after the next one --------------
do
  local skips, attempts = 0, 0
  for seed = 1, 10 do
    local e = MJ.Engine.New(MakeRng(seed * 977))
    e:Start()
    local lastIndex, aimedIndex
    e:SetListener(function(ev, b)
      if ev == "target" and not b.fork then
        if aimedIndex and b.index == aimedIndex and lastIndex and b.index >= lastIndex + 2 then
          skips = skips + 1
        end
        lastIndex = b.index
        aimedIndex = nil
      end
    end)
    for _ = 1, 60 * 90 do
      if e.state ~= "playing" then break end
      local floorY = e.lastTargetY or -math.huge
      local main = {}
      for _, b in ipairs(e.targets.active) do
        if b.state == "idle" and not b.fork and b.y > floorY then main[#main + 1] = b end
      end
      table.sort(main, function(p, q) return p.y < q.y end)
      local aim = main[1]
      -- when the two next targets are low enough, aim straight at the second one
      if not aimedIndex and main[2] and e.lastTargetY and main[2].y - e.lastTargetY < 300 then
        aimedIndex = main[2].index
        attempts = attempts + 1
      end
      if aimedIndex then
        for _, b in ipairs(main) do if b.index == aimedIndex then aim = b end end
      end
      e:Jump()
      e:Update(1 / 60, aim and aim.cx or e.murky.x)
    end
  end
  print(string.format("  skips: %d targets skipped over in %d attempts", skips, attempts))
  check(skips >= 10, "a bounce can skip a target and land on the next one")
end

-- 4d. A bounce reaches two targets up at most, however close they are --------------
do
  local bounces, touched3, worstMargin, skips = 0, 0, math.huge, 0
  for seed = 1, 12 do
    local e = MJ.Engine.New(MakeRng(seed * 4099))
    e:Start()
    local touch3, maxY, land2
    local function Track(refY, aboveY)
      local main = {}
      for _, t in ipairs(e.targets.active) do
        if t.state == "idle" and not t.fork and t.y > aboveY then main[#main + 1] = t end
      end
      table.sort(main, function(p, q) return p.y < q.y end)
      local t3 = main[C.JUMP_TARGETS + 1]
      touch3 = t3 and (t3.y - C.MURKY_H * 0.5 - t3.h * 0.5) or nil
      local t2 = main[C.JUMP_TARGETS]
      land2 = t2 and (t2.y + C.MURKY_H * 0.5 + t2.h * 0.5) or nil
      maxY = refY
    end
    e:SetListener(function(ev, b)
      if ev == "target" or ev == "whelp" then
        if touch3 and maxY >= touch3 then touched3 = touched3 + 1 end
        if touch3 then worstMargin = math.min(worstMargin, touch3 - maxY) end
        if ev == "target" then Track(e.murky.y, b.y + C.SIBLING_DY) else Track(e.murky.y, e.murky.y) end
        bounces = bounces + 1
      end
    end)
    for _ = 1, 60 * 90 do
      if e.state ~= "playing" or e.falling then break end
      e:Jump()
      -- the apex depends only on the bounce speed, not on where the bot steers
      e:Update(1 / 60, BotTarget(e))
      if e.murky.y > (maxY or 0) then maxY = e.murky.y end
    end
  end
  print(string.format("  %d bounces, closest approach to the third target %.1f px", bounces, worstMargin))
  check(bounces > 300, "many bounces checked")
  check(touched3 == 0, "a bounce never reaches the third target up (" .. touched3 .. ")")
end

-- 4e. ...but it does reach the second one (you can skip a target) -----------------
do
  local MJP = MJ.Physics
  local e = MJ.Engine.New(MakeRng(321))
  e:Start()
  local ok, total = 0, 0
  for _ = 1, 60 * 40 do
    if e.state ~= "playing" or e.falling then break end
    e:Jump()
    e:Update(1 / 60, BotTarget(e))
  end
  -- every bounce speed the engine picks for the current targets reaches the 2nd one
  for _, t in ipairs(e.targets.active) do
    if t.state == "idle" and not t.fork then
      local refY = t.y + C.MURKY_H * 0.5 + t.h * 0.5
      local v = e:BounceSpeed(refY, t.y + C.SIBLING_DY)
      local main = {}
      for _, q in ipairs(e.targets.active) do
        if q.state == "idle" and not q.fork and q.y > t.y + C.SIBLING_DY then main[#main + 1] = q end
      end
      table.sort(main, function(p, q) return p.y < q.y end)
      if main[2] then
        total = total + 1
        local need = main[2].y + C.MURKY_H * 0.5 + main[2].h * 0.5 - refY
        if MJP.ApexHeight(v) >= need then ok = ok + 1 end
      end
    end
  end
  check(total > 3 and ok == total, string.format("the bounce reaches the second target up (%d/%d)", ok, total))
end

-- 5. Difficulty: targets get smaller and gaps larger --------------------------------
do
  local e = MJ.Engine.New(MakeRng(99))
  e:Start()
  local early, late = {}, {}
  e:SetListener(function(ev, b)
    if ev == "target" then
      if b.index <= 20 then early[#early + 1] = b.scale end
      if b.index >= 400 then late[#late + 1] = b.scale end
    end
  end)
  Run(e, 900, 60, true)
  local function avg(t) local s = 0 for _, v in ipairs(t) do s = s + v end return #t > 0 and s / #t or 0 end
  print(string.format("  scale early %.2f, late %.2f (late samples %d, height %d yd)",
    avg(early), avg(late), #late, MJ.ScoreManager.ToYards(e.score.maxHeight)))
  check(#late == 0 or avg(late) < avg(early) - 0.2, "targets shrink with height")
end

-- 6. Missing the targets ends the game ---------------------------------------------
do
  local e = MJ.Engine.New(MakeRng(5))
  e:Start()
  local over
  e:SetListener(function(ev, r) if ev == "gameover" then over = r end end)
  Run(e, 20, 60, true)              -- climb a bit
  local targets = e.score.targets
  Run(e, 30, 60, false, 0)          -- then stop chasing targets (left edge)
  Run(e, 30, 60, false, C.FIELD_W)  -- and the right edge
  check(e.state == "gameover", "game over after missing targets")
  check(over and over.targets >= targets, "results reported")
end

-- 6b. After a miss Murky falls, faster and faster, back to the start ---------------
do
  local e = MJ.Engine.New(MakeRng(6))
  e:Start()
  local fellAt, landAt, overAt
  e:SetListener(function(ev)
    if ev == "fall" then fellAt = e.time elseif ev == "land" then landAt = e.time elseif ev == "gameover" then overAt = e.time end
  end)
  while e.time < 60 and e.score.targets < 25 and e.state == "playing" do e:Update(1 / 60, BotTarget(e)) end
  local height = e.murky.y
  local prevVy, accelerating, minCamFrac = 0, true, 1
  for _ = 1, 60 * 30 do
    if e.state ~= "playing" then break end
    e:Update(1 / 60, e.falling and e.murky.x or (e.murky.x < C.FIELD_W / 2 and C.FIELD_W or 0))
    if e.falling and e.state == "playing" then
      if e.murky.vy > prevVy + 0.001 then accelerating = false end
      prevVy = e.murky.vy
      local f = (e.murky.y - e.camera.y) / C.FIELD_H
      if f < minCamFrac then minCamFrac = f end
    end
  end
  check(fellAt ~= nil and overAt ~= nil and e.state == "gameover", "missing starts a fall that ends the run")
  check(landAt and fellAt < landAt and landAt < overAt, "the crash is told between the miss and the results")
  local dur = (overAt or 0) - (fellAt or 0)
  print(string.format("  fall from %.0f px took %.2f s", height, dur))
  check(dur <= C.FALL_TIME_MAX + 0.05 and dur >= C.FALL_TIME_MIN - 0.05, "fall time within bounds")
  check(accelerating, "the fall keeps speeding up")
  check(math.abs(e.murky.y - e:GroundCenter()) < 0.01, "lands back at the start")
  check(minCamFrac > -0.05, "the camera follows the fall")
  check(e.results.height > 0 and e.results.targets >= 20, "results keep the height reached")
  -- on the results screen Murky still walks on the snow after the mouse
  for _ = 1, 120 do e:Update(1 / 60, 60) end
  check(e.state == "gameover" and math.abs(e.murky.x - 60) < 2 and e.murky.y == e:GroundCenter(),
    "walks on the snow after the run")
  check(e:GetMurkyAnim() == "idle", "idle animation when standing")
end

-- 6c. The landing: Murky crashes and gets up, or Pepe catches it above the ground ----------
do
  local function Lose(rescue, seed)
    local e = MJ.Engine.New(MakeRng(seed))
    e.rescue = rescue
    e:Start()
    while e.time < 60 and e.score.targets < 15 and e.state == "playing" do e:Update(1 / 60, BotTarget(e)) end
    while e.time < 120 and e.state == "playing" and not e.falling and not e.landing do
      e:Update(1 / 60, e.murky.x < C.FIELD_W / 2 and C.FIELD_W or 0)
    end
    return e
  end
  local function Land(e)
    local r = { anims = {}, time = 0, low = math.huge, high = 0 }
    local x
    while e.state == "playing" and r.time < 10 do
      local anim = e:GetMurkyAnim()
      if r.anims[#r.anims] ~= anim then r.anims[#r.anims + 1] = anim end
      if e.landing then
        x = x or e.murky.x
        local h = e.murky.y - e:GroundCenter()
        if not r.caught then r.caught = h end
        if e.landing < C.RESCUE_BOB_TIME and h < r.low then r.low = h end
        if e.landing > 0 and not r.score then r.score = e.score.score end
        r.moved = r.moved or e.murky.x ~= x or e:Jump()
        r.time = r.time + 1 / 60
      end
      e:Update(1 / 60, 30)
    end
    r.kept = e.results and e.results.score == r.score
    r.list = table.concat(r.anims, " ")
    return r
  end
  local e = Lose(false, 6)
  local r = Land(e)
  check(r.list == "tumble splat push dizzy", "Murky spins, crashes and gets up (" .. r.list .. ")")
  check(math.abs(r.time - C.LAND_TIME) < 0.05 and r.caught == 0, "then the run ends")
  check(not r.moved and r.kept, "it can't move meanwhile, and the score stays")
  e = Lose(true, 6)
  r = Land(e)
  check(r.list == "tumble hang idle", "Pepe carries Murky (" .. r.list .. ")")
  check(math.abs(r.caught - C.RESCUE_H) < 0.01 and r.low > 20 and r.low < 30, "caught just above the ground")
  check(math.abs(r.time - C.RESCUE_TIME) < 0.05 and e.murky.y == e:GroundCenter(), "and is set down on it")
  check(not r.moved and r.kept, "the rescue changes no score")
  -- a pause freezes it; a new game clears it
  e = Lose(false, 6)
  while not e.landing do e:Update(1 / 60, 30) end
  e:Pause()
  local t = e.landing
  e:Update(1, 30)
  check(e.landing == t, "a pause freezes the landing")
  e:Resume()
  e:Start()
  check(not e.landing and not e.falling and e:Jump(), "a new game in the middle of it")
  -- lower than where Pepe waits, or straight onto the ground
  for _, h in ipairs({ 60, 0 }) do
    e = MJ.Engine.New(MakeRng(6))
    e.rescue = true
    e:Start()
    e.onGround, e.score.targets = false, 3
    e.murky.y = e:GroundCenter() + h
    e:StartFall(e:GroundCenter())
    r = Land(e)
    check(e.state == "gameover" and r.list == "hang idle" and r.low >= 0, "a rescue from " .. h .. " px (" .. r.list .. ")")
  end
end

-- 6c2. Pepe along: one save per run, his feathers and the extra jump --------------------------
do
  local every = C.FEATHER_TARGETS
  C.FEATHER_TARGETS = 10
  local function Miss(e) return e.murky.x < C.FIELD_W / 2 and C.FIELD_W or 0 end
  local saves, visible, skipped, went, reached, shown, picked, overs, zonesUp = 0, true, true, 0, true, 0, 0, 0, true
  for seed = 1, 20 do
    local e = MJ.Engine.New(MakeRng(seed * 977))
    e.rescue = true
    local ev = {}
    e:SetListener(function(name) ev[name] = (ev[name] or 0) + 1 end)
    e:Start()
    while e.time < 120 and e.score.targets < 12 + seed do e:Jump() e:Update(1 / 60, BotTarget(e)) end
    e.feathers = 0
    local n = 0
    while e.state == "playing" and not e.saving and n < 60 * 60 do e:Update(1 / 60, Miss(e)) n = n + 1 end
    local score, targets, lastY = e.score.score, e.score.targets, e.lastTargetY
    while e.saving do
      e:Update(1 / 60, 30)
      local y = e.murky.y - e.camera.y
      if e.saving and e.saving > C.SAVE_CATCH_TIME and (y < 20 or y > C.FIELD_H - 20) then visible = false end
      if e:Jump() then visible = false end
    end
    skipped = skipped and e.score.score == score and e.score.targets == targets
    if e.lastTargetY > lastY + 2 * C.TARGET_GAP_MIN - 40 and e.murky.y > e.lastTargetY then went = went + 1 end
    n = 0
    while e.score.targets < targets + 25 and e.state == "playing" and not e.falling and n < 60 * 90 do
      e:Update(1 / 60, BotTarget(e))
      n = n + 1
    end
    reached = reached and e.score.targets >= targets + 25
    saves = saves + (ev.save or 0)
    shown, picked = shown + math.floor(e.score.targets / 10), picked + (ev.feather or 0)
    for i = 2, #e.zoneY do zonesUp = zonesUp and e.zoneY[i] > e.zoneY[i - 1] end
    e.feathers = 0
    n = 0
    while e.state == "playing" and n < 60 * 60 do e:Update(1 / 60, Miss(e)) n = n + 1 end
    if e.state == "gameover" and ev.save == 1 and ev.saved == 1 and ev.fall == 1 then overs = overs + 1 end
  end
  check(saves == 20 and overs == 20, "Pepe saves the first miss only (" .. saves .. ", " .. overs .. ")")
  check(visible and skipped, "carried in view, and the targets skipped give nothing")
  check(went == 20 and reached, "left over the second target up, and the run goes on (" .. went .. ")")
  print(string.format("  feathers picked up by a bot going for the targets: %d of %d", picked, shown))
  check(picked >= shown * 0.6 and zonesUp, "his feathers are on the way")

  -- picking one up: a bounce, no points
  local e = MJ.Engine.New(MakeRng(5))
  e.rescue = true
  e:Start()
  local at
  e:SetListener(function(name) if name == "feather" then at = { e.score.targets, e.score.score, e.bounceTime } end end)
  while e.time < 60 and e.score.targets < 5 do e:Jump() e:Update(1 / 60, BotTarget(e)) end
  local t, s = e.score.targets, e.score.score
  e.feather.cx, e.feather.y, e.feather.on = e.murky.x, e.murky.y, true
  e.murky.vy, e.murky.launchT = -100, 0
  e:Update(C.STEP * 1.01, nil)
  check(at and at[1] == t and at[2] == s and at[3] == 0 and e.feathers == 1 and not e.feather.on, "a feather bounces Murky and gives no points")
  -- spending it
  check(not e:Jump() and e.feathers == 1, "a double click spends nothing")
  e.bounceTime, e.murky.launchT, e.murky.vy = 1, 0, 450
  check(not e:Jump() and e.feathers == 1, "nor does a click while it rises faster than that")
  e.murky.vy = -300
  check(e:Jump() and e.feathers == 0 and e.score.score == s and e.bounceTime == 0, "a click in mid-air spends a feather")
  local y0, top = e.murky.y, 0
  e.targets.active, e.whelps.active = {}, {}
  for _ = 1, 90 do e:Update(1 / 60, nil) top = math.max(top, e.murky.y - y0) end
  check(math.abs(top - MJ.Physics.ApexHeight(C.GROUND_HOP_V)) < 3 or e.score.targets > t, "as high as the first jump")
  e.bounceTime = 1
  check(not e:Jump(), "without feathers there is no extra jump")
  -- landing on the snow is a miss too; a story chapter has none of this
  for _, chapter in ipairs({ false, 3 }) do
    e = MJ.Engine.New(MakeRng(5))
    e.rescue = not chapter
    e:Start(chapter or nil)
    e.onGround, e.score.targets, e.lastTargetY = false, 9, 120
    e.murky.y, e.murky.vy = e:GroundCenter() + 2, -150
    for i = #e.targets.active, 1, -1 do if e.targets.active[i].y < 125 then table.remove(e.targets.active, i) end end
    e:Update(1 / 30, nil)
    check((e.saving ~= nil) == not chapter and (e.landing ~= nil) == not not chapter, "on the snow: " .. (chapter and "a chapter ends" or "Pepe takes it up"))
    if not chapter then
      local low = math.huge
      while e.saving do e:Update(1 / 60, nil) low = math.min(low, e.murky.y) end
      check(low >= e:GroundCenter() and e.state == "playing", "without going under the ground")
      e:Start()
      check(not e.saved and e.feathers == 0 and not e.feather.on and #e.zoneY == 0, "a new run starts over")
    end
  end
  -- the results screen: Murky hops, the camera stays
  e:GameOver("fall")
  check(e:Jump() and not e:Jump(), "a hop on the results screen, one at a time")
  local cam, high, anims = e.camera.y, 0, {}
  for _ = 1, 60 * 3 do
    e:Update(1 / 60, 400)
    high = math.max(high, e.murky.y - e:GroundCenter())
    anims[e:GetMurkyAnim()] = true
  end
  check(high > 150 and e.murky.y == e:GroundCenter() and e.camera.y == cam and e.state == "gameover", "it comes back down")
  check(anims.crouch and anims.leap and anims.fall and not e.hopping, "with the jump's animation")
  C.FEATHER_TARGETS = every
end

-- 6d. The jump animation: a spring, a somersault with every whelp and with few targets ----------
do
  local order = { crouch = 1, leap = 2, flip = 3, rise = 4, apex = 5, fall = 6 }
  local targets, flips, whelps, whelpFlips, inOrder, ran = 0, 0, 0, 0, true, false
  for seed = 1, 20 do
    local e = MJ.Engine.New(MakeRng(seed * 17))
    e:Start()
    local last, flipped = 0, false
    e:SetListener(function(ev)
      if ev == "target" then
        targets = targets + 1
        if e.flip then flips = flips + 1 end
      elseif ev == "whelp" then
        whelps = whelps + 1
        if e.flip then whelpFlips = whelpFlips + 1 end
      end
    end)
    while e.time < 60 and e.state == "playing" and not e.falling do
      local since = e.bounceTime
      e:Update(1 / 60, BotTarget(e))
      if e.state ~= "playing" or e.falling then break end
      local anim = e:GetMurkyAnim()
      if e.bounceTime < since then last, flipped = 0, false end
      if anim == "run" and not e.onGround then ran = true end
      if order[anim] then
        if order[anim] < last then inOrder = false end
        last = order[anim]
        if anim == "flip" and not e.flip then inOrder = false end
      end
    end
  end
  check(inOrder and not ran, "crouch, leap, (flip), rise, apex and fall, and no running in the air")
  check(whelps > 10 and whelpFlips == whelps, "every whelp gives a somersault (" .. whelps .. ")")
  check(targets > 500 and flips > 0 and flips / targets < 0.1,
    string.format("few targets do (%d of %d)", flips, targets))
  -- the same bounce with and without it
  local a, b = MJ.Engine.New(MakeRng(1)), MJ.Engine.New(MakeRng(1))
  for _, e in ipairs({ a, b }) do e:Start(); e.onGround = false; e:Bounce(400, e == a) end
  for _ = 1, 30 do a:Step(C.STEP); b:Step(C.STEP) end
  check(a.murky.y == b.murky.y and a.murky.vy == b.murky.vy, "the somersault changes nothing but the drawing")
end

-- 7. Whelps double the score ------------------------------------------------------------
do
  local sm = MJ.ScoreManager.New()
  MJ.ScoreManager.AddTarget(sm)
  MJ.ScoreManager.AddTarget(sm)
  check(sm.score == 30, "10 + 20 points")
  MJ.ScoreManager.ApplyWhelp(sm)
  check(sm.score == 60 and sm.whelps == 1, "whelp x2")

  -- pearls: the first at a million, each one 250,000 dearer; a whelp doubles only the points
  local SM, M = MJ.ScoreManager, 1000000
  local function Is(score, pearls, points)
    local n, rest = SM.Split(score)
    return n == pearls and rest == points
  end
  check(Is(0, 0, 0) and Is(M - 1, 0, M - 1) and Is(M, 1, 0) and Is(2.25 * M - 1, 1, 1.25 * M - 1) and Is(2.25 * M, 2, 0)
    and Is(3.75 * M + 7, 3, 7), "what each pearl costs")
  local exact, total = true, 0
  for n = 1, 5000 do
    total = total + M + (n - 1) * 250000
    exact = exact and Is(total - 1, n - 1, M + (n - 1) * 250000 - 1) and Is(total, n, 0)
  end
  check(exact, "and none is off by one point")
  sm = SM.New()
  sm.score, sm.points = M - 10, M - 10
  local points, pearl = SM.AddTarget(sm)
  check(points == 10 and pearl and sm.pearls == 1 and sm.points == 0, "a target completes a pearl")
  sm.score = sm.score + 700000
  sm.points = 700000
  local newScore, second = SM.ApplyWhelp(sm)
  check(second and newScore == 2.4 * M and sm.pearls == 2 and sm.points == 150000, "a whelp doubles the points, not the pearls, and the rest is kept")
  check(not select(2, SM.ApplyWhelp(sm)) and sm.points == 300000, "without a pearl it says so")
  -- scores up to 1.0.2, when a whelp doubled everything
  local From = SM.FromDoubling
  check(From(547720) == 547720 and From(M) == M and From(nil) == nil, "under a million nothing changes")
  check(SM.Split(From(495868600)) == 4 and SM.Split(From(15073678340)) == 6 and SM.Split(From(1.48441101805703e21)) == 23, "old scores in pearls")
  local rising, last = true, 0
  for i = 0, 3000 do
    local now = From(M * 1.07 ^ i)
    rising, last = rising and now > last, now
  end
  check(rising, "and in the same order")

  -- in a real run, a whelp collision fires and doubles
  local caught = 0
  for seed = 1, 20 do
    local e = MJ.Engine.New(MakeRng(seed * 31))
    e:Start()
    e:SetListener(function(ev, _, newScore)
      if ev == "whelp" then caught = caught + 1 end
    end)
    -- bot that also chases whelps near its height
    local dt = 1 / 60
    for _ = 1, 60 * 120 do
      if e.state ~= "playing" then break end
      local x = BotTarget(e)
      for _, b in ipairs(e.whelps.active) do
        -- like a player: only go for a whelp while rising toward it
        if b.state == "fly" and e.murky.vy > 150 and b.y > e.murky.y
          and b.y - e.murky.y < 100 and math.abs(b.x - e.murky.x) < 140 then x = b.x end
      end
      e:Update(dt, x)
    end
  end
  print("  whelps caught by the bot in 20 runs: " .. caught)
  check(caught > 0, "whelps can be caught")
end

-- 8. Frame-rate independence ------------------------------------------------------------
do
  local function trajectory(fps)
    local e = MJ.Engine.New(MakeRng(1234))
    e:Start()
    e:Jump()
    local dt = 1 / fps
    local samples = {}
    local t, nextSample = 0, 0.5
    while t < 3.0 do
      e:Update(dt, 400)
      t = t + dt
      if t >= nextSample - 1e-9 then
        samples[#samples + 1] = { e.murky.x, e.murky.y }
        nextSample = nextSample + 0.5
      end
    end
    return samples, e.score.targets
  end
  local a, ba = trajectory(30)
  local b, bb = trajectory(240)
  local maxErr = 0
  for i = 1, math.min(#a, #b) do
    maxErr = math.max(maxErr, math.abs(a[i][1] - b[i][1]), math.abs(a[i][2] - b[i][2]))
  end
  print(string.format("  30 vs 240 FPS: max position difference %.2f px", maxErr))
  check(maxErr < 15, "same trajectory at 30 and 240 FPS")
  check(ba == bb, "same targets hit at 30 and 240 FPS")
end

-- 9. Hitch protection: a 5 s frame advances at most MAX_FRAME --------------------------
do
  local e = MJ.Engine.New(MakeRng(3))
  e:Start()
  e:Update(5, 290)
  check(math.abs(e.time - C.MAX_FRAME) < C.STEP + 1e-9, "long frame clamped")
end

-- 10. Pause stops the simulation ---------------------------------------------------------
do
  local e = MJ.Engine.New(MakeRng(4))
  e:Start()
  e:Jump()
  e:Update(0.1, 290)
  e:Pause()
  local y, t = e.murky.y, e.time
  e:Update(1, 100)
  check(e.state == "paused" and e.murky.y == y and e.time == t, "paused engine does not move")
  e:Resume()
  e:Update(0.1, 290)
  check(e.time > t, "resumes")
end

-- 11. Record ------------------------------------------------------------------------------
do
  local best = {}
  local isNew = MJ.ScoreManager.CommitRecord(best, { score = 100, targets = 3, whelps = 0, height = 12 }, 1)
  check(isNew and best.score == 100 and best.games == 1, "first record")
  isNew = MJ.ScoreManager.CommitRecord(best, { score = 50, targets = 2, whelps = 0, height = 20 }, 2)
  check(not isNew and best.score == 100 and best.bestHeight == 20 and best.games == 2, "lower score keeps record")
end

-- 12. Camera keeps Murky on screen while climbing -------------------------------------
do
  local e = MJ.Engine.New(MakeRng(77))
  e:Start()
  local worstTop, worstBottom = 0, 1
  for _ = 1, 60 * 60 do
    if e.state ~= "playing" then break end
    e:Update(1 / 60, BotTarget(e))
    if e.state == "playing" and not e.falling then
      local f = (e.murky.y - e.camera.y) / C.FIELD_H
      if f > worstTop then worstTop = f end
      if e.score.targets > 3 and f < worstBottom then worstBottom = f end
    end
  end
  print(string.format("  murky screen position range %.2f .. %.2f of the field", worstBottom, worstTop))
  check(worstTop <= C.CAMERA_TOP_MARGIN + 0.01, "murky never leaves through the top")
end

-- 13. Zones: +1 every ZONE_TARGETS targets, capped at the route length ---------------
do
  local e = MJ.Engine.New(MakeRng(8))
  e:Start()
  check(e:GetZoneIndex(9) == 1, "first zone at the start")
  e.score.targets = MJ.Config.ZONE_TARGETS - 1
  check(e:GetZoneIndex(9) == 1, "same zone before ZONE_TARGETS targets")
  e.score.targets = MJ.Config.ZONE_TARGETS
  check(e:GetZoneIndex(9) == 2, "next zone after ZONE_TARGETS targets")
  e.score.targets = MJ.Config.ZONE_TARGETS * 20
  check(e:GetZoneIndex(9) == 9, "zone capped at the last one of the route")
  e.testMode = true
  e.score.targets = 25
  check(e:GetZoneIndex(9) == 3, "test mode: a new zone every TEST_ZONE_TARGETS targets")
  e.testMode = nil
  check(#MJ.Config.ZONE_ROUTES.Alliance == #MJ.Config.ZONE_ROUTES.Horde, "both routes have the same length")
end

-- 13b. Story mode: a chapter is a path of STORY_TARGETS targets that ends at its goal ---------------
do
  local PM, Story = MJ.PlatformManager, MJ.Story
  check(Story.COUNT == 10 and C.ZONE_ROUTES.Alliance[10] == "onyxia" and C.ZONE_ROUTES.Horde[10] == "onyxia",
    "ten chapters, the last one in Onyxia's Lair")

  -- the generated path: goal-th target is the goal, alone at the top, and nothing after it
  for _, chapter in ipairs({ 1, 10 }) do
    local pm = PM.New(MakeRng(chapter))
    PM.Reset(pm, C.FIELD_W / 2, 150, C.STORY_TARGETS, chapter * C.STORY_LEAD)
    local goals, last, top, reach = 0, nil, 0, true
    local prev
    for cam = 0, 60000, 200 do
      PM.Fill(pm, cam)
      for _, t in ipairs(pm.active) do
        if t.y > top then
          top = t.y
          if t.goal then goals = goals + 1; last = t end
        end
      end
      if pm.path == C.STORY_TARGETS and not prev then prev = #pm.active end
      if #pm.active > 5000 then reach = false break end
    end
    check(reach and goals == 1 and last.y == top and last.path == C.STORY_TARGETS and pm.path == C.STORY_TARGETS,
      "chapter " .. chapter .. ": the path ends at its only goal")
    check(last.swayAmp == 0 and not last.fork and last.w == C.GOAL_W, "chapter " .. chapter .. ": the goal stands still")
    check(#pm.active == prev, "chapter " .. chapter .. ": nothing is spawned after the goal")
  end

  -- a chapter starts harder than its zone in Arcade, and the difficulty never passes the maximum
  local harder = true
  do
    local e = MJ.Engine.New(MakeRng(3))
    e:Start()
    local arcade, zone = {}, 1
    arcade[1] = 0
    while e.state == "playing" and zone < 9 and e.time < 900 do
      e:Update(1 / 60, BotTarget(e))
      if e.progress >= zone * C.ZONE_TARGETS then
        zone = zone + 1
        arcade[zone] = e:GetDifficulty()
      end
    end
    check(zone == 9, "the bot reached Arcade's ninth zone")
    for i = 1, zone do
      if PM.Difficulty(i * C.STORY_LEAD) <= arcade[i] then harder = false end
    end
  end
  check(harder, "every chapter starts harder than its zone in Arcade")
  check(PM.Difficulty(10 * C.STORY_LEAD) == 1, "the last chapter is played at the maximum")

  -- a bot completes the first and the last chapter; the rest of the state follows the chapter
  for _, chapter in ipairs({ 1, 10 }) do
    local e = MJ.Engine.New(MakeRng(20 + chapter))
    local done
    e.listener = function(event, a) if event == "chapter" then done = a end end
    e:Start(chapter)
    check(e:GetZoneIndex(10) == chapter, "chapter " .. chapter .. " is played in its zone")
    Run(e, 600, 60, true)
    check(e.state == "won" and done and done.progress == C.STORY_TARGETS and done.score > 0,
      "the bot completes chapter " .. chapter .. " (" .. e.state .. ", " .. e.progress .. ")")
    check(e:GetZoneIndex(10) == chapter, "the zone does not change with the targets hit")
    local y, t = e.murky.y, e.time
    for _ = 1, 60 do e:Update(1 / 60, 10) end
    check(e.murky.y == y and e.time == t, "nothing moves after the goal")
    e:Start()
    check(e.chapter == nil and e.goal == nil and e.lead == 0 and e.targets.goal == nil and e.progress == 0,
      "Arcade after a chapter is endless again")
  end

  -- test mode: short chapters. Falling reports how far the goal was.
  local e = MJ.Engine.New(MakeRng(5))
  e.testMode = true
  e:Start(3)
  check(e.goal == C.TEST_ZONE_TARGETS, "test mode: 10 targets per chapter")
  Run(e, 120, 60, true)           -- (the bot clicks every frame: it flies up to the goal)
  check(e.state == "won" and e.progress == C.TEST_ZONE_TARGETS, "test mode: clicks in mid-air don't fly past the goal")
  e.testMode = nil
  e:Start(2)
  while e.progress < 5 and e.state == "playing" do e:Update(1 / 60, BotTarget(e)) end
  Run(e, 60, 60, false, 0)
  check(e.state == "gameover" and e.results.progress >= 5 and e.results.progress < C.STORY_TARGETS,
    "falling keeps how far Murky got")

  -- whelps above the goal don't carry Murky away from it
  e.testMode = true
  e:Start(1)
  e.testMode = nil
  while e.state == "playing" and not (e.targets.goalY and e.murky.y > e.targets.goalY) and e.time < 120 do
    e:Update(1 / 60, BotTarget(e))
  end
  check(e.state == "playing", "Murky gets above the goal")
  local score, whelps = e.score.score, e.score.whelps
  local w = MJ.WhelpManager.Spawn(e.whelps, e.camera.y, 1)
  w.x, w.baseY, w.w, w.h = e.murky.x, e.murky.y, 60, 60
  e:Step(C.STEP, e.murky.x)
  check(e.state == "playing" and MJ.Collision.BodyHits(e.murky, w), "(the whelp is on Murky)")
  check(e.score.whelps == whelps and e.score.score == score, "a whelp above the goal does nothing")

  -- progress
  local save = { done = 0, best = {}, seen = false }
  check(Story.Open(save) == 1 and not Story.IsFinished(save), "only chapter 1 is open at first")
  check(Story.Complete(save, 1, 500) and save.done == 1 and save.best[1] == 500 and Story.Open(save) == 2, "a chapter opens the next")
  check(not Story.Complete(save, 1, 300) and save.best[1] == 500 and save.done == 1, "a worse replay changes nothing")
  save.done = 9
  check(Story.Complete(save, 10, 1) and Story.IsFinished(save) and Story.Open(save) == 10, "the tenth chapter finishes the story")
  Story.Complete(save, 2, 1)
  check(save.done == 10, "a replay never loses progress")
end

-- 14. High Scores: sorted, ties below the older game, only the top 10 -----------------
do
  local SM, list = MJ.ScoreManager, {}
  check(SM.AddHighScore(list, { score = 0, height = 0, targets = 0, whelps = 0 }, 1) == nil and #list == 0,
    "a game with no points is not listed")
  check(SM.AddHighScore(list, { score = 100, height = 5, targets = 4, whelps = 0 }, 1, "elwynn") == 1, "first score rank 1")
  check(SM.AddHighScore(list, { score = 300, height = 9, targets = 7, whelps = 1 }, 2, "westfall") == 1, "higher score goes first")
  check(SM.AddHighScore(list, { score = 100, height = 6, targets = 4, whelps = 0 }, 3, "elwynn") == 3, "a tie goes below the older game")
  check(list[1].score == 300 and list[1].zone == "westfall" and list[1].date == 2 and list[2].date == 1, "entries keep their data")
  for i = 1, 20 do
    SM.AddHighScore(list, { score = 1000 + i, height = 1, targets = 1, whelps = 0 }, 10 + i)
  end
  check(#list == MJ.Config.HIGH_SCORES_MAX and list[1].score == 1020 and list[10].score == 1011, "only the top 10 are kept")
  check(SM.AddHighScore(list, { score = 50, height = 1, targets = 1, whelps = 0 }, 99) == nil and #list == 10,
    "a score below the top 10 is not listed")
  local sorted = true
  for i = 2, #list do if list[i].score > list[i - 1].score then sorted = false end end
  check(sorted, "the list stays sorted")
end

-- Leaderboard (guild and friends records) -----------------------------------------
do
  local LB = MJ.Leaderboard
  local r = LB.Check("48210", "512", "elwynn", "HUNTER", "1766000000", "abc123def")
  check(r and r.score == 48210 and r.height == 512 and r.class == "HUNTER" and r.id == "abc123def", "a record is read")
  check(LB.Check("0", "1", "elwynn") == nil and LB.Check("-1", "1", "elwynn") == nil, "no score: no record")
  check(LB.Check("1e16", "1", "elwynn") == nil and LB.Check("10", "1e8", "elwynn") == nil, "huge values refused")
  check(LB.Check("nan", "1", "elwynn") == nil and LB.Check("10", "x", "elwynn") == nil, "non-numbers refused")
  check(LB.Check("10", "1", "atlantis") == nil, "unknown zone refused")
  local odd = LB.Check("10.7", "3.2", "elwynn", "bad class!", "12", "no")
  check(odd and odd.score == 10 and odd.class == nil and odd.date == nil and odd.id == nil, "bad optional fields dropped")
  local back = LB.Decode(LB.Split(LB.Encode(r)))
  check(back and back.score == r.score and back.zone == r.zone and back.date == r.date and back.id == r.id,
    "encode/decode round trip")
  local big = LB.Decode(LB.Split(LB.Encode({ score = 1234567890123456, height = 1, zone = "elwynn" })))
  check(big and big.score == 1234567890123456, "big scores keep every digit on the wire")
  check(#LB.Split(string.rep("a\t", 40)) == 16, "split stops at 16 fields")
  check(LB.ValidName("Ramaseca") and not LB.ValidName("Trusted Individual") and not LB.ValidName("a|cff")
    and not LB.ValidName(""), "names checked")

  local store = {}
  check(LB.Remember(store, "Ramaseca", LB.Check(100, 10, "elwynn", nil, nil, "aaaaaa1"), "mine0001", 5),
    "a record is kept")
  check(not LB.Remember(store, "Ramaseca", LB.Check(50, 10, "elwynn"), "mine0001", 6) and store.Ramaseca.score == 100,
    "a lower score is not kept")
  LB.Remember(store, "Ramaseca", LB.Check(100, 10, "elwynn", "MAGE"), "mine0001", 7)
  check(store.Ramaseca.class == "MAGE", "a tie fills in the class")
  LB.Remember(store, "Ramalt", LB.Check(90, 10, "elwynn", nil, nil, "aaaaaa1"), "mine0001", 8)
  local function names()
    local t = {}
    for i, row in ipairs(LB.Rows(store, "Me")) do t[i] = row.name end
    return table.concat(t, ",")
  end
  check(names() == "Ramaseca" and LB.Count(store, "Me") == 1, "alts merge, showing the better game")
  LB.Remember(store, "Mallory", LB.Check(1, 1, "elwynn", nil, nil, "aaaaaa1"), "mine0001", 8)
  check(names() == "Ramaseca", "a copied install id takes no row")
  LB.Remember(store, "Mallory", LB.Check(999, 1, "elwynn", nil, nil, "aaaaaa1"), "mine0001", 8)
  check(names() == "Mallory" and store.Ramaseca.score == 100, "with a higher score it hides the row, but deletes nothing")
  check(LB.Rows(store, "Me", nil, function(n) return n ~= "Mallory" end)[1].name == "Ramaseca", "which is back once Mallory is gone")
  store.Mallory = nil
  local reset = {}
  LB.Remember(reset, "Bob", LB.Check(500, 1, "elwynn", nil, 1700000000, "bobbob1"), "mine0001", 1)
  LB.Remember(reset, "Bob", LB.Check(20, 1, "elwynn", nil, 1700000500, "bobbob1"), "mine0001", 2)
  check(reset.Bob.score == 20, "a later game with the same install id replaces a reset record")
  check(not LB.Remember(reset, "Bob", LB.Check(10, 1, "elwynn", nil, 1700000500), "mine0001", 3), "without an id it does not")
  check(not LB.Remember(store, "MyAlt", LB.Check(999, 10, "elwynn", nil, nil, "mine0001"), "mine0001", 9)
    and not store.MyAlt, "our own alts are not kept")
  LB.Remember(store, "Glub", LB.Check(100, 10, "elwynn", nil, 1700000000), "mine0001", 10)
  LB.Remember(store, "Zed", LB.Check(300, 10, "elwynn"), "mine0001", 11)
  local rows = LB.Rows(store, "Me", { score = 200, height = 5, zone = "elwynn" })
  check(#rows == 4 and rows[1].name == "Zed" and rows[2].own and rows[2].rank == 2, "rows ranked with our own")
  check(rows[3].name == "Glub" and rows[4].name == "Ramaseca", "a tie goes to the earlier game")
  check(LB.OwnRow(rows) == rows[2] and LB.Count(store, "Me") == 3, "own row and count")
  local shownRows = LB.Rows(store, "Me", nil, function(n) return n ~= "Zed" end)
  check(#shownRows == 2 and LB.Count(store, "Me", function(n) return n ~= "Zed" end) == 2, "a filter leaves rows out")
end

-- Flight times (Core/Flight.lua) ------------------------------------------------
do
  local F = MJ.Flight
  check(F.Key("A", "B") == "A>B" and F.Key(nil, "B") == nil and F.Key("A", "") == nil, "route keys need both names")
  local routes = {}
  check(not F.Record(routes, "A>B", 5) and not F.Record(routes, "A>B", 4000) and next(routes) == nil,
    "too short or too long flights are not kept")
  check(not F.Record(routes, nil, 60) and F.Record(routes, "A>B", 61.6) and routes["A>B"] == 62, "a flight's time is kept")
  check(F.Expected(routes, "A>B") == 62 and F.Expected(routes, "B>A") == nil and F.Expected(routes, nil) == nil,
    "known and unknown routes")
  routes["X>Y"] = "bad"
  check(F.Expected(routes, "X>Y") == nil, "a broken saved time is ignored")
  local p, left = F.Progress(62, 31)
  check(p == 0.5 and left == 31, "half way")
  p, left = F.Progress(62, 70)
  check(p == 1 and left == 0, "late flights stop at the end")
  check(F.Progress(nil, 10) == nil, "no progress without a known time")
  local fr = F.Fractions({ { 0, 0 }, { 0, 3 }, { 4, 3 } })
  check(fr and math.abs(fr[1] - 3 / 7) < 1e-9 and fr[2] == 1, "stops along the route by distance")
  check(F.Fractions({ { 0, 0 } }) == nil and F.Fractions({ { 0, 0 }, { 0, 0 } }) == nil and F.Fractions(nil) == nil,
    "no fractions without a route")
  local r = { ["A>B"] = 30 }
  local i, t = F.NextStop(r, "A", { "B", "C", "D" }, nil, nil, 10)
  check(i == 1 and t == 30, "next stop from a learned time")
  i = F.NextStop(r, "A", { "B", "C", "D" }, nil, nil, 40)
  check(i == nil, "past B with no time for C: can't tell")
  i, t = F.NextStop(r, "A", { "B", "C", "D" }, { 0.25, 0.5, 1 }, 200, 40)
  check(i == 2 and t == 100, "C's time from the whole route's by distance")
  i, t = F.NextStop(r, "A", { "B", "C", "D" }, { 0.25, 0.5, 1 }, 200, 150)
  check(i == 3 and t == 200, "past the last stop: the destination")
  check(F.NextStop(r, "A", {}, nil, nil, 1) == nil and F.NextStop(r, "A", nil, nil, nil, 1) == nil, "no stops")
  local line = { { 0, 0 }, { 0, 3 }, { 4, 3 } }
  check(F.Along(line, 0, 0) == 0 and F.Along(line, 4, 3) == 1, "along: origin and destination")
  check(math.abs(F.Along(line, 1, 1.5) - 1.5 / 7) < 1e-9, "along: a point beside the first leg")
  check(math.abs(F.Along(line, 2, 4) - 5 / 7) < 1e-9, "along: a point off the second leg")
  check(F.Along(line, -5, -5) == 0 and F.Along(line, 9, 3) == 1, "along: before and past the ends")
  check(F.Along({ { 1, 1 }, { 1, 1 } }, 1, 1) == nil and F.Along(line, nil, 1) == nil and F.Along(nil, 0, 0) == nil,
    "along: nothing without a route or a position")
  check(F.EstimateLeft(0.25, 30) == 90 and F.EstimateLeft(1, 30) == 0, "time left from how far along")
  check(F.EstimateLeft(0.01, 30) == nil and F.EstimateLeft(nil, 30) == nil and F.EstimateLeft(0.5, 0) == nil,
    "no estimate right after takeoff")
  check(F.Clock(0) == "0:00" and F.Clock(41.2) == "0:42" and F.Clock(62) == "1:02" and F.Clock(-3) == "0:00", "m:ss clock")

  -- route length, learned pace, live rate
  check(F.Length({ { 0, 0 }, { 0, 3 }, { 4, 3 } }) == 7, "length: the sum of the legs")
  check(F.Length({ { 0, 0 }, { 0, 0 } }) == nil and F.Length({ { 0, 0 } }) == nil and F.Length(nil) == nil
    and F.Length("x") == nil, "length: nothing for a point, a zero line or no route")
  check(F.Length({ { 0, 0 }, { "a", 1 } }) == nil and F.Length({ { 0, 0 }, false }) == nil
    and F.Length({ { 0, 0 }, { 1 } }) == nil, "length: a bad point gives nothing")
  local paces = { a = 100, low = 0.5, high = 2e6, str = "9", [7] = 1 }
  check(F.Pace(paces, "a") == 100 and F.Pace(paces, 7) == 1 and F.Pace(paces, "b") == nil, "pace: known and unknown maps")
  check(F.Pace(paces, "low") == nil and F.Pace(paces, "high") == nil and F.Pace(paces, "str") == nil,
    "pace: a saved value out of range or not a number is ignored")
  check(F.Pace(nil, "a") == nil and F.Pace("x", "a") == nil and F.Pace(paces, nil) == nil, "pace: no table or no map")
  local pc = {}
  check(F.RecordPace(pc, 1, 0.5, 50) and pc[1] == 100, "record pace: the first flight sets it")
  check(F.RecordPace(pc, 1, 1, 200) and math.abs(pc[1] - (100 * 0.6 + 200 * 0.4)) < 1e-9, "record pace: blended 60/40 with the known one")
  pc[2] = "bad"
  check(F.RecordPace(pc, 2, 1, 50) and pc[2] == 50, "record pace: a broken saved value is replaced")
  local before = pc[1]
  check(not F.RecordPace(pc, 1, 1, 5) and not F.RecordPace(pc, 1, 1, 4000) and pc[1] == before, "record pace: time outside the limits")
  check(not F.RecordPace(pc, 1, 0, 60) and not F.RecordPace(pc, 1, -1, 60) and not F.RecordPace(pc, 1, nil, 60)
    and not F.RecordPace(pc, 1, 1, nil) and not F.RecordPace(pc, nil, 1, 60) and pc[1] == before, "record pace: bad length, time or map")
  check(not F.RecordPace(pc, 3, 1e9, 60) and pc[3] == nil, "record pace: a pace under the minimum is dropped")
  check(not F.RecordPace(pc, 3, 1e-9, 60) and pc[3] == nil, "record pace: a pace over the maximum is dropped")
  local rate, counted = F.SmoothRate(nil, 0.02)
  check(rate == 0.02 and counted, "rate: the first sample is the rate")
  rate, counted = F.SmoothRate(0.02, 0.04)
  check(math.abs(rate - 0.026) < 1e-12 and counted, "rate: a new sample counts 30%")
  for _, bad in ipairs({ 0, -1, "x" }) do
    rate, counted = F.SmoothRate(0.02, bad)
    check(rate == 0.02 and not counted, "rate: ignores " .. tostring(bad))
  end
  rate, counted = F.SmoothRate(nil, nil)
  check(rate == nil and not counted, "rate: no sample, no rate")
  check(F.LeftByRate(0.5, 0.01) == 50 and F.LeftByRate(0, 0.5) == 2, "left by rate")
  check(F.LeftByRate(0.5, 0.01, 10) == 40 and F.LeftByRate(0.5, 0.01, 99) == 0, "left by rate keeps counting down")
  local _, off = F.Along({ { 0, 0 }, { 1, 0 } }, 0.5, 0.3)
  check(math.abs(off - 0.3) < 1e-9, "along also gives the distance off the route")
  check(F.LeftByRate(1, 0.01) == 0 and F.LeftByRate(1.2, 0.01) == 0, "left by rate: never negative")
  check(F.LeftByRate(nil, 0.01) == nil and F.LeftByRate(0.5, nil) == nil and F.LeftByRate(0.5, 0) == nil
    and F.LeftByRate(0.5, -1) == nil, "left by rate: nothing without a position or a positive rate")
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
  error("core tests failed")
end
