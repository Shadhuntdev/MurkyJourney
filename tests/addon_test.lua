--[[
  MurkyJourney - tests/addon_test.lua

  Loads the whole addon (in TOC order) on top of a minimal mock of the WoW UI
  API and plays it: opening the window, mouse control with a UI scale,
  pausing on hide and on combat, game over, record saved across a "/reload",
  and no texture/frame creation while playing.

  The mock only implements the methods the addon is expected to use; calling
  any other method raises an error, so typos and unexpected API use are caught.
  It cannot prove that the real client renders correctly: see COMPATIBILITY.md
  for the checks that need the game.

  Run from the addon folder:   lua tests/addon_test.lua
]]

local ADDON = "MurkyJourney"
local passed, failed = 0, 0
local function check(cond, msg)
  if cond then
    passed = passed + 1
  else
    failed = failed + 1
    print("FAIL: " .. msg)
  end
end

--------------------------------------------------------------------- WoW mock

local created = { frames = 0, textures = 0, fontstrings = 0 }
local eventFrames = {}
local missingAssets = {}
local cursorScreenX, cursorScreenY = 0, 0
local UI_SCALE = 0.8          -- effective scale of the window (UI scale x window scale)
local FIELD_LEFT = 140        -- left edge of the play field in its own coordinates

local function fileExists(path)
  local f = io.open(path, "rb")
  if f then f:close() return true end
  return false
end

-- Social mock state: game clock, pending C_Timer callbacks, addon messages sent
clock, timers, sent, prefixes = 0, {}, {}, {}
guild = { name = nil, members = {} }   -- members: the roster, as GetGuildRosterInfo names them
friendList = {}
inCombat = false

-- Advances the clock and runs the timers that are due.
local function Advance(seconds)
  clock = clock + seconds
  local again = true
  while again do
    again = false
    for i, tm in ipairs(timers) do
      if tm.at <= clock then
        table.remove(timers, i)
        tm.fn()
        again = true
        break
      end
    end
  end
end

local Methods = {}
-- Methods the addon feature-tests before calling (absent in a modern client).
local OPTIONAL = { SetGradientAlpha = true }

local function NewObject(kind, parent, name)
  local o = {
    _kind = kind, _parent = parent, _name = name, _shown = true,
    _scripts = {}, _w = 0, _h = 0, _level = parent and (parent._level or 0) + 1 or 0,
    _scale = 1, _points = {},
  }
  return setmetatable(o, {
    __index = function(_, k)
      if type(k) == "string" and k:sub(1, 1) == "_" then
        return nil                   -- mock-internal fields
      end
      local m = Methods[kind][k]
      if not m and OPTIONAL[k] then
        return nil
      end
      if not m then
        error("mock: " .. kind .. " has no method '" .. tostring(k) .. "'", 2)
      end
      return m
    end,
  })
end

local Region = {
  SetSize = function(s, w, h) s._w, s._h = w, h end,
  SetWidth = function(s, w) s._w = w end,
  SetHeight = function(s, h) s._h = h end,
  GetWidth = function(s) return s._w end,
  GetHeight = function(s) return s._h end,
  SetPoint = function(s, p, ...) s._points[p] = { ... } end,
  ClearAllPoints = function(s) s._points = {} end,
  SetAllPoints = function(s) s._points.ALL = true end,
  GetPoint = function() return "CENTER", nil, "CENTER", 10, -20 end,
  Show = function(s)
    local was = s._shown
    s._shown = true
    if not was and s._scripts.OnShow then s._scripts.OnShow(s) end
  end,
  Hide = function(s)
    local was = s._shown
    s._shown = false
    if was and s._scripts.OnHide then s._scripts.OnHide(s) end
  end,
  IsShown = function(s) return s._shown end,
  SetShown = function(s, v) if v then s:Show() else s:Hide() end end,
  SetAlpha = function(s, a) s._alpha = a end,
}

local function extend(base, extra)
  local t = {}
  for k, v in pairs(base) do t[k] = v end
  for k, v in pairs(extra) do t[k] = v end
  return t
end

Methods.Texture = extend(Region, {
  SetTexture = function(s, path)
    if type(path) == "string" and path:find("^Interface\\AddOns\\" .. ADDON) then
      local file = path:gsub("^Interface\\AddOns\\" .. ADDON .. "\\", ""):gsub("\\", "/") .. ".tga"
      if not fileExists(file) then missingAssets[file] = true end
    end
    s._tex = path
  end,
  SetColorTexture = function() end,
  SetGradient = function(s, orient, c1, c2)
    assert(orient == "VERTICAL" and type(c1) == "table" and type(c2) == "table", "SetGradient args")
  end,
  SetTexCoord = function(s, ...) s._coords = { ... } end,
  SetBlendMode = function() end,
  SetVertexColor = function() end,
  SetRotation = function(s, a) assert(type(a) == "number" and a == a, "rotation is a number") end,
})

Methods.FontString = extend(Region, {
  SetFont = function(s, path, size) assert(type(path) == "string" and size > 0, "SetFont args"); s._fontSize = size end,
  -- a rough width: half the font size per character
  GetStringWidth = function(s) return #(s._text or "") * (s._fontSize or 12) * 0.5 end,
  SetTextColor = function() end,
  SetShadowOffset = function() end,
  SetShadowColor = function() end,
  SetText = function(s, t) s._text = t end,
  GetText = function(s) return s._text end,
  SetJustifyH = function() end,
  SetSpacing = function() end,
})

Methods.Frame = extend(Region, {
  SetScript = function(s, name, fn) s._scripts[name] = fn end,
  GetScript = function(s, name) return s._scripts[name] end,
  SetFrameStrata = function() end,
  SetToplevel = function() end,
  SetClampedToScreen = function() end,
  SetMovable = function() end,
  EnableMouse = function() end,
  RegisterForDrag = function() end,
  StartMoving = function() end,
  StopMovingOrSizing = function() end,
  SetDontSavePosition = function() end,
  SetClipsChildren = function(s, v) s._clips = v end,
  SetFrameLevel = function(s, l) s._level = l end,
  GetFrameLevel = function(s) return s._level end,
  SetScale = function(s, v) s._scale = v end,
  GetLeft = function() return FIELD_LEFT end,
  GetCenter = function() return 700, 500 end,
  RegisterForClicks = function() end,
  GetEffectiveScale = function() return UI_SCALE end,
  IsMouseOver = function() return false end,
  IsVisible = function(s)
    local f = s
    while f do
      if not f._shown then return false end
      f = f._parent
    end
    return true
  end,
  RegisterEvent = function(s, e)
    s._events = s._events or {}
    s._events[e] = true
    eventFrames[s] = true
  end,
  UnregisterEvent = function(s, e) if s._events then s._events[e] = nil end end,
  CreateTexture = function(s)
    created.textures = created.textures + 1
    return NewObject("Texture", s)
  end,
  CreateFontString = function(s)
    created.fontstrings = created.fontstrings + 1
    return NewObject("FontString", s)
  end,
})
Methods.Button = extend(Methods.Frame, {})

local UIParent = NewObject("Frame")

local function SetupGlobals(toc)
  _G.UIParent = UIParent
  _G.Minimap = NewObject("Frame", UIParent, "Minimap")
  _G.Minimap:SetSize(140, 140)
  _G.CreateFrame = function(kind, name, parent)
    assert(Methods[kind], "mock CreateFrame: unsupported type " .. tostring(kind))
    created.frames = created.frames + 1
    local f = NewObject(kind, parent, name)
    if name then _G[name] = f end
    return f
  end
  _G.GetBuildInfo = function()
    if toc == 16001 then return "1.60.1", "60000", "Nov 1 2026", 16001 end
    return "12.1.7", "61000", "Dec 1 2026", toc
  end
  _G.GetCursorPosition = function() return cursorScreenX, cursorScreenY end
  _G.GetLocale = function() return "enUS" end
  _G.CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
  _G.UISpecialFrames = {}
  _G.SlashCmdList = {}
  _G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
  _G.SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 856 }
  _G.PlaySound = function() end
  _G.time = os.time
  _G.date = os.date
  _G.WOW_PROJECT_ID = 1
  _G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) _G.__lastChat = m end }
  -- guild and friends (Social/Social.lua)
  _G.GetTime = function() return clock end
  _G.C_Timer = { After = function(s, fn) timers[#timers + 1] = { at = clock + s, fn = fn } end }
  _G.C_ChatInfo = {
    RegisterAddonMessagePrefix = function(p) prefixes[p] = true end,
    SendAddonMessage = function(p, text, channel, target)
      sent[#sent + 1] = { prefix = p, text = text, channel = channel, target = target }
    end,
  }
  _G.IsInGuild = function() return guild.name ~= nil end
  _G.GetGuildInfo = function() return guild.name end
  _G.UnitName = function() return "Murkfan" end
  _G.UnitClass = function() return "Hunter", "HUNTER" end
  -- our realm is "Realm": "none" cuts only it off, "short" cuts any realm
  _G.Ambiguate = function(name, context)
    return (name:gsub(context == "short" and "%-.*$" or "%-Realm$", ""))
  end
  _G.GetNumGuildMembers = function() return guild.total or #guild.members end
  _G.GetGuildRosterInfo = function(i) return guild.members[i] end
  _G.InCombatLockdown = function() return inCombat end
  _G.C_FriendList = {
    GetNumFriends = function() return #friendList end,
    GetFriendInfoByIndex = function(i) return friendList[i] end,
  }
end

local function FireEvent(event, ...)
  for f in pairs(eventFrames) do
    if f._events and f._events[event] and f._scripts.OnEvent then
      f._scripts.OnEvent(f, event, ...)
    end
  end
end

local function TocFiles()
  local files = {}
  for line in io.lines(ADDON .. ".toc") do
    line = line:gsub("\r", "")
    if line ~= "" and not line:find("^#") then
      files[#files + 1] = (line:gsub("\\", "/"))
    end
  end
  return files
end

-- Loads the addon like the client does: every file gets (addonName, namespace).
local function LoadAddon(toc)
  SetupGlobals(toc)
  eventFrames = {}
  local ns = {}
  for _, file in ipairs(TocFiles()) do
    local chunk, err = loadfile(file)
    assert(chunk, err)
    chunk(ADDON, ns)
  end
  FireEvent("ADDON_LOADED", ADDON)
  return ns
end

-- Moves the mouse so that it is at field X = fx.
local function SetCursorFieldX(fx)
  cursorScreenX = (fx + FIELD_LEFT) * UI_SCALE
end

local function Frame(win, elapsed)
  if win:IsVisible() and win._scripts.OnUpdate then
    win._scripts.OnUpdate(win, elapsed)
  end
end

-- Left click on the play field.
local function Click(game)
  local field = game.window.field
  field._scripts.OnMouseDown(field, "LeftButton")
end

local function BotX(e)
  local floorY = e.lastTargetY or -math.huge
  local best, bestY
  for _, b in ipairs(e.targets.active) do
    if b.state == "idle" and b.y > floorY and (not bestY or b.y < bestY) then
      best, bestY = b, b.y
    end
  end
  return best and best.cx or e.murky.x
end

------------------------------------------------------------------------ tests

-- Load as Retail ------------------------------------------------------------
_G.MurkyJourneyDB = nil
local MJ = LoadAddon(120107)
check(MJ.Client.flavor == "retail" and MJ.Client.IsSupported(), "retail detected")
check(type(MurkyJourneyDB) == "table" and MurkyJourneyDB.best.score == 0, "SavedVariables initialised")
check(created.frames <= 3, "nothing heavy built before the game is opened (" .. created.frames .. " frames)")
check(SlashCmdList.MURKYJOURNEY ~= nil and SLASH_MURKYJOURNEY1 == "/murkyjourney", "slash command registered")
check(type(MurkyJourney_OnAddonCompartmentClick) == "function", "addon compartment function")
do
  local mm = _G.MurkyJourneyMinimapButton
  check(mm and mm._parent == Minimap and mm:IsShown() and mm._points.CENTER, "minimap button on the minimap")
  local dx, dy = mm._points.CENTER[3], mm._points.CENTER[4]
  check(math.abs(math.sqrt(dx * dx + dy * dy) - 75) < 0.01, "minimap button sits on the edge")
  mm._scripts.OnDragStart(mm)
  cursorScreenX, cursorScreenY = (700 + 100) * UI_SCALE, 500 * UI_SCALE
  mm._scripts.OnUpdate(mm)
  mm._scripts.OnDragStop(mm)
  check(math.abs(MurkyJourneyDB.minimap.angle) < 0.01 and not mm._scripts.OnUpdate, "dragging moves it around the edge")
end
do
  -- the addon list icon (TOC IconTexture) exists on disk
  local icon
  for line in io.lines(ADDON .. ".toc") do
    icon = icon or line:match("^## IconTexture:%s*(%S+)")
  end
  local rel = icon and icon:gsub("^Interface\\AddOns\\" .. ADDON .. "\\", ""):gsub("\\", "/")
  local fh = rel and io.open(rel .. ".tga", "rb")
  check(fh ~= nil, "TOC icon texture exists (" .. tostring(rel) .. ".tga)")
  if fh then fh:close() end
end

-- Open the window
SlashCmdList.MURKYJOURNEY("")
local win = _G.MurkyJourneyFrame
check(win and win:IsShown(), "/murkyjourney opens the window")
check(next(missingAssets) == nil, "all textures exist on disk")
for file in pairs(missingAssets) do print("  missing asset: " .. file) end
local Game, engine = MJ.Game, MJ.Game.engine
check(Game.menu.start:IsShown(), "main menu shown")
check(Game.menu.continueButton._alpha == 0.4, "Continue is dimmed with no run to continue")
Game.menu.continueButton._scripts.OnClick(Game.menu.continueButton)
check(Game.menu.start:IsShown() and Game.engine.state == "menu", "a dimmed Continue does nothing")
Game.menu.highScoresButton._scripts.OnClick(Game.menu.highScoresButton)
check(Game.menu.highScores:IsShown() and not Game.menu.start:IsShown(), "High Scores button opens the list")
check(Game.menu.hsEmpty:IsShown() and not Game.menu.hsRows[1][2]:IsShown(), "empty High Scores message")
check(Game.menu.tabs.me:IsSelected() and not Game.menu.tabs.guild:IsSelected(), "the personal tab opens first")
Game:ShowMainMenu()
check(Game.menu.start:IsShown(), "back to the main menu")
check(Game.window.clipped, "play field clips its children")
local found = false
for _, n in ipairs(UISpecialFrames) do if n == "MurkyJourneyFrame" then found = true end end
check(found, "Escape closes the window")

-- Idle frames on the start screen
for _ = 1, 30 do Frame(win, 1 / 60) end
check(engine.state == "menu", "engine waits on the start screen")

-- Start the game
local before = { frames = created.frames, textures = created.textures, fontstrings = created.fontstrings }
Game:StartGame()
check(engine.state == "playing" and not Game.menu:IsAnyShown(), "Start Game starts the run")

-- Murky waits on the snow until the player clicks
for _ = 1, 120 do Frame(win, 1 / 60) end
check(engine:IsWaitingForJump() and engine.murky.vy == 0, "no automatic jump at the start")
check(Game.renderer.hint:IsShown(), "click-to-jump hint shown while waiting")
Click(Game)
check(engine.murky.vy > 0 and engine.murky.launchT > 0, "a click on the field jumps")
Frame(win, 1 / 60)
check(not Game.renderer.hint:IsShown(), "hint hidden after the jump")
Click(Game)
check(not engine:Jump(), "no double jump in the air")

-- Mouse with a UI scale: Murky goes where the cursor is.
-- Disable the fall check while we steer it around without aiming at targets.
local realGameOver = engine.GameOver
engine.GameOver = function() end
SetCursorFieldX(100)
for _ = 1, 150 do Frame(win, 1 / 60) end
check(math.abs(engine.murky.x - 100) < 2, "Murky follows the cursor with UI scale (x=" .. engine.murky.x .. ")")
SetCursorFieldX(480)
for _ = 1, 150 do Frame(win, 1 / 60) end
check(math.abs(engine.murky.x - 480) < 2, "Murky follows the cursor to the right")
check(Game.renderer.murkyFacing == 1, "sprite faces right")

-- Cursor far outside the field: clamped inside
SetCursorFieldX(-500)
for _ = 1, 60 do Frame(win, 1 / 60) end
check(engine.murky.x >= engine.murky.w / 2 - 0.01, "Murky stays inside the field")
check(Game.renderer.murkyFacing == -1, "sprite faces left")
engine.GameOver = realGameOver

-- The cursor checks above may end the run (Murky wanders off its targets):
-- start a fresh one for the bot.
Game:StartGame()

-- Play with the bot until some targets and whelps
local targetsSeen, whelpsSeen = 0, 0
local maxTargetsShown = 0
for _ = 1, 60 * 60 do
  if engine.state ~= "playing" then break end
  local x = BotX(engine)
  for _, b in ipairs(engine.whelps.active) do
    -- like a player: only go for a whelp while rising toward it
    if b.state == "fly" and engine.murky.vy > 150 and b.y > engine.murky.y
      and b.y - engine.murky.y < 100 and math.abs(b.x - engine.murky.x) < 140 then x = b.x end
  end
  SetCursorFieldX(x)
  Click(Game)                        -- harmless in the air; jumps when standing on the snow
  Frame(win, 1 / 60)
  targetsSeen = engine.score.targets
  whelpsSeen = engine.score.whelps
  local shown = 0
  for _, v in ipairs(Game.renderer.targetVis) do if v.target:IsShown() then shown = shown + 1 end end
  if shown > maxTargetsShown then maxTargetsShown = shown end
  if targetsSeen > 60 and whelpsSeen > 0 then break end
end
check(engine.state == "playing", "bot still playing")
if _G.MJ_SNAPSHOT then _G.MJ_SNAPSHOT(Game) end  -- optional hook for tooling
check(targetsSeen > 25, "targets hit through the UI loop (" .. targetsSeen .. ")")
print(string.format("  played: %d targets, %d whelps, score %d, max targets on screen %d",
  targetsSeen, whelpsSeen, engine.score.score, maxTargetsShown))
check(maxTargetsShown > 3 and maxTargetsShown < 32, "target sprites visible and pool not exhausted")
check(Game.hud.values.targets._text == tostring(targetsSeen), "HUD shows targets")
check(created.frames == before.frames and created.textures == before.textures
  and created.fontstrings == before.fontstrings, "no frames/textures created while playing")

-- Zones: the scenery follows the player's faction and changes every 50 targets
do
  local r, Zones = Game.renderer, MJ.Zones
  check(r.route[1] == "elwynn" and r.ground._tex:find("elwynn_ground", 1, true) ~= nil, "Alliance starts in Elwynn")
  local played = engine.score.targets
  engine.score.targets = math.max(played, MJ.Config.ZONE_TARGETS)
  r:UpdateZone(engine, 1 / 60)
  check(r.skyNext:IsShown() and r.skyNext._tex:find("westfall_sky", 1, true) ~= nil, "next zone's sky fades in")
  check(r.zoneIndex == 2 and r.zone.id == "westfall", "zone 2 after 50 targets (" .. tostring(r.zone.id) .. ")")
  check(r.zoneLabel._text == "Westfall" and r.zoneLabel:IsShown(), "the zone name stays at the top of the field")
  check(math.abs(r.zoneLabel:GetStringWidth() - MJ.Config.FIELD_W / 2) < 0.5, "the zone name spans half the field")
  for _ = 1, 60 * 4 do r:UpdateZone(engine, 1 / 60) end
  check(r.sky._tex:find("westfall_sky", 1, true) and not r.skyNext:IsShown(),
    "sky cross-fade finishes")
  check(r.snowAlpha == 0, "no snow in Westfall")
  -- every zone of both routes has its three textures on disk
  local missing = {}
  for _, faction in ipairs({ "Alliance", "Horde" }) do
    for _, id in ipairs(Zones.Route(faction)) do
      local z = Zones.Get(id)
      check(z.name ~= id, "zone " .. id .. " has a localized name")
      for _, path in ipairs({ z.sky, z.far, z.ground }) do
        local rel = path:gsub("^Interface\\AddOns\\" .. ADDON .. "\\", ""):gsub("\\", "/")
        if not fileExists(rel .. ".tga") then missing[#missing + 1] = rel end
      end
    end
  end
  check(#missing == 0, "zone textures exist (" .. table.concat(missing, ", ") .. ")")
  check(Zones.Get("winterspring").snow and Zones.Get("tanaris").snow == false, "snow only in Winterspring")

  -- a Horde character starts in Durotar; snow fades in in Winterspring
  _G.UnitFactionGroup = function() return "Horde" end
  Game:StartGame()
  check(r.route[1] == "durotar" and r.sky._tex:find("durotar_sky", 1, true) ~= nil, "Horde starts in Durotar")
  check(r.snowAlpha == 0, "no snow in Durotar")
  local index = 0
  for i, id in ipairs(r.route) do if id == "winterspring" then index = i end end
  engine.score.targets = (index - 1) * MJ.Config.ZONE_TARGETS
  for _ = 1, 60 * 4 do r:UpdateZone(engine, 1 / 60) end
  check(r.zone.id == "winterspring" and r.snowAlpha == 1, "snow fades in in Winterspring")
  engine.score.targets = 10000
  r:UpdateZone(engine, 1 / 60)
  check(r.zoneIndex == #r.route, "the last zone stays until the end")
  _G.UnitFactionGroup = nil
  Game:StartGame()
  check(r.route[1] == "elwynn" and r.zoneIndex == 1, "new run starts again in the first zone")
end

-- Hiding the window pauses the game
local y, t = engine.murky.y, engine.time
win:Hide()
check(engine.state == "paused", "hiding the window pauses")
for _ = 1, 120 do Frame(win, 1 / 60) end
check(engine.murky.y == y and engine.time == t, "no simulation while hidden")
SlashCmdList.MURKYJOURNEY("show")
check(Game.menu.pause:IsShown(), "pause screen when shown again")
Frame(win, 1 / 60)
check(engine.time == t, "still paused until Resume")
Game:Resume()
check(engine.state == "playing" and not Game.menu:IsAnyShown(), "Resume continues")

-- Main menu during a run: the run pauses and Continue resumes it
do
  local my, mt = engine.murky.y, engine.time
  Game:ShowMainMenu()
  check(engine.state == "paused" and Game.menu.start:IsShown(), "main menu pauses the run")
  check(Game.menu.continueButton._alpha == 1, "Continue is enabled while a run is paused")
  for _ = 1, 60 do Frame(win, 1 / 60) end
  check(engine.murky.y == my and engine.time == mt, "no simulation behind the main menu")
  Game.menu.continueButton._scripts.OnClick(Game.menu.continueButton)
  check(engine.state == "playing" and not Game.menu:IsAnyShown(), "Continue resumes the run")
end

-- Entering combat pauses
FireEvent("PLAYER_REGEN_DISABLED")
check(engine.state == "paused" and Game.menu.pause:IsShown(), "combat pauses")
Game:Resume()

-- Header Restart button restarts a running game
local restartScript = Game.window.restartButton._scripts.OnClick
restartScript(Game.window.restartButton)
check(engine.state == "playing" and engine.score.targets == 0, "Restart button starts a new run")

-- Play a little, then fall
for _ = 1, 60 * 8 do
  if engine.state ~= "playing" then break end
  SetCursorFieldX(BotX(engine))
  Click(Game)
  Frame(win, 1 / 60)
end
local scoreBefore = engine.score.score
SetCursorFieldX(-100)
for _ = 1, 60 * 30 do
  if engine.state ~= "playing" then break end
  Frame(win, 1 / 60)
  if engine.state == "playing" and not engine.falling then
    SetCursorFieldX(engine.murky.x < MJ.Config.FIELD_W / 2 and MJ.Config.FIELD_W or 0)
  end
end
check(engine.state == "gameover", "missing the targets ends the game")
check(math.abs(engine.murky.y - engine:GroundCenter()) < 0.01 and engine.camera.y < 1,
  "Murky falls back to the start before the results")
check(Game.menu.results:IsShown(), "results screen")
SetCursorFieldX(120)
for _ = 1, 240 do Frame(win, 1 / 60) end
check(math.abs(engine.murky.x - 120) < 2, "Murky walks on the snow on the results screen")
check(Game.renderer.murkyTex and (Game.renderer.murkyTex:find("murky_idle") ~= nil), "idle animation on the snow")
check(MurkyJourneyDB.best.score >= scoreBefore and MurkyJourneyDB.best.score > 0, "record saved (" .. MurkyJourneyDB.best.score .. ")")
check(MurkyJourneyDB.best.games == 1, "games counted")
do
  local list = MurkyJourneyDB.scores
  check(#list == 1 and list[1].score == MurkyJourneyDB.best.score and list[1].zone == "elwynn",
    "the game is in the High Scores (" .. tostring(list[1] and list[1].zone) .. ")")
  check(Game.menu.resultBest._text:find("#1", 1, true) ~= nil, "results show the High Scores rank")
  Game:ShowHighScores()
  check(Game.menu.highScores:IsShown() and not Game.menu.hsEmpty:IsShown(), "High Scores list shown")
  local row1 = Game.menu.hsRows[1]
  check(row1.badge.num._text == 1 and row1[1]._text == MJ.HUD.FormatNumber(list[1].score)
    and row1[3]._text == "Elwynn Forest" and not Game.menu.hsRows[2][1]:IsShown(),
    "High Scores rows (" .. tostring(row1[3]._text) .. ")")
  check(Game.sidebar.rows[1].score._text == MJ.HUD.FormatNumber(list[1].score)
    and Game.sidebar.recordValue._text == MJ.HUD.FormatNumber(list[1].score), "the sidebar shows the record")
  Game:ShowMainMenu()
  check(Game.menu.start:IsShown() and Game.menu.continueButton._alpha == 0.4, "after game over there is nothing to continue")
end

-- Skins, sidebar and the scoreboard's tabs --------------------------------------
do
  local menu, side, window = Game.menu, Game.sidebar, Game.window
  check(window.side:IsShown() and win._w == MJ.MainWindow.WINDOW_W, "the sidebar is open by default")
  window.foldButton._scripts.OnClick(window.foldButton)
  check(not window.side:IsShown() and win._w == MJ.MainWindow.WINDOW_W_FOLDED and MurkyJourneyDB.window.folded,
    "the arrow folds the sidebar away")
  window.foldButton._scripts.OnClick(window.foldButton)
  check(window.side:IsShown() and not MurkyJourneyDB.window.folded, "and back")

  -- every skin: textures on disk, nothing created when switching
  local count = { frames = created.frames, textures = created.textures, fontstrings = created.fontstrings }
  local corner = window.chrome.nine.TL
  for _, id in ipairs(MJ.Skins.ORDER) do
    SlashCmdList.MURKYJOURNEY("skin " .. id)
    check(MurkyJourneyDB.skin == id and corner._tex:find("skin_" .. id .. "_win_corner", 1, true) ~= nil,
      "skin " .. id .. " applied")
    Game:ShowHighScores("guild")
    Game:ShowOptions()
  end
  check(next(missingAssets) == nil, "every skin's textures exist on disk")
  for file in pairs(missingAssets) do print("  missing asset: " .. file) end
  check(created.frames == count.frames and created.textures == count.textures
    and created.fontstrings == count.fontstrings, "switching skins creates nothing")
  SlashCmdList.MURKYJOURNEY("skin atlantis")
  check(MurkyJourneyDB.skin == "classic", "an unknown skin is refused")
  Game.menu.skinButtons.alliance._scripts.OnClick(Game.menu.skinButtons.alliance)
  check(MurkyJourneyDB.skin == "alliance", "the Options skin buttons switch the skin")

  -- tabs with no guild and no friends
  Game:ShowHighScores("guild")
  check(menu.tabs.guild:IsSelected() and menu.hsEmpty:IsShown()
    and menu.hsEmpty._text == MJ.L.NO_GUILD, "guild tab outside a guild (" .. tostring(menu.hsEmpty._text) .. ")")
  menu.tabs.friends._scripts.OnClick(menu.tabs.friends)
  check(menu.tabs.friends:IsSelected() and menu.hsRows[1][1]._text == "Murkfan " .. MJ.L.YOU_TAG
    and menu.hsEmpty._text == MJ.L.NO_FRIEND_SCORES, "friends tab: only you so far")
  side.tabs.guild._scripts.OnClick(side.tabs.guild)
  check(MurkyJourneyDB.sideScope == "guild" and side.empty._text == MJ.L.NO_GUILD, "sidebar guild tab")
  Game:ShowMainMenu()
end

-- Guild and friends -------------------------------------------------------------
do
  local Social, LB = MJ.Social, MJ.Leaderboard
  local db = MurkyJourneyDB
  local own = db.scores[1]
  local function Msg(text, channel, sender, prefix)
    FireEvent("CHAT_MSG_ADDON", prefix or "MurkyJ", text, channel, sender)
  end
  local function Sent(match, channel)
    for _, m in ipairs(sent) do
      if m.text:find(match) and (not channel or m.channel == channel) then return m end
    end
  end
  check(prefixes.MurkyJ, "addon message prefix registered")

  -- joining a guild: after the login delay, a request and our best go out
  guild.name = "Los Pantanosos"
  Advance(20)
  check(Sent("^R$", "GUILD") and Sent("^B\t" .. own.score .. "\t", "GUILD"), "login: request and best sent to the guild")
  local mine = Sent("^B\t", "GUILD")
  local f = LB.Split(mine.text)
  check(f[4] == own.zone and f[5] == "HUNTER" and LB.ValidId(f[7]), "our record carries zone, class and install id")

  -- records from guildmates
  Msg("B\t71330\t688\tungoro\tHUNTER\t1766000000\tabcdef123", "GUILD", "Ramaseca-Realm")
  Msg("B\t200\t20\telwynn\tMAGE\t1766000000\t", "GUILD", "Glubglub")
  check(db.guild.Ramaseca and db.guild.Ramaseca.score == 71330 and db.guild.Glubglub, "guild records kept")
  check(db.guildName == "Los Pantanosos", "the guild is noted")
  Msg("B\tnan\t1\telwynn\t\t\t", "GUILD", "Bad1")
  Msg("B\t500\t1\tatlantis\t\t\t", "GUILD", "Bad2")
  Msg("B\t-5\t1\telwynn\t\t\t", "GUILD", "Bad3")
  Msg("B\t500\t1\telwynn\t\t\t", "GUILD", "Bad4", "OtherAddon")
  Msg("B\t500\t1\telwynn\t\t\t", "GUILD", "Trusted Individual")
  check(not (db.guild.Bad1 or db.guild.Bad2 or db.guild.Bad3 or db.guild.Bad4 or db.guild["Trusted Individual"]),
    "bad records, other prefixes and stand-in names are dropped")
  Msg("B\t100\t1\telwynn\t\t\t", "GUILD", "Ramaseca")
  check(db.guild.Ramaseca.score == 71330, "a lower score does not replace a best")
  -- an alt of Ramaseca's (same install id) is one row, under the latest name
  Msg("B\t80000\t700\tungoro\tMAGE\t1766000100\tabcdef123", "GUILD", "Ramalt")
  check(db.guild.Ramalt and db.guild.Ramalt.score == 80000 and not db.guild.Ramaseca, "alts merge into one row")
  -- one of our own characters (our install id) is never listed
  Msg("B\t90000\t700\tungoro\tMAGE\t1766000100\t" .. Social.InstallId(), "GUILD", "MyAlt")
  check(not db.guild.MyAlt, "our own alts are not listed")
  -- a copied install id takes nobody's row
  Msg("B\t1\t1\telwynn\t\t1766000200\tabcdef123", "GUILD", "Mallory")
  check(db.guild.Ramalt and db.guild.Ramalt.score == 80000 and not db.guild.Mallory, "a copied install id takes no row")
  -- a namesake on another realm is another player, and so is our own name there
  Msg("B\t300\t20\telwynn\t\t\t", "GUILD", "Glubglub-OtherRealm")
  Msg("B\t400\t20\telwynn\t\t\t", "GUILD", "Murkfan-OtherRealm")
  check(db.guild.Glubglub.score == 200 and db.guild["Glubglub-OtherRealm"].score == 300
    and db.guild["Murkfan-OtherRealm"], "namesakes on other realms are kept apart")
  db.guild["Glubglub-OtherRealm"], db.guild["Murkfan-OtherRealm"] = nil, nil

  local rows = Social.Rows("guild")
  check(#rows == 3 and rows[1].name == "Ramalt" and LB.OwnRow(rows), "guild ranking: others and us")
  Game:ShowHighScores("guild")
  local menu = Game.menu
  check(menu.hsRows[1][1]._text == "Ramalt" and menu.hsRows[1][2]._text == "80,000" and not menu.hsEmpty:IsShown(),
    "the guild tab lists the records")
  check(menu.sheetHead._text == "<Los Pantanosos>", "the guild's name heads the list")
  check(MJ.HUD.FormatNumber(1234567890123456) == "1,234,567,890,123,456", "big scores are written in full")
  check(Game.sidebar.rows[1].name._text == "Ramalt", "the sidebar's guild tab too")

  -- who left the guild is no longer shown; a roster with gaps (only those online) hides nobody
  guild.members, guild.total = { "Ramalt-Realm", "Murkfan-Realm" }, 3
  FireEvent("GUILD_ROSTER_UPDATE")
  check(#Social.Rows("guild") == 3, "an incomplete roster hides nobody")
  guild.total = nil
  FireEvent("GUILD_ROSTER_UPDATE")
  check(#Social.Rows("guild") == 2 and Social.Count("guild") == 1 and db.guild.Glubglub, "former guildmates are hidden")

  -- a request is answered once a minute at most
  local before = #sent
  Msg("R", "GUILD", "Lumentia")
  Advance(5)
  check(#sent == before + 1 and sent[#sent].text:find("^B\t"), "a request is answered with our best")
  Msg("R", "GUILD", "Lumentia")
  Advance(5)
  check(#sent == before + 1, "but not twice in a minute")

  -- nothing goes out in combat
  inCombat = true
  clock = clock + 120
  Msg("R", "GUILD", "Lumentia")
  Advance(5)
  check(#sent == before + 1, "nothing sent in combat")
  inCombat = false
  Advance(6)
  check(#sent == before + 2, "sent once combat ends")

  -- a new guild: the old guild's records go
  guild.name = "Otra Hermandad"
  FireEvent("PLAYER_GUILD_UPDATE")
  check(next(db.guild) == nil and db.guildName == "Otra Hermandad", "changing guild clears its records")

  -- friends: asked when seen online; their answers kept; strangers ignored
  friendList[1] = { name = "Kaelthrin-OtherRealm", connected = true }
  friendList[2] = { name = "Pecezuelo", connected = false }
  FireEvent("FRIENDLIST_UPDATE")
  Advance(3)
  check(Sent("^FR$", "WHISPER") and Sent("^FR$", "WHISPER").target == "Kaelthrin-OtherRealm", "an online friend is asked")
  FireEvent("CHAT_MSG_ADDON", "MurkyJ", "FB\t82015\t790\tburningsteppes\tDEATHKNIGHT\t1766000000\tzzzzzz999", "WHISPER", "Kaelthrin-OtherRealm")
  FireEvent("CHAT_MSG_ADDON", "MurkyJ", "FB\t99999\t790\tburningsteppes\t\t\t", "WHISPER", "Stranger")
  check(db.friends["Kaelthrin-OtherRealm"] and db.friends["Kaelthrin-OtherRealm"].score == 82015 and not db.friends.Stranger,
    "friends' records kept, strangers' ignored")
  local n = #sent
  FireEvent("CHAT_MSG_ADDON", "MurkyJ", "FR", "WHISPER", "Kaelthrin-OtherRealm")
  Advance(3)
  check(#sent > n and Sent("^FB\t", "WHISPER"), "a friend's request is answered")
  Game:ShowHighScores("friends")
  check(menu.hsRows[1][1]._text == "Kaelthrin-OtherRealm", "the friends tab lists them")
  check(MJ.Boards.RankLine():find("#2", 1, true) ~= nil, "the main menu shows our place")

  -- the Share button: our best to the guild and to friends who run the addon, then a pause
  Game:ShowMainMenu()
  n = #sent
  menu.shareButton._scripts.OnClick(menu.shareButton)
  Advance(5)
  local guildMsg, friendMsg = false, false
  for i = n + 1, #sent do
    if sent[i].text:find("^B\t") and sent[i].channel == "GUILD" then guildMsg = true end
    if sent[i].text:find("^FB\t") and sent[i].target == "Kaelthrin-OtherRealm" then friendMsg = true end
  end
  -- the test mode switch: off by default, saved, used from the next new game
  local tb = menu.testModeButton
  check(not db.testMode and tb.label._text:find(": Off", 1, true), "test mode starts off")
  tb._scripts.OnClick(tb)
  check(db.testMode and tb.label._text:find(": On", 1, true), "the switch turns test mode on")
  Game:StartGame()
  check(Game.engine.testMode, "a new game uses test mode")
  Game:ShowMainMenu()
  tb._scripts.OnClick(tb)
  Game:StartGame()
  check(not db.testMode and not Game.engine.testMode, "and normal play once it is off")
  Game:ShowMainMenu()
  check(guildMsg and friendMsg and _G.__lastChat == MJ.L.SHARE_DONE_GUILD:format(1), "Share sends our best to the guild and friends")
  n = #sent
  menu.shareButton._scripts.OnClick(menu.shareButton)
  Advance(5)
  check(#sent == n and _G.__lastChat == MJ.L.SHARE_WAIT, "Share cannot be spammed")

  -- sharing off: nothing is kept or sent
  SlashCmdList.MURKYJOURNEY("share guild off")
  check(db.share.guild == false, "/murkyjourney share guild off")
  guild.name = "Otra Hermandad"
  n = #sent
  Msg("B\t5000\t100\telwynn\t\t\t", "GUILD", "Nimbria")
  Msg("R", "GUILD", "Nimbria")
  clock = clock + 120
  Advance(5)
  check(not db.guild.Nimbria and #sent == n, "with guild sharing off nothing is kept or sent")
  Game:ShowHighScores("guild")
  check(menu.hsEmpty._text == MJ.L.SHARE_OFF_GUILD, "the guild tab says sharing is off")
  Game:ShowOptions()
  menu.shareButtons.guild._scripts.OnClick(menu.shareButtons.guild)
  check(db.share.guild == true and menu.shareButtons.guild.label._text:find(MJ.L.ON, 1, true), "Options turn it back on")
  Advance(20)
  Game:ShowMainMenu()
end

local record = MurkyJourneyDB.best.score
for _ = 1, 30 do Frame(win, 1 / 60) end   -- frames on the results screen are fine

-- Restart from the results screen, and Close
Game:StartGame()
check(engine.state == "playing" and engine.score.score == 0, "restart from results")
SlashCmdList.MURKYJOURNEY("hide")
check(not win:IsShown() and engine.state == "paused", "/murkyjourney hide closes and pauses")

-- Slash commands
SlashCmdList.MURKYJOURNEY("scale 1.2")
check(MurkyJourneyDB.window.scale == 1.2 and win._scale == 1.2, "scale command")
SlashCmdList.MURKYJOURNEY("scale 9")
check(MurkyJourneyDB.window.scale == 1.2, "bad scale rejected")
Game:ShowOptions()
local menu = Game.menu
menu.scaleUp._scripts.OnClick(menu.scaleUp)
check(MurkyJourneyDB.window.scale == 1.3 and win._scale == 1.3 and menu.scaleValue._text == "130%", "Options + grows the window 10%")
SlashCmdList.MURKYJOURNEY("scale 1.47")
menu.scaleUp._scripts.OnClick(menu.scaleUp)
check(MurkyJourneyDB.window.scale == 1.5, "a step snaps to the nearest 10%")
menu.scaleUp._scripts.OnClick(menu.scaleUp)
check(MurkyJourneyDB.window.scale == 1.5 and menu.scaleUp.label._text == "+", "+ stops at 150%")
for _ = 1, 12 do menu.scaleDown._scripts.OnClick(menu.scaleDown) end
check(MurkyJourneyDB.window.scale == 0.5 and menu.scaleValue._text == "50%", "- stops at 50%")
SlashCmdList.MURKYJOURNEY("scale 1")
do
  local mm = _G.MurkyJourneyMinimapButton
  menu.minimapToggle._scripts.OnClick(menu.minimapToggle)
  check(MurkyJourneyDB.minimap.hide and not mm:IsShown() and menu.minimapToggle.label._text:find(MJ.L.OFF, 1, true), "Options hide the minimap button")
  SlashCmdList.MURKYJOURNEY("minimap")
  check(not MurkyJourneyDB.minimap.hide and mm:IsShown(), "/murkyjourney minimap shows it again")
  local was = win:IsShown()
  mm._scripts.OnClick(mm)
  check(win:IsShown() ~= was, "the minimap button opens or closes the game")
  mm._scripts.OnClick(mm)
end
Game:ShowMainMenu()
SlashCmdList.MURKYJOURNEY("help")
check(type(_G.__lastChat) == "string" and _G.__lastChat:find("/murkyjourney"), "help printed")

-- "/reload": load everything again with the same SavedVariables table
local saved = MurkyJourneyDB
created = { frames = 0, textures = 0, fontstrings = 0 }
_G.MurkyJourneyFrame = nil
MJ = LoadAddon(120107)
check(MurkyJourneyDB == saved and MurkyJourneyDB.best.score == record, "record kept after /reload")
check(#MurkyJourneyDB.scores == 1 and MurkyJourneyDB.scores[1].score == record, "High Scores kept after /reload")
SlashCmdList.MURKYJOURNEY("")
check(MJ.Game.menu.startRecord._text and MJ.Game.menu.startRecord._text:find("Record"), "start screen shows the record")

SlashCmdList.MURKYJOURNEY("resetrecord")
check(MurkyJourneyDB.best.score == 0 and #MurkyJourneyDB.scores == 0, "resetrecord clears the record and the High Scores")
SlashCmdList.MURKYJOURNEY("scores")
check(MJ.Game.menu.highScores:IsShown() and MJ.Game.menu.hsEmpty:IsShown(), "/murkyjourney scores")

-- Forever client detection ----------------------------------------------------
_G.MurkyJourneyDB = nil
created = { frames = 0, textures = 0, fontstrings = 0 }
MJ = LoadAddon(16001)
check(MJ.Client.flavor == "forever" and MJ.Client.IsSupported(), "forever detected")
SlashCmdList.MURKYJOURNEY("")
MJ.Game:StartGame()
for _ = 1, 120 do Frame(_G.MurkyJourneyFrame, 1 / 60) end
check(MJ.Game.engine.state == "playing", "plays on forever")

-- Old SavedVariables (dbVersion 1 called the whelps "birds") are migrated ------
_G.MurkyJourneyDB = { dbVersion = 1, best = { score = 500, height = 40, targets = 9, birds = 3, date = 1, bestHeight = 40, games = 4 } }
created = { frames = 0, textures = 0, fontstrings = 0 }
MJ = LoadAddon(120107)
check(MurkyJourneyDB.best.whelps == 3 and MurkyJourneyDB.best.birds == nil and MurkyJourneyDB.best.score == 500
  and MurkyJourneyDB.dbVersion == 4, "old record migrated (birds -> whelps)")
check(MurkyJourneyDB.skin == "alliance" and MurkyJourneyDB.share.guild == true and type(MurkyJourneyDB.guild) == "table",
  "new settings get their defaults")
check(#MurkyJourneyDB.scores == 1 and MurkyJourneyDB.scores[1].score == 500 and MurkyJourneyDB.scores[1].whelps == 3,
  "an old record becomes the first High Score")

-- Unsupported clients warn once -------------------------------------------------
_G.__lastChat = nil
MJ = LoadAddon(11507)
check(MJ.Client.flavor == "classic_era" and not MJ.Client.IsSupported(), "classic era detected as untested")
check(_G.__lastChat and _G.__lastChat:find("not been tested"), "untested client warning")

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
  error("addon tests failed")
end
