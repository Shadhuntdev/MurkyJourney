--[[
  MurkyJourney - UI/Menu.lua

  Overlays drawn on top of the play field:
    - Main menu: title, Murky illustration, controls, record, and the
      New Game / Continue / High Scores buttons. Continue resumes the paused
      run and is dimmed when there is none.
    - High Scores: the 10 best games (score, height, zone reached, date).
    - Pause screen: shown after the window was hidden or combat started.
    - Results screen: score, height, targets, whelps, record, Restart / Main Menu.

  Animations of the overlays are driven by Menu:Update(), called from the
  addon's single OnUpdate (no extra OnUpdate scripts).
]]
local _, MJ = ...
local C = MJ.Config
local API = MJ.API
local Widgets = MJ.Widgets
local HUD = MJ.HUD
local L = MJ.L
local Zones = MJ.Zones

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

-- game: controller with StartGame(), Resume(), ShowMainMenu(), ShowHighScores().
function Menu.Create(field, game)
  local self = setmetatable({}, Menu)
  self.game = game
  self.time = 0

  ------------------------------------------------------------------ main menu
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
  art:SetSize(160, 160)
  art:SetPoint("TOP", 0, -108)
  self.art = art

  local artGlow = start:CreateTexture(nil, "BORDER")
  artGlow:SetTexture(API.Asset("glow"))
  artGlow:SetBlendMode("ADD")
  artGlow:SetVertexColor(0.4, 0.9, 0.85, 0.35)
  artGlow:SetSize(250, 250)
  artGlow:SetPoint("CENTER", art, "CENTER", 0, 0)

  local howto = Widgets.Font(start, 14, "OVERLAY", 0.92, 0.95, 1)
  howto:SetPoint("TOP", 0, -282)
  howto:SetWidth(C.FIELD_W - 60)
  howto:SetJustifyH("CENTER")
  howto:SetSpacing(5)
  howto:SetText(L.HOWTO)

  local record = Widgets.Font(start, 13, "OVERLAY", 1, 0.82, 0.25)
  record:SetPoint("TOP", howto, "BOTTOM", 0, -14)
  self.startRecord = record

  local newGame = Widgets.Button(start, L.NEW_GAME, 230, 44, function() game:StartGame() end, 20)
  newGame:SetPoint("BOTTOM", 0, 168)
  self.newGameButton = newGame
  local continue = Widgets.Button(start, L.CONTINUE, 230, 38, function() game:Resume() end, 17)
  continue:SetPoint("TOP", newGame, "BOTTOM", 0, -10)
  self.continueButton = continue
  local scores = Widgets.Button(start, L.HIGH_SCORES, 230, 38, function() game:ShowHighScores() end, 17)
  scores:SetPoint("TOP", continue, "BOTTOM", 0, -10)
  self.highScoresButton = scores

  ---------------------------------------------------------------- high scores
  local hs = Overlay(field, 0.7)
  self.highScores = hs

  local hsTitle = Widgets.Font(hs, 36, "OVERLAY", 1, 0.82, 0.25, "THICKOUTLINE")
  hsTitle:SetPoint("TOP", 0, -36)
  hsTitle:SetText(L.HIGH_SCORES)

  -- columns: x of the left edge, width, justify, header
  local cols = {
    { 24, 34, "RIGHT", "#" },
    { 66, 112, "RIGHT", L.SCORE },
    { 190, 70, "RIGHT", L.HEIGHT },
    { 276, 190, "LEFT", L.ZONE },
    { 470, 92, "LEFT", L.DATE },
  }
  local ROW_TOP, ROW_H = -118, 30
  for _, c in ipairs(cols) do
    local h = Widgets.Font(hs, 12, "OVERLAY", 0.62, 0.72, 0.9)
    h:SetPoint("TOPLEFT", c[1], ROW_TOP + 22)
    h:SetWidth(c[2])
    h:SetJustifyH(c[3])
    h:SetText(c[4])
  end
  self.hsRows = {}
  for i = 1, C.HIGH_SCORES_MAX do
    local row = {}
    for k, c in ipairs(cols) do
      local f = Widgets.Font(hs, k == 2 and 16 or 14, "OVERLAY")
      f:SetPoint("TOPLEFT", c[1], ROW_TOP - (i - 1) * ROW_H)
      f:SetWidth(c[2])
      f:SetJustifyH(c[3])
      row[k] = f
    end
    self.hsRows[i] = row
  end
  local hsEmpty = Widgets.Font(hs, 15, "OVERLAY", 0.8, 0.86, 1)
  hsEmpty:SetPoint("CENTER", 0, 40)
  hsEmpty:SetWidth(C.FIELD_W - 80)
  hsEmpty:SetText(L.NO_SCORES)
  self.hsEmpty = hsEmpty

  local back = Widgets.Button(hs, L.BACK, 180, 40, function() game:ShowMainMenu() end, 18)
  back:SetPoint("BOTTOM", 0, 40)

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
  local pMenu = Widgets.Button(pause, L.MAIN_MENU, 180, 34, function() game:ShowMainMenu() end, 15)
  pMenu:SetPoint("TOP", pRestart, "BOTTOM", 0, -10)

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
  local rMenu = Widgets.Button(results, L.MAIN_MENU, 160, 40, function() game:ShowMainMenu() end, 18)
  rMenu:SetPoint("BOTTOMLEFT", results, "BOTTOM", 8, 16)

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
  self.highScores:Hide()
  self.pause:Hide()
  self.results:Hide()
end

-- canContinue: a run is paused and Continue can resume it.
function Menu:ShowStart(best, canContinue)
  self:HideAll()
  self.startRecord:SetText(RecordText(best))
  self.continueButton:SetEnabled(canContinue and true or false)
  self.start:Show()
end

-- list: the High Scores array (best first); highlight: rank of the last game.
function Menu:ShowHighScores(list, highlight)
  self:HideAll()
  for i, row in ipairs(self.hsRows) do
    local e = list[i]
    if e then
      row[1]:SetText(i .. ".")
      row[2]:SetText(HUD.FormatNumber(e.score or 0))
      row[3]:SetText(L.YARDS:format(e.height or 0))
      row[4]:SetText(e.zone and Zones.Get(e.zone).name or "-")
      row[5]:SetText(API.FormatDate(e.date))
      local r, g, b = 0.92, 0.95, 1
      if i == highlight then
        r, g, b = 0.45, 1, 0.75
      elseif i == 1 then
        r, g, b = 1, 0.82, 0.25
      end
      for _, f in ipairs(row) do
        f:SetTextColor(r, g, b)
        f:Show()
      end
    else
      for _, f in ipairs(row) do f:Hide() end
    end
  end
  if list[1] then self.hsEmpty:Hide() else self.hsEmpty:Show() end
  self.highScores:Show()
end

function Menu:ShowPause()
  self:HideAll()
  self.pause:Show()
end

-- rank: place in the High Scores list, or nil.
function Menu:ShowResults(results, isNewRecord, best, rank)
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
  if rank then
    bestText = bestText .. "\n" .. L.HIGH_SCORE_RANK:format(rank)
  end
  self.resultBest:SetText(bestText)
  self.results:Show()
end

function Menu:IsAnyShown()
  return self.start:IsShown() or self.highScores:IsShown() or self.pause:IsShown() or self.results:IsShown()
end

function Menu:Update(elapsed)
  self.time = self.time + elapsed
  if self.start:IsShown() then
    local t = self.time
    self.art:SetPoint("TOP", 0, -108 + 5 * sin(t * 2.2))
  end
  if self.results:IsShown() then
    self.resultArt:SetPoint("TOP", self.resultTitle, "BOTTOM", 0, -6 + 3 * sin(self.time * 3))
  end
end
