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
  SetFont = function(s, path, size) assert(type(path) == "string" and size > 0, "SetFont args") end,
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
check(created.frames <= 2, "nothing heavy built before the game is opened (" .. created.frames .. " frames)")
check(SlashCmdList.MURKYJOURNEY ~= nil and SLASH_MURKYJOURNEY1 == "/murkyjourney", "slash command registered")
check(type(MurkyJourney_OnAddonCompartmentClick) == "function", "addon compartment function")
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
check(Game.menu.start:IsShown(), "start screen shown")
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
SlashCmdList.MURKYJOURNEY("help")
check(type(_G.__lastChat) == "string" and _G.__lastChat:find("/murkyjourney"), "help printed")

-- "/reload": load everything again with the same SavedVariables table
local saved = MurkyJourneyDB
created = { frames = 0, textures = 0, fontstrings = 0 }
_G.MurkyJourneyFrame = nil
MJ = LoadAddon(120107)
check(MurkyJourneyDB == saved and MurkyJourneyDB.best.score == record, "record kept after /reload")
SlashCmdList.MURKYJOURNEY("")
check(MJ.Game.menu.startRecord._text and MJ.Game.menu.startRecord._text:find("Record"), "start screen shows the record")

SlashCmdList.MURKYJOURNEY("resetrecord")
check(MurkyJourneyDB.best.score == 0, "resetrecord")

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
  and MurkyJourneyDB.dbVersion == 2, "old record migrated (birds -> whelps)")

-- Unsupported clients warn once -------------------------------------------------
_G.__lastChat = nil
MJ = LoadAddon(11507)
check(MJ.Client.flavor == "classic_era" and not MJ.Client.IsSupported(), "classic era detected as untested")
check(_G.__lastChat and _G.__lastChat:find("not been tested"), "untested client warning")

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
  error("addon tests failed")
end
