--[[
  MurkyJourney - scripts/play.lua

  The Lua side of scripts/play.py: runs the real engine, renderer and event
  handling of the addon on a small mock of the WoW UI that hands every visible
  texture and text to the host. No menus, HUD, skins or saved data.

  Loaded with (options, host):
    options  test, pepe, horde, english: booleans; chapter: story chapter or nil (Arcade)
    host     drawTexture(path, add, x, y, w, h, r, g, b, a, texcoords...)   path nil: solid color
             drawText(text, size, x, y, r, g, b, a)
             textSize(text, size) -> width, height
             playSound(path)
  x, y: center, in field pixels from its bottom left corner.
]]
local options, host = ...
local MJ = {}

------------------------------------------------------------------ mock of the UI

local LAYERS = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4 }
local regions = {}               -- textures and texts, in drawing order
local frames = 0

-- The pearl icon inside a text, as a word.
local function Plain(text)
  return (text:gsub("|T.-|t", options.english and "pearl" or "perla"))
end

local Region = {}
Region.__index = Region

function Region:SetAllPoints() self.fill = true end
function Region:SetSize(w, h) self.w, self.h = w, h end
function Region:SetPoint(point, rel, relPoint, x, y)
  if type(rel) ~= "table" then                  -- SetPoint(point, x, y)
    rel, relPoint, x, y = self.parent, point, rel, relPoint
  end
  self.point, self.rel, self.relPoint, self.x, self.y = point, rel, relPoint, x or 0, y or 0
end
function Region:Show() self.shown = true end
function Region:Hide() self.shown = false end
function Region:SetShown(shown) self.shown = shown and true or false end
function Region:IsShown() return self.shown end
function Region:SetAlpha(a) self.alpha = a end
function Region:GetFrameLevel() return self.level end
function Region:SetFrameLevel(level) self.level = level end
function Region:SetTexture(path) self.path = path end
function Region:SetColorTexture(r, g, b, a) self.r, self.g, self.b, self.a = r, g, b, a end
function Region:SetVertexColor(r, g, b, a) self.r, self.g, self.b, self.a = r, g, b, a or 1 end
Region.SetTextColor = Region.SetVertexColor
function Region:SetBlendMode(mode) self.add = mode == "ADD" end
function Region:SetTexCoord(...)
  for i = 1, 8 do self.coords[i] = (select(i, ...)) end
end
function Region:SetFont(_, size) self.size = size end
function Region:SetText(text) self.text = Plain(text) end
function Region:GetStringWidth() return (host.textSize(self.text, self.size)) end

local function New(parent)
  return setmetatable({ parent = parent, shown = true, alpha = 1, r = 1, g = 1, b = 1, a = 1,
    level = 0, coords = {} }, Region)
end

local function NewRegion(frame, layer, sub)
  local region = New(frame)
  region.order = { frame.id, LAYERS[layer], sub or 0, #regions }
  regions[#regions + 1] = region
  return region
end
function Region:CreateTexture(_, layer, _, sub) return NewRegion(self, layer, sub) end
function Region:CreateFontString(_, layer)
  local text = NewRegion(self, layer)
  text.isText, text.text = true, ""
  return text
end

function Region:RegisterEvent() end
function Region:SetScript() end

function CreateFrame(_, _, parent)
  local frame = New(parent)
  frames = frames + 1
  frame.id = frames              -- (a child is made after its parent, and drawn over it)
  return frame
end

-- Where a named point is, from the center, as fractions of the size.
local function Offset(point)
  return point:find("LEFT") and -0.5 or point:find("RIGHT") and 0.5 or 0,
    point:find("BOTTOM") and -0.5 or point:find("TOP") and 0.5 or 0
end

-- Center and size on the field.
local function Rect(region)
  if region.fill then
    return Rect(region.parent)
  end
  local w, h = region.w, region.h
  if region.isText then
    w, h = host.textSize(region.text, region.size)
  end
  if not region.point then
    return w / 2, h / 2, w, h    -- the field itself
  end
  local x, y, rw, rh = Rect(region.rel)
  local ox, oy = Offset(region.relPoint)
  local px, py = Offset(region.point)
  return x + ox * rw + region.x - px * w, y + oy * rh + region.y - py * h, w, h
end

local function IsVisible(region)
  while region do
    if not region.shown then return false end
    region = region.parent
  end
  return true
end

local function DrawAll()
  for _, t in ipairs(regions) do
    if t.alpha > 0 and IsVisible(t) then
      local x, y, w, h = Rect(t)
      if t.isText then
        host.drawText(t.text, t.size, x, y, t.r, t.g, t.b, t.a * t.alpha)
      else
        host.drawTexture(t.path, t.add, x, y, w, h, t.r, t.g, t.b, t.a * t.alpha, unpack(t.coords, 1, 8))
      end
    end
  end
end

----------------------------------------------------------------------- the addon

function GetLocale() return options.english and "enUS" or "esES" end
function UnitFactionGroup() return options.horde and "Horde" or "Alliance" end
PlaySoundFile = host.playSound
SlashCmdList = {}

-- Stands for the parts left out: any method does nothing.
local nothing = setmetatable({}, { __index = function() return function() end end })

MJ.TESTING = true
MJ.Social = { EVENTS = {}, OnNewRecord = function() end }
MJ.Widgets = {
  Panel = function() end,
  Font = function(parent, size, layer, r, g, b)
    local text = parent:CreateFontString(nil, layer)
    text:SetFont(nil, size)
    text:SetTextColor(r or 1, g or 1, b or 1)
    return text
  end,
}

local WANTED = { ["Locales.lua"] = true, ["Compatibility/API.lua"] = true, ["UI/HUD.lua"] = true,
  ["UI/Zones.lua"] = true, ["UI/GameRenderer.lua"] = true, ["MurkyJourney.lua"] = true }
for line in io.lines("MurkyJourney.toc") do
  local path = line:gsub("%s+$", ""):gsub("\\", "/")
  if WANTED[path] or path:find("^Core/") then
    assert(loadfile(path))("MurkyJourney", MJ)
  end
end

local C, Game = MJ.Config, MJ.Game
local field = CreateFrame("Frame")
field:SetSize(C.FIELD_W, C.FIELD_H)

local engine = MJ.Engine.New()
local renderer = MJ.GameRenderer.Create(field, true)
table.sort(regions, function(a, b)
  for i = 1, 4 do
    if a.order[i] ~= b.order[i] then return a.order[i] < b.order[i] end
  end
  return false
end)

-- Game:Build and Game:InitDB without the window and the saved data
Game.built = true
Game.engine, Game.renderer, Game.sidebar = engine, renderer, nothing
Game.menu = setmetatable({ story = nothing }, getmetatable(nothing))
Game.ApplySkin = function() end
Game.db = {
  sound = true, testMode = options.test, best = {}, scores = {},
  story = { done = (options.pepe or options.chapter) and MJ.Story.COUNT or 0, best = {} },
}
engine:SetListener(function(event, ...) Game:OnEngineEvent(event, ...) end)
Game:StartGame(options.chapter)

local Play = { engine = engine }

function Play.Frame(elapsed, cursorX)
  engine:Update(elapsed, cursorX)
  if engine.state ~= "paused" then
    renderer:Draw(engine, elapsed)
  end
  DrawAll()
end

function Play.Click() engine:Jump() end

function Play.TogglePause()
  if engine.state == "paused" then Game:Resume() else Game:Pause() end
end

function Play.Status()
  local s, L = engine.score, MJ.L
  return ("%s   %s   %s: %d   %s: %d"):format(Plain(MJ.HUD.FormatScore(s.score)),
    L.YARDS:format(MJ.ScoreManager.ToYards(s.maxHeight)), L.TARGETS, s.targets, L.WHELPS, s.whelps), engine.state
end

return Play
