--[[
  MurkyJourney - UI/HUD.lua

  Score bar under the title band: Score, Height, Targets, Whelps and Best,
  each in a slot drawn with the current skin. In story mode Targets shows how
  far along the path to the goal Murky is, and the last slot shows the chapter.
  Values are only re-formatted when they change, to avoid creating strings
  every frame.
]]
local _, MJ = ...
local Widgets = MJ.Widgets
local SM = MJ.ScoreManager
local L = MJ.L
local API = MJ.API

local VALUE_SIZE, MIN_SIZE, PAD = 14, 8, 9

local HUD = {}
HUD.__index = HUD
MJ.HUD = HUD

local CHAPTER_FMT = "%d/" .. MJ.Story.COUNT
local FIELDS = { "score", "height", "targets", "whelps", "best" }

local function FormatNumber(n)
  local s = ("%.0f"):format(math.floor(n))   -- tostring turns big scores into 1e+15
  local formatted, k = s, 0
  repeat
    formatted, k = formatted:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
  until k == 0
  return formatted
end

-- Big numbers, shortened: from 100,000 up, three significant digits and a
-- suffix (123K, 4.56M, 331B); past the last suffix, 1.48e+36.
local function FormatShort(n)
  n = math.floor(n)
  if n < 100000 then
    return FormatNumber(n)
  end
  local full, suffixes, i = n, L.NUMBER_SUFFIXES, 0
  while n >= 999.5 and i < #suffixes do
    n, i = n / 1000, i + 1
  end
  if n >= 999.5 then
    return ("%.2e"):format(full)
  end
  local fmt = n >= 99.95 and "%.0f" or n >= 9.995 and "%.1f" or "%.2f"
  return fmt:format(n) .. suffixes[i]
end
HUD.FormatShort = FormatShort

local function Pearls(n)
  return ("|T%s:0|t×%d"):format(API.Asset("pearl"), n)
end

-- Every score on screen goes through here: its pearls, if any, and the points toward the next.
function HUD.FormatScore(score)
  local pearls, points = SM.Split(score)
  return (pearls > 0 and Pearls(pearls) .. " " or "") .. FormatShort(points)
end

function HUD.Create(parent)
  local self = setmetatable({}, HUD)
  self.labels = {}
  self.values = {}
  self.cache = {}
  self.names = { score = L.SCORE, best = L.BEST }
  local labels = {
    score = L.SCORE, height = L.HEIGHT, targets = L.TARGETS, whelps = L.WHELPS, best = L.BEST,
  }
  local width = parent:GetWidth()
  if not width or width == 0 then
    width = MJ.Config.FIELD_W
  end
  local height = parent:GetHeight()
  if not height or height == 0 then
    height = 30
  end
  local gap = 6
  local cell = (width - gap * (#FIELDS - 1)) / #FIELDS
  self.cell = cell
  for i, key in ipairs(FIELDS) do
    -- each value in a slot of the skin's own
    local slot = CreateFrame("Frame", nil, parent)
    slot:SetPoint("TOPLEFT", (i - 1) * (cell + gap), 0)
    slot:SetSize(cell, height)
    Widgets.Panel(slot, "slot", { w = cell, h = height })
    local label = Widgets.Text(slot, 10, "muted")
    label:SetPoint("LEFT", PAD, 0)
    label:SetJustifyH("LEFT")
    label:SetText(labels[key])
    local value = Widgets.Text(slot, 14, key == "best" and "gold" or "value")
    value:SetPoint("RIGHT", -PAD, 0)
    value:SetJustifyH("RIGHT")
    self.labels[key] = label
    self.values[key] = value
  end
  Widgets.SetRole(self.values.whelps, nil)
  self.values.whelps:SetTextColor(1, 0.6, 0.35)   -- whelp orange, on every skin
  -- a skin change restores the full font size, so fit again after it (registered after the texts)
  MJ.Skins.Register(function()
    for _, key in ipairs(FIELDS) do
      self:Fit(key)
    end
  end)
  return self
end

-- Shrinks a value's font until it fits beside its label (long labels, "1421 yd").
function HUD:Fit(key)
  local value, room = self.values[key], self.cell - 3 * PAD - self.labels[key]:GetStringWidth()
  local size = VALUE_SIZE
  value:SetFont(API.GetFontPath(), size, "OUTLINE")
  while size > MIN_SIZE and value:GetStringWidth() > room do
    size = size - 1
    value:SetFont(API.GetFontPath(), size, "OUTLINE")
  end
end

function HUD:Set(key, number, fmt)
  if self.cache[key] ~= number then
    self.cache[key] = number
    local text
    if fmt then
      text = fmt:format(number)
    elseif self.names[key] then           -- a score: its pearls take the place of the label
      local pearls, points = SM.Split(number)
      text = FormatShort(points)
      self.labels[key]:SetText(pearls > 0 and Pearls(pearls) or self.names[key])
    else
      text = FormatShort(number)
    end
    self.values[key]:SetText(text)
    self:Fit(key)
  end
end

-- Arcade (goal nil) or story mode: labels and formats.
function HUD:SetGoal(goal)
  self.goal = goal
  self.goalFmt = goal and "%d/" .. goal or nil
  self.labels.best:SetText(goal and L.CHAPTER or L.BEST)
  self.cache.targets, self.cache.best = nil, nil
end

function HUD:Update(engine, best)
  local sm = engine.score
  if self.goal ~= engine.goal then
    self:SetGoal(engine.goal)
  end
  self:Set("score", sm.score)
  self:Set("height", SM.ToYards(sm.maxHeight), L.YARDS)
  self:Set("whelps", sm.whelps)
  if self.goal then
    self:Set("targets", engine.progress, self.goalFmt)
    self:Set("best", engine.chapter, CHAPTER_FMT)
  else
    self:Set("targets", sm.targets)
    self:Set("best", math.max(best.score or 0, sm.score))
  end
end
