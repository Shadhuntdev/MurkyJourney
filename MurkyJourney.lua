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

  Flights (option "Open the game when you take a flight", on by default):
    - Picking a flight on the flight map is read with a post-hook on
      TakeTaxiNode (API.HookTakeTaxi): it only reads the route.
    - On takeoff the window opens as it was left (a run waits paused) with
      the flight bar (UI/FlightBar.lua) under the field.
    - "Land at the next stop" (TaxiRequestEarlyLanding, also read with a
      post-hook) moves the destination to the next stop of the route and the
      bar and the ETA follow it (Flight.NextStop).
    - On landing the bar goes away, a running game pauses and the flight's
      time is kept for the route (Core/Flight.lua).
]]
local addonName, MJ = ...
local L = MJ.L
local API = MJ.API
local Client = MJ.Client

-- Test mode and its check button in Options > AddOns: only in the copies made straight into
-- the game's folders (scripts/deploy.ps1). Packaging a release comments this block out.
--@debug@
MJ.TESTING = true
--@end-debug@

local defaults = {
  dbVersion = 5,
  -- skin: the one picked in Options; nil: the character's faction's (UI/Skins.lua)
  sideScope = "me",        -- the sidebar's tab: me, guild or friends
  share = { guild = true, friends = true },   -- Social/Social.lua
  guild = {},              -- guildmates' best games, by name (Core/Leaderboard.lua)
  friends = {},            -- friends' best games, by name
  -- guildName, installId are written by Social/Social.lua
  -- newsSeen: the version whose news are not to be shown again by themselves (Game:AnnounceNews)
  -- betaCleared: the progress made on the betas was already deleted (Game:ClearBeta)
  -- High Scores: the HIGH_SCORES_MAX best games, best first
  -- ({ score, height, targets, whelps, zone, date }, see ScoreManager.AddHighScore)
  -- pearls: the scores were already converted to pearls (Game:ConvertScores); oldScore: the
  -- one a High Score had before (story.oldBest: those of the chapters)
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
    folded = false,        -- the sidebar is folded away
    -- point, relPoint, x, y are written when the window is moved
  },
  minimap = { hide = false, angle = 225 },   -- UI/MinimapButton.lua
  sound = true,            -- sound effects (Options > AddOns)
  testMode = false,        -- Options > AddOns, never in a release (MJ.TESTING): a new zone every TEST_ZONE_TARGETS targets
  -- story mode progress (Core/Story.lua); tips: the card on Pepe's tricks in Arcade was shown
  story = { done = 0, best = {}, seen = false, tips = false },
  flight = {
    autoOpen = true,       -- open the game on takeoff (Options > AddOns)
    routes = {},           -- "From>To" -> seconds (Core/Flight.lua)
    pace = {},             -- flight map id -> seconds per map unit of route length (Core/Flight.lua)
    -- active: the flight in progress (Game.flight), so a /reload in the air picks it up again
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

local function Print(msg)
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage(msg)
  end
end

-- Everyone starts from zero in the final version: the progress made on the betas is deleted,
-- once. Nothing made since is ever deleted by a new version. wasBeta: saved by an old beta.
function Game:ClearBeta(wasBeta)
  local db, since = self.db, MJ.Leaderboard.FINAL_SINCE
  if db.betaCleared then
    return
  end
  db.betaCleared = true
  wasBeta = wasBeta or tostring(db.scoresVersion):find("beta", 1, true)
  db.scoresVersion = nil
  for _, score in ipairs(db.scores) do
    wasBeta = wasBeta or (score.date or 0) < since
  end
  for _, list in ipairs({ db.guild, db.friends }) do
    for name, record in pairs(list) do
      if type(record) ~= "table" or (record.date or 0) < since then
        list[name] = nil
      end
    end
  end
  if wasBeta then
    local had = #db.scores > 0 or db.story.done > 0
    self:ResetRecord()
    MJ.Story.Reset(db.story)
    if had then
      Print(L.BETA_CLEARED)
    end
  end
end

-- Up to 1.0.2 a whelp doubled the whole score: the scores saved then are converted, once.
function Game:ConvertScores()
  local db, From = self.db, MJ.ScoreManager.FromDoubling
  if db.pearls then
    return
  end
  db.pearls = true
  if (tonumber(db.best.score) or 0) >= MJ.Config.PEARL_COST then
    Print(L.PEARLS_CONVERTED)
  end
  for _, score in ipairs(db.scores) do
    score.oldScore = score.score
  end
  for _, list in ipairs({ { db.best }, db.scores, db.guild, db.friends }) do
    for _, record in pairs(list) do
      if type(record) == "table" then
        record.score = From(tonumber(record.score))
      end
    end
  end
  db.story.oldBest = {}
  for chapter, score in pairs(db.story.best) do
    db.story.oldBest[chapter] = score
    db.story.best[chapter] = From(tonumber(score))
  end
end

function Game:InitDB()
  local version = API.AddonVersion()
  if type(MurkyJourneyDB) ~= "table" then
    MurkyJourneyDB = { newsSeen = version }        -- a new player has no news to read
  end
  self.newsDue = MurkyJourneyDB.newsSeen ~= version and MJ.NewsScreen.Has(version)
  CopyDefaults(MurkyJourneyDB, defaults)
  local db = MurkyJourneyDB
  -- up to dbVersion 4 every new player was saved with the Alliance skin, picked or not
  if db.dbVersion < 5 and db.skin == "alliance" then
    db.skin = nil
  end
  local wasBeta = db.dbVersion < 5
  MurkyJourneyDB.dbVersion = defaults.dbVersion
  self.db = MurkyJourneyDB
  self:ClearBeta(wasBeta)
  self:ConvertScores()
  self:ApplySkin()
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
  self.sidebar = MJ.Sidebar.Create(self.window.side, self)
  self.menu = MJ.Menu.Create(self.window.field, self)
  self.flightBar = MJ.FlightBar.Create(self.window.flight, self)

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

  -- Click on the play field: first jump from the snow, or one of Pepe's feathers in mid-air
  local field = self.window.field
  field:EnableMouse(true)
  field:SetScript("OnMouseDown", function()
    self.engine:Jump()
  end)

  self.renderer.pepeFree = MJ.Story.IsFinished(self.db.story)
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
  self.menu.story:Update(engine)
  self.renderer.zoneLabel:SetShown(not self.menu:IsAnyShown())   -- (it would sit under their titles)
  local flight = self.flight
  if flight then
    local now = GetTime()
    local timely = now - flight.tick < 2     -- the window was open: we see the landing on time
    flight.tick = now
    if not API.OnTaxi() then
      self:OnLanding(timely)
    elseif flight.bar then
      self.flightBar:Update(now - flight.start)
    end
  end
end

-- engine event -> sound (Assets/sound_*.ogg); "target" and "land" are picked in PlayEventSound
local SOUNDS = {
  hop = "jump", saved = "jump", whelp = "whelp", feather = "feather", spend = "spend",
  save = "pepe", fall = "fall", pearl = "pearl", gameover = "gameover", chapter = "chapter",
}

function Game:PlayEventSound(event)
  if not self.db.sound then
    return
  end
  local name = SOUNDS[event]
  if event == "target" then
    name = "target" .. (self.engine.score.targets - 1) % 3 + 1      -- three notes, in turn
  elseif event == "land" then
    name = self.engine.rescue and "pepe" or "crash"
  end
  if name then
    API.PlayEffect(name)
  end
end

function Game:OnEngineEvent(event, a, b)
  self:PlayEventSound(event)
  if event == "target" then
    self.renderer:Popup("+" .. MJ.HUD.FormatShort(b), a.cx, a.y + 26)
  elseif event == "whelp" then
    self.renderer:Popup("x2!", a.x, a.y + 24, true)
  elseif event == "pearl" then
    self.renderer:Popup("+1 |T" .. API.Asset("pearl") .. ":0|t", a, b + 60, true)
  elseif event == "feather" or event == "spend" then
    self.renderer:FeatherEffect(a, b, event == "spend")
  elseif event == "hop" and self.engine.rescue then
    self.db.story.tips = true        -- (the card with Pepe's tricks has been read)
  elseif event == "chapter" then
    self:OnChapterDone(a)
  elseif event == "gameover" and self.engine.chapter then
    self.menu:ShowStoryFail(a, self.engine.chapter, self.engine.goal)   -- (no record, nothing shared)
  elseif event == "gameover" then
    local best = self.db.best
    local now = API.Now()
    local isNew = MJ.ScoreManager.CommitRecord(best, a, now)
    local rank = MJ.ScoreManager.AddHighScore(self.db.scores, a, now, self.renderer.zone and self.renderer.zone.id)
    self.lastRank = rank
    self.menu:ShowResults(a, isNew, best, rank)
    if rank == 1 then
      MJ.Social.OnNewRecord()      -- the new best goes to the guild and friends
    end
    self.sidebar:Refresh()
  end
end

-- A run already lost (Murky falling or getting up) counts before it is replaced.
function Game:EndLostRun()
  if self.engine.falling or self.engine.landing then
    self.engine:GameOver("fall")
  end
end

-- chapter: the story chapter to play; nil for Arcade.
function Game:StartGame(chapter)
  -- no chapter can be skipped
  if chapter and chapter > MJ.Story.Open(self.db.story) then
    self:ShowStory()
    return
  end
  self:Build()
  self:EndLostRun()
  self.engine.testMode = MJ.TESTING and self.db.testMode and true or false
  self.menu:HideAll()
  self.renderer:ClearPopups()
  local pepe = not chapter and MJ.Story.IsFinished(self.db.story)
  self.renderer.pepeFree = pepe
  self.engine.rescue = pepe       -- his save, his feathers, and the catch at the end of the fall
  self.engine:Start(chapter)
  self.renderer:ResetZones(chapter)
  if chapter then
    self.menu.story:SetChapter(chapter, self.renderer.zone, self.engine.goal)
  end
end

-- The story map (the introduction the first time). A running game is paused first.
function Game:ShowStory()
  if not self.db.story.seen then
    self:ShowStoryIntro()
    return
  end
  self:Build()
  if self.engine.state == "playing" then
    self.engine:Pause()
  end
  self.menu:HideAll()
  self.menu.story:ShowMap(self.db.story)
end

function Game:ShowStoryIntro()
  self:Build()
  if self.engine.state == "playing" then
    self.engine:Pause()
  end
  self.menu:HideAll()
  self.menu.story:ShowIntro()
end

function Game:CloseStoryIntro()
  self.db.story.seen = true
  self:ShowStory()
end

-- The goal of a chapter was reached: keep the progress and show it. Test mode's
-- short chapters give no best score.
function Game:OnChapterDone(results)
  local engine = self.engine
  local isBest = MJ.Story.Complete(self.db.story, engine.chapter, engine.testMode and 0 or results.score)
  self:ApplySkin()       -- (a dragon's skin picked before it was locked is back)
  self.menu:HideAll()
  if engine.chapter == MJ.Story.COUNT then
    self.menu.story:ShowEnd()
  else
    self.menu.story:ShowDone(engine.chapter, self.renderer.zone, results, isBest, self.db.story.done)
  end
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

-- The scoreboard (scope: "me", "guild" or "friends"; the last tab if nil);
-- the last game's row is highlighted in the personal tab.
function Game:ShowHighScores(scope)
  self:Build()
  if self.engine.state == "playing" then
    self.engine:Pause()
  end
  self.menu:ShowHighScores(self.db, scope, self.lastRank)
end

function Game:ShowOptions()
  self:Build()
  if self.engine.state == "playing" then
    self.engine:Pause()
  end
  self.menu:ShowOptions()
end

-- What's new. alone: it opened by itself, and closing it closes the game window.
function Game:ShowNews(alone)
  self:Show()
  if self.engine.state == "playing" then
    self.engine:Pause()
  end
  self.newsAlone = alone
  self.menu:ShowNews(self.db.newsSeen == API.AddonVersion())
end

function Game:CloseNews()
  if self.newsAlone then
    self:Hide()                -- (OnWindowHidden leaves the main menu for the next time)
  else
    self:ShowMainMenu()
  end
end

function Game:SetNewsSeen(seen)
  self.db.newsSeen = seen and API.AddonVersion() or nil
end

-- After an update, once per login: not in combat, on a flight or over the game.
function Game:AnnounceNews()
  if (InCombatLockdown and InCombatLockdown()) or API.OnTaxi() or (self.built and self.window.frame:IsShown()) then
    C_Timer.After(5, function() self:AnnounceNews() end)
  else
    self:ShowNews(true)
  end
end

-- Switches the skin (UI/Skins.lua): only colors and textures change.
function Game:ApplySkin()
  local id = MJ.Skins.Choose(self.db.skin, self.db.story)
  if id ~= MJ.Skins.Current().id then
    MJ.Skins.Apply(id)
  end
end

function Game:SetSkin(id)
  self.db.skin = id
  self:ApplySkin()
  if self.built and self.menu.options:IsShown() then
    self.menu:RefreshOptions()
  end
end

function Game:SetMinimapButton(on)
  self.db.minimap.hide = not on
  MJ.MinimapButton.SetShown(on)
  if self.built and self.menu.options:IsShown() then
    self.menu:RefreshOptions()
  end
end

function Game:SetSharing(scope, on)
  MJ.Social.SetSharing(scope, on)
  if self.built and self.menu.options:IsShown() then
    self.menu:RefreshOptions()
  end
end

-- Options > AddOns.
function Game:SetSound(on)
  self.db.sound = on and true or false
end

-- Options > AddOns: takes effect with the next new game.
function Game:SetTestMode(on)
  self.db.testMode = on and true or false
end

-- Main menu button: shares our best game now and says how it went in the chat.
function Game:ShareScore()
  local key, friends = MJ.Social.ShareNow()
  Print(L[key]:format(friends))
end

function Game:ToggleSidebar()
  local w = self.db.window
  w.folded = not w.folded
  if self.built then
    MJ.MainWindow.SetFolded(self.window, w.folded)
    if self.menu.highScores:IsShown() then
      self.menu:RefreshScores()        -- its columns follow the width
    end
  end
end

-- Guild or friends records changed (Social/Social.lua): redraw what shows them.
function Game:OnSocialChanged()
  if not self.built then return end
  self.sidebar:Refresh()
  if self.menu.highScores:IsShown() then
    self.menu:RefreshScores()
  elseif self.menu.start:IsShown() then
    self.menu.startRanks:SetText(MJ.Boards.RankLine())
  end
end

-------------------------------------------------------------------- flights

-- The player picked a flight on the flight map (route: see API.HookTakeTaxi).
function Game:OnFlightPicked(route)
  route.at = GetTime()
  self.picked = route
  -- the taxi starts a moment later; PLAYER_CONTROL_LOST should tell us, these are a fallback
  if C_Timer and C_Timer.After then
    C_Timer.After(0.5, function() self:CheckTaxi() end)
    C_Timer.After(2, function() self:CheckTaxi() end)
  end
end

-- Takeoff or landing, whichever happened. onTime: the landing event fired just now.
function Game:CheckTaxi(onTime)
  local on = API.OnTaxi()
  if not on and not self.flight then
    self.db.flight.active = nil     -- landed while the addon wasn't looking (logout, crash)
  end
  if on and not self.flight then
    self:OnTakeoff()
  elseif not on and self.flight then
    self:OnLanding(onTime)
  end
end

function Game:OnTakeoff()
  local now = GetTime()
  local pick = self.picked
  self.picked = nil
  if not (pick and now - pick.at < 30) then
    if self:ResumeFlight(now) then
      return
    end
    pick = {}
  end
  local key = MJ.Flight.Key(pick.from, pick.to)
  local expected = MJ.Flight.Expected(self.db.flight.routes, key)
  local flight = {
    from = pick.from, to = pick.to, key = key, start = now, tick = now,
    expected = expected,
    total = expected,                                   -- the whole route's time
    stops = pick.stops, fractions = MJ.Flight.Fractions(pick.path or pick.points),
    map = pick.map, path = pick.path,                   -- to estimate a new route's progress (UI/FlightBar.lua)
    bar = self.db.flight.autoOpen and true or false,
    at = API.Now(),                                     -- takeoff in clock time, to resume after a /reload
  }
  self:SetPace(flight)
  self:ShowFlight(flight, 0)
end

-- The flight in progress becomes this one, saved for a /reload; shows the bar if it opens the game.
function Game:ShowFlight(flight, elapsed)
  self.flight = flight
  self.db.flight.active = flight
  if flight.bar then
    self:ApplySkin()     -- (as in Show)
    self:Build()
    MJ.MainWindow.SetFlightBar(self.window, true)
    self.flightBar:Start(flight, elapsed)
    self.window.frame:Show()
  end
end

-- After a /reload (or a relog) in the air: the saved flight goes on where it was,
-- its elapsed time from the clock. Every progress field is relative to takeoff, so the
-- bar and the position-based estimate keep their state. False if none fits.
-- shortcut: API.Now() counts whole seconds, so the bar may jump up to 1 s; enough for a bar.
function Game:ResumeFlight(now)
  local flight = self.db.flight.active
  local elapsed = type(flight) == "table" and type(flight.at) == "number" and API.Now() - flight.at
  if not elapsed or elapsed < 0 or elapsed > MJ.Flight.MAX_TIME then
    self.db.flight.active = nil
    return false
  end
  flight.start, flight.tick = now - elapsed, now
  flight.readAt = nil                                   -- read the position again right away
  flight.bar = self.db.flight.autoOpen and true or false
  self:ShowFlight(flight, elapsed)
  return true
end

-- The path's length and, for a route with no learned time but a pace known for
-- its map, the time that pace gives (paceTotal: the bar's guess from second one).
function Game:SetPace(flight)
  flight.length = MJ.Flight.Length(flight.path)
  local pace = MJ.Flight.Pace(self.db.flight.pace, flight.map)
  flight.paceTotal = (not flight.expected and pace and flight.length) and flight.length * pace or nil
end

-- The player asked to land at the next stop: the destination becomes that stop.
-- If we can't tell which stop it is, the bar shows "next stop" with no ETA.
function Game:OnEarlyLanding()
  local flight = self.flight
  if not flight or flight.early then
    return
  end
  flight.early = true
  local now = GetTime()
  local i, t = MJ.Flight.NextStop(self.db.flight.routes, flight.from, flight.stops, flight.fractions,
    flight.total, now - flight.start)
  local stops = flight.stops
  if not i and flight.along and flight.fractions then
    -- a new route: the next stop is the first one ahead of where the bar saw us
    for k = 1, #flight.fractions do
      if flight.fractions[k] > flight.along then
        i = k
        break
      end
    end
  end
  if i and i == #stops then
    return               -- the next stop is the destination: nothing changes
  end
  if i then
    flight.to = stops[i]
    flight.key = MJ.Flight.Key(flight.from, flight.to)
    flight.expected = MJ.Flight.Expected(self.db.flight.routes, flight.key) or t
    if flight.path then
      local path = {}
      for k = 1, i + 1 do path[k] = flight.path[k] end
      flight.path, flight.along, flight.readAt = path, nil, nil
      flight.rate, flight.rateN, flight.prevAlong, flight.prevAt = nil, nil, nil, nil
      self:SetPace(flight)
    end
  else
    flight.to, flight.key, flight.expected, flight.path = nil, nil, nil, nil
    flight.length, flight.paceTotal = nil, nil
  end
  if flight.bar and self.built then
    self.flightBar:Start(flight, now - flight.start)
  end
end

-- record: we saw the landing on time, so the flight's time can be kept.
function Game:OnLanding(record)
  local flight = self.flight
  self.flight = nil
  self.db.flight.active = nil
  if record then
    local seconds = GetTime() - flight.start
    MJ.Flight.Record(self.db.flight.routes, flight.key, seconds)
    MJ.Flight.RecordPace(self.db.flight.pace, flight.map, flight.length, seconds)
  end
  if flight.bar and self.built then
    MJ.MainWindow.SetFlightBar(self.window, false)
    self:Pause()
  end
end

-- Flight bar button: the time left on the bar, to the party or raid.
-- about: it is an estimate (a route not flown before), and the message says so.
function Game:ShareETA(left, about)
  local flight = self.flight
  local channel = API.GroupChannel()
  if not (flight and flight.to and left and channel) then
    return
  end
  local s = MJ.Flight.Seconds(left)
  local time = s >= 60 and L.ETA_MIN_SEC:format(math.floor(s / 60), s % 60) or L.ETA_SEC:format(s)
  API.SendChat((about and L.ETA_MESSAGE_ABOUT or L.ETA_MESSAGE):format(flight.to, time), channel)
end

-- Options > AddOns checkbox and /murky flight on|off.
function Game:SetFlightAutoOpen(on)
  self.db.flight.autoOpen = on and true or false
end

function Game:Pause()
  if self.built and self.engine.state == "playing" then
    self.engine:Pause()
    self.menu:ShowPause()
  end
end

-- Restart the same mode: Arcade, or the chapter being played.
function Game:OnRestartClicked()
  self:StartGame(self.engine and self.engine.chapter)
end

function Game:OnWindowHidden()
  self:Pause()
  if self.menu.news.frame:IsShown() then
    self:ShowMainMenu()
  end
end

function Game:Show()
  self:ApplySkin()       -- (the faction may not be known yet when the addon loads)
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

Game.SCALE_MIN, Game.SCALE_MAX = 0.5, 1.5

function Game:SetScale(scale)
  self.db.window.scale = scale
  if self.built then
    MJ.MainWindow.ApplyLayout(self.window, self.db)
    if self.menu.options:IsShown() then
      self.menu:RefreshOptions()
    end
  end
end

-- One 10% step up (dir 1) or down (-1), from the nearest step.
function Game:StepScale(dir)
  local s = math.floor((self.db.window.scale or 1) * 10 + 0.5) + dir
  self:SetScale(math.max(Game.SCALE_MIN * 10, math.min(Game.SCALE_MAX * 10, s)) / 10)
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
  if self.built then
    self.sidebar:Refresh()
  end
  if self.built and self.menu.start:IsShown() then
    self:ShowMainMenu()
  elseif self.built and self.menu.highScores:IsShown() then
    self:ShowHighScores()
  end
end

-- /murky resetstory: the story from the beginning, without Pepe or the dragon's skin.
-- A game in progress is dropped; the record and the High Scores stay.
function Game:ResetStory()
  if self.built then
    self:EndLostRun()
  end
  MJ.Story.Reset(self.db.story)
  self:ApplySkin()
  if self.built then
    self.engine.rescue = false
    self.engine:Stop()
    self.renderer.pepeFree = false
    self.renderer:ClearPopups()
    self.renderer:ResetZones()
    self:ShowMainMenu()
  end
end

------------------------------------------------------------------- slash commands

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
    if s and s >= Game.SCALE_MIN and s <= Game.SCALE_MAX then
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
  elseif cmd == "options" then
    Game:Show()
    Game:ShowOptions()
  elseif cmd == "changelog" or cmd == "news" then
    Game:ShowNews()
  elseif cmd == "skin" then
    if MJ.Skins.Valid(arg) and MJ.Skins.IsLocked(arg, Game.db.story) then
      Print(L.SKIN_LOCKED:format(L[MJ.Skins.Get(arg).nameKey]))
    elseif MJ.Skins.Valid(arg) then
      Game:SetSkin(arg)
      Print(L.SKIN_SET:format(L[MJ.Skins.Get(arg).nameKey]))
    else
      Print(L.SKIN_BAD:format(table.concat(MJ.Skins.ORDER, ", ")))
    end
  elseif cmd == "share" then
    local scope, state = arg:match("^(%S+)%s+(%S+)$")
    if (scope == "guild" or scope == "friends") and (state == "on" or state == "off") then
      Game:SetSharing(scope, state == "on")
      Print(L.SHARE_SET:format(scope == "guild" and L.SHARE_GUILD or L.SHARE_FRIENDS, state == "on" and L.ON or L.OFF))
    else
      Print(L.HELP)
    end
  elseif cmd == "minimap" then
    local on = Game.db.minimap.hide
    Game:SetMinimapButton(on)
    Print(L.MINIMAP_SET:format(on and L.ON or L.OFF))
  elseif cmd == "flight" and (arg == "on" or arg == "off") then
    Game:SetFlightAutoOpen(arg == "on")
    Print(L.FLIGHT_SET:format(arg == "on" and L.ON or L.OFF))
  elseif cmd == "resetrecord" then
    Game:ResetRecord()
    Print(L.RECORD_RESET)
  elseif cmd == "resetstory" then
    Game:ResetStory()
    Print(L.STORY_RESET)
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
-- takeoff and landing (a client without an event skips it)
for _, e in ipairs({ "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "PLAYER_ENTERING_WORLD" }) do
  pcall(events.RegisterEvent, events, e)
end
-- guild and friends messages and lists (Social/Social.lua); a client without an event skips it
for _, e in ipairs(MJ.Social.EVENTS) do
  pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(self, event, arg1, ...)
  if event == "ADDON_LOADED" and arg1 == addonName then
    Game:InitDB()
    MJ.Social.Init(Game.db, Game)
    MJ.MinimapButton.Create(Game.db, Game)
    MJ.OptionsPanel.Create(Game)
    API.HookTakeTaxi(function(route) Game:OnFlightPicked(route) end)
    API.HookEarlyLanding(function() Game:OnEarlyLanding() end)
    if not Client.IsSupported() then
      Print(L.UNSUPPORTED:format(Client.Describe()))
    end
    self:UnregisterEvent("ADDON_LOADED")
  elseif event == "PLAYER_REGEN_DISABLED" then
    Game:Pause()
  elseif event == "PLAYER_CONTROL_LOST" or event == "PLAYER_CONTROL_GAINED" or event == "PLAYER_ENTERING_WORLD" then
    if Game.db then Game:CheckTaxi(event == "PLAYER_CONTROL_GAINED") end
    if event == "PLAYER_ENTERING_WORLD" and Game.newsDue and C_Timer and C_Timer.After then
      Game.newsDue = false
      C_Timer.After(3, function() Game:AnnounceNews() end)
    end
  elseif event ~= "ADDON_LOADED" then
    MJ.Social.OnEvent(event, arg1, ...)
  end
end)
