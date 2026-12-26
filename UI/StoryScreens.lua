--[[
  MurkyJourney - UI/StoryScreens.lua

  The screens of the story mode, over the play field (created once with the
  menu, like its overlays):
    - Introduction: three panels, shown the first time and from the map.
    - Map: the ten chapters, first at the bottom and Onyxia's Lair at the top;
      click an open one to pick it.
    - Chapter card: the chapter's line, while Murky waits for the first click.
    - Chapter done: Pepe's feather was found.
    - Ending: Pepe is free.
  Falling shows the results screen (Menu:ShowStoryFail).

  The scenes are pieces of the zones' textures, set when a screen opens (the
  faction picks the first zones).
]]
local _, MJ = ...
local C = MJ.Config
local API = MJ.API
local Widgets = MJ.Widgets
local Skins = MJ.Skins
local Story = MJ.Story
local Zones = MJ.Zones
local HUD = MJ.HUD
local L = MJ.L

local Screens = {}
Screens.__index = Screens
MJ.StoryScreens = Screens

local W, H = C.FIELD_W, C.FIELD_H
local GROUND_H = 145              -- the ground and far strips, as in UI/GameRenderer.lua
local FAR_UP = 34
local TEAL = { 0.25, 0.83, 0.74 }
local LOCKED = { 0.35, 0.35, 0.38 }
local THUMB_W, THUMB_H = 134, 66
local BOSS_W, BOSS_H = 264, 98
local MAP_W, MAP_H = 556, 594
-- the map's chapters, { center x, top } in the map: the path climbs in rows of three
local NODES = {
  { 98, 412 }, { 278, 412 }, { 458, 412 }, { 458, 294 }, { 278, 294 }, { 98, 294 },
  { 98, 176 }, { 278, 176 }, { 458, 176 }, { 278, 42 },
}

local function Route()
  return Zones.Route(API.PlayerFaction())
end

local function Sprite(parent, asset, size, x, y, layer, sub)
  local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
  t:SetTexture(API.Asset(asset))
  t:SetSize(size, size)
  t:SetPoint("CENTER", parent, "TOPLEFT", x, -y)
  return t
end

-- Shows the part of the sky texture seen in the field between x0, y0 and x1, y1 (from the top left).
local function CropSky(tex, x0, y0, x1, y1)
  tex:SetTexCoord(0.5 + (x0 - W / 2) / H, 0.5 + (x1 - W / 2) / H, y0 / H, y1 / H)
end

-- A window on a zone's scenery as the field shows it at the start: the w x h
-- area at (ox, oy) of the field. Returns a function that sets the zone.
local function Scene(parent, w, h, ox, oy)
  local sky = parent:CreateTexture(nil, "BACKGROUND", nil, -8)
  sky:SetAllPoints()
  CropSky(sky, ox, oy, ox + w, oy + h)
  local function strip(up, sub)
    local t = parent:CreateTexture(nil, "BACKGROUND", nil, sub)
    local top = H - up - GROUND_H
    local y0, y1 = math.max(oy, top), math.min(oy + h, top + GROUND_H)
    if y1 <= y0 then
      t:Hide()
      return t
    end
    t:SetPoint("TOPLEFT", 0, oy - y0)
    t:SetSize(w, y1 - y0)
    t:SetTexCoord(ox / W, (ox + w) / W, (y0 - top) / GROUND_H, (y1 - top) / GROUND_H)
    return t
  end
  local far, ground = strip(FAR_UP, -6), strip(0, -4)
  return function(zone)
    sky:SetTexture(zone.sky)
    far:SetTexture(zone.far)
    ground:SetTexture(zone.ground)
  end
end

-- Pepe sitting on somebody's head: sprite sizes as fractions of the carrier's.
local function MurkyAndPepe(parent, murky, pepe, size, x, y)
  Sprite(parent, pepe, size * 0.46, x, y - size * 0.5, "ARTWORK", 2)
  Sprite(parent, murky, size, x, y, "ARTWORK", 1)
end

-- game: controller with StartGame(chapter), ShowStory(), ShowStoryIntro(), CloseStoryIntro(), ShowMainMenu().
function Screens.Create(field, game)
  local self = setmetatable({}, Screens)
  self.game = game
  self:CreateIntro(field)
  self:CreateMap(game.window)
  self:CreateCard(field)
  self:CreateDone(field)
  self:CreateEnd(field)
  Skins.Register(function()
    if self.map:IsShown() then self:RefreshMap() end
  end)
  return self
end

function Screens:HideAll()
  self.intro:Hide()
  self.map:Hide()
  self.card:Hide()
  self.tips:Hide()
  self.done:Hide()
  self.ending:Hide()
end

-- (the chapter card is not an overlay: the game goes on under it)
function Screens:IsAnyShown()
  return self.intro:IsShown() or self.map:IsShown() or self.done:IsShown() or self.ending:IsShown()
end

---------------------------------------------------------------- introduction

local function Panel(parent, x, y, w, h, ox, oy, text)
  local p = CreateFrame("Frame", nil, parent)
  p:SetPoint("TOPLEFT", x, -y)
  p:SetSize(w, h)
  local set = Scene(p, w, h, ox, oy)
  local border = CreateFrame("Frame", nil, p)      -- a little larger: its round corners cover the scene's
  border:SetPoint("TOPLEFT", -3, 3)
  border:SetPoint("BOTTOMRIGHT", 3, -3)
  Widgets.Panel(border, nil)
  local band = p:CreateTexture(nil, "ARTWORK", nil, 4)
  band:SetPoint("BOTTOMLEFT", 1, 1)
  band:SetPoint("BOTTOMRIGHT", -1, 1)
  band:SetHeight(w > 300 and 34 or 52)
  API.SetColor(band, 0.02, 0.05, 0.1, 0.85)
  local fs = Widgets.Font(p, 14, "OVERLAY", 1, 0.95, 0.79)
  fs:SetPoint("CENTER", band, "CENTER", 0, 0)
  fs:SetWidth(w - 24)
  fs:SetText(text)
  return p, set
end

function Screens:CreateIntro(field)
  local f = MJ.Menu.Overlay(field, 0.7)
  self.intro = f
  local a, setA = Panel(f, 16, 16, 270, 256, 155, 372, L.STORY_INTRO_1)
  MurkyAndPepe(a, "murky_idle1", "pepe", 104, 135, 152)
  local b, setB = Panel(f, 294, 16, 270, 256, 150, 60, L.STORY_INTRO_2)
  Sprite(b, "pepe", 48, 150, 66, "ARTWORK", 2)
  Sprite(b, "whelp_fly1", 100, 130, 112, "ARTWORK", 1)
  local c, setC = Panel(f, 16, 282, 548, 286, 16, 268, L.STORY_INTRO_3)
  Sprite(c, "pepe_cage", 96, 104, 122, "ARTWORK", 1)
  self.setIntro = function()
    local zone = Zones.Get(Route()[1])
    setA(zone)
    setB(zone)
    setC(Zones.Get("onyxia"))
  end
  local go = Widgets.Button(f, L.TO_RESCUE, 240, 38, function() self.game:CloseStoryIntro() end, 17, "primary")
  go:SetPoint("BOTTOM", 0, 11)
  self.introButton = go
end

function Screens:ShowIntro()
  self.setIntro()
  self.intro:Show()
end

------------------------------------------------------------------------- map

function Screens:CreateMap(window)
  local f = MJ.Menu.FullOverlay(window)
  self.map = f
  local whole = MJ.Menu.Card(f, L.STORY_TITLE)
  -- the map keeps its size, in the middle of the card
  local card = CreateFrame("Frame", nil, whole)
  card:SetSize(MAP_W, MAP_H)
  card:SetPoint("CENTER")

  -- the path between the chapters
  local function line(x, y, w, h)
    local t = card:CreateTexture(nil, "ARTWORK")
    t:SetPoint("TOPLEFT", x, -y)
    t:SetSize(w, h)
    API.SetColor(t, 1, 0.82, 0.25, 0.45)
  end
  for i = 1, 8 do
    local a, b = NODES[i], NODES[i + 1]
    if a[2] == b[2] then
      line(math.min(a[1], b[1]) + THUMB_W / 2 + 6, a[2] + THUMB_H / 2, 34, 3)
    else
      line(a[1] - 1, b[2] + THUMB_H + 34, 3, a[2] - b[2] - THUMB_H - 38)
    end
  end
  line(457, 92, 3, 80)
  line(278 + BOSS_W / 2 + 6, 92, 41, 3)

  self.nodes = {}
  for i, pos in ipairs(NODES) do
    local boss = i == Story.COUNT
    local w, h = boss and BOSS_W or THUMB_W, boss and BOSS_H or THUMB_H
    local b = CreateFrame("Button", nil, card)
    b:SetSize(w, h)
    b:SetPoint("TOPLEFT", card, "TOPLEFT", pos[1] - w / 2, -pos[2])
    local edge = b:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("TOPLEFT", -3, 3)
    edge:SetPoint("BOTTOMRIGHT", 3, -3)
    local thumb = b:CreateTexture(nil, "BORDER")      -- under the badge
    thumb:SetAllPoints()
    local bottom = boss and 550 or 598
    CropSky(thumb, 0, bottom - W * h / w, W, bottom)
    local badge = Widgets.Badge(b, 24)
    badge:SetPoint("CENTER", b, "TOPLEFT", 2, -2)
    local feather = Sprite(b, boss and "pepe" or "feather", 26, w - 4, 4, "OVERLAY", 1)
    local name = Widgets.Text(b, 12, "text")
    name:SetPoint("TOP", b, "BOTTOM", 0, -6)
    name:SetWidth(boss and w or 170)
    b:SetScript("OnClick", function()
      if i <= self.open then
        API.PlayClick()
        self.picked = i
        self:RefreshMap()
      end
    end)
    self.nodes[i] = { button = b, edge = edge, thumb = thumb, badge = badge, feather = feather, name = name }
  end

  local best = Widgets.Text(card, 12, "gold")
  best:SetPoint("BOTTOM", 0, 58)
  self.mapBest = best
  local play = Widgets.Button(card, "", 290, 36, function() self.game:StartGame(self.picked) end, 16, "primary")
  play:SetPoint("BOTTOMLEFT", 28, 14)
  self.playButton = play
  local back = Widgets.Button(card, L.BACK, 196, 36, function() self.game:ShowMainMenu() end, 16)
  back:SetPoint("BOTTOMRIGHT", -28, 14)
  local intro = Widgets.Button(card, L.INTRO, 104, 24, function() self.game:ShowStoryIntro() end, 11)
  intro:SetPoint("TOPLEFT", 16, -16)
end

-- save: MurkyJourneyDB.story.
function Screens:ShowMap(save)
  self.save = save
  self.open = Story.Open(save)
  self.picked = math.min(save.done + 1, Story.COUNT)
  local route = Route()
  for i, node in ipairs(self.nodes) do
    local zone = Zones.Get(route[i])
    node.thumb:SetTexture(zone.sky)
    node.name:SetText(zone.name)
  end
  self:RefreshMap()
  self.map:Show()
end

function Screens:RefreshMap()
  local save, gold = self.save, Skins.Current().gold
  for i, node in ipairs(self.nodes) do
    local done, open = i <= save.done, i <= self.open
    local c = i == self.picked and TEAL or done and gold or LOCKED
    API.SetColor(node.edge, c[1], c[2], c[3], 1)
    node.badge:Set(i)
    node.badge.disc:SetVertexColor(c[1], c[2], c[3])
    local k = open and 1 or 0.3
    node.thumb:SetVertexColor(k, k, k)
    node.feather:SetShown(done)
    Widgets.SetRole(node.name, open and "text" or "muted")
  end
  self.playButton:SetLabel(L.PLAY_CHAPTER:format(self.picked))
  local best = save.best[self.picked]
  self.mapBest:SetText(best and L.CHAPTER_BEST:format(HUD.FormatScore(best)) or "")
end

---------------------------------------------------------------- chapter card

function Screens:CreateCard(field)
  local f = CreateFrame("Frame", nil, field)       -- (no mouse: a click goes to the field and jumps)
  f:SetFrameLevel(field:GetFrameLevel() + 8)
  f:SetSize(440, 150)
  f:SetPoint("TOP", 0, -104)              -- under the zone's name
  Widgets.Panel(f, "card", { w = 440, h = 150 })
  local title = Widgets.Text(f, 20, "gold")
  title:SetPoint("TOP", 0, -14)
  local text = Widgets.Text(f, 15, "text")
  text:SetPoint("TOP", 0, -46)
  text:SetWidth(400)
  text:SetSpacing(4)
  local goal = Widgets.Text(f, 13, "gold")
  goal:SetPoint("BOTTOM", 0, 14)
  self.card, self.cardTitle, self.cardText, self.cardGoal = f, title, text, goal
  f:Hide()

  -- What Pepe brings to Arcade, on the first run with him
  local tips = CreateFrame("Frame", nil, field)    -- (no mouse either)
  tips:SetFrameLevel(field:GetFrameLevel() + 8)
  tips:SetSize(450, 288)
  tips:SetPoint("TOP", 0, -48)
  Widgets.Panel(tips, "card", { w = 450, h = 288 })
  local head = Widgets.Text(tips, 22, "gold")
  head:SetPoint("TOP", 0, -16)
  head:SetText(L.TIPS_TITLE)
  for i, tip in ipairs({ { "pepe_up", 46, L.TIP_SAVE }, { "feather", 34, L.TIP_FEATHER }, { "murky_leap", 50, L.TIP_JUMP } }) do
    local y = -86 - (i - 1) * 74
    local art = tips:CreateTexture(nil, "ARTWORK")
    art:SetTexture(API.Asset(tip[1]))
    art:SetSize(tip[2], tip[2])
    art:SetPoint("CENTER", tips, "TOPLEFT", 48, y)
    local name = Widgets.Text(tips, 16, "title")
    name:SetPoint("BOTTOMLEFT", tips, "TOPLEFT", 88, y + 2)
    name:SetText(tip[3][1])
    local line = Widgets.Text(tips, 13, "text")
    line:SetPoint("TOPLEFT", tips, "TOPLEFT", 88, y - 3)
    line:SetWidth(346)
    line:SetJustifyH("LEFT")
    line:SetText(tip[3][2])
  end
  self.tips = tips
  tips:Hide()
end

function Screens:SetChapter(chapter, zone, goal)
  self.cardTitle:SetText(L.CHAPTER_N:format(chapter))
  self.cardText:SetText(L["STORY_" .. zone.id])
  self.cardGoal:SetText((chapter == Story.COUNT and L.STORY_GOAL_CAGE or L.STORY_GOAL):format(goal))
end

-- Called every frame by the addon's OnUpdate: a card is up until Murky jumps.
function Screens:Update(engine)
  local want = engine.chapter ~= nil and engine:IsWaitingForJump()
  if want ~= self.card:IsShown() then
    self.card:SetShown(want)
  end
  want = engine.rescue and not self.game.db.story.tips and engine:IsWaitingForJump() or false
  if want ~= self.tips:IsShown() then
    self.tips:SetShown(want)
  end
end

---------------------------------------------------------------- chapter done

function Screens:CreateDone(field)
  local f = MJ.Menu.Overlay(field, 0.62)
  self.done = f
  local title = Widgets.Text(f, 34, "gold", "OVERLAY", "THICKOUTLINE")
  title:SetPoint("TOP", 0, -44)
  title:SetText(L.FEATHER_FOUND)
  local glow = Sprite(f, "glow", 260, W / 2, 190, "BORDER")
  glow:SetBlendMode("ADD")
  glow:SetVertexColor(1, 0.8, 0.4, 0.45)
  Sprite(f, "murky_apex", 120, W / 2 - 20, 206)
  Sprite(f, "feather", 60, W / 2 + 52, 150, "ARTWORK", 1)
  local lines = Widgets.Text(f, 16, "text")
  lines:SetPoint("TOP", 0, -290)
  lines:SetSpacing(6)
  self.doneLines = lines
  local best = Widgets.Text(f, 13, "gold")
  best:SetPoint("TOP", lines, "BOTTOM", 0, -8)
  self.doneBest = best
  self.doneFeathers = {}
  for i = 1, Story.COUNT - 1 do
    self.doneFeathers[i] = Sprite(f, "feather", 30, W / 2 + (i - Story.COUNT / 2) * 39, 415)
  end
  local nextOne = Widgets.Button(f, "", 240, 42, function()
    self.game:StartGame(self.doneChapter + 1)
  end, 19, "primary")
  nextOne:SetPoint("TOP", 0, -470)
  self.nextButton = nextOne
  local map = Widgets.Button(f, L.MAP, 240, 36, function() self.game:ShowStory() end, 16)
  map:SetPoint("TOP", nextOne, "BOTTOM", 0, -10)
end

-- done: the highest chapter completed (a replay shows every feather found so far).
function Screens:ShowDone(chapter, zone, results, isBest, done)
  self.doneChapter = chapter
  self.doneLines:SetText(L.CHAPTER_DONE:format(chapter, HUD.FormatScore(results.score), results.whelps))
  self.doneBest:SetText(isBest and L.CHAPTER_NEW_BEST:format(zone.name) or "")
  for i, t in ipairs(self.doneFeathers) do
    local k = i <= done and 1 or 0.2
    t:SetVertexColor(k, k, k)
  end
  self.nextButton:SetLabel(L.CHAPTER_N:format(chapter + 1))
  self.done:Show()
end

---------------------------------------------------------------------- ending

function Screens:CreateEnd(field)
  local f = MJ.Menu.Overlay(field, 0)
  self.ending = f
  self.setEnd = Scene(f, W, H, 0, 0)
  local glow = Sprite(f, "glow", 300, W / 2, 440, "BORDER")
  glow:SetBlendMode("ADD")
  glow:SetVertexColor(1, 0.95, 0.8, 0.4)
  MurkyAndPepe(f, "murky_apex", "pepe_happy", 132, W / 2, 502)
  local title = Widgets.Text(f, 38, "gold", "OVERLAY", "THICKOUTLINE")
  title:SetPoint("TOP", 0, -34)
  title:SetText(L.STORY_FINISHED)
  local box = CreateFrame("Frame", nil, f)
  box:SetPoint("TOP", 0, -96)
  box:SetSize(470, 84)
  Widgets.Panel(box, "card", { w = 470, h = 84 })
  local text = Widgets.Text(box, 15, "text")
  text:SetPoint("CENTER", 0, 0)
  text:SetWidth(440)
  text:SetSpacing(5)
  text:SetText(L.STORY_END)
  local reward = Widgets.Text(f, 14, "gold")
  reward:SetPoint("TOP", 0, -185)
  reward:SetText(L.STORY_REWARD)
  local play = Widgets.Button(f, L.PLAY_ARCADE, 180, 40, function() self.game:StartGame() end, 16, "primary")
  play:SetPoint("TOPRIGHT", f, "TOP", -8, -226)
  local map = Widgets.Button(f, L.MAP, 180, 40, function() self.game:ShowStory() end, 16)
  map:SetPoint("TOPLEFT", f, "TOP", 8, -226)
end

function Screens:ShowEnd()
  self.setEnd(Zones.Get(Route()[1]))
  self.ending:Show()
end
