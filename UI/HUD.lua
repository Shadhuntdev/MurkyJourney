--[[
  MurkyJourney - UI/HUD.lua

  Score bar under the title band: Score, Height, Targets, Whelps and Best,
  each in a slot drawn with the current skin.
  Values are only re-formatted when they change, to avoid creating strings
  every frame.
]]
local _, MJ = ...
local Widgets = MJ.Widgets
local SM = MJ.ScoreManager
local L = MJ.L

local HUD = {}
HUD.__index = HUD
MJ.HUD = HUD

local FIELDS = { "score", "height", "targets", "whelps", "best" }

local function FormatNumber(n)
  local s = ("%.0f"):format(math.floor(n))   -- tostring turns big scores into 1e+15
  local formatted, k = s, 0
  repeat
    formatted, k = formatted:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
  until k == 0
  return formatted
end
HUD.FormatNumber = FormatNumber

function HUD.Create(parent)
  local self = setmetatable({}, HUD)
  self.labels = {}
  self.values = {}
  self.cache = {}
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
  for i, key in ipairs(FIELDS) do
    -- each value in a slot of the skin's own
    local slot = CreateFrame("Frame", nil, parent)
    slot:SetPoint("TOPLEFT", (i - 1) * (cell + gap), 0)
    slot:SetSize(cell, height)
    Widgets.Panel(slot, "slot", { w = cell, h = height })
    local label = Widgets.Text(slot, 10, "muted")
    label:SetPoint("LEFT", 9, 0)
    label:SetJustifyH("LEFT")
    label:SetText(labels[key])
    local value = Widgets.Text(slot, 14, key == "best" and "gold" or "value")
    value:SetPoint("RIGHT", -9, 0)
    value:SetJustifyH("RIGHT")
    self.labels[key] = label
    self.values[key] = value
  end
  Widgets.SetRole(self.values.whelps, nil)
  self.values.whelps:SetTextColor(1, 0.6, 0.35)   -- whelp orange, on every skin
  return self
end

function HUD:Set(key, number, fmt)
  if self.cache[key] ~= number then
    self.cache[key] = number
    local text = FormatNumber(number)
    if fmt then
      text = fmt:format(number)
    end
    self.values[key]:SetText(text)
  end
end

function HUD:Update(engine, best)
  local sm = engine.score
  self:Set("score", sm.score)
  self:Set("height", SM.ToYards(sm.maxHeight), L.YARDS)
  self:Set("targets", sm.targets)
  self:Set("whelps", sm.whelps)
  self:Set("best", math.max(best.score or 0, sm.score))
end
