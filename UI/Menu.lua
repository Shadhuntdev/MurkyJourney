--[[
  MurkyJourney - UI/Menu.lua

  Overlays drawn on top of the play field, with the current skin:
    - Main menu: Murky, how to play, Story / Arcade (with your progress and
      your record), Continue / High Scores / Options, and your place in the
      guild and friends lists.
      Continue resumes the paused run and is dimmed when there is none.
    - Scoreboard: three tabs, Personal (your 10 best games), Guild and Friends
      (the best game of each player who runs MurkyJourney, yours included).
    - Options: the skin, and sharing with the guild and with friends.
    - Pause screen: shown after the window was hidden or combat started.
    - Results screen: score, height, targets, whelps, record, Restart / Main Menu;
      in story mode, how far the goal was, Retry / Map.
  The other story screens are in UI/StoryScreens.lua.

  Animations of the overlays are driven by Menu:Update(), called from the
  addon's single OnUpdate (no extra OnUpdate scripts).
]]
local _, MJ = ...
local C = MJ.Config
local API = MJ.API
local Widgets = MJ.Widgets
local Skins = MJ.Skins
local Boards = MJ.Boards
local HUD = MJ.HUD
local L = MJ.L

local Menu = {}
Menu.__index = Menu
MJ.Menu = Menu

local sin = math.sin
local RESULTS_GROUND_GAP = 100   -- px of the field (the ground) left uncovered by the results screen
local CARD_TOP = 22              -- room for a card's title ribbon
local SHEET_IN = 10              -- the scoreboard's margin inside its card
local SHEET_ROWS, SHEET_ROW_H = 10, 30

-- alpha 1: opaque.
local function Overlay(field, alpha)
  local f = CreateFrame("Frame", nil, field)
  f:SetAllPoints()
  f:SetFrameLevel(field:GetFrameLevel() + 10)
  f:EnableMouse(true)                    -- block clicks while an overlay is up
  local bg = f:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  API.SetColor(bg, 1, 1, 1, 1)
  Skins.Register(function(skin)
    local d = skin.dim
    API.SetVerticalGradient(bg, { d[1], d[2], d[3], alpha < 1 and alpha * 0.8 or 1 }, { d[1], d[2], d[3], alpha })
  end)
  f:Hide()
  return f
end

-- An overlay as big as the window (MainWindow's full slot), whose card is all of it.
local function FullOverlay(window)
  local f = Overlay(window.full, 1)
  f:SetScript("OnShow", function() MJ.MainWindow.SetCovered(window, true) end)
  f:SetScript("OnHide", function() MJ.MainWindow.SetCovered(window, false) end)
  return f
end

-- A card (dialog) on a full overlay: the skin's card panel with a title ribbon.
local function Card(parent, title)
  local card = CreateFrame("Frame", nil, parent)
  card:SetPoint("TOPLEFT", 0, -CARD_TOP)
  card:SetPoint("BOTTOMRIGHT")
  Widgets.Panel(card, "card", { w = MJ.MainWindow.WINDOW_W, h = MJ.MainWindow.WINDOW_H })
  local ribbon = Widgets.Ribbon(card, title, 250, 42, 20)
  ribbon:SetFrameLevel(card:GetFrameLevel() + 5)
  Skins.Register(function(skin)
    ribbon:ClearAllPoints()
    if skin.ribbon then
      ribbon:SetPoint("CENTER", card, "TOP", 0, 2)
    else
      ribbon:SetPoint("TOP", card, "TOP", 0, -8)
    end
  end)
  card.ribbon = ribbon
  return card
end

Menu.CARD_TOP = CARD_TOP
Menu.Overlay, Menu.FullOverlay, Menu.Card = Overlay, FullOverlay, Card     -- also for UI/StoryScreens.lua

-- Murky on the main menu: its size, alone and with Pepe on its head (smaller, so both fit)
local ART, ART_PEPE = 150, 130

-- columns of the scoreboard rows: { x, width, justify } for each of the five cells, on a sheet
-- SHEET_W wide (the folded window); a wider one stretches them
local SHEET_W = 576
local COLS = {
  me = { { 42, 112, "RIGHT" }, { 160, 66, "RIGHT" }, { 242, 150, "LEFT" }, { 396, 66, "RIGHT" }, { 466, 98, "RIGHT" } },
  social = { { 44, 118, "LEFT" }, { 164, 104, "RIGHT" }, { 272, 62, "RIGHT" }, { 348, 122, "LEFT" }, { 472, 92, "RIGHT" } },
}

-- game: controller with StartGame(chapter), Resume(), OnRestartClicked(), ShowMainMenu(), ShowStory(),
-- ShowStoryIntro(), CloseStoryIntro(), ShowHighScores(), ShowOptions(),
-- SetSkin(id), SetSharing(scope, on).
function Menu.Create(field, game)
  local self = setmetatable({}, Menu)
  self.game = game
  self.time = 0
  self.scope = "me"

  ------------------------------------------------------------------ main menu
  local start = Overlay(field, 0.55)
  self.start = start

  local art = start:CreateTexture(nil, "ARTWORK")
  art:SetTexture(API.Asset("murky_title"))
  self.art = art                  -- (ShowStart gives its size and place)
  -- on its head once the story is finished, as in Arcade
  local artPepe = start:CreateTexture(nil, "ARTWORK", nil, 1)
  artPepe:SetTexture(API.Asset("pepe"))
  artPepe:SetSize(ART_PEPE * 0.46, ART_PEPE * 0.46)
  artPepe:SetPoint("CENTER", art, "CENTER", 0, ART_PEPE * 0.5)
  self.artPepe = artPepe

  local artGlow = start:CreateTexture(nil, "BORDER")
  artGlow:SetTexture(API.Asset("glow"))
  artGlow:SetBlendMode("ADD")
  artGlow:SetVertexColor(0.4, 0.9, 0.85, 0.35)
  artGlow:SetSize(240, 240)
  artGlow:SetPoint("CENTER", art, "CENTER", 0, 0)

  local howto = Widgets.Text(start, 14, "text")
  howto:SetPoint("TOP", 0, -186)
  howto:SetWidth(C.FIELD_W - 60)
  howto:SetJustifyH("CENTER")
  howto:SetSpacing(5)
  howto:SetText(L.HOWTO)

  -- the two modes side by side, each with your progress under it
  local story = Widgets.Button(start, L.STORY, 253, 42, function() game:ShowStory() end, 19, "primary")
  story:SetPoint("TOPRIGHT", start, "TOP", -7, -294)
  self.storyButton = story
  local storyLine = Widgets.Text(start, 12, "gold")
  storyLine:SetPoint("TOP", story, "BOTTOM", 0, -5)
  self.startStory = storyLine
  local arcade = Widgets.Button(start, L.ARCADE, 253, 42, function() game:StartGame() end, 19, "primary")
  arcade:SetPoint("TOPLEFT", start, "TOP", 7, -294)
  self.arcadeButton = arcade
  local record = Widgets.Text(start, 12, "gold")
  record:SetPoint("TOP", arcade, "BOTTOM", 0, -5)
  self.startRecord = record

  local continue = Widgets.Button(start, L.CONTINUE, 240, 34, function() game:Resume() end, 16)
  continue:SetPoint("TOP", 0, -382)
  self.continueButton = continue
  local scores = Widgets.Button(start, L.HIGH_SCORES, 240, 34, function() game:ShowHighScores() end, 16)
  scores:SetPoint("TOP", continue, "BOTTOM", 0, -9)
  self.highScoresButton = scores
  local share = Widgets.Button(start, L.SHARE_SCORE, 240, 34, function() game:ShareScore() end, 16)
  share:SetPoint("TOP", scores, "BOTTOM", 0, -9)
  share.tooltip = L.SHARE_HELP
  self.shareButton = share
  local options = Widgets.Button(start, L.OPTIONS, 240, 34, function() game:ShowOptions() end, 16)
  options:SetPoint("TOP", share, "BOTTOM", 0, -9)
  self.optionsButton = options

  local ranks = Widgets.Text(start, 12, "gold")
  ranks:SetPoint("BOTTOM", 0, 12)     -- on the grass, under the small Murky
  self.startRanks = ranks

  ---------------------------------------------------------------- scoreboard
  local hs = FullOverlay(game.window)
  self.highScores = hs
  local card = Card(hs, L.HIGH_SCORES)

  self.tabs = {}
  local tabW = 168
  for i, scope in ipairs(Boards.SCOPES) do
    local tab = Widgets.Tab(card, L[Boards.TAB_KEYS[scope]], tabW, 32, function()
      self:SelectScope(scope)
    end, 14)
    tab:SetPoint("TOPLEFT", SHEET_IN + (i - 1) * (tabW + 6), -40)
    self.tabs[scope] = tab
  end

  local sheet = CreateFrame("Frame", nil, card)
  sheet:SetPoint("TOPLEFT", SHEET_IN, -72)
  sheet:SetPoint("BOTTOMRIGHT", -SHEET_IN, 62)
  Widgets.Panel(sheet, "sheet", { w = 530, h = 470 })
  self.sheet = sheet

  local head = Widgets.Text(sheet, 14, "sheetText")
  head:SetPoint("TOPLEFT", 14, -12)
  head:SetJustifyH("LEFT")
  self.sheetHead = head
  local headRight = Widgets.Text(sheet, 11, "sheetMuted")
  headRight:SetPoint("TOPRIGHT", -14, -14)
  headRight:SetJustifyH("RIGHT")
  self.sheetHeadRight = headRight

  -- column headers, on a band (the metal skins' bronze)
  local band = sheet:CreateTexture(nil, "ARTWORK")
  band:SetPoint("TOPLEFT", 6, -34)
  band:SetPoint("TOPRIGHT", -6, -34)
  band:SetHeight(20)
  Skins.Register(function(skin)
    local c = skin.headerRow
    API.SetColor(band, c[1], c[2], c[3], c[4])
  end)
  self.colHeads = {}
  local rank = Widgets.Text(sheet, 11, "sheetMuted")
  rank:SetPoint("LEFT", band, "LEFT", 12, 0)
  rank:SetText("#")
  for k = 1, 5 do
    local h = Widgets.Text(sheet, 11, "sheetMuted")
    h:SetPoint("TOP", band, "TOP", 0, -4)
    self.colHeads[k] = h
  end

  self.hsRows = {}
  for i = 1, SHEET_ROWS do
    local y = -58 - (i - 1) * SHEET_ROW_H
    local bg = sheet:CreateTexture(nil, "ARTWORK")
    bg:SetPoint("TOPLEFT", 6, y)
    bg:SetPoint("TOPRIGHT", -6, y)
    bg:SetHeight(SHEET_ROW_H - 3)
    local row = { bg = bg, y = y }
    row.badge = Widgets.Badge(sheet, 22)
    row.badge:SetPoint("LEFT", bg, "LEFT", 8, 0)
    for k = 1, 5 do
      row[k] = Widgets.Text(sheet, k == 1 and 15 or 13, "sheetText")
      row[k]:SetWordWrap(false)
    end
    self.hsRows[i] = row
  end

  local hsEmpty = Widgets.Text(sheet, 15, "sheetText")
  hsEmpty:SetPoint("TOP", 0, -150)
  hsEmpty:SetWidth(460)
  self.hsEmpty = hsEmpty

  local footLine = sheet:CreateTexture(nil, "ARTWORK")
  footLine:SetPoint("BOTTOMLEFT", 10, 30)
  footLine:SetPoint("BOTTOMRIGHT", -10, 30)
  footLine:SetHeight(1)
  API.SetColor(footLine, 0.3, 0.25, 0.18, 0.5)
  local foot = Widgets.Text(sheet, 11, "sheetMuted")
  foot:SetPoint("BOTTOMLEFT", 14, 11)
  foot:SetWidth(500)
  foot:SetJustifyH("LEFT")
  self.sheetFoot = foot

  local back = Widgets.Button(card, L.BACK, 160, 36, function() game:ShowMainMenu() end, 16)
  back:SetPoint("BOTTOMRIGHT", card, "BOTTOM", -8, 16)
  local play = Widgets.Button(card, L.NEW_GAME, 160, 36, function() game:StartGame() end, 16, "primary")
  play:SetPoint("BOTTOMLEFT", card, "BOTTOM", 8, 16)

  ------------------------------------------------------------------- options
  local opt = FullOverlay(game.window)
  self.options = opt
  local ocard = Card(opt, L.OPTIONS)

  local skinLabel = Widgets.Text(ocard, 15, "gold")
  skinLabel:SetPoint("TOP", 0, -50)
  skinLabel:SetText(L.SKIN)
  self.skinButtons = {}
  for i, id in ipairs(Skins.ORDER) do
    local b = Widgets.Button(ocard, L[Skins.Get(id).nameKey], 240, 30, function() game:SetSkin(id) end, 14)
    b:SetPoint("TOP", 0, -72 - (i - 1) * 34)
    self.skinButtons[id] = b
  end
  -- beside the dragon's skin while it is locked
  local cage = ocard:CreateTexture(nil, "ARTWORK")
  cage:SetTexture(API.Asset("pepe_cage"))
  cage:SetSize(30, 30)
  cage:SetPoint("LEFT", self.skinButtons.dragon, "RIGHT", 6, 0)
  local lockHint = Widgets.Text(ocard, 11, "gold")
  lockHint:SetPoint("LEFT", cage, "RIGHT", 4, 0)
  lockHint:SetJustifyH("LEFT")
  lockHint:SetText(L.SKIN_LOCK_HINT)
  self.skinLock = { cage, lockHint }

  -- window size in fixed 10% steps (a slider would slide away under the
  -- mouse, since the window it sits in changes size while dragging)
  local scaleLabel = Widgets.Text(ocard, 15, "gold")
  scaleLabel:SetPoint("TOP", 0, -248)
  scaleLabel:SetText(L.WINDOW_SIZE)
  self.scaleValue = Widgets.Text(ocard, 16, "value")
  self.scaleValue:SetPoint("TOP", 0, -280)
  self.scaleDown = Widgets.Button(ocard, "-", 40, 32, function() game:StepScale(-1) end, 18)
  self.scaleDown:SetPoint("TOPRIGHT", ocard, "TOP", -45, -272)
  self.scaleUp = Widgets.Button(ocard, "+", 40, 32, function() game:StepScale(1) end, 18)
  self.scaleUp:SetPoint("TOPLEFT", ocard, "TOP", 45, -272)
  self.minimapToggle = Widgets.Button(ocard, "", 300, 30, function()
    game:SetMinimapButton(game.db.minimap.hide)
  end, 14)
  self.minimapToggle:SetPoint("TOP", 0, -312)

  local shareLabel = Widgets.Text(ocard, 15, "gold")
  shareLabel:SetPoint("TOP", 0, -360)
  shareLabel:SetText(L.SHARING)
  self.shareButtons = {}
  for i, scope in ipairs({ "guild", "friends" }) do
    local b
    b = Widgets.Button(ocard, "", 300, 32, function()
      game:SetSharing(scope, not MJ.Social.Sharing(scope))
    end, 14)
    b:SetPoint("TOP", 0, -386 - (i - 1) * 38)
    self.shareButtons[scope] = b
  end
  local shareHelp = Widgets.Text(ocard, 12, "muted")
  shareHelp:SetPoint("TOP", 0, -466)
  shareHelp:SetWidth(470)
  shareHelp:SetSpacing(3)
  shareHelp:SetText(L.SHARE_HELP)

  self.newsButton = Widgets.Button(ocard, L.NEWS, 300, 30, function() game:ShowNews() end, 14)
  self.newsButton:SetPoint("TOP", 0, -550)

  local oback = Widgets.Button(ocard, L.BACK, 180, 36, function() game:ShowMainMenu() end, 16)
  oback:SetPoint("BOTTOM", 0, 16)

  ---------------------------------------------------------------- pause screen
  local pause = Overlay(field, 0.6)
  self.pause = pause

  local pTitle = Widgets.Text(pause, 40, "title", "OVERLAY", "THICKOUTLINE")
  pTitle:SetPoint("CENTER", 0, 90)
  pTitle:SetText(L.PAUSED)

  local pHint = Widgets.Text(pause, 13, "text")
  pHint:SetPoint("TOP", pTitle, "BOTTOM", 0, -12)
  pHint:SetWidth(C.FIELD_W - 80)
  pHint:SetText(L.PAUSED_HINT)

  local resume = Widgets.Button(pause, L.RESUME, 190, 40, function() game:Resume() end, 18, "primary")
  resume:SetPoint("CENTER", 0, -20)
  local pRestart = Widgets.Button(pause, L.RESTART, 190, 34, function() game:OnRestartClicked() end, 15)
  pRestart:SetPoint("TOP", resume, "BOTTOM", 0, -12)
  local pMenu = Widgets.Button(pause, L.MAIN_MENU, 190, 34, function() game:ShowMainMenu() end, 15)
  pMenu:SetPoint("TOP", pRestart, "BOTTOM", 0, -10)

  -------------------------------------------------------------- results screen
  local results = Overlay(field, 0.62)
  -- leave the ground at the bottom clear: Murky walks there after the mouse
  results:ClearAllPoints()
  results:SetPoint("TOPLEFT")
  results:SetPoint("BOTTOMRIGHT", 0, RESULTS_GROUND_GAP)
  results:SetScript("OnMouseDown", function() game.engine:Jump() end)   -- Murky hops behind it
  self.results = results

  local rTitle = Widgets.Text(results, 42, "title", "OVERLAY", "THICKOUTLINE")
  rTitle:SetPoint("TOP", 0, -34)
  self.resultTitle = rTitle

  local rArt = results:CreateTexture(nil, "ARTWORK")
  rArt:SetTexture(API.Asset("murky_fall"))
  rArt:SetSize(110, 110)
  rArt:SetPoint("TOP", rTitle, "BOTTOM", 0, -6)
  self.resultArt = rArt

  local rScoreLabel = Widgets.Text(results, 13, "muted")
  rScoreLabel:SetPoint("TOP", rArt, "BOTTOM", 0, -6)
  rScoreLabel:SetText(L.SCORE)

  local rScore = Widgets.Font(results, 40, "OVERLAY", 1, 0.9, 0.45, "THICKOUTLINE")
  rScore:SetPoint("TOP", rScoreLabel, "BOTTOM", 0, -4)
  self.resultScore = rScore

  local rLines = Widgets.Text(results, 16, "text")
  rLines:SetPoint("TOP", rScore, "BOTTOM", 0, -16)
  rLines:SetSpacing(6)
  rLines:SetJustifyH("CENTER")
  self.resultLines = rLines

  local rBest = Widgets.Text(results, 13, "gold")
  rBest:SetPoint("TOP", rLines, "BOTTOM", 0, -18)
  self.resultBest = rBest

  local rRestart = Widgets.Button(results, L.RESTART, 160, 40, function() game:OnRestartClicked() end, 18, "primary")
  rRestart:SetPoint("BOTTOMRIGHT", results, "BOTTOM", -8, 16)
  local rMenu = Widgets.Button(results, L.MAIN_MENU, 160, 40, function()
    if self.resultStory then game:ShowStory() else game:ShowMainMenu() end
  end, 18)
  rMenu:SetPoint("BOTTOMLEFT", results, "BOTTOM", 8, 16)
  self.resultRestart, self.resultBack = rRestart, rMenu

  self.story = MJ.StoryScreens.Create(field, game)
  self.news = MJ.NewsScreen.Create(game)

  -- a skin change redraws what is open
  Skins.Register(function()
    if self.highScores:IsShown() then self:RefreshScores() end
    if self.options:IsShown() then self:RefreshOptions() end
  end)
  return self
end

local function RecordText(best)
  if not best or (best.score or 0) <= 0 then
    return L.NO_RECORD
  end
  return L.RECORD_LINE:format(HUD.FormatScore(best.score), L.YARDS:format(best.height or 0))
end

function Menu:HideAll()
  self.start:Hide()
  self.highScores:Hide()
  self.options:Hide()
  self.pause:Hide()
  self.results:Hide()
  self.story:HideAll()
  self.news.frame:Hide()
end

-- canContinue: a run is paused and Continue can resume it.
function Menu:ShowStart(best, canContinue)
  self:HideAll()
  self.startRecord:SetText(RecordText(best))
  local save = self.game.db.story
  local pepe = MJ.Story.IsFinished(save)
  local size = pepe and ART_PEPE or ART
  self.art:SetSize(size, size)
  self.artY = pepe and -43 or -26
  self.art:SetPoint("TOP", 0, self.artY)
  self.artPepe:SetShown(pepe)
  self.startStory:SetText(pepe and L.STORY_FINISHED
    or L.CHAPTER_OF:format(MJ.Story.Open(save), MJ.Story.COUNT))
  self.startRanks:SetText(Boards.RankLine())
  self.continueButton:SetEnabled(canContinue and true or false)
  self.start:Show()
end

-- db: MurkyJourneyDB; scope: tab to open ("me", "guild", "friends"; the last one if nil);
-- highlight: rank of the last game in the personal list.
function Menu:ShowHighScores(db, scope, highlight)
  self:HideAll()
  self.db = db
  self.scope = scope or self.scope or "me"
  self.highlight = highlight
  self.highScores:Show()
  self:RefreshScores()
end

function Menu:SelectScope(scope)
  self.scope = scope
  self:RefreshScores()
end

function Menu:RefreshScores()
  local db = self.db
  if not db then return end
  local skin = Skins.Current()
  local scope = self.scope
  for s, tab in pairs(self.tabs) do
    tab:SetSelected(s == scope)
  end

  -- heading and columns
  local cols = COLS[scope == "me" and "me" or "social"]
  local stretch = (self.game.window.full:GetWidth() - 2 * SHEET_IN) / SHEET_W
  local heads
  if scope == "me" then
    self.sheetHead:SetText(L.SHEET_HEAD_ME)
    self.sheetHeadRight:SetText(L.BEST_HEIGHT .. ": " .. L.YARDS:format(db.best.bestHeight or 0))
    heads = { L.SCORE, L.HEIGHT, L.ZONE, L.TARGETS, L.DATE }
  else
    local guild = scope == "guild" and MJ.Social.GuildName()
    self.sheetHead:SetText(scope == "guild" and (guild and ("<" .. guild .. ">") or L.TAB_GUILD) or L.SHEET_HEAD_FRIENDS)
    self.sheetHeadRight:SetText(Boards.Footer(scope, db))
    heads = { L.PLAYER, L.SCORE, L.HEIGHT, L.ZONE, L.DATE }
  end
  for k, h in ipairs(self.colHeads) do
    local c = cols[k]
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", self.sheet, "TOPLEFT", c[1] * stretch, -38)
    h:SetWidth(c[2] * stretch)
    h:SetJustifyH(c[3])
    h:SetText(heads[k])
  end

  local rows = Boards.Rows(scope, db)
  local shown = Boards.Visible(rows, SHEET_ROWS)
  local light = skin.sheetLight
  local alt = light and skin.rowAlt or skin.rowAltDark
  for i, line in ipairs(self.hsRows) do
    local row = shown[i]
    for k = 1, 5 do
      local c = cols[k]
      local f = line[k]
      f:ClearAllPoints()
      f:SetPoint("LEFT", line.bg, "LEFT", c[1] * stretch - 6, 0)
      f:SetWidth(c[2] * stretch)
      f:SetJustifyH(c[3])
    end
    if row then
      line.badge:Set(row.rank)
      local values
      if scope == "me" then
        values = { Boards.Number(row.score), L.YARDS:format(row.height or 0), Boards.ZoneName(row.zone),
          tostring(row.targets or 0), API.FormatDate(row.date) }
      else
        values = { row.name, Boards.Number(row.score),
          L.YARDS:format(row.height or 0), Boards.ZoneName(row.zone), API.FormatDate(row.date) }
      end
      local text = skin.sheetText
      for k = 1, 5 do
        line[k]:SetText(values[k])
        line[k]:SetTextColor(text[1], text[2], text[3])
        line[k]:Show()
      end
      -- the score in gold on the dark sheets; a player's name in their class color
      if not light then line[scope == "me" and 1 or 2]:SetTextColor(skin.gold[1], skin.gold[2], skin.gold[3]) end
      if scope ~= "me" then
        local r, g, b = Skins.ClassColor(row.class, light)
        if row.own then r, g, b = nil, nil, nil end
        if r then line[1]:SetTextColor(r, g, b) end
      end
      local mark = (scope == "me" and i == self.highlight) or (scope ~= "me" and row.own)
      local c = mark and skin.rowMe or (i % 2 == 1 and alt) or nil
      if c then
        API.SetColor(line.bg, c[1], c[2], c[3], c[4])
        line.bg:Show()
      else
        line.bg:Hide()
      end
    else
      line.badge:Set(nil)
      for k = 1, 5 do line[k]:Hide() end
      line.bg:Hide()
    end
  end
  local empty = Boards.EmptyText(scope, rows)
  self.hsEmpty:ClearAllPoints()
  self.hsEmpty:SetPoint("TOP", self.sheet, "TOP", 0, -76 - #shown * SHEET_ROW_H)
  self.hsEmpty:SetText(empty or "")
  if empty then self.hsEmpty:Show() else self.hsEmpty:Hide() end
  self.sheetFoot:SetText(scope == "me" and L.SHEET_FOOT_ME or scope == "guild" and L.SHEET_FOOT_GUILD or L.SHEET_FOOT_FRIENDS)
end

function Menu:ShowOptions()
  self:HideAll()
  self.options:Show()
  self:RefreshOptions()
end

-- seen: not to be shown again by itself for this version.
function Menu:ShowNews(seen)
  self:HideAll()
  self.news:Show(seen)
end

function Menu:RefreshOptions()
  local current = Skins.Current().id
  for id, b in pairs(self.skinButtons) do
    b:SetVariant(id == current and "primary" or "secondary")
  end
  local locked = Skins.IsLocked("dragon", self.game.db.story)
  self.skinButtons.dragon:SetEnabled(not locked)
  for _, o in ipairs(self.skinLock) do o:SetShown(locked) end
  for scope, b in pairs(self.shareButtons) do
    local on = MJ.Social.Sharing(scope)
    b:SetLabel((scope == "guild" and L.SHARE_GUILD or L.SHARE_FRIENDS) .. ": " .. (on and L.ON or L.OFF))
    b:SetVariant(on and "primary" or "secondary")
  end
  local mmOn = not self.game.db.minimap.hide
  self.minimapToggle:SetLabel(L.MINIMAP_BUTTON .. ": " .. (mmOn and L.ON or L.OFF))
  self.minimapToggle:SetVariant(mmOn and "primary" or "secondary")
  local scale = self.game.db.window.scale or 1
  self.scaleValue:SetText(("%d%%"):format(scale * 100 + 0.5))
  self.scaleDown:SetEnabled(scale > MJ.Game.SCALE_MIN + 0.001)
  self.scaleUp:SetEnabled(scale < MJ.Game.SCALE_MAX - 0.001)
end

function Menu:ShowPause()
  self:HideAll()
  self.pause:Show()
end

-- The results screen's buttons: Restart / Main Menu, or Retry / Map in story mode.
function Menu:SetResultMode(story)
  self.resultStory = story
  self.resultRestart:SetLabel(story and L.RETRY or L.RESTART)
  self.resultBack:SetLabel(story and L.MAP or L.MAIN_MENU)
end

-- Story mode: Murky fell. goal: targets of the chapter's path.
function Menu:ShowStoryFail(results, chapter, goal)
  self:HideAll()
  self:SetResultMode(true)
  self.resultTitle:SetText(L.GAME_OVER)
  Widgets.SetRole(self.resultTitle, "title")
  self.resultArt:SetTexture(API.Asset("murky_fall"))
  self.resultScore:SetText(HUD.FormatScore(results.score))
  local text = chapter == MJ.Story.COUNT and L.STORY_FAIL_CAGE or L.STORY_FAIL
  self.resultLines:SetText(text:format(goal - results.progress))
  self.resultBest:SetText(L.STORY_FAIL_HINT)
  self.results:Show()
end

-- rank: place in the High Scores list, or nil.
function Menu:ShowResults(results, isNewRecord, best, rank)
  self:HideAll()
  self:SetResultMode(false)
  self.resultTitle:SetText(isNewRecord and L.NEW_RECORD or L.GAME_OVER)
  Widgets.SetRole(self.resultTitle, isNewRecord and "gold" or "title")
  self.resultArt:SetTexture(API.Asset(isNewRecord and "murky_apex" or "murky_fall"))
  self.resultScore:SetText(HUD.FormatScore(results.score))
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
  return self.start:IsShown() or self.highScores:IsShown() or self.options:IsShown()
    or self.pause:IsShown() or self.results:IsShown() or self.story:IsAnyShown()
end

function Menu:Update(elapsed)
  self.time = self.time + elapsed
  if self.start:IsShown() then
    local t = self.time
    self.art:SetPoint("TOP", 0, self.artY + 5 * sin(t * 2.2))
  end
  if self.results:IsShown() then
    self.resultArt:SetPoint("TOP", self.resultTitle, "BOTTOM", 0, -6 + 3 * sin(self.time * 3))
  end
end
