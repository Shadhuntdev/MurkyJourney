--[[
  MurkyJourney - UI/GameRenderer.lua

  Draws the engine state into the play field. It owns fixed pools of textures
  created once (targets, whelps, popups, snowflakes) and only moves, resizes and
  shows/hides them every frame: no frame or texture is created while playing.

  Coordinates: textures are anchored by their CENTER to the field's
  BOTTOMLEFT at (worldX, worldY - camera.y). SetPoint with the same anchor
  point replaces the previous anchor, so no ClearAllPoints is needed per frame.

  Draw layers (bottom to top):
    BACKGROUND -8 sky, -7 next zone's sky (cross-fade), -6 far trees (parallax), -4 ground
    BORDER        target glows, back snowflakes
    ARTWORK       targets (0), the story's goal or Pepe's feather in Arcade (1), whelps (2), dust (3), Murky (4), Pepe (5), clods, stars and feathers (6)
    OVERLAY       ring flashes (ADD), front snowflakes, score popups
]]
local _, MJ = ...
local C = MJ.Config
local API = MJ.API
local Widgets = MJ.Widgets
local L = MJ.L
local Zones = MJ.Zones

local Renderer = {}
Renderer.__index = Renderer
MJ.GameRenderer = Renderer

local sin, cos, floor, random, exp = math.sin, math.cos, math.floor, math.random, math.exp
local min, max, rad = math.min, math.max, math.rad

local TARGET_POOL = 32
local WHELP_POOL = C.WHELP_MAX_ACTIVE + 2
local POPUP_POOL = 10
local SNOW_COUNT = 64
local WIND = 70          -- px/s sideways for the nearest flakes in a blizzard (zone.wind)
local GUST = 1.7         -- and they fall this much faster
local GROUND_H = 145         -- on-screen height of the ground / tree strips
local POPUP_TIME = 0.9

-- Murky frames: a 4-frame run cycle plus the jump animation.
-- All face right; the renderer mirrors and turns them with SetTexCoord (Turn).
local MURKY_TEX = {
  run = {
    API.Asset("murky_run1"), API.Asset("murky_run2"),
    API.Asset("murky_run3"), API.Asset("murky_run4"),
  },
  rise = API.Asset("murky_rise"),
  apex = API.Asset("murky_apex"),
  fall = API.Asset("murky_fall"),
  idle = { API.Asset("murky_idle1"), API.Asset("murky_idle2") },   -- breathing
  blink = API.Asset("murky_idle_blink"),
  -- the start of a jump, and losing (scripts/fall.py)
  crouch = API.Asset("murky_crouch"),
  leap = API.Asset("murky_leap"),
  flip = API.Asset("murky_tuck"),
  tumble = { API.Asset("murky_tumble1"), API.Asset("murky_tumble2") },
  splat = API.Asset("murky_splat"),
  push = API.Asset("murky_push"),
  dizzy = API.Asset("murky_dizzy"),
  hang = API.Asset("murky_hang"),
}
-- Those poses and Pepe flying are drawn smaller in their texture, so a turn
-- does not cut the corners. When Murky loses they always face right.
local POSE_PAD = 0.72
local LOSING = { tumble = true, splat = true, push = true, dizzy = true, hang = true }
-- The x2 bonus: a baby dragon (whelp), 4-frame wing flap.
local WHELP_TEX = {
  API.Asset("whelp_fly1"), API.Asset("whelp_fly2"), API.Asset("whelp_fly3"), API.Asset("whelp_fly4"),
}

-- Story mode: the goal of a chapter (Pepe's feather, his cage in the last one).
local FEATHER_TEX, CAGE_TEX = API.Asset("feather"), API.Asset("pepe_cage")
-- Pepe rides on Murky's head in Arcade once the story is finished: his size and
-- how far above Murky's center he sits, as fractions of Murky's sprite.
local PEPE_SIZE, PEPE_UP = 0.46, 0.5
local PEPE_TEX, PEPE_WING_UP, PEPE_WING_DOWN = API.Asset("pepe"), API.Asset("pepe_up"), API.Asset("pepe_down")
local PEPE_HOLD = 27            -- px from Murky's center up to Pepe's when he carries it
local PEPE_DIVE = 0.5           -- seconds: diving back at the end of the fall
local PEPE_THROWN = 0.2         -- thrown off the head on the first miss, before he dives after Murky

-- Pepe's feathers in Arcade: the one picked up flies to the counter, the one spent bursts
local PICK_TIME, SPEND_TIME, MINUS_TIME = 0.45, 0.6, 0.9
local BURST = 7
local COUNTER_W, COUNTER_H, COUNTER_ICON = 74, 34, 26

local LEAN_UP, LEAN_DOWN = 16, -10   -- degrees Murky leans at full sideways speed

-- The landing's particles (DrawLanding)
local JUMP_PUFF_TIME = 0.3
local PUFFS, CLODS, STARS, FEATHERS = 9, 12, 3, 4

local function Place(tex, layer, x, y)
  tex:SetPoint("CENTER", layer, "BOTTOMLEFT", x, y)
end

-- Turns a sprite (clockwise degrees) and then mirrors it if facing < 0, with the
-- texcoords of its four corners: the same in every client.
local function Turn(tex, degrees, facing)
  local a = rad(degrees)
  local c, s = cos(a) * 0.5, sin(a) * 0.5
  local cx = facing < 0 and -c or c
  local sx = facing < 0 and -s or s
  tex:SetTexCoord(0.5 - cx - s, 0.5 + sx - c, 0.5 - cx + s, 0.5 + sx + c,
    0.5 + cx - s, 0.5 - sx - c, 0.5 + cx + s, 0.5 - sx + c)
end

function Renderer.Create(field, clipped)
  local self = setmetatable({}, Renderer)
  self.clipped = clipped
  self.time = 0

  local layer = CreateFrame("Frame", nil, field)
  layer:SetAllPoints()
  layer:SetFrameLevel(field:GetFrameLevel() + 1)
  self.layer = layer

  -- Sky: cropped (not stretched) to the field aspect ratio
  local sky = layer:CreateTexture(nil, "BACKGROUND", nil, -8)
  sky:SetAllPoints()
  -- the next zone's sky fades in over the current one
  local skyNext = layer:CreateTexture(nil, "BACKGROUND", nil, -7)
  skyNext:SetAllPoints()
  skyNext:Hide()
  local aspect = C.FIELD_W / C.FIELD_H   -- the sky texture is square
  for _, tex in ipairs({ sky, skyNext }) do
    if aspect <= 1 then
      tex:SetTexCoord(0.5 - aspect / 2, 0.5 + aspect / 2, 0, 1)
    else
      local v = 1 / aspect              -- wider field: keep the full width, crop top and bottom
      tex:SetTexCoord(0, 1, 0.5 - v / 2, 0.5 + v / 2)
    end
  end
  self.sky = sky
  self.skyNext = skyNext

  local trees = layer:CreateTexture(nil, "BACKGROUND", nil, -6)
  trees:SetSize(C.FIELD_W, GROUND_H)
  self.trees = trees

  local ground = layer:CreateTexture(nil, "BACKGROUND", nil, -4)
  ground:SetSize(C.FIELD_W, GROUND_H)
  self.ground = ground

  -- Targets
  self.targetVis = {}
  for i = 1, TARGET_POOL do
    local glow = layer:CreateTexture(nil, "BORDER")
    glow:SetTexture(API.Asset("glow"))
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(0.85, 0.92, 1)
    local target = layer:CreateTexture(nil, "ARTWORK", nil, 0)
    target:SetTexture(API.Asset("target"))
    local ring = layer:CreateTexture(nil, "OVERLAY", nil, 0)
    ring:SetTexture(API.Asset("target_ring"))
    ring:SetBlendMode("ADD")
    glow:Hide()
    target:Hide()
    ring:Hide()
    self.targetVis[i] = { glow = glow, target = target, ring = ring }
  end

  -- The goal of a story chapter, with a golden halo; the cage hangs from a chain
  local goalGlow = layer:CreateTexture(nil, "BORDER")
  goalGlow:SetTexture(API.Asset("glow"))
  goalGlow:SetBlendMode("ADD")
  goalGlow:SetVertexColor(1, 0.78, 0.35)
  goalGlow:Hide()
  local goal = layer:CreateTexture(nil, "ARTWORK", nil, 1)
  goal:Hide()
  local chain = layer:CreateTexture(nil, "ARTWORK", nil, 0)
  API.SetColor(chain, 0.23, 0.17, 0.17, 1)
  chain:Hide()
  self.goalGlow, self.goal, self.chain = goalGlow, goal, chain

  -- Whelps
  self.whelpVis = {}
  for i = 1, WHELP_POOL do
    local tex = layer:CreateTexture(nil, "ARTWORK", nil, 2)
    tex:SetSize(C.WHELP_SPRITE, C.WHELP_SPRITE)
    tex:Hide()
    self.whelpVis[i] = { tex = tex, frame = 0, dir = 0 }
  end

  -- Murky
  local murky = layer:CreateTexture(nil, "ARTWORK", nil, 4)
  murky:SetSize(C.MURKY_SPRITE, C.MURKY_SPRITE)
  self.murky = murky
  self.murkyTex = nil
  self.murkyFacing = 1
  local pepe = layer:CreateTexture(nil, "ARTWORK", nil, 5)
  pepe:SetTexture(PEPE_TEX)
  pepe:SetSize(C.MURKY_SPRITE * PEPE_SIZE, C.MURKY_SPRITE * PEPE_SIZE)
  pepe:Hide()
  self.pepe = pepe
  self.pepeTex = PEPE_TEX
  self.pepeFree = false        -- set by the controller: Pepe rides along

  -- The landing: dust and clods in the color of the ground, stars, Pepe's feathers
  local function particles(n, asset, sub)
    local list = {}
    for i = 1, n do
      local tex = layer:CreateTexture(nil, "ARTWORK", nil, sub)
      tex:SetTexture(API.Asset(asset))
      tex:Hide()
      list[i] = { tex = tex, a = random(), b = random(), size = 5 + 5 * random() }
    end
    return list
  end
  self.puffs = particles(PUFFS, "puff", 3)
  self.clods = particles(CLODS, "clod", 6)
  self.stars = particles(STARS, "star", 6)
  self.jumpPuffs = particles(2, "puff", 0)     -- under the last target hit
  self.feathers = particles(FEATHERS, "feather", 6)
  self.landingShown = false
  self.burst = particles(BURST, "feather", 6)
  local ring = layer:CreateTexture(nil, "OVERLAY", nil, 0)
  ring:SetTexture(API.Asset("target_ring"))
  ring:SetBlendMode("ADD")
  ring:Hide()
  self.effectRing = ring
  self.effectT = math.huge           -- seconds since a feather was picked up or spent

  -- Counter of Pepe's feathers, in the top right corner (Arcade with Pepe)
  local counter = CreateFrame("Frame", nil, layer)
  counter:SetSize(COUNTER_W, COUNTER_H)
  counter:SetPoint("TOPRIGHT", -8, -8)
  Widgets.Panel(counter, "slot", { w = COUNTER_W, h = COUNTER_H })
  local icon = counter:CreateTexture(nil, "OVERLAY")
  icon:SetTexture(FEATHER_TEX)
  icon:SetPoint("CENTER", counter, "LEFT", 20, 0)
  icon:SetSize(COUNTER_ICON, COUNTER_ICON)
  local count = Widgets.Font(counter, 17, "OVERLAY", 1, 0.83, 0.35)
  count:SetPoint("CENTER", counter, "RIGHT", -24, 0)
  local minus = Widgets.Font(counter, 17, "OVERLAY", 1, 0.54, 0.44)
  minus:SetText("-1")
  minus:Hide()
  counter:Hide()
  self.counter, self.counterIcon, self.counterText, self.counterMinus = counter, icon, count, minus

  -- Snow (screen-space particles with parallax)
  self.snow = {}
  for i = 1, SNOW_COUNT do
    local depth = 0.25 + 0.75 * random()
    local front = depth > 0.82
    local tex = layer:CreateTexture(nil, front and "OVERLAY" or "BORDER", nil, front and 2 or 0)
    tex:SetTexture(API.Asset("glow"))
    local size = 3 + depth * 6
    tex:SetSize(size, size)
    tex:SetVertexColor(0.9, 0.95, 1, 0.35 + 0.5 * depth)
    self.snow[i] = {
      tex = tex,
      x = random() * C.FIELD_W,
      y = random() * C.FIELD_H,
      depth = depth,
      speed = 18 + 40 * depth,
      phase = random() * 6.28,
    }
  end
  self.lastCamY = 0

  -- Score popups
  self.popups = {}
  for i = 1, POPUP_POOL do
    local fs = Widgets.Font(layer, 16, "OVERLAY")
    fs:Hide()
    self.popups[i] = { fs = fs, t = 0, active = false, x = 0, y = 0 }
  end
  self.nextPopup = 1

  -- "Click to jump" hint while Murky waits on the snow
  local hint = Widgets.Font(layer, 15, "OVERLAY", 1, 0.85, 0.35)
  hint:SetPoint("CENTER", layer, "BOTTOM", 0, C.FIELD_H * 0.42)
  hint:SetText(L.CLICK_TO_JUMP)
  hint:Hide()
  self.hint = hint

  -- Zone name, always at the top of the field, as wide as half the field (SetZoneLabel)
  local zoneLabel = Widgets.Font(layer, 20, "OVERLAY", 1, 0.86, 0.45)
  zoneLabel:SetPoint("TOP", layer, "TOP", 0, -6)
  zoneLabel:SetAlpha(0.85)
  self.zoneLabel = zoneLabel

  self:ResetZones()
  return self
end

-- The zone name at the top: the font size is picked so it spans half the field.
function Renderer:SetZoneLabel(name)
  local label = self.zoneLabel
  label:SetFont(API.GetFontPath(), 20, "OUTLINE")
  label:SetText(name)
  local w = label:GetStringWidth()
  if w and w > 0 then
    label:SetFont(API.GetFontPath(), 20 * C.FIELD_W * 0.5 / w, "OUTLINE")
  end
end

-- Back to the first zone of the player's faction (new game), or to the zone of
-- a story chapter. The faction is read again each time, in case the window was
-- built on another character.
function Renderer:ResetZones(chapter)
  self.route = Zones.Route(API.PlayerFaction())
  self.zoneIndex = chapter or 1
  local zone = Zones.Get(self.route[self.zoneIndex])
  self.caged = self.zoneIndex == #self.route
  self.goal:SetTexture(self.caged and CAGE_TEX or FEATHER_TEX)
  self.zone = zone                 -- the zone reached
  self.view = zone                 -- the one on screen: also those passed on the way down
  self.fallIndex = nil
  self.sky:SetTexture(zone.sky)
  self.trees:SetTexture(zone.far)
  self.ground:SetTexture(zone.ground)
  local dust = zone.dust
  for i = 1, PUFFS do self.puffs[i].tex:SetVertexColor(dust[1], dust[2], dust[3]) end
  for i = 1, CLODS do self.clods[i].tex:SetVertexColor(dust[1], dust[2], dust[3]) end
  self:SetZoneLabel(zone.name)
  self.skyNext:Hide()
  self.fade = nil
  self.snowAlpha = zone.snow and 1 or 0
  for i = 1, #self.snow do
    self.snow[i].tex:SetAlpha(self.snowAlpha)
  end
end

-- Follows the engine's zone: cross-fades the sky and shows the zone name.
-- The ground and far trees keep the first zone: they are only seen at the
-- start (and when Murky falls all the way back to it).
function Renderer:UpdateZone(engine, elapsed)
  if self.fallIndex or engine.falling then
    self:DrawFallZones(engine)
  end
  local index = engine:GetZoneIndex(#self.route)
  if index < self.zoneIndex then
    self:ResetZones(engine.chapter)     -- a new run started
  elseif index > self.zoneIndex then
    if self.fade then
      self.sky:SetTexture(self.zone.sky) -- finish the previous fade at once
    end
    self.zoneIndex = index
    local zone = Zones.Get(self.route[index])
    self.zone, self.view = zone, zone
    self.skyNext:SetTexture(zone.sky)
    self.skyNext:SetAlpha(0)
    self.skyNext:Show()
    self.fade = 0
    self:SetZoneLabel(zone.name)
  end
  if self.fade then
    self.fade = self.fade + elapsed
    local k = self.fade / C.ZONE_FADE_TIME
    if k >= 1 then
      self.sky:SetTexture(self.zone.sky)
      self.skyNext:Hide()
      self.fade = nil
    else
      self.skyNext:SetAlpha(k)
    end
  end
  -- the snow fades in or out with the zone
  local want = self.view.snow and 1 or 0
  if self.snowAlpha ~= want then
    local step = elapsed / C.ZONE_FADE_TIME
    if self.snowAlpha < want then
      self.snowAlpha = self.snowAlpha + step > want and want or self.snowAlpha + step
    else
      self.snowAlpha = self.snowAlpha - step < want and want or self.snowAlpha - step
    end
    for i = 1, #self.snow do
      self.snow[i].tex:SetAlpha(self.snowAlpha)
    end
  end
end

-- On the way down Murky passes the zones it climbed, at the heights where it left
-- them (engine.zoneY): each sky fades into the one below. In a story chapter
-- there is only one.
function Renderer:DrawFallZones(engine)
  local bounds, y, last = engine.zoneY, engine.murky.y, #self.route
  if engine.chapter then
    return
  end
  local i = 1
  while i < last and bounds[i] and y > bounds[i] do
    i = i + 1
  end
  local top = i < last and bounds[i]
  if i ~= self.fallIndex then
    self.fallIndex = i
    self.fade = nil
    self.view = Zones.Get(self.route[i])
    self.sky:SetTexture(self.view.sky)
    self:SetZoneLabel(self.view.name)
    if top then
      self.skyNext:SetTexture(Zones.Get(self.route[i + 1]).sky)
    end
  end
  local k = top and 1 - (top - y) / C.FALL_ZONE_FADE or 0
  if k > 0 then
    self.skyNext:SetAlpha(k)
    self.skyNext:Show()
  else
    self.skyNext:Hide()
  end
end

-- Floating text at a world position (e.g. "+30" or "x2!").
function Renderer:Popup(text, x, y, big)
  local p = self.popups[self.nextPopup]
  self.nextPopup = self.nextPopup % POPUP_POOL + 1
  p.active = true
  p.t = 0
  p.x, p.y = x, y
  p.big = big
  p.fs:SetFont(API.GetFontPath(), big and 26 or 15, "OUTLINE")
  if big then
    p.fs:SetTextColor(1, 0.6, 0.2)
  else
    p.fs:SetTextColor(1, 0.92, 0.55)
  end
  p.fs:SetText(text)
  p.fs:Show()
end

function Renderer:ClearPopups()
  for _, p in ipairs(self.popups) do
    p.active = false
    p.fs:Hide()
  end
  self.effectT = math.huge
  self.effectRing:Hide()
  self.counterMinus:Hide()
  for _, p in ipairs(self.burst) do p.tex:Hide() end
end

-- A feather was picked up, or spent (spent) at a world position.
function Renderer:FeatherEffect(x, y, spent)
  self.effectT, self.effectX, self.effectY, self.effectSpent = 0, x, y, spent
end

-- The effect in progress and the counter.
function Renderer:DrawFeathers(engine, elapsed, camY)
  local counter = self.counter
  local shown = engine.rescue and engine.state ~= "menu" and true or false
  if shown ~= counter:IsShown() then
    counter:SetShown(shown)
  end
  if not shown and self.effectT == math.huge then
    return
  end
  if self.shownFeathers ~= engine.feathers then
    self.shownFeathers = engine.feathers
    self.counterText:SetText("×" .. engine.feathers)
    self.counterIcon:SetAlpha(engine.feathers > 0 and 1 or 0.4)
  end
  local t = self.effectT + elapsed
  self.effectT = t
  local spent = self.effectSpent
  local ring, minus, burst = self.effectRing, self.counterMinus, self.burst
  local size = COUNTER_ICON
  local k = t / SPEND_TIME
  if k < 1 then
    local w = spent and 26 + 60 * k or 30 + 70 * k
    ring:SetSize(w, spent and 18 + 26 * k or w)
    ring:SetAlpha(1 - k)
    self:Particle(ring, self.effectX, self.effectY - camY - (spent and 16 or 0))
  else
    ring:Hide()
  end
  for i = 1, BURST do
    local tex = burst[i].tex
    if spent and k < 1 then                       -- a handful of feathers under its feet
      local a, r = ((i - 1) / (BURST - 1) - 0.5) * 2.4, k ^ 0.5
      tex:SetSize(11, 11)
      tex:SetAlpha(1 - k * k)
      Turn(tex, 200 * k * (i % 2 * 2 - 1) + 50 * i, 1)
      self:Particle(tex, self.effectX + sin(a) * 52 * r, self.effectY - camY - 24 - cos(a) * 30 * r - 14 * k)
    elseif i == 1 and not spent and t < PICK_TIME then   -- to the counter
      local p = t / PICK_TIME
      local e = p * p * (3 - 2 * p)
      local x, y = self.effectX, self.effectY - camY
      tex:SetSize(C.FEATHER_SPRITE, C.FEATHER_SPRITE)
      tex:SetAlpha(1)
      Turn(tex, 360 * e, 1)
      self:Particle(tex, x + (C.FIELD_W - 8 - COUNTER_W + 20 - x) * e, y + (C.FIELD_H - 8 - COUNTER_H / 2 - y) * e)
    else
      tex:Hide()
    end
  end
  if spent and t < MINUS_TIME then
    minus:SetPoint("CENTER", counter, "BOTTOMRIGHT", -24, -10 - 14 * t)
    minus:SetAlpha(1 - t / MINUS_TIME)
    minus:Show()
  else
    minus:Hide()
    if not spent and t > PICK_TIME and t < PICK_TIME + 0.4 then
      size = size * (1 + 0.35 * sin((t - PICK_TIME) / 0.4 * math.pi))
    end
  end
  self.counterIcon:SetSize(size, size)
  if t > MINUS_TIME then
    self.effectT = math.huge
  end
end

-- Is a sprite of the given size at screen height sy (at least partly) visible?
local function OnScreen(sy, size)
  return sy > -size and sy < C.FIELD_H + size
end

function Renderer:DrawScenery(camY)
  local layer = self.layer
  -- ground scrolls with the world, far trees with parallax
  local gy = GROUND_H * 0.5 - camY
  if gy > -GROUND_H then
    Place(self.ground, layer, C.FIELD_W * 0.5, gy)
    self.ground:Show()
  else
    self.ground:Hide()
  end
  local ty = GROUND_H * 0.5 + 34 - camY * 0.3
  if ty > -GROUND_H then
    Place(self.trees, layer, C.FIELD_W * 0.5, ty)
    self.trees:Show()
  else
    self.trees:Hide()
  end
end

function Renderer:DrawSnow(elapsed, camY)
  if self.snowAlpha <= 0 then
    self.lastCamY = camY
    return
  end
  local H, W = C.FIELD_H + 20, C.FIELD_W
  local dCam = camY - self.lastCamY
  self.lastCamY = camY
  if dCam > H or dCam < -H then
    dCam = 0                         -- camera reset (new game): don't sweep the snow
  end
  local layer = self.layer
  local t = self.time
  local blizzard = self.view.wind
  local wind, fall = blizzard and WIND or 0, blizzard and GUST or 1
  for i = 1, #self.snow do
    local s = self.snow[i]
    -- falls by itself and moves down with the camera (parallax by depth)
    local y = s.y - s.speed * fall * elapsed - dCam * s.depth * 0.6
    if wind > 0 then
      s.x = s.x + wind * s.depth * elapsed
      if s.x > W + 10 then s.x = s.x - W - 20 end
    end
    if y < -10 then
      y = y + H
      s.x = random() * W
    elseif y > H - 10 then
      y = y - H
    end
    s.y = y
    local x = s.x + sin(t * 0.8 + s.phase) * 10 * s.depth
    Place(s.tex, layer, x, y)
  end
end

-- The goal at the end of a chapter's path (b: its target, or nil), or the feather
-- on the way in Arcade.
function Renderer:DrawGoal(b, camY)
  local size = self.caged and C.CAGE_SPRITE or C.FEATHER_SPRITE
  local sy = b and b.y - camY
  if not b or not OnScreen(sy, size * 1.5) then
    if self.goal:IsShown() then
      self.goal:Hide()
      self.goalGlow:Hide()
      self.chain:Hide()
    end
    return
  end
  local layer = self.layer
  local pulse = sin(self.time * 3)
  self.goal:SetSize(size, size)
  Place(self.goal, layer, b.cx, sy)
  self.goal:Show()
  local g = size * (3 + 0.2 * pulse)
  self.goalGlow:SetSize(g, g)
  self.goalGlow:SetAlpha(0.6 + 0.12 * pulse)
  Place(self.goalGlow, layer, b.cx, sy)
  self.goalGlow:Show()
  local top = sy + size * 0.45                -- the ring of the cage
  if self.caged and top < C.FIELD_H then
    self.chain:SetSize(3, C.FIELD_H - top)
    Place(self.chain, layer, b.cx, (C.FIELD_H + top) * 0.5)
    self.chain:Show()
  else
    self.chain:Hide()
  end
end

function Renderer:DrawTargets(engine, camY)
  local layer = self.layer
  local active = engine.targets.active
  local vis = self.targetVis
  local t = self.time
  local n = 0
  local goal, stepped
  for i = 1, #active do
    local b = active[i]
    local sy = b.y - camY
    local size = C.TARGET_SPRITE * b.scale
    if b.goal then
      goal = b
    elseif n < TARGET_POOL and OnScreen(sy, size * 1.5) then
      n = n + 1
      local v = vis[n]
      local target, glow, ring = v.target, v.glow, v.ring
      if b.state == "hit" then
        local p = b.t / C.TARGET_HIT_TIME
        if p > 1 then p = 1 end
        if b.t < C.JUMP_CROUCH_TIME then       -- it sinks under Murky's weight
          target:SetSize(size * 1.25, size * 0.62)
          target:SetAlpha(1)
          Place(target, layer, b.cx, sy - 3)
        else
          local s = size * (1 + 0.45 * p)
          target:SetSize(s, s)
          target:SetAlpha(1 - p)
          Place(target, layer, b.cx, sy + 10 * p)
        end
        if not stepped or b.t < stepped.t then stepped = b end
        local r = size * (0.9 + 1.7 * p)
        ring:SetSize(r, r)
        ring:SetAlpha(1 - p)
        Place(ring, layer, b.cx, sy)
        ring:Show()
        glow:Hide()
      else
        target:SetSize(size, size)
        target:SetAlpha(1)
        Place(target, layer, b.cx, sy)
        local g = size * 1.9
        glow:SetSize(g, g)
        glow:SetAlpha(0.22 + 0.08 * sin(t * 3 + b.phase))
        Place(glow, layer, b.cx, sy)
        glow:Show()
        ring:Hide()
      end
      target:Show()
    end
  end
  self:DrawGoal(goal or engine.feather.on and engine.feather or nil, camY)
  local k = stepped and stepped.t / JUMP_PUFF_TIME or 1
  for i = 1, 2 do
    local tex = self.jumpPuffs[i].tex
    if k < 1 then
      tex:SetSize(7 + 6 * k, 7 + 6 * k)
      tex:SetAlpha(0.85 * (1 - k))
      self:Particle(tex, stepped.cx + (i * 2 - 3) * (7 + 15 * k), stepped.y - camY - 3 - 5 * k)
    else
      tex:Hide()
    end
  end
  for i = n + 1, TARGET_POOL do
    local v = vis[i]
    if v.target:IsShown() then
      v.target:Hide()
      v.glow:Hide()
      v.ring:Hide()
    end
  end
end

function Renderer:DrawWhelps(engine, camY)
  local layer = self.layer
  local active = engine.whelps.active
  local vis = self.whelpVis
  local n = 0
  for i = 1, #active do
    local b = active[i]
    local sy = b.y - camY
    if n < WHELP_POOL and OnScreen(sy, C.WHELP_SPRITE) then
      n = n + 1
      local v = vis[n]
      local tex = v.tex
      -- wing flap: 4 frames, faster when caught
      local frame = (floor(b.t * (b.state == "hit" and C.WHELP_FPS_HIT or C.WHELP_FPS)) % 4) + 1
      if v.frame ~= frame then
        tex:SetTexture(WHELP_TEX[frame])
        v.frame = frame
        v.dir = 0                        -- re-apply the flip after a texture change
      end
      if v.dir ~= b.dir then
        if b.dir > 0 then
          tex:SetTexCoord(0, 1, 0, 1)
        else
          tex:SetTexCoord(1, 0, 0, 1)
        end
        v.dir = b.dir
      end
      tex:SetAlpha(b.state == "hit" and (1 - b.t / 0.8) or 1)
      Place(tex, layer, b.x, sy)
      tex:Show()
    end
  end
  for i = n + 1, WHELP_POOL do
    vis[i].tex:Hide()
  end
end

function Renderer:DrawMurky(engine, camY, elapsed)
  local m = engine.murky
  local tex = self.murky
  local anim = engine:GetMurkyAnim()
  local path
  -- Run cycle cadence: eases toward a target rate that depends on the speed,
  -- so the legs speed up (and slow down) gradually instead of jumping.
  local speed = m.vx < 0 and -m.vx or m.vx
  local wanted = C.RUN_FPS_MIN
  if anim == "run" then
    local k = speed / C.MAX_SPEED_X
    if k > 1 then k = 1 end
    wanted = C.RUN_FPS_MIN + (C.RUN_FPS_MAX - C.RUN_FPS_MIN) * k
  end
  local fps = self.runFps or C.RUN_FPS_MIN
  fps = fps + (wanted - fps) * (1 - exp(-C.RUN_FPS_ACCEL * elapsed))
  self.runFps = fps
  if anim == "run" then
    self.runPhase = (self.runPhase or 0) + elapsed * fps
    path = MURKY_TEX.run[floor(self.runPhase) % 4 + 1]
  elseif anim == "idle" then
    -- breathing loop with a blink every IDLE_BLINK_EVERY seconds
    local t = self.time
    if t % C.IDLE_BLINK_EVERY < C.IDLE_BLINK_TIME then
      path = MURKY_TEX.blink
    else
      path = MURKY_TEX.idle[floor(t / C.IDLE_BREATH_TIME) % 2 + 1]
    end
  elseif anim == "tumble" then
    path = MURKY_TEX.tumble[floor((engine.saving or engine.fallTime) * 9) % 2 + 1]
  else
    path = MURKY_TEX[anim]
  end
  if path ~= self.murkyTex then
    tex:SetTexture(path)
    self.murkyTex = path
  end
  local losing = LOSING[anim]
  local facing = (losing or engine.state == "menu") and 1 or m.facing
  self.murkyFacing = facing
  local size = C.MURKY_SPRITE
  local y = m.y - camY + C.MURKY_SPRITE_OFFSET_Y
  -- turn (degrees) and squash (its height); seat: Pepe's height over his place on the head
  local turn, squash, seat = 0, 1, 0
  local padded = losing
  if losing then
    local t = engine.saving and engine.saving - C.SAVE_CATCH_TIME or engine.landing
    if anim == "tumble" then
      t = engine.saving or engine.fallTime
      turn = (360 * (1.1 * t + 0.42 * t * t)) % 360
    elseif anim == "splat" then
      squash = 1 - 0.38 * exp(-9 * t) * cos(26 * t)
    elseif anim == "dizzy" then
      turn = 7 * sin((t - C.PUSH_TIME) * 30) * (C.LAND_TIME - t) / (C.LAND_TIME - C.PUSH_TIME)
    elseif anim == "hang" then
      if t < C.RESCUE_BOB_TIME then
        turn = 16 * sin(t * 15) * exp(-2.5 * t)
        squash = 1 + 0.22 * exp(-7 * t) * cos(16 * t)
      elseif engine.saving then
        turn = 6 * sin((t - C.RESCUE_BOB_TIME) * 7)
      else
        turn = 5 * sin((t - C.RESCUE_BOB_TIME) * 7) * (C.RESCUE_DOWN_TIME - t) / (C.RESCUE_DOWN_TIME - C.RESCUE_BOB_TIME)
      end
    end
  elseif anim ~= "idle" and anim ~= "run" then
    -- a jump: it leans the way it goes
    local t = engine.bounceTime
    local lean = min(speed / C.MAX_SPEED_X, 1) * (m.vy > 0 and LEAN_UP or LEAN_DOWN)
    if anim == "crouch" then
      squash = 1 - 0.24 * sin(t / C.JUMP_CROUCH_TIME * math.pi / 2)
      seat = -size * (1 - squash) - 6
      padded = true
    elseif anim == "leap" then
      local k = t - C.JUMP_CROUCH_TIME
      squash = 1 + 0.24 * exp(-9 * k) * cos(16 * k)
      turn = lean
      padded = true
    elseif anim == "flip" then
      local k = (t - C.JUMP_LEAP_TIME) / (C.JUMP_FLIP_TIME - C.JUMP_LEAP_TIME)
      turn = lean * (1 - k) + 360 * k * k * (3 - 2 * k)
      seat = 9 * sin(k * math.pi)
      padded = true
    elseif engine.state ~= "won" then
      turn = lean * min((m.vy < 0 and -m.vy or m.vy) / 200, 1)
    end
  end
  Turn(tex, turn, facing)
  local s = padded and size / POSE_PAD or size
  tex:SetSize(s * (2 - squash), s * squash)
  -- (squashed on something: the feet stay where they are)
  local onFeet = anim == "splat" or anim == "crouch"
  Place(tex, self.layer, m.x, onFeet and y - size * 0.5 * (1 - squash) or y)
  -- without clipping, hide it once it has fully left the field
  if not self.clipped and not OnScreen(y, size) then
    tex:Hide()
    self.pepe:Hide()
  else
    tex:Show()
    if self.pepeFree then
      self:DrawPepe(engine, m.x, y, seat)
    else
      self.pepe:Hide()
    end
  end
end

-- Pepe rides on Murky's head (x, y: Murky's center on the field; seat: px over
-- his place there, in a crouch or a somersault). On the first miss he is thrown
-- off, dives after Murky, carries it up (engine.saving) and flies away. When Murky
-- loses he comes back at the end of the fall, catches it, sets it down and sits on
-- its head again.
function Renderer:DrawPepe(engine, x, y, seat)
  local tex, size = self.pepe, C.MURKY_SPRITE * PEPE_SIZE
  local away
  local flap, turn = nil, 0        -- wing beats per second (0: wings up); nil: sitting
  local px, py = x, y + C.MURKY_SPRITE * PEPE_UP + seat
  local t = engine.landing
  if engine.falling then
    local dive = min(PEPE_DIVE, engine.fallTotal * 0.5)
    local left = engine.fallTotal - engine.fallTime
    if left < dive then
      local k = 1 - max(left, 0) / dive
      k = 1 - k * k                -- 1 far away, 0 at Murky
      flap, turn = 0, 62 * k
      px, py = x - 150 * k, y + PEPE_HOLD + (C.FIELD_H - y) * k
    else
      tex:Hide()
      return
    end
  elseif engine.saving then
    local s = engine.saving
    if s < PEPE_THROWN then
      local k = s / PEPE_THROWN
      flap, turn = 16, -200 * k
      px, py = x - 46 * k, py + 70 * k
    elseif s < C.SAVE_CATCH_TIME then
      local k = (s - PEPE_THROWN) / (C.SAVE_CATCH_TIME - PEPE_THROWN)
      k = 1 - k * k * (3 - 2 * k)          -- 1 far away, 0 at Murky
      flap, turn = 0, 50 * k
      px, py = x - 46 * k, y + PEPE_HOLD + 66 * k
    else
      flap = 16
      py = y + PEPE_HOLD
    end
  elseif t and t < C.RESCUE_DOWN_TIME then
    flap = t < C.RESCUE_BOB_TIME and 18 or 11
    py = y + PEPE_HOLD
  elseif t then
    local k = (t - C.RESCUE_DOWN_TIME) / (C.RESCUE_TIME - C.RESCUE_DOWN_TIME)
    flap = 11
    py = y + PEPE_HOLD + 9 * sin(k * math.pi) + (C.MURKY_SPRITE * PEPE_UP - PEPE_HOLD) * k
  elseif engine.saved and engine.state ~= "gameover" then
    local k = (engine.time - engine.savedAt) / C.SAVE_LEAVE_TIME     -- off to the farther side
    if k >= 1 then
      tex:Hide()
      return
    end
    away = engine.savedX > C.FIELD_W / 2 and -1 or 1
    flap, turn = 14, -14
    px = engine.savedX + away * (40 * k + 330 * k * k)
    py = engine.savedY - engine.camera.y + PEPE_HOLD + 30 * sin(3 * k) + 250 * k * k
  end
  local path = PEPE_TEX
  if flap then
    path = floor(self.time * flap) % 2 == 0 and PEPE_WING_UP or PEPE_WING_DOWN
    size = size * 1.1 / POSE_PAD
  end
  if path ~= self.pepeTex then
    tex:SetTexture(path)
    self.pepeTex = path
  end
  Turn(tex, turn, away or flap and 1 or self.murkyFacing)
  tex:SetSize(size, size)
  self:Particle(tex, px, py)
end

-- Places a texture at a point of the field; without clipping, only inside it.
function Renderer:Particle(tex, x, y)
  if self.clipped or (x > 0 and x < C.FIELD_W and y > 0 and y < C.FIELD_H) then
    Place(tex, self.layer, x, y)
    tex:Show()
  else
    tex:Hide()
  end
end

local function HideAll(list)
  for i = 1, #list do list[i].tex:Hide() end
end

-- Pepe's flying feathers, t seconds after he caught Murky; y: height of the first.
function Renderer:DrawCatch(t, x, y)
  local k = t / 1.5
  for i = 1, FEATHERS do
    local p = self.feathers[i]
    if t >= 0 and k < 1 then
      p.tex:SetSize(8, 8)
      p.tex:SetAlpha(1 - k)
      self:Particle(p.tex, x + (p.a * 2 - 1) * 34 + 7 * sin(t * 5 + i * 2), y - 10 * i - 50 * t)
    else
      p.tex:Hide()
    end
  end
end

-- Murky's crash (dust, clods, stars) or Pepe's rescue (feathers, a little dust
-- when it touches the ground). Everything follows engine.landing, so a pause freezes it.
function Renderer:DrawLanding(engine, camY)
  local t = engine.landing
  if engine.saving then
    self.landingShown = true
    self:DrawCatch(engine.saving - C.SAVE_CATCH_TIME, engine.caughtX, engine.caughtY - camY + 30)
    return
  end
  if not t then
    if self.landingShown then
      HideAll(self.puffs)
      HideAll(self.clods)
      HideAll(self.stars)
      HideAll(self.feathers)
      self.landingShown = false
    end
    return
  end
  self.landingShown = true
  local x, ground = engine.murky.x, C.GROUND_Y - 6 - camY    -- under Murky's feet
  if engine.rescue then
    self:DrawCatch(t, x, ground + 138)
    local k = (t - C.RESCUE_DOWN_TIME) / (C.RESCUE_TIME - C.RESCUE_DOWN_TIME)
    if k >= 0 then
      for i = 1, 2 do
        local tex, size = self.puffs[i].tex, 9 + 5 * k
        tex:SetSize(size, size)
        tex:SetAlpha(0.8 * (1 - k))
        self:Particle(tex, x + (i * 2 - 3) * (9 + 13 * k), ground + 4)
      end
    end
    return
  end
  local k = t / 0.75
  for i = 1, PUFFS do
    local tex = self.puffs[i].tex
    if k < 1 then
      local d = (i - 1) / (PUFFS - 1) * 2 - 1          -- -1 left .. 1 right
      local e = 1 - (1 - k) * (1 - k)
      tex:SetSize(12 + 18 * e, 12 + 18 * e)
      tex:SetAlpha(0.95 * (1 - k * k))
      self:Particle(tex, x + d * (14 + 44 * e), ground + 5 + (1 - (d < 0 and -d or d)) * 16 * e + 6 * e)
    else
      tex:Hide()
    end
  end
  for i = 1, CLODS do
    local p = self.clods[i]
    local up = 4 + (130 + 170 * p.b) * t - 420 * t * t
    if up > 0 then
      p.tex:SetSize(p.size, p.size)
      self:Particle(p.tex, x + (p.a * 2 - 1) * 150 * t, ground + up)
    else
      p.tex:Hide()
    end
  end
  local left = (C.LAND_TIME - t) / 0.2
  for i = 1, STARS do
    local tex = self.stars[i].tex
    if t > 0.12 then
      local a = t * 6 + i * 2.094
      local size = 9 - 2 * sin(a)
      tex:SetSize(size, size)
      tex:SetAlpha(left < 1 and max(left, 0) or 1)
      self:Particle(tex, x + 5 + 15 * cos(a), ground + (t < C.SPLAT_TIME and 24 or 43) + 4 * sin(a))
    else
      tex:Hide()
    end
  end
end

function Renderer:DrawPopups(elapsed, camY)
  local layer = self.layer
  for i = 1, POPUP_POOL do
    local p = self.popups[i]
    if p.active then
      p.t = p.t + elapsed
      if p.t >= POPUP_TIME then
        p.active = false
        p.fs:Hide()
      else
        local k = p.t / POPUP_TIME
        p.fs:SetAlpha(1 - k * k)
        p.fs:SetPoint("CENTER", layer, "BOTTOMLEFT", p.x, p.y - camY + 46 * k)
      end
    end
  end
end

-- Called every frame by the single OnUpdate in MurkyJourney.lua.
function Renderer:Draw(engine, elapsed)
  self.time = self.time + elapsed
  local camY = engine.camera.y
  self:UpdateZone(engine, elapsed)
  self:DrawScenery(camY)
  self:DrawSnow(elapsed, camY)
  self:DrawTargets(engine, camY)
  self:DrawWhelps(engine, camY)
  self:DrawMurky(engine, camY, elapsed)
  self:DrawLanding(engine, camY)
  self:DrawFeathers(engine, elapsed, camY)
  self:DrawPopups(elapsed, camY)
  self:DrawHint(engine)
end

function Renderer:DrawHint(engine)
  local hint = self.hint
  if engine:IsWaitingForJump() then
    hint:SetAlpha(0.65 + 0.35 * sin(self.time * 4))
    hint:Show()
  elseif hint:IsShown() then
    hint:Hide()
  end
end
