--[[
  MurkyJourney - MurkyJourney.lua

  Entry point and controller: SavedVariables, slash commands, the single
  OnUpdate loop and the glue between the engine (Core/) and the UI (UI/).

  The window and all its textures are built the first time the game is
  opened, so the addon costs almost nothing until it is used.

  Pausing:
    - OnUpdate only runs while the window is shown, so hiding the window
      stops the simulation; OnHide also switches the engine to "paused" and
      the pause screen is shown when the window comes back.
    - Entering combat pauses a running game.
]]
local addonName, MJ = ...
local L = MJ.L
local API = MJ.API
local Client = MJ.Client

local defaults = {
  dbVersion = 3,
  -- High Scores: the HIGH_SCORES_MAX best games, best first
  -- ({ score, height, targets, whelps, zone, date }, see ScoreManager.AddHighScore)
  scores = {},
  best = {
    score = 0,       -- best score and the stats of that game
    height = 0,
    targets = 0,
    whelps = 0,
    date = 0,
    bestHeight = 0,  -- highest height ever (any game)
    games = 0,
  },
  window = {
    scale = 1,
    -- point, relPoint, x, y are written when the window is moved
  },
}

local function CopyDefaults(dst, src)
  for k, v in pairs(src) do
    if type(v) == "table" then
      if type(dst[k]) ~= "table" then
        dst[k] = {}
      end
      CopyDefaults(dst[k], v)
    elseif dst[k] == nil then
      dst[k] = v
    end
  end
end

local Game = {}
MJ.Game = Game

function Game:InitDB()
  if type(MurkyJourneyDB) ~= "table" then
    MurkyJourneyDB = {}
  end
  -- dbVersion 1 called the whelps "birds"
  local best = MurkyJourneyDB.best
  if type(best) == "table" and best.birds ~= nil then
    if best.whelps == nil then
      best.whelps = best.birds
    end
    best.birds = nil
  end
  CopyDefaults(MurkyJourneyDB, defaults)
  -- dbVersion 2 only kept the record: it becomes the first High Score
  local db = MurkyJourneyDB
  if (db.dbVersion or 0) < 3 and #db.scores == 0 and (db.best.score or 0) > 0 then
    MJ.ScoreManager.AddHighScore(db.scores, db.best, db.best.date)
  end
  MurkyJourneyDB.dbVersion = defaults.dbVersion
  self.db = MurkyJourneyDB
end

-- Builds the window, renderer, HUD and menus (once).
function Game:Build()
  if self.built then
    return
  end
  self.built = true

  self.engine = MJ.Engine.New()
  self.window = MJ.MainWindow.Create(self)
  self.renderer = MJ.GameRenderer.Create(self.window.field, self.window.clipped)
  self.hud = MJ.HUD.Create(self.window.hud)
  self.menu = MJ.Menu.Create(self.window.field, self)

  self.engine:SetListener(function(event, ...)
    self:OnEngineEvent(event, ...)
  end)

  local frame = self.window.frame
  -- The one and only OnUpdate of the addon.
  frame:SetScript("OnUpdate", function(_, elapsed)
    self:OnUpdate(elapsed)
  end)
  frame:SetScript("OnHide", function()
    self:OnWindowHidden()
  end)

  -- Click on the play field: first jump from the snow
  local field = self.window.field
  field:EnableMouse(true)
  field:SetScript("OnMouseDown", function()
    self.engine:Jump()
  end)

  self.menu:ShowStart(self.db.best, false)
end

function Game:OnUpdate(elapsed)
  local engine = self.engine
  if engine.state == "playing" or engine.state == "gameover" then
    engine:Update(elapsed, API.GetCursorXIn(self.window.field))
  end
  self.renderer:Draw(engine, elapsed)
  self.hud:Update(engine, self.db.best)
  self.menu:Update(elapsed)
end

function Game:OnEngineEvent(event, a, b)
  if event == "target" then
    self.renderer:Popup("+" .. b, a.cx, a.y + 26)
  elseif event == "whelp" then
    self.renderer:Popup("x2!", a.x, a.y + 24, true)
  elseif event == "gameover" then
    local best = self.db.best
    local now = API.Now()
    local isNew = MJ.ScoreManager.CommitRecord(best, a, now)
    local rank = MJ.ScoreManager.AddHighScore(self.db.scores, a, now, self.renderer.zone and self.renderer.zone.id)
    self.lastRank = rank
    self.menu:ShowResults(a, isNew, best, rank)
  end
end

function Game:StartGame()
  self:Build()
  self.menu:HideAll()
  self.renderer:ClearPopups()
  self.engine:Start()
  self.renderer:ResetZones()
end

function Game:Resume()
  if self.engine.state == "paused" then
    self.menu:HideAll()
    self.engine:Resume()
  end
end

-- Main menu. A running game is paused first; Continue resumes it.
function Game:ShowMainMenu()
  self:Build()
  if self.engine.state == "playing" then
    self.engine:Pause()
  end
  self.menu:ShowStart(self.db.best, self.engine.state == "paused")
end

-- High Scores; the last game's row is highlighted.
function Game:ShowHighScores()
  self:Build()
  if self.engine.state == "playing" then
    self.engine:Pause()
  end
  self.menu:ShowHighScores(self.db.scores, self.lastRank)
end

function Game:Pause()
  if self.built and self.engine.state == "playing" then
    self.engine:Pause()
    self.menu:ShowPause()
  end
end

function Game:OnRestartClicked()
  self:StartGame()
end

function Game:OnWindowHidden()
  self:Pause()
end

function Game:Show()
  self:Build()
  self.window.frame:Show()
end

function Game:Hide()
  if self.built then
    self.window.frame:Hide()
  end
end

function Game:Toggle()
  if self.built and self.window.frame:IsShown() then
    self:Hide()
  else
    self:Show()
  end
end

function Game:SavePosition()
  local point, _, relPoint, x, y = self.window.frame:GetPoint()
  local w = self.db.window
  w.point, w.relPoint, w.x, w.y = point, relPoint, x, y
end

function Game:SetScale(scale)
  self.db.window.scale = scale
  if self.built then
    MJ.MainWindow.ApplyLayout(self.window, self.db)
  end
end

function Game:CenterWindow()
  local w = self.db.window
  w.point, w.relPoint, w.x, w.y = nil, nil, nil, nil
  if self.built then
    MJ.MainWindow.ApplyLayout(self.window, self.db)
  end
end

function Game:ResetRecord()
  local best = self.db.best
  for k in pairs(best) do
    best[k] = nil
  end
  CopyDefaults(best, defaults.best)
  local scores = self.db.scores
  for i = #scores, 1, -1 do
    scores[i] = nil
  end
  self.lastRank = nil
  if self.built and self.menu.start:IsShown() then
    self:ShowMainMenu()
  elseif self.built and self.menu.highScores:IsShown() then
    self:ShowHighScores()
  end
end

------------------------------------------------------------------- slash commands

local function Print(msg)
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage(msg)
  end
end

SLASH_MURKYJOURNEY1 = "/murkyjourney"
SLASH_MURKYJOURNEY2 = "/murky"
SlashCmdList.MURKYJOURNEY = function(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local cmd, arg = msg:match("^(%S*)%s*(.-)$")
  if cmd == "" or cmd == "toggle" then
    Game:Toggle()
  elseif cmd == "show" or cmd == "open" then
    Game:Show()
  elseif cmd == "hide" or cmd == "close" then
    Game:Hide()
  elseif cmd == "scale" then
    local s = tonumber(arg)
    if s and s >= 0.5 and s <= 1.5 then
      Game:SetScale(s)
      Print(L.SCALE_SET:format(s))
    else
      Print(L.SCALE_BAD)
    end
  elseif cmd == "scores" then
    Game:Show()
    Game:ShowHighScores()
  elseif cmd == "center" then
    Game:CenterWindow()
  elseif cmd == "resetrecord" then
    Game:ResetRecord()
    Print(L.RECORD_RESET)
  else
    Print(L.HELP)
  end
end

-- Retail addon compartment (minimap addons menu); ignored by other clients.
function MurkyJourney_OnAddonCompartmentClick()
  Game:Toggle()
end

-------------------------------------------------------------------------- events

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" and arg1 == addonName then
    Game:InitDB()
    if not Client.IsSupported() then
      Print(L.UNSUPPORTED:format(Client.Describe()))
    end
    self:UnregisterEvent("ADDON_LOADED")
  elseif event == "PLAYER_REGEN_DISABLED" then
    Game:Pause()
  end
end)
