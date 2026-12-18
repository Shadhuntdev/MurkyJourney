--[[
  MurkyJourney - UI/HUD.lua

  Score bar under the window header: Score, Height, Targets, Whelps and Best.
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
  n = math.floor(n)
  local s = tostring(n)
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
  local cell = width / #FIELDS
  for i, key in ipairs(FIELDS) do
    local label = Widgets.Font(parent, 10, "OVERLAY", 0.55, 0.68, 0.85)
    label:SetPoint("TOPLEFT", (i - 1) * cell, -2)
    label:SetWidth(cell)
    label:SetJustifyH("CENTER")
    label:SetText(labels[key])
    local value = Widgets.Font(parent, 14, "OVERLAY", 1, 1, 1)
    value:SetPoint("TOP", label, "BOTTOM", 0, -1)
    value:SetWidth(cell)
    value:SetJustifyH("CENTER")
    self.labels[key] = label
    self.values[key] = value
  end
  self.values.best:SetTextColor(1, 0.82, 0.25)
  self.values.whelps:SetTextColor(1, 0.6, 0.35)   -- whelp orange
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
