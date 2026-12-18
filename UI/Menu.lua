--[[
  MurkyJourney - UI/Menu.lua

  Overlays drawn on top of the play field:
    - Start screen: title, Murky illustration, controls, record, Start Game.
    - Pause screen: shown after the window was hidden or combat started.
    - Results screen: score, height, targets, whelps, record, Restart / Close.

  Animations of the overlays are driven by Menu:Update(), called from the
  addon's single OnUpdate (no extra OnUpdate scripts).
]]
local _, MJ = ...
local C = MJ.Config
local API = MJ.API
local Widgets = MJ.Widgets
local HUD = MJ.HUD
local L = MJ.L

local Menu = {}
Menu.__index = Menu
MJ.Menu = Menu

local sin = math.sin
local RESULTS_GROUND_GAP = 100   -- px of the field (the snow) left uncovered by the results screen

local function Overlay(field, alpha)
  local f = CreateFrame("Frame", nil, field)
  f:SetAllPoints()
  f:SetFrameLevel(field:GetFrameLevel() + 10)
  f:EnableMouse(true)                    -- block clicks while an overlay is up
  Widgets.AddBackground(f, { 0.01, 0.03, 0.09, alpha }, { 0.03, 0.07, 0.18, alpha * 0.6 })
  f:Hide()
  return f
end

-- game: controller with StartGame(), Resume(), Hide(), ShowStart().
function Menu.Create(field, game)
  local self = setmetatable({}, Menu)
  self.game = game
  self.time = 0

  ---------------------------------------------------------------- start screen
  local start = Overlay(field, 0.55)
  self.start = start

  local title = Widgets.Font(start, 44, "OVERLAY", 0.55, 0.95, 0.9, "THICKOUTLINE")
  title:SetPoint("TOP", 0, -34)
  title:SetText(L.TITLE)

  local subtitle = Widgets.Font(start, 13, "OVERLAY", 0.75, 0.85, 1)
  subtitle:SetPoint("TOP", title, "BOTTOM", 0, -6)
  subtitle:SetText(L.SUBTITLE)

  local art = start:CreateTexture(nil, "ARTWORK")
  art:SetTexture(API.Asset("murky_title"))
  art:SetSize(200, 200)
  art:SetPoint("TOP", 0, -112)
  self.art = art

  local artGlow = start:CreateTexture(nil, "BORDER")
  artGlow:SetTexture(API.Asset("glow"))
  artGlow:SetBlendMode("ADD")
  artGlow:SetVertexColor(0.4, 0.9, 0.85, 0.35)
  artGlow:SetSize(300, 300)
  artGlow:SetPoint("CENTER", art, "CENTER", 0, 0)

  local howto = Widgets.Font(start, 14, "OVERLAY", 0.92, 0.95, 1)
  howto:SetPoint("TOP", 0, -330)
  howto:SetWidth(C.FIELD_W - 60)
  howto:SetJustifyH("CENTER")
  howto:SetSpacing(5)
  howto:SetText(L.HOWTO)

  local record = Widgets.Font(start, 13, "OVERLAY", 1, 0.82, 0.25)
  record:SetPoint("TOP", howto, "BOTTOM", 0, -18)
  self.startRecord = record

  local startButton = Widgets.Button(start, L.START, 200, 44, function() game:StartGame() end, 20)
  startButton:SetPoint("BOTTOM", 0, 70)

  ---------------------------------------------------------------- pause screen
  local pause = Overlay(field, 0.6)
  self.pause = pause

  local pTitle = Widgets.Font(pause, 40, "OVERLAY", 0.62, 0.84, 1, "THICKOUTLINE")
  pTitle:SetPoint("CENTER", 0, 90)
  pTitle:SetText(L.PAUSED)

  local pHint = Widgets.Font(pause, 13, "OVERLAY", 0.8, 0.86, 1)
  pHint:SetPoint("TOP", pTitle, "BOTTOM", 0, -12)
  pHint:SetWidth(C.FIELD_W - 80)
  pHint:SetText(L.PAUSED_HINT)

  local resume = Widgets.Button(pause, L.RESUME, 180, 40, function() game:Resume() end, 18)
  resume:SetPoint("CENTER", 0, -20)
  local pRestart = Widgets.Button(pause, L.RESTART, 180, 34, function() game:StartGame() end, 15)
  pRestart:SetPoint("TOP", resume, "BOTTOM", 0, -12)

  -------------------------------------------------------------- results screen
  local results = Overlay(field, 0.62)
  -- leave the snow at the bottom clear: Murky walks there after the mouse
  results:ClearAllPoints()
  results:SetPoint("TOPLEFT")
  results:SetPoint("BOTTOMRIGHT", 0, RESULTS_GROUND_GAP)
  self.results = results

  local rTitle = Widgets.Font(results, 42, "OVERLAY", 0.62, 0.84, 1, "THICKOUTLINE")
  rTitle:SetPoint("TOP", 0, -40)
  self.resultTitle = rTitle

  local rArt = results:CreateTexture(nil, "ARTWORK")
  rArt:SetTexture(API.Asset("murky_fall"))
  rArt:SetSize(110, 110)
  rArt:SetPoint("TOP", rTitle, "BOTTOM", 0, -6)
  self.resultArt = rArt

  local rScoreLabel = Widgets.Font(results, 13, "OVERLAY", 0.62, 0.72, 0.9)
  rScoreLabel:SetPoint("TOP", rArt, "BOTTOM", 0, -6)
  rScoreLabel:SetText(L.SCORE)

  local rScore = Widgets.Font(results, 40, "OVERLAY", 1, 0.9, 0.45, "THICKOUTLINE")
  rScore:SetPoint("TOP", rScoreLabel, "BOTTOM", 0, -4)
  self.resultScore = rScore

  local rLines = Widgets.Font(results, 16, "OVERLAY", 0.92, 0.95, 1)
  rLines:SetPoint("TOP", rScore, "BOTTOM", 0, -16)
  rLines:SetSpacing(6)
  rLines:SetJustifyH("CENTER")
  self.resultLines = rLines

  local rBest = Widgets.Font(results, 13, "OVERLAY", 1, 0.82, 0.25)
  rBest:SetPoint("TOP", rLines, "BOTTOM", 0, -18)
  self.resultBest = rBest

  local rRestart = Widgets.Button(results, L.RESTART, 160, 40, function() game:StartGame() end, 18)
  rRestart:SetPoint("BOTTOMRIGHT", results, "BOTTOM", -8, 16)
  local rClose = Widgets.Button(results, L.CLOSE, 160, 40, function() game:Hide() end, 18)
  rClose:SetPoint("BOTTOMLEFT", results, "BOTTOM", 8, 16)

  return self
end

local function RecordText(best)
  if not best or (best.score or 0) <= 0 then
    return L.NO_RECORD
  end
  return L.RECORD_LINE:format(HUD.FormatNumber(best.score), L.YARDS:format(best.height or 0))
end

function Menu:HideAll()
  self.start:Hide()
  self.pause:Hide()
  self.results:Hide()
end

function Menu:ShowStart(best)
  self:HideAll()
  self.startRecord:SetText(RecordText(best))
  self.start:Show()
end

function Menu:ShowPause()
  self:HideAll()
  self.pause:Show()
end

function Menu:ShowResults(results, isNewRecord, best)
  self:HideAll()
  self.resultTitle:SetText(isNewRecord and L.NEW_RECORD or L.GAME_OVER)
  if isNewRecord then
    self.resultTitle:SetTextColor(1, 0.82, 0.25)
    self.resultArt:SetTexture(API.Asset("murky_apex"))
  else
    self.resultTitle:SetTextColor(0.62, 0.84, 1)
    self.resultArt:SetTexture(API.Asset("murky_fall"))
  end
  self.resultScore:SetText(HUD.FormatNumber(results.score))
  self.resultLines:SetText(L.RESULT_LINES:format(L.YARDS:format(results.height), results.targets, results.whelps))
  local bestText = RecordText(best)
  if best and best.bestHeight and best.bestHeight > 0 then
    bestText = bestText .. "\n" .. L.BEST_HEIGHT .. ": " .. L.YARDS:format(best.bestHeight)
  end
  self.resultBest:SetText(bestText)
  self.results:Show()
end

function Menu:IsAnyShown()
  return self.start:IsShown() or self.pause:IsShown() or self.results:IsShown()
end

function Menu:Update(elapsed)
  self.time = self.time + elapsed
  if self.start:IsShown() then
    local t = self.time
    self.art:SetPoint("TOP", 0, -112 + 6 * sin(t * 2.2))
  end
  if self.results:IsShown() then
    self.resultArt:SetPoint("TOP", self.resultTitle, "BOTTOM", 0, -6 + 3 * sin(self.time * 3))
  end
end
