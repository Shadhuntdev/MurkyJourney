--[[
  MurkyJourney - Core/Engine.lua

  Game state machine and simulation loop (no WoW API).

  States: "menu" -> "playing" <-> "paused" -> "gameover" -> "playing" ...
  ("gameover" still takes Update(): Murky walks on the snow after the mouse,
  and hops on a click.)
  Story mode (Start(chapter)): touching the goal at the end of the path ends
  the chapter in the state "won", where nothing moves any more.

  While playing:
    - A run starts with Murky standing on the snow; it only jumps when
      the player clicks (engine:Jump()). Until the first target, landing on
      the snow puts it back on its feet, ready for another click.
    - Falling out of the bottom of the view does not end the run at once:
      Murky falls (faster and faster) all the way back to the start
      (self.falling), crashes and gets up (self.landing), and the run ends.
      With Pepe along (self.rescue, set by the controller) he catches Murky
      just above the ground and sets it down.

  Pepe along (self.rescue, Arcade only) also brings:
    - One save per run: the first miss does not end it. He catches Murky at
      once and carries it over the second target above (self.saving); the
      targets skipped give nothing. Then he flies off (self.saved).
    - Feathers: every FEATHER_TARGETS targets hit, one appears a bit further up
      the path (self.feather). Touching it bounces Murky and keeps it
      (self.feathers); it is not a target and gives no points.
    - An extra jump: a click in mid-air spends a feather.

  The UI calls engine:Update(elapsed, cursorX) from its single OnUpdate.
  The engine accumulates the elapsed time and advances the world in fixed
  STEP increments, so the game runs the same at 30 or 240 FPS.

  The UI is told about things that happened through a listener:
    listener(event, ...)  with events
      "start"
      "hop"                       jump from the ground (player click)
      "feather", x, y             a feather was picked up
      "spend", x, y               ...and spent on a jump in mid-air
      "save" / "saved"            Pepe catches Murky / lets it go, higher up
      "fall"                      missed: Murky falls back to the start
      "land"                      ...and crashes there, or Pepe catches it
      "target",  target, points       a target was hit
      "whelp",  whelp, newScore     a whelp was caught (x2)
      "pearl", x, y               the points of the last target or whelp completed a pearl
      "pause" / "resume"
      "gameover", results         results = ScoreManager.Results(...)
      "chapter", results          story mode: the goal was reached
]]
local _, MJ = ...
local C = MJ.Config
local Physics = MJ.Physics
local Collision = MJ.Collision
local Camera = MJ.Camera
local PM = MJ.PlatformManager
local BM = MJ.WhelpManager
local SM = MJ.ScoreManager

local Engine = {}
Engine.__index = Engine
MJ.Engine = Engine

-- rng: optional function returning a float in [0, 1) (defaults to math.random).
function Engine.New(rng)
  local e = setmetatable({}, Engine)
  e.rng = rng or math.random
  e.state = "menu"
  e.murky = Physics.NewBody(C.MURKY_W, C.MURKY_H)
  e.camera = Camera.New()
  e.targets = PM.New(e.rng)
  e.whelps = BM.New(e.rng)
  e.score = SM.New()
  e.time = 0
  e.acc = 0
  e.bounceTime = math.huge        -- seconds since the last bounce (for the animation)
  e.flip = false                  -- ...and whether it is a somersault
  e.lead = 0
  e.progress = 0
  e.zoneY = {}                    -- Arcade: height at which each zone was left behind
  e.feather = { cx = 0, y = 0, w = C.FEATHER_BOX, h = C.FEATHER_BOX, on = false }
  e:PlaceAtStart()
  return e
end

function Engine:SetListener(fn)
  self.listener = fn
end

function Engine:Emit(event, ...)
  if self.listener then
    self.listener(event, ...)
  end
end

function Engine:GroundCenter()
  return C.GROUND_Y + C.MURKY_H * 0.5
end

-- Murky standing on the snow in the middle of the field (menu pose).
function Engine:PlaceAtStart()
  local m = self.murky
  m.x = C.FIELD_W * 0.5
  m.y = self:GroundCenter()
  m.vx, m.vy, m.facing = 0, 0, 1
  Physics.StopLaunch(m)
  self.targetX = m.x
  self.onGround = true
  self.falling = false
  self.landing = nil              -- seconds since it crashed, or since Pepe caught it
  self.hopping = false            -- jumping on the results screen
  self.saving = nil               -- seconds since the miss Pepe saves it from
  self.saved = false              -- he did, this run
  self.feathers = 0
  self.feather.on = false
  for i = #self.zoneY, 1, -1 do
    self.zoneY[i] = nil
  end
  Camera.Reset(self.camera)
end

-- chapter: story mode, the chapter (1..Story.COUNT) to play; nil for Arcade.
function Engine:Start(chapter)
  self.chapter = chapter
  self.goal = chapter and (self.testMode and C.TEST_ZONE_TARGETS or C.STORY_TARGETS) or nil
  self.lead = chapter and chapter * C.STORY_LEAD or 0
  self.progress = 0               -- how far along the path the last target hit was
  self.time = 0
  self.acc = 0
  self.bounceTime, self.flip = math.huge, false
  self.lastTargetY = nil
  self:PlaceAtStart()             -- standing on the snow: the first jump waits for a click
  local m = self.murky

  SM.Reset(self.score)
  local firstY = self:GroundCenter() + Physics.ApexHeight(C.GROUND_HOP_V) * 0.72
  PM.Reset(self.targets, m.x, firstY, self.goal, self.lead)
  PM.Fill(self.targets, self.camera.y)
  BM.Reset(self.whelps)

  self.state = "playing"
  self:Emit("start")
end

-- Player click: jump from the snow (only before the first target, or on the
-- results screen, for fun). In mid-air it spends one of Pepe's feathers on the
-- same jump, but not while Murky already rises that fast (or in a double click). In test
-- mode (self.testMode) a click in mid-air bounces like a target, with no points,
-- but not above the goal of a story chapter: Murky would fly past it.
function Engine:Jump()
  local m = self.murky
  if self.state == "gameover" and not self.hopping then
    self.hopping = true
    self:Bounce(C.GROUND_HOP_V, false)
    return true
  end
  if self.state ~= "playing" or self.falling or self.landing or self.saving then
    return false
  end
  if self.onGround and self.score.targets == 0 then
    self.onGround = false
    self:Bounce(C.GROUND_HOP_V, false)
  elseif not self.onGround and self.feathers > 0 then
    if self.bounceTime < C.LAUNCH_TIME or m.vy >= C.GROUND_HOP_V then
      return false
    end
    self.feathers = self.feathers - 1
    self:Bounce(C.GROUND_HOP_V, false)
    self:Emit("spend", m.x, m.y)
    return true
  elseif self.testMode and not self.onGround and m.y < (self.targets.goalY or math.huge) then
    self:Bounce(self:BounceSpeed(m.y, m.y), false)
  else
    return false
  end
  self:Emit("hop")
  return true
end

function Engine:Bounce(v, flip)
  Physics.Impulse(self.murky, v)
  self.bounceTime, self.flip = 0, flip
end

-- Waiting on the snow for the first click?
function Engine:IsWaitingForJump()
  return self.state == "playing" and self.onGround and self.score.targets == 0
end

function Engine:Pause()
  if self.state == "playing" then
    self.state = "paused"
    self:Emit("pause")
  end
end

function Engine:Resume()
  if self.state == "paused" then
    self.state = "playing"
    self.acc = 0
    self:Emit("resume")
  end
end

-- Back to the title screen.
function Engine:Stop()
  self.state = "menu"
  self.chapter, self.goal, self.lead = nil, nil, 0
  PM.Reset(self.targets, C.FIELD_W * 0.5, 0)
  BM.Reset(self.whelps)
  SM.Reset(self.score)
  self:PlaceAtStart()
end

function Engine:IsRunning()
  return self.state == "playing"
end

-- elapsed: seconds since the last frame; cursorX: field X of the cursor (or nil).
function Engine:Update(elapsed, cursorX)
  local state = self.state
  if state ~= "playing" and state ~= "gameover" then
    return
  end
  if cursorX then
    self.targetX = cursorX
  end
  if elapsed > C.MAX_FRAME then
    elapsed = C.MAX_FRAME
  end
  local acc = self.acc + elapsed
  local step = C.STEP
  if state == "gameover" then
    -- results screen: Murky can still walk on the snow after the mouse
    while acc >= step do
      self:StepGround(step)
      acc = acc - step
    end
    self.acc = acc
    return
  end
  while acc >= step do
    self:Step(step)
    acc = acc - step
    if self.state ~= "playing" then
      acc = 0
      break
    end
  end
  self.acc = acc
end

-- One fixed physics step.
function Engine:Step(dt)
  self.time = self.time + dt
  local m = self.murky
  local sm = self.score
  local half = m.w * 0.5

  local ground = self:GroundCenter()

  if self.landing then
    self:StepLanding(dt, ground)
    return
  end
  if self.saving then
    self:StepSave(dt, ground)
    return
  end

  -- 1. Murky movement
  Physics.FollowX(m, self.targetX, dt, half, C.FIELD_W - half)
  self.bounceTime = self.bounceTime + dt

  if self.falling then
    self:StepFall(dt, ground)
    return
  end

  if self.onGround then
    m.y, m.vy = ground, 0
  else
    Physics.ApplyGravity(m, dt)
  end

  -- 2. Ground: stand and wait for a click until the first target; afterwards
  --    landing on the snow ends the run
  if not self.onGround and m.y <= ground and m.vy <= 0 then
    m.y, m.vy = ground, 0
    Physics.StopLaunch(m)
    if sm.targets > 0 then
      if self.rescue and not self.saved then
        self:StartSave(C.SAVE_CATCH_TIME)
      else
        self:StartLanding(ground, "ground")
      end
      return
    end
    self.onGround = true
  end

  -- 3. World: target sway/animations, whelps
  local difficulty = PM.Difficulty(m.y - ground + self.lead)
  PM.Update(self.targets, dt, self.time, self.camera.y)
  BM.Update(self.whelps, dt, self.camera.y, sm.targets >= C.WHELP_MIN_TARGETS, difficulty)

  -- 4. Collisions (at most one target per step)
  local targets = self.targets.active
  for i = 1, #targets do
    local b = targets[i]
    if b.state == "idle" and Collision.BodyHits(m, b) then
      b.state = "hit"
      b.t = 0
      -- (siblings of a fork, almost at the same height, do not count as "above")
      self:Bounce(self:BounceSpeed(m.y, b.y + C.SIBLING_DY), self.rng() < C.JUMP_FLIP_CHANCE)
      self.lastTargetY = b.y
      if b.path > self.progress then self.progress = b.path end
      local points, pearl = SM.AddTarget(sm)
      if not self.chapter and sm.targets % self:ZoneTargets() == 0 then
        self.zoneY[#self.zoneY + 1] = m.y
      end
      if self.rescue and sm.targets % (self.testMode and C.TEST_ZONE_TARGETS or C.FEATHER_TARGETS) == 0 then
        self:PlaceFeather(b.y + C.SIBLING_DY)
      end
      self:Emit("target", b, points)
      if pearl then self:Emit("pearl", m.x, m.y) end
      if b.goal then
        SM.UpdateHeight(sm, m.y - ground)
        self:Finish("won", "chapter")
        return
      end
      break
    end
  end

  local whelps = self.whelps.active
  for i = 1, #whelps do
    local b = whelps[i]
    -- (none above a chapter's goal: with no targets left, two in a row would carry Murky away from it)
    if b.state == "fly" and m.y < (self.targets.goalY or math.huge) and Collision.BodyHits(m, b) then
      b.state = "hit"
      b.t = 0
      self:Bounce(self:BounceSpeed(m.y, m.y), true)
      local newScore, pearl = SM.ApplyWhelp(sm)
      self:Emit("whelp", b, newScore)
      if pearl then self:Emit("pearl", m.x, m.y) end
      break
    end
  end

  local feather = self.feather
  if feather.on and Collision.BodyHits(m, feather) then
    self:Bounce(self:BounceSpeed(m.y, m.y), false)
    self:TakeFeather()
  end

  -- 5. Height, camera
  SM.UpdateHeight(sm, m.y - ground)
  Camera.Update(self.camera, m.y, dt, self.lastTargetY)

  -- 6. Fell out of the bottom of the view: saved by Pepe, or all the way back to the start
  if m.y + m.h * 0.5 < self.camera.y then
    if self.rescue and not self.saved then
      self:StartSave(0)
    else
      self:StartFall(ground)
    end
  end
end

-- A feather between the second and third targets of the path above aboveY.
function Engine:PlaceFeather(aboveY)
  local list, count = self:PathAbove(aboveY)
  if count < 3 then
    return
  end
  local f = self.feather
  f.cx, f.y = (list[2].cx + list[3].cx) * 0.5, (list[2].y + list[3].y) * 0.5
  f.on = true
end

function Engine:TakeFeather()
  local f = self.feather
  f.on = false
  self.feathers = self.feathers + 1
  self:Emit("feather", f.cx, f.y)
end

-- Pepe's save, once per run. t: 0 out of the view, SAVE_CATCH_TIME when Murky is
-- already on the ground.
function Engine:StartSave(t)
  local m = self.murky
  Physics.StopLaunch(m)
  self.saved, self.saving = true, t
  -- (the path is always spawned further up than this)
  local to = self:PathAbove(self.lastTargetY + C.SIBLING_DY)[C.JUMP_TARGETS]
  self.saveX, self.saveY = to.cx, to.y
  self.caughtX, self.caughtY = m.x, m.y
  self:Emit("save")
end

function Engine:StepSave(dt, ground)
  local m = self.murky
  local t = self.saving + dt
  self.saving = t
  PM.Update(self.targets, dt, self.time, self.camera.y)
  BM.Update(self.whelps, dt, self.camera.y, false, 0)
  local held = t - C.SAVE_CATCH_TIME
  if held < 0 then
    Physics.ApplyGravity(m, dt)
    if m.y < ground then m.y = ground end
    self.caughtX, self.caughtY = m.x, m.y
  elseif held < C.SAVE_DIP_TIME then
    m.vx, m.vy = 0, 0
    m.y = math.max(self.caughtY - C.SAVE_DIP_H * math.sin(held / C.SAVE_DIP_TIME * math.pi / 2), ground)
  else
    local k = (held - C.SAVE_DIP_TIME) / C.SAVE_RISE_TIME
    if k > 1 then k = 1 end
    local e = k * k * (3 - 2 * k)
    local from = math.max(self.caughtY - C.SAVE_DIP_H, ground)
    m.x = self.caughtX + (self.saveX - self.caughtX) * e
    m.y = from + (self.saveY + C.SAVE_OVER - from) * e
    if k == 1 then
      self.saving = nil
      self.savedAt, self.savedX, self.savedY = self.time, m.x, m.y
      self.lastTargetY = self.saveY
      self:Bounce(self:BounceSpeed(m.y, self.saveY + C.SIBLING_DY), false)
      if self.feather.on and self.feather.y > self.caughtY and self.feather.y < m.y then     -- carried past it: picked up on the way
        self:TakeFeather()
      end
      self:Emit("saved")
    end
  end
  Camera.FollowSave(self.camera, m.y, self.saveY, dt)
end

-- The fall back to the start takes FALL_TIME_BASE + height / FALL_TIME_PER_PX
-- seconds (clamped); the acceleration is picked so Murky gets there in
-- that time, speeding up the whole way.
function Engine:StartFall(ground)
  local m = self.murky
  self.falling = true
  Physics.StopLaunch(m)
  local floorY = ground + (self.rescue and C.RESCUE_H or 0)
  self.fallFloor = floorY
  local d = m.y - floorY
  self.fallTime, self.fallTotal = 0, 0
  if d <= 0 then                  -- already lower than where Pepe catches it
    self:Emit("fall")
    self:StartLanding(ground, "fall")
    return
  end
  local T = C.FALL_TIME_BASE + d / C.FALL_TIME_PER_PX
  if T < C.FALL_TIME_MIN then T = C.FALL_TIME_MIN elseif T > C.FALL_TIME_MAX then T = C.FALL_TIME_MAX end
  local v0 = m.vy < 0 and -m.vy or 0
  local a = 2 * (d - v0 * T) / (T * T)
  if a < C.GRAVITY then a = C.GRAVITY end
  self.fallAccel = a
  self.fallTotal = (math.sqrt(v0 * v0 + 2 * a * d) - v0) / a
  self:Emit("fall")
end

function Engine:StepFall(dt, ground)
  local m = self.murky
  self.fallTime = self.fallTime + dt
  m.vy = m.vy - self.fallAccel * dt
  m.y = m.y + m.vy * dt
  if m.y <= self.fallFloor then
    m.y = self.fallFloor
    self:StartLanding(ground, "fall")
  end
  Camera.FollowFall(self.camera, m.y, m.vy, dt)
end

function Engine:StartLanding(ground, reason)
  local m = self.murky
  m.vx, m.vy = 0, 0
  self.falling = false
  self.landing = 0
  self.landReason = reason
  self.caughtAt = m.y - ground
  self:Emit("land")
end

-- Height over the ground t seconds after Pepe caught Murky at height h.
local function RescueHeight(t, h)
  local dip, bob = math.min(h, C.RESCUE_DIP_H), C.RESCUE_BOB_H
  if t < C.RESCUE_DIP_TIME then
    return h - (h - dip) * math.sin(t / C.RESCUE_DIP_TIME * math.pi / 2)
  end
  local k
  if t < C.RESCUE_BOB_TIME then
    k = (t - C.RESCUE_DIP_TIME) / (C.RESCUE_BOB_TIME - C.RESCUE_DIP_TIME)
    return dip + (bob - dip) * k * k * (3 - 2 * k)
  elseif t < C.RESCUE_DOWN_TIME then
    k = (t - C.RESCUE_BOB_TIME) / (C.RESCUE_DOWN_TIME - C.RESCUE_BOB_TIME)
    return bob * (1 - k * k * (3 - 2 * k))
  end
  return 0
end

function Engine:StepLanding(dt, ground)
  local m = self.murky
  local t = self.landing + dt
  self.landing = t
  m.y = ground + (self.rescue and RescueHeight(t, self.caughtAt) or 0)
  Camera.FollowFall(self.camera, m.y, 0, dt)
  if t >= (self.rescue and C.RESCUE_TIME or C.LAND_TIME) then
    self.landing = nil
    self:GameOver(self.landReason)
  end
end

-- The JUMP_TARGETS + 1 lowest targets of the path still to hit above aboveY, in
-- order, and how many there are. No allocation: the list is reused.
function Engine:PathAbove(aboveY)
  local k = C.JUMP_TARGETS
  local list = self.bounceList
  if not list then
    list = {}
    self.bounceList = list
  end
  local count = 0
  local targets = self.targets.active
  for i = 1, #targets do
    local t = targets[i]
    if t.state == "idle" and not t.fork and t.y > aboveY then
      -- insert in order, keeping only the k + 1 lowest
      local pos = count + 1
      while pos > 1 and list[pos - 1].y > t.y do
        pos = pos - 1
      end
      if pos <= k + 1 then
        local last = count < k + 1 and count + 1 or k + 1
        for j = last, pos + 1, -1 do
          list[j] = list[j - 1]
        end
        list[pos] = t
        count = last
      end
    end
  end
  return list, count
end

-- Bounce speed so the apex lets Murky land on the JUMP_TARGETS-th target
-- of the path above aboveY, without ever touching the one after it.
-- refY: Murky height at the bounce.
function Engine:BounceSpeed(refY, aboveY)
  local k = C.JUMP_TARGETS
  local list, count = self:PathAbove(aboveY)
  if count < k then
    return C.TARGET_BOUNCE_V
  end
  local mh = C.MURKY_H * 0.5
  -- (Murky center when it stands on target t is t.y + mh + t.h / 2)
  local apex = list[k].y + mh + list[k].h * 0.5 + C.JUMP_MARGIN - refY
  if count > k then
    local nextT = list[k + 1]
    local cap = nextT.y - mh - nextT.h * 0.5 - C.JUMP_CAP_MARGIN - refY
    if cap < apex then apex = cap end
  end
  -- always enough to land on the next target
  local low = list[1].y + mh + list[1].h * 0.5 + C.JUMP_MARGIN - refY
  if apex < low then apex = low end
  local v = Physics.SpeedForApex(apex)
  if v > C.TARGET_BOUNCE_V then v = C.TARGET_BOUNCE_V end
  return v
end

-- After the run: walk on the snow (results screen), and hop. The camera stays.
function Engine:StepGround(dt)
  local m = self.murky
  local half = m.w * 0.5
  Physics.FollowX(m, self.targetX, dt, half, C.FIELD_W - half)
  self.bounceTime = self.bounceTime + dt
  if self.hopping then
    Physics.ApplyGravity(m, dt)
    if m.y > self:GroundCenter() or m.vy > 0 then
      return
    end
    self.hopping = false
  end
  m.y, m.vy = self:GroundCenter(), 0
end

function Engine:Finish(state, event, reason)
  self.state = state
  self.falling, self.landing = false, nil
  self.acc = 0
  self.results = SM.Results(self.score)
  self.results.reason = reason
  self.results.progress = self.progress
  self:Emit(event, self.results)
end

function Engine:GameOver(reason)
  self:Finish("gameover", "gameover", reason)
end

-- Murky animation:
--   "idle"  title screen, or standing still on the snow (also on the results screen)
--   "run"   run cycle while moving sideways (the sprite is flipped by direction)
--   "tumble"  spinning out of control after a miss
--   "splat" / "push" / "dizzy"  the crash and getting up; "hang"  held by Pepe
--   "crouch" / "leap" / "flip"  the start of a jump: squashed, stretched, somersault
--   "rise" / "apex" / "fall"  the rest of it, by vertical speed
function Engine:GetMurkyAnim()
  local m = self.murky
  if self.state == "menu" then
    return "idle"
  end
  if self.falling then
    return "tumble"
  end
  if self.saving then
    return self.saving < C.SAVE_CATCH_TIME and "tumble" or "hang"
  end
  local t = self.landing
  if t and self.rescue then
    return t < C.RESCUE_DOWN_TIME and "hang" or "idle"
  elseif t then
    return t < C.SPLAT_TIME and "splat" or t < C.PUSH_TIME and "push" or "dizzy"
  end
  if self.state == "gameover" and not self.hopping and m.y > self:GroundCenter() + 0.5 then
    return "fall"
  end
  if self.onGround or (self.state == "gameover" and not self.hopping) then
    if m.vx >= C.RUN_ANIM_MIN_VX or m.vx <= -C.RUN_ANIM_MIN_VX then
      return "run"
    end
    return "idle"
  end
  if self.state == "won" then
    return "apex"
  end
  t = self.bounceTime
  if t < C.JUMP_CROUCH_TIME then
    return "crouch"
  elseif t < C.JUMP_LEAP_TIME then
    return "leap"
  elseif self.flip and t < C.JUMP_FLIP_TIME then
    return "flip"
  end
  if m.vy > C.APEX_VY then
    if t < C.JUMP_LEAP_LONG then
      return "leap"
    end
    return "rise"
  elseif m.vy < -C.APEX_VY then
    return "fall"
  end
  return "apex"
end

function Engine:ZoneTargets()
  return self.testMode and C.TEST_ZONE_TARGETS or C.ZONE_TARGETS
end

-- Zone of the run: 1 at the start, +1 every ZONE_TARGETS targets
-- (TEST_ZONE_TARGETS in test mode), capped at routeLength (the last zone of
-- the route repeats). In story mode, the chapter's zone.
function Engine:GetZoneIndex(routeLength)
  if self.chapter then
    return self.chapter
  end
  local i = math.floor(self.score.targets / self:ZoneTargets()) + 1
  if routeLength and i > routeLength then
    i = routeLength
  end
  return i
end

-- Current difficulty 0..1 (for the HUD / debugging).
function Engine:GetDifficulty()
  return PM.Difficulty(self.murky.y - self:GroundCenter() + self.lead)
end
