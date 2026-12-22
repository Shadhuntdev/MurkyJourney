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
    ARTWORK       targets (0), the story's goal (1), whelps (2), Murky (4), Pepe on his head (5)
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

local sin, floor, random, exp = math.sin, math.floor, math.random, math.exp

local TARGET_POOL = 32
local WHELP_POOL = C.WHELP_MAX_ACTIVE + 2
local POPUP_POOL = 10
local SNOW_COUNT = 64
local WIND = 70          -- px/s sideways for the nearest flakes in a blizzard (zone.wind)
local GUST = 1.7         -- and they fall this much faster
local GROUND_H = 145         -- on-screen height of the ground / tree strips
local POPUP_TIME = 0.9

-- Murky frames: a 4-frame run cycle plus the jump animation (rise/apex/fall).
-- All face right; the renderer flips them with SetTexCoord.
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
}
-- The x2 bonus: a baby dragon (whelp), 4-frame wing flap.
local WHELP_TEX = {
  API.Asset("whelp_fly1"), API.Asset("whelp_fly2"), API.Asset("whelp_fly3"), API.Asset("whelp_fly4"),
}

-- Story mode: the goal of a chapter (Pepe's feather, his cage in the last one).
local FEATHER_TEX, CAGE_TEX = API.Asset("feather"), API.Asset("pepe_cage")
-- Pepe rides on Murky's head in Arcade once the story is finished: his size and
-- how far above Murky's center he sits, as fractions of Murky's sprite.
local PEPE_SIZE, PEPE_UP = 0.46, 0.5

local function Place(tex, layer, x, y)
  tex:SetPoint("CENTER", layer, "BOTTOMLEFT", x, y)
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
  pepe:SetTexture(API.Asset("pepe"))
  pepe:SetSize(C.MURKY_SPRITE * PEPE_SIZE, C.MURKY_SPRITE * PEPE_SIZE)
  pepe:Hide()
  self.pepe = pepe
  self.pepeFree = false        -- set by the controller: Pepe rides along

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
  self.zone = zone
  self.sky:SetTexture(zone.sky)
  self.trees:SetTexture(zone.far)
  self.ground:SetTexture(zone.ground)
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
  local index = engine:GetZoneIndex(#self.route)
  if index < self.zoneIndex then
    self:ResetZones(engine.chapter)     -- a new run started
  elseif index > self.zoneIndex then
    if self.fade then
      self.sky:SetTexture(self.zone.sky) -- finish the previous fade at once
    end
    self.zoneIndex = index
    local zone = Zones.Get(self.route[index])
    self.zone = zone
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
  local want = self.zone.snow and 1 or 0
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
  local blizzard = self.zone and self.zone.wind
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

-- The goal at the end of a chapter's path (b: its target, or nil).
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
  local goal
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
        local s = size * (1 + 0.45 * p)
        target:SetSize(s, s)
        target:SetAlpha(1 - p)
        Place(target, layer, b.cx, sy + 10 * p)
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
  self:DrawGoal(goal, camY)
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
  else
    path = MURKY_TEX[anim]
  end
  if path ~= self.murkyTex then
    tex:SetTexture(path)
    self.murkyTex = path
    self.murkyFacing = 0                -- re-apply the flip after a texture change
  end
  local facing = engine.state == "menu" and 1 or m.facing
  if facing ~= self.murkyFacing then
    if facing < 0 then
      tex:SetTexCoord(1, 0, 0, 1)
      self.pepe:SetTexCoord(1, 0, 0, 1)
    else
      tex:SetTexCoord(0, 1, 0, 1)
      self.pepe:SetTexCoord(0, 1, 0, 1)
    end
    self.murkyFacing = facing
  end
  local size = C.MURKY_SPRITE
  local y = m.y - camY + C.MURKY_SPRITE_OFFSET_Y
  tex:SetSize(size, size)
  Place(tex, self.layer, m.x, y)
  -- without clipping, hide it once it has fully left the field
  if not self.clipped and not OnScreen(y, size) then
    tex:Hide()
    self.pepe:Hide()
  else
    tex:Show()
    if self.pepeFree then
      Place(self.pepe, self.layer, m.x, y + size * PEPE_UP)
      self.pepe:Show()
    else
      self.pepe:Hide()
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
