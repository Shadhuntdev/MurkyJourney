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
-- flights, groups and the options panel
taxi = { on = false, nodes = {}, routes = {} }   -- nodes: { name, type, x, y }; routes: slot -> its hops' slots
inGroup = false
chatSent, optionPanels = {}, {}
played = {}                   -- sound files played, by name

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
  SetVertexColor = function(s, r) s._red = r end,
})

Methods.FontString = extend(Region, {
  SetFont = function(s, path, size) assert(type(path) == "string" and size > 0, "SetFont args"); s._fontSize = size end,
  -- a rough width: half the font size per character
  GetStringWidth = function(s) return #(s._text or "") * (s._fontSize or 12) * 0.5 end,
  SetTextColor = function() end,
  -- a rough height: the lines its width breaks it into
  GetStringHeight = function(s)
    local size = s._fontSize or 12
    return math.max(1, math.ceil(#(s._text or "") * size * 0.5 / math.max(1, s._w))) * (size + 3)
  end,
  SetWordWrap = function(s, on) s._wrap = on end,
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
Methods.ScrollFrame = extend(Methods.Frame, {
  SetScrollChild = function(s, child) s._child = child end,
  EnableMouseWheel = function() end,
  SetVerticalScroll = function(s, v) s._scroll = v end,
})
Methods.CheckButton = extend(Methods.Button, {
  SetChecked = function(s, v) s._checked = v and true or false end,
  GetChecked = function(s) return s._checked end,
})

local UIParent = NewObject("Frame")

local addonVersion = "9.9.9"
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
  _G.PlaySoundFile = function(path, channel)
    assert(channel == "SFX", "sound channel")
    local file = path:gsub("^Interface\\AddOns\\" .. ADDON .. "\\", ""):gsub("\\", "/")
    if not fileExists(file) then missingAssets[file] = true end
    played[#played + 1] = file:match("sound_(%w+)%.ogg$")
  end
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
  _G.UnitOnTaxi = function() return taxi.on end
  _G.NumTaxiNodes = function() return #taxi.nodes end
  _G.TaxiNodeName = function(i) return taxi.nodes[i] and taxi.nodes[i][1] end
  _G.TaxiNodeGetType = function(i) return taxi.nodes[i] and taxi.nodes[i][2] end
  _G.TakeTaxiNode = function() end
  _G.TaxiNodePosition = function(i) local n = taxi.nodes[i]; if n then return n[3], n[4] end end
  _G.GetNumRoutes = function(i) return taxi.routes[i] and #taxi.routes[i] or 0 end
  _G.TaxiGetNodeSlot = function(i, hop, isSource) assert(isSource == false, "hop destinations"); return taxi.routes[i][hop] end
  _G.TaxiRequestEarlyLanding = function() end
  -- the flight map and the player's position on it (taxi.map nil: a client without them)
  local function vec(x, y) return { GetXY = function() return x, y end } end
  _G.GetTaxiMapID = function() return taxi.map end
  _G.C_TaxiMap = { GetAllTaxiNodes = function(map)
    local list = {}
    for i, n in ipairs(taxi.nodes) do list[i] = { slotIndex = i, position = vec(n[3] or 0, n[4] or 0) } end
    return map == taxi.map and list or {}
  end }
  _G.C_Map = { GetPlayerMapPosition = function(map, unit)
    return map == taxi.map and unit == "player" and taxi.pos and vec(taxi.pos[1], taxi.pos[2]) or nil
  end }
  _G.hooksecurefunc = function(name, post)
    local orig = _G[name]
    _G[name] = function(...) orig(...) post(...) end
  end
  _G.LE_PARTY_CATEGORY_HOME, _G.LE_PARTY_CATEGORY_INSTANCE = 1, 2
  _G.IsInGroup = function(category) return category ~= 2 and inGroup end
  _G.IsInRaid = function() return false end
  _G.C_ChatInfo.SendChatMessage = function(msg, channel) chatSent[#chatSent + 1] = { msg = msg, channel = channel } end
  _G.C_AddOns = { GetAddOnMetadata = function(_, field) return field == "Version" and addonVersion or nil end }
  if toc == 16001 then
    -- an older options API
    _G.Settings = nil
    _G.InterfaceOptions_AddCategory = function(panel) optionPanels[#optionPanels + 1] = panel end
  else
    _G.InterfaceOptions_AddCategory = nil
    _G.Settings = {
      RegisterCanvasLayoutCategory = function(panel, name)
        optionPanels[#optionPanels + 1] = panel
        return { name = name }
      end,
      RegisterAddOnCategory = function(category) assert(category.name, "a category") end,
    }
  end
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

-- A score with pearls, as shown.
local function Pearly(pearls, points)
  return "|TInterface\\AddOns\\MurkyJourney\\Assets\\pearl:0|t×" .. pearls .. " " .. points
end

-- A record as a player with our version sends it (the version is the 8th field).
local function Ver(text)
  local _, tabs = text:gsub("\t", "")
  return text:find("^F?B\t") and tabs == 6 and text .. "\t" .. addonVersion or text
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
-- release: as packaged, with the --@debug@ blocks commented out.
local function LoadAddon(toc, release)
  SetupGlobals(toc)
  eventFrames = {}
  local ns = {}
  for _, file in ipairs(TocFiles()) do
    local f = assert(io.open(file, "rb"))
    local code = f:read("*a")
    f:close()
    if release then
      code = code:gsub("%-%-@debug@", "--[==[@debug@"):gsub("%-%-@end%-debug@", "--@end-debug@]==]")
    end
    local chunk, err = loadstring(code, "@" .. file)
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
-- events, minimap button, and the options panel with its check buttons
check(created.frames <= 6, "nothing heavy built before the game is opened (" .. created.frames .. " frames)")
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
do
  local C, at = MJ.Config, Game.menu.startRanks._points.BOTTOM
  local feet = C.GROUND_Y + C.MURKY_H * 0.5 + C.MURKY_SPRITE_OFFSET_Y - C.MURKY_SPRITE * 0.5
  check(at and at[2] + 12 < feet, "your places in the lists are under the small Murky")
end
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
  r.snow[1].x = 100
  r:DrawSnow(0.1, r.lastCamY)
  check(r.zone.sky:find("winterspring_sky", 1, true) and r.snow[1].x > 100, "Winterspring by day, its snow blown by the wind")
  engine.score.targets = 10000
  r:UpdateZone(engine, 1 / 60)
  check(r.zoneIndex == #r.route, "the last zone stays until the end")
  _G.UnitFactionGroup = nil
  Game:StartGame()
  check(r.route[1] == "elwynn" and r.zoneIndex == 1, "new run starts again in the first zone")
end

-- Story mode: introduction, map, a chapter, falling, the feather, the ending and the reward
do
  local menu, story, r, hud = Game.menu, Game.menu.story, Game.renderer, Game.hud
  local db = MurkyJourneyDB
  local function press(b) b._scripts.OnClick(b) end
  local function finish(chapter)              -- reach the goal without playing the 200 targets
    Game:StartGame(chapter)
    Click(Game)
    Frame(win, 1 / 60)
    engine.progress = engine.goal
    engine.score.score = 100
    engine:Finish("won", "chapter")
  end
  local objects = { created.frames, created.textures, created.fontstrings }

  Game:ShowMainMenu()
  check(menu.startStory._text == "Chapter 1 of 10", "the main menu shows the story's progress")
  press(menu.storyButton)
  check(engine.state == "paused" and story.intro:IsShown() and not menu.start:IsShown(), "the first time Story shows the introduction")
  press(story.introButton)
  check(story.map:IsShown() and not story.intro:IsShown() and db.story.seen, "then the map")
  check(story.nodes[1].name._text == "Elwynn Forest" and story.nodes[10].name._text == "Onyxia's Lair", "the map follows the route")
  press(story.nodes[2].button)
  check(story.picked == 1, "a locked chapter can't be picked")
  press(story.playButton)
  check(engine.state == "playing" and engine.chapter == 1 and engine.goal == MJ.Config.STORY_TARGETS and not menu:IsAnyShown(),
    "Play starts the chapter")
  Frame(win, 1 / 60)
  check(story.card:IsShown() and story.cardText._text == MJ.L.STORY_elwynn, "the chapter card waits for the first click")
  check(hud.values.targets._text == "0/200" and hud.values.best._text == "1/10" and hud.labels.best._text == "Chapter",
    "the HUD shows the goal and the chapter")
  Click(Game)
  Frame(win, 1 / 60)
  check(not story.card:IsShown(), "the card goes away with the jump")
  press(Game.window.restartButton)
  check(engine.chapter == 1 and engine:IsWaitingForJump(), "Restart plays the same chapter")

  -- the goal is drawn as the feather when it comes into view
  local goal = { cx = 200, y = engine.camera.y + 300, goal = true }
  r:DrawGoal(goal, engine.camera.y)
  check(r.goal:IsShown() and r.goal._tex:find("feather", 1, true) and not r.chain:IsShown(), "the feather is the goal")
  r:DrawGoal(nil, engine.camera.y)
  check(not r.goal:IsShown() and not r.goalGlow:IsShown(), "no goal in sight, nothing drawn")

  -- falling: no record, nothing kept
  local games, scores = db.best.games, #db.scores
  Click(Game)
  Frame(win, 1 / 60)
  engine.progress = 58
  engine:GameOver("missed")
  check(menu.results:IsShown() and menu.resultLines._text == "The feather was 142 targets away", "falling tells how far the feather was")
  check(menu.resultRestart.label._text == "Try Again" and menu.resultBack.label._text == "Map", "retry or map")
  press(menu.resultBack)
  check(story.map:IsShown() and db.story.done == 0, "Map after falling")

  -- the feather
  finish(1)
  check(story.done:IsShown() and db.story.done == 1 and db.story.best[1] == 100, "a completed chapter is kept")
  press(story.nextButton)
  check(engine.chapter == 2 and r.zone.id == "westfall" and r.ground._tex:find("westfall_ground", 1, true), "the next chapter, in its zone")

  -- a replay shows every feather found so far
  db.story.done = 4
  finish(2)
  local lit = 0
  for _, t in ipairs(story.doneFeathers) do
    if t._red == 1 then lit = lit + 1 end
  end
  check(lit == 4 and db.story.done == 4, "a replay shows every feather found (" .. lit .. ")")
  db.story.done = 1

  -- test mode: no chapter can be skipped either; the completed ones are kept, with no best score
  Game:SetTestMode(true)
  Game:ShowStory()
  press(story.nodes[10].button)
  check(story.picked == 2, "test mode opens no locked chapter")
  press(story.nodes[1].button)
  check(story.picked == 1, "a completed chapter can be picked")
  Game:StartGame(5)
  check(story.map:IsShown() and engine.chapter ~= 5, "a locked chapter can't be started")
  db.story.done = 9
  Game:ShowStory()
  press(story.playButton)
  check(engine.chapter == 10 and engine.goal == MJ.Config.TEST_ZONE_TARGETS and r.zone.id == "onyxia", "test mode has short chapters")
  r:DrawGoal(goal, engine.camera.y)
  check(r.goal._tex:find("pepe_cage", 1, true) and r.chain:IsShown(), "the cage is the last goal")
  local skin = db.skin
  db.skin, db.story.done = "dragon", 9
  Game:ApplySkin()
  check(MJ.Skins.Current().id ~= "dragon", "the dragon's skin waits for Pepe")
  finish(10)
  check(MJ.Skins.Current().id == "dragon", "and is back as soon as he is free")
  db.skin = skin
  Game:ApplySkin()
  check(story.ending:IsShown() and MJ.Story.IsFinished(db.story), "test mode keeps the progress")
  check(db.story.best[10] == nil, "but no best score")
  db.story.done = 4

  -- a whole short chapter through the UI loop, up to the real goal
  Game:StartGame(5)
  local seen = false
  for _ = 1, 60 * 120 do
    if engine.state ~= "playing" then break end
    if engine:IsWaitingForJump() then Click(Game) end
    SetCursorFieldX(BotX(engine))
    Frame(win, 1 / 60)
    seen = seen or r.goal:IsShown()
  end
  check(engine.state == "won" and seen and story.done:IsShown(), "a chapter played to its feather (" .. engine.state .. ")")
  check(db.story.done == 5, "its feather is a checkpoint")
  Game:ShowStory()
  check(story.picked == 6, "the map goes on from the next chapter")

  -- pausing a chapter: Continue after a look at the map
  Game:StartGame(5)
  win:Hide()
  win:Show()
  check(menu.pause:IsShown() and engine.state == "paused", "hiding the window pauses a chapter")
  Game:ShowStory()
  Game:ShowMainMenu()
  press(menu.continueButton)
  check(engine.state == "playing" and engine.chapter == 5, "Continue resumes the chapter")

  Game:SetTestMode(false)
  engine:Finish("won", "chapter")
  press(story.nextButton)
  check(engine.state == "playing" and engine.chapter == 6 and not engine.testMode, "its feather opens the next one")

  -- the ending: Pepe rides along in Arcade
  Game:StartGame()
  Frame(win, 1 / 60)
  check(not r.pepe:IsShown() and hud.labels.best._text == "Best", "Arcade: no Pepe before the end of the story")
  db.story.done = 9
  finish(10)
  check(story.ending:IsShown() and MJ.Story.IsFinished(db.story), "the story ends")
  Game:StartGame()
  Frame(win, 1 / 60)
  check(engine.chapter == nil and r.pepe:IsShown(), "Pepe rides along in Arcade")
  -- losing: with Pepe he catches Murky; in the story it crashes
  local function turned(tex) return #tex._coords == 8 and math.abs(tex._coords[2]) > 1e-6 end
  local function lose()
    local seen = {}
    local function shown(list)
      for _, p in ipairs(list) do if p.tex:IsShown() then return true end end
      return false
    end
    Click(Game)
    engine.score.targets = 3
    engine.murky.y = engine:GroundCenter() + 3000
    engine.camera.y = engine.murky.y - 100
    engine:StartFall(engine:GroundCenter())
    for _ = 1, 60 * 6 do
      if engine.state ~= "playing" then break end
      Frame(win, 1 / 60)
      local tex = r.murkyTex:match("murky_(%a+)")
      seen[tex] = true
      if tex == "tumble" and turned(r.murky) then seen.turned = true end
      if r.pepe:IsShown() then seen[r.pepeTex:match("pepe_?%a*$")] = true end
      if engine.falling and not r.pepe:IsShown() then seen.alone = true end
      for _, name in ipairs({ "puffs", "clods", "stars", "feathers" }) do
        if shown(r[name]) then seen[name] = true end
      end
    end
    Frame(win, 1 / 60)
    seen.clean = not (shown(r.puffs) or shown(r.clods) or shown(r.stars) or shown(r.feathers)) and not turned(r.murky)
    return seen
  end
  local best, list = db.best, db.scores       -- (this game does not count)
  db.best, db.scores = { score = 0 }, {}
  local s = lose()
  db.best, db.scores = best, list
  check(s.tumble and s.turned and s.hang and s.idle and not s.splat, "Arcade with Pepe: he catches Murky")
  check(s.alone and s.pepe_up and s.pepe_down and s.feathers and not s.stars, "he flies back from afar")
  check(engine.state == "gameover" and s.clean and r.pepe:IsShown() and r.pepeTex:find("pepe$"), "and ends on Murky's head")
  Game:StartGame(3)
  Frame(win, 1 / 60)
  check(not r.pepe:IsShown(), "Pepe is not in the story's chapters")
  s = lose()
  check(s.tumble and s.turned and s.splat and s.push and s.dizzy and not s.hang, "a chapter: Murky crashes and gets up")
  check(s.puffs and s.clods and s.stars and not s.feathers and s.clean, "with dust and stars, gone afterwards")
  check(db.best.games == games and #db.scores == scores, "the story touches no record")
  check(created.frames == objects[1] and created.textures == objects[2] and created.fontstrings == objects[3],
    "the story creates no objects")
  -- Pepe's tricks in Arcade: the card, his feathers, the extra jump, the save
  do
    local pepeUp
    local function burst() local n = 0 for _, p in ipairs(r.burst) do if p.tex:IsShown() then n = n + 1 end end return n end
    check(not r.counter:IsShown(), "no feather counter in a chapter")
    db.story.tips = false
    Game:StartGame()
    Frame(win, 1 / 60)
    check(story.tips:IsShown() and r.counter:IsShown() and r.counterText._text == "×0", "the card explains them, and the counter shows")
    Click(Game)
    Frame(win, 1 / 60)
    check(not story.tips:IsShown() and db.story.tips, "the first click closes it")
    Game:StartGame()
    Frame(win, 1 / 60)
    check(not story.tips:IsShown(), "and it does not come back")
    Click(Game)
    for _ = 1, 60 * 60 do
      if engine.score.targets >= 4 then break end
      SetCursorFieldX(BotX(engine))
      Frame(win, 1 / 60)
    end
    local f = engine.feather
    f.cx, f.y, f.on = 100, engine.camera.y + 500, true
    r:Draw(engine, 0)
    check(r.goal:IsShown() and r.goal._tex:find("feather", 1, true) and not r.chain:IsShown(), "the feather is drawn")
    f.on, engine.feathers = false, 1
    engine:Emit("feather", 100, engine.camera.y + 500)
    r:Draw(engine, 0.1)
    check(not r.goal:IsShown() and burst() == 1 and r.counterText._text == "×1", "it flies to the counter")
    r:Draw(engine, 2) r:Draw(engine, 0.1)
    check(burst() == 0 and not r.effectRing:IsShown(), "and is gone")
    engine.bounceTime, engine.murky.launchT, engine.murky.vy = 1, 0, -200
    Click(Game)
    r:Draw(engine, 0.1)
    check(engine.feathers == 0 and burst() == 7 and r.counterMinus:IsShown() and r.counterText._text == "×0", "a click in mid-air spends it")
    -- in a chapter nothing of it is left
    Game:StartGame(3)
    Frame(win, 1 / 60)
    check(burst() == 0 and not r.counterMinus:IsShown() and not r.effectRing:IsShown() and not r.counter:IsShown(), "a chapter clears it")
    -- the save
    Game:StartGame()
    Click(Game)
    for _ = 1, 60 * 60 do
      if engine.score.targets >= 6 then break end
      SetCursorFieldX(BotX(engine))
      Frame(win, 1 / 60)
    end
    engine.murky.y, engine.murky.vy, engine.murky.launchT = engine.camera.y - 30, -300, 0
    Frame(win, 1 / 60)
    check(engine.saving, "the first miss")
    while engine.saving do
      Frame(win, 1 / 60)
      pepeUp = pepeUp or (r.murkyTex:find("murky_hang", 1, true) and r.pepe:IsShown() and r.pepeTex:find("pepe_", 1, true))
    end
    check(pepeUp and engine.state == "playing" and not menu.results:IsShown(), "Pepe carries Murky up and the run goes on")
    r:Draw(engine, 0)
    check(r.pepe:IsShown(), "he flies off")
    engine.time = engine.time + 2
    r:Draw(engine, 0)
    check(not r.pepe:IsShown(), "and is gone")
  end
  -- the way down goes through the zones climbed
  db.best, db.scores = { score = 0 }, {}
  do
    Game:StartGame()
    Click(Game)
    for i = 1, 4 do engine.zoneY[i] = 4400 * i end
    engine.score.targets, engine.score.score, engine.saved, engine.savedAt = 210, 500, true, -9
    engine.murky.y = 4400 * 4 + 1500
    engine.camera.y = engine.murky.y - 100
    Frame(win, 0)
    local reached = r.zone.id
    check(reached == MJ.Zones.Route("Alliance")[5], "zone 5 reached")
    engine:StartFall(engine:GroundCenter())
    local order, fades = {}, true
    for _ = 1, 60 * 7 do
      if engine.state ~= "playing" then break end
      Frame(win, 1 / 60)
      if engine.falling and order[#order] ~= r.view.id then
        order[#order + 1] = r.view.id
        fades = fades and r.sky._tex == r.view.sky and r.zone.id == reached
      end
    end
    local route = MJ.Zones.Route("Alliance")
    check(table.concat(order, " ") == table.concat({ route[5], route[4], route[3], route[2], route[1] }, " ") and fades,
      "the fall shows the zones on the way back (" .. table.concat(order, " ") .. ")")
    check(engine.state == "gameover" and #db.scores == 1 and db.scores[1].zone == reached, "the score keeps the zone reached")
    check(not r.skyNext:IsShown(), "and ends in the first one")
    -- a click behind the results
    menu.results._scripts.OnMouseDown(menu.results, "LeftButton")
    Frame(win, 0.1)
    check(engine.hopping and engine.murky.y > engine:GroundCenter() and menu.results:IsShown(), "Murky hops behind the results")
  end
  db.best, db.scores = best, list
  check(created.frames == objects[1] and created.textures == objects[2] and created.fontstrings == objects[3],
    "none of it creates objects")
  -- the window is dragged from its frame, not from the field
  do
    local moved, point = 0, win.GetPoint
    local start, stop = win.StartMoving, win.StopMovingOrSizing
    win.StartMoving, win.StopMovingOrSizing = function() moved = moved + 1 end, function() moved = moved + 10 end
    win._scripts.OnDragStart(win) win._scripts.OnDragStop(win)
    check(moved == 11 and not Game.window.field._scripts.OnDragStart and Game.window.header._scripts.OnDragStart, "drag the window from its frame")
    win.StartMoving, win.StopMovingOrSizing, win.GetPoint = start, stop, point
  end
  -- a new game while Murky falls, or gets up: the lost run counts first
  db.best, db.scores = { score = 0 }, {}
  for i, stage in ipairs({ "falling", "landing" }) do
    Game:StartGame()
    Click(Game)
    engine.score.targets, engine.score.score = 3, 1000 * i
    engine.murky.y = engine:GroundCenter() + 3000
    engine:StartFall(engine:GroundCenter())
    for _ = 1, 60 * 6 do
      if engine[stage] then break end
      Frame(win, 1 / 60)
    end
    check(engine[stage] and engine.state == "playing", "Murky is " .. stage)
    Game:OnRestartClicked()
    check(db.best.score == 1000 * i and #db.scores == i and engine.state == "playing" and not engine.falling
      and not engine.landing and not menu.results:IsShown(), "restarting while " .. stage .. " keeps the score")
  end
  db.best, db.scores = best, list
  -- every chapter has its text
  for _, faction in ipairs({ "Alliance", "Horde" }) do
    for _, id in ipairs(MJ.Zones.Route(faction)) do
      check(rawget(MJ.L, "STORY_" .. id) ~= nil, "story text for " .. id)
    end
  end
  db.story.done, db.story.best = 0, {}
  Game:StartGame()
end

-- A jump is drawn: crouched on the target, stretched, and a somersault to either side
do
  local r, m = Game.renderer, engine.murky
  Game:StartGame()
  Click(Game)
  local function at(t, facing, flip)
    engine.bounceTime, engine.flip = t, flip
    m.facing, m.vx, m.vy = facing, facing * 347, 300
    r:DrawMurky(engine, engine.camera.y, 0)
    return r.murky._coords, r.murkyTex:match("murky_(%a+)")
  end
  local c, tex = at(0.07, 1, false)
  check(tex == "crouch" and r.murky._h < r.murky._w and c[1] < c[5], "crouched, facing right")
  c, tex = at(0.1, -1, false)
  check(tex == "leap" and r.murky._h > r.murky._w and c[1] > c[5], "stretched, facing left")
  c, tex = at(0.48, 1, true)
  check(tex == "tuck" and c[2] > 0.9 and c[4] < 0.1, "upside down halfway through the somersault")
  c, tex = at(0.6, 1, false)
  local right = { unpack(c) }
  c = at(0.6, -1, false)
  check(tex == "rise" and math.abs(right[1] - c[5]) < 1e-9 and math.abs(right[2] - c[6]) < 1e-9
    and math.abs(right[3] - c[7]) < 1e-9 and right[2] ~= 0, "it leans forward to both sides")
  -- the target sinks under Murky and raises two puffs
  local b = engine.targets.active[1]
  b.state, b.t = "hit", 0.04
  r:DrawTargets(engine, engine.camera.y)
  check(r.jumpPuffs[1].tex:IsShown() and r.targetVis[1].target._w > r.targetVis[1].target._h, "the target gives way")
  b.t = 0.32
  r:DrawTargets(engine, engine.camera.y)
  check(not r.jumpPuffs[1].tex:IsShown() and r.targetVis[1].target._w == r.targetVis[1].target._h, "and is itself again")
  Game:StartGame()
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
  check(row1.badge.num._text == 1 and row1[1]._text == MJ.HUD.FormatShort(list[1].score)
    and row1[3]._text == "Elwynn Forest" and not Game.menu.hsRows[2][1]:IsShown(),
    "High Scores rows (" .. tostring(row1[3]._text) .. ")")
  check(Game.sidebar.rows[1].score._text == MJ.HUD.FormatShort(list[1].score)
    and Game.sidebar.recordValue._text == MJ.HUD.FormatShort(list[1].score), "the sidebar shows the record")
  Game:ShowMainMenu()
  check(Game.menu.start:IsShown() and Game.menu.continueButton._alpha == 0.4, "after game over there is nothing to continue")
end

-- Skins, sidebar and the scoreboard's tabs --------------------------------------
do
  local menu, side, window = Game.menu, Game.sidebar, Game.window
  check(window.side:IsShown() and win._w == MJ.MainWindow.WINDOW_W, "the sidebar is open by default")
  check(window.foldButton.icon._coords[1] == 1, "its arrows point left")
  window.foldButton._scripts.OnClick(window.foldButton)
  check(window.foldButton.icon._coords[1] == 0, "and right once it is folded")
  check(not window.side:IsShown() and win._w == MJ.MainWindow.WINDOW_W_FOLDED and MurkyJourneyDB.window.folded,
    "the arrow folds the sidebar away")
  window.foldButton._scripts.OnClick(window.foldButton)
  check(window.side:IsShown() and not MurkyJourneyDB.window.folded, "and back")
  do  -- the scoreboard, the options and the story map are as big as the window
    local MW, line = MJ.MainWindow, menu.hsRows[1]
    local function Fits()
      local right = 0
      for k = 1, 5 do
        local x = line[k]._points.LEFT[3]
        if x < right then return false end
        right = x + line[k]._w
      end
      return right <= window.full._w - 20
    end
    for _, scope in ipairs({ "me", "guild" }) do
      Game:ShowHighScores(scope)
      check(window.full._w == MW.WINDOW_W - 32 and not window.side:IsShown() and Fits(), "a wide scoreboard: " .. scope)
      local wide = line[1]._w
      window.foldButton._scripts.OnClick(window.foldButton)
      check(window.full._w == MW.WINDOW_W_FOLDED - 32 and line[1]._w < wide and Fits(), "folding narrows it: " .. scope)
      window.foldButton._scripts.OnClick(window.foldButton)
      check(line[1]._w == wide and not window.side:IsShown(), "and back, over the sidebar: " .. scope)
    end
    check(line[1]._wrap == false, "a score never takes two lines")
    Game:ShowOptions()
    check(not window.side:IsShown(), "the options cover the sidebar")
    menu:HideAll()
    menu.story:ShowMap({ done = 0, best = {}, seen = true })
    check(not window.side:IsShown(), "and so does the story map")
    menu:HideAll()
    check(window.side:IsShown(), "closing them brings it back")
    Game:ShowMainMenu()
    check(window.side:IsShown() and menu.start:IsShown(), "the main menu stays on the field")
  end

  -- every skin: textures on disk, nothing created when switching
  local count = { frames = created.frames, textures = created.textures, fontstrings = created.fontstrings }
  local corner = window.chrome.nine.TL

  -- the dragon's skin is the prize for finishing the story
  local dragon, story = Game.menu.skinButtons.dragon, MurkyJourneyDB.story
  local before, done = MurkyJourneyDB.skin, story.done
  story.done = 9
  Game:ShowOptions()
  check(dragon._alpha < 1 and Game.menu.skinLock[1]:IsShown() and Game.menu.skinLock[2]:IsShown(), "the dragon's skin is locked, and says why")
  dragon._scripts.OnClick(dragon)
  SlashCmdList.MURKYJOURNEY("skin dragon")
  check(MurkyJourneyDB.skin == before and _G.__lastChat:find("locked", 1, true), "a locked skin can't be picked")
  story.done = 10
  Game:ShowOptions()
  check(dragon._alpha == 1 and not Game.menu.skinLock[1]:IsShown() and not Game.menu.skinLock[2]:IsShown(), "rescuing Pepe unlocks it")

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
  story.done = done
  SlashCmdList.MURKYJOURNEY("skin atlantis")
  check(MurkyJourneyDB.skin == "classic", "an unknown skin is refused")
  Game.menu.skinButtons.alliance._scripts.OnClick(Game.menu.skinButtons.alliance)
  check(MurkyJourneyDB.skin == "alliance", "the Options skin buttons switch the skin")

  -- tabs with no guild and no friends
  Game:ShowHighScores("guild")
  check(menu.tabs.guild:IsSelected() and menu.hsEmpty:IsShown()
    and menu.hsEmpty._text == MJ.L.NO_GUILD, "guild tab outside a guild (" .. tostring(menu.hsEmpty._text) .. ")")
  menu.tabs.friends._scripts.OnClick(menu.tabs.friends)
  check(menu.tabs.friends:IsSelected() and menu.hsRows[1][1]._text == "Murkfan"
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
    FireEvent("CHAT_MSG_ADDON", prefix or "MurkyJ", Ver(text), channel, sender)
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
  check(f[4] == own.zone and f[5] == "HUNTER" and LB.ValidId(f[7]) and f[8] == "9.9.9" and f[9] == "2", "our record carries zone, class, install id, version and scoring rules")

  -- records from guildmates
  Msg("B\t71330\t688\tungoro\tHUNTER\t1799000000\tabcdef123", "GUILD", "Ramaseca-Realm")
  Msg("B\t200\t20\telwynn\tMAGE\t1799000000\t", "GUILD", "Glubglub")
  check(db.guild.Ramaseca and db.guild.Ramaseca.score == 71330 and db.guild.Glubglub, "guild records kept")
  check(db.guildName == "Los Pantanosos", "the guild is noted")
  Msg("B\tnan\t1\telwynn\t\t1799000000\t", "GUILD", "Bad1")
  Msg("B\t500\t1\tatlantis\t\t\t", "GUILD", "Bad2")
  Msg("B\t-5\t1\telwynn\t\t1799000000\t", "GUILD", "Bad3")
  Msg("B\t500\t1\telwynn\t\t1799000000\t", "GUILD", "Bad4", "OtherAddon")
  Msg("B\t500\t1\telwynn\t\t1799000000\t", "GUILD", "Trusted Individual")
  check(not (db.guild.Bad1 or db.guild.Bad2 or db.guild.Bad3 or db.guild.Bad4 or db.guild["Trusted Individual"]),
    "bad records, other prefixes and stand-in names are dropped")
  Msg("B\t100\t1\telwynn\t\t1799000000\t", "GUILD", "Ramaseca")
  check(db.guild.Ramaseca.score == 71330, "a lower score does not replace a best")
  -- an alt of Ramaseca's (same install id) is one row, under the name with the better game
  Msg("B\t80000\t700\tungoro\tMAGE\t1799000100\tabcdef123", "GUILD", "Ramalt")
  local function listed(who)
    for _, row in ipairs(Social.Rows("guild")) do if row.name == who then return true end end
    return false
  end
  check(listed("Ramalt") and not listed("Ramaseca") and db.guild.Ramaseca, "alts merge into one row, and nothing is deleted")
  -- one of our own characters (our install id) is never listed
  Msg("B\t90000\t700\tungoro\tMAGE\t1799000100\t" .. Social.InstallId(), "GUILD", "MyAlt")
  check(not db.guild.MyAlt, "our own alts are not listed")
  -- a copied install id takes nobody's row
  Msg("B\t1\t1\telwynn\t\t1799000200\tabcdef123", "GUILD", "Mallory")
  check(listed("Ramalt") and db.guild.Ramalt.score == 80000 and not listed("Mallory"), "a copied install id takes no row")
  -- a namesake on another realm is another player, and so is our own name there
  Msg("B\t300\t20\telwynn\t\t1799000000\t", "GUILD", "Glubglub-OtherRealm")
  Msg("B\t400\t20\telwynn\t\t1799000000\t", "GUILD", "Murkfan-OtherRealm")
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
  do
    -- big scores are shortened in every tab: in full they don't fit their column
    local social, real, scores = MJ.Social.Rows, menu.scope, db.scores
    local big = { rank = 1, name = "Shad Hunt", score = 13562300, height = 1094, zone = "onyxia", date = 1 }
    MJ.Social.Rows = function() return { big } end
    menu:RefreshScores()
    check(menu.hsRows[1][2]._text == Pearly(7, "1.31M"), "a big score is shortened in the guild tab")
    MJ.Social.Rows = social
    db.scores = { big }
    menu:SelectScope("me")
    check(menu.hsRows[1][1]._text == Pearly(7, "1.31M"), "and in the personal tab")
    db.scores = scores
    menu:SelectScope(real)
  end
  check(MJ.HUD.FormatShort(1484411018057029779456) == "1.48Sx" and MJ.HUD.FormatShort(9.996e35) == "1.00e+36"
    and MJ.HUD.FormatShort(1.484e40) == "1.48e+40", "huge scores stay short, also past the last suffix")
  do  -- every screen with a score shortens it, and the zone name leaves room for their titles
    local menu, story, big = Game.menu, Game.menu.story, 87812300
    local results = { score = big, height = 2282, targets = 513, whelps = 57, progress = 3 }
    local label = Game.renderer.zoneLabel
    local function Short(fs) return fs._text:find(Pearly(23, "1.56M"), 1, true) end
    menu:ShowResults(results, true, { score = big, height = 2282 }, 1)
    Frame(Game.window.frame, 1 / 60)
    check(Short(menu.resultScore) and Short(menu.resultBest), "the results shorten the score and the record")
    check(not label:IsShown(), "no zone name under the results title")
    menu:ShowStoryFail(results, 1, 50)
    check(Short(menu.resultScore), "the story results shorten the score")
    menu:HideAll()
    story:ShowDone(1, Game.renderer.zone, results, true, 1)
    check(Short(story.doneLines), "a finished chapter shortens the score")
    menu:HideAll()
    story:ShowMap({ done = 1, best = { big, big }, seen = true })
    check(Short(story.mapBest), "the story map shortens the chapter's best score")
    menu:HideAll()
    Frame(Game.window.frame, 1 / 60)
    check(label:IsShown(), "the zone name is back without a menu")
    menu:ShowStart({ score = big, height = 2282 }, false)
    check(Short(menu.startRecord), "the main menu shortens the record")
    Game:ShowMainMenu()
  end
  check(MJ.HUD.FormatShort(99999) == "99,999" and MJ.HUD.FormatShort(100000) == "100K" and MJ.HUD.FormatShort(999999) == "1.00M" and MJ.HUD.FormatShort(4567890) == "4.57M" and MJ.HUD.FormatShort(330766987500) == "331B" and MJ.HUD.FormatShort(3971440) == "3.97M", "slots abbreviate big numbers")
  do  -- the score bar: the pearls take the place of the label
    local hud = Game.hud
    hud:Set("score", 87812300)
    check(hud.labels.score._text .. " " .. hud.values.score._text == Pearly(23, "1.56M"), "pearls in the score bar")
    hud:Set("score", 999999)
    check(hud.labels.score._text == MJ.L.SCORE and hud.values.score._text == "1.00M", "and the label is back without them")
    local popup, shown = Game.renderer.Popup
    Game.renderer.Popup = function(_, text) shown = text end
    Game:OnEngineEvent("pearl", 100, 200)
    Game.renderer.Popup = popup
    check(shown and shown:find("pearl", 1, true) and io.open("Assets/pearl.tga", "rb"), "a new pearl is announced")
  end
  do  -- a long value shrinks to fit beside its label, a short one keeps the full size
    local hud = Game.hud
    hud:Set("height", 123456, "%d yd")
    local v = hud.values.height
    check(v._fontSize < 14 and hud.labels.height:GetStringWidth() + v:GetStringWidth() + 27 <= hud.cell, "a long height fits its slot")
    hud:Set("height", 5, "%d yd")
    check(v._fontSize == 14, "a short height keeps the full size")
  end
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
  -- sharing turned off while something waits: it is not sent
  inCombat = true
  clock = clock + 120
  Msg("R", "GUILD", "Lumentia")
  Advance(5)
  check(#Social.queue == 1, "an answer waits for the end of combat")
  db.share.guild = false
  inCombat = false
  Advance(6)
  check(#sent == before + 2 and #Social.queue == 0, "and is dropped if sharing was turned off")
  db.share.guild = true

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
  FireEvent("CHAT_MSG_ADDON", "MurkyJ", Ver("FB\t82015\t790\tburningsteppes\tDEATHKNIGHT\t1799000000\tzzzzzz999"), "WHISPER", "Kaelthrin-OtherRealm")
  FireEvent("CHAT_MSG_ADDON", "MurkyJ", Ver("FB\t99999\t790\tburningsteppes\t\t\t"), "WHISPER", "Stranger")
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
  check(Game.window.version._text == "v9.9.9", "the addon version beside Main Menu")
  -- test mode, a check button in Options > AddOns: off by default, saved, used from the next new game
  local tb = MJ.OptionsPanel.testCheck
  MJ.OptionsPanel.panel._scripts.OnShow(MJ.OptionsPanel.panel)
  check(not db.testMode and tb:GetChecked() == false, "test mode starts off")
  tb:SetChecked(true)
  tb._scripts.OnClick(tb)
  check(db.testMode == true, "the check button turns test mode on")
  Game:StartGame()
  check(Game.engine.testMode, "a new game uses test mode")
  Game:ShowMainMenu()
  tb:SetChecked(false)
  tb._scripts.OnClick(tb)
  Game:StartGame()
  check(not db.testMode and not Game.engine.testMode, "and normal play once it is off")
  -- sound effects: on by default, one per event, none once turned off
  local sb = MJ.OptionsPanel.soundCheck
  check(db.sound == true and sb:GetChecked() == true, "sound effects start on")
  played = {}
  Click(Game)
  check(#played == 1 and played[1] == "jump", "the first jump sounds")
  played = {}
  for i = 1, 4 do
    Game.engine.score.targets = i
    Game:PlayEventSound("target")
  end
  for _, e in ipairs({ "whelp", "feather", "spend", "pearl", "save", "saved", "fall", "land", "gameover", "chapter", "pause" }) do
    Game:PlayEventSound(e)
  end
  Game.engine.rescue = true
  Game:PlayEventSound("land")
  Game.engine.rescue = false
  check(table.concat(played, " ") == "target1 target2 target3 target1 whelp feather spend pearl pepe jump fall crash gameover chapter pepe",
    "each event has its sound: " .. table.concat(played, " "))
  check(next(missingAssets) == nil, "every sound is on disk")
  played = {}
  sb:SetChecked(false)
  sb._scripts.OnClick(sb)
  Game:PlayEventSound("target")
  check(db.sound == false and #played == 0, "no sound once turned off")
  sb:SetChecked(true)
  sb._scripts.OnClick(sb)
  Game:StartGame()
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
  Msg("B\t5000\t100\telwynn\t\t1799000000\t", "GUILD", "Nimbria")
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

-- Flights ----------------------------------------------------------------------
do
  local L = MJ.L
  local panel = optionPanels[#optionPanels]
  check(panel and panel.name == "Murky's Journey", "options panel registered under AddOns")
  panel._scripts.OnShow(panel)
  local box = MJ.OptionsPanel.check
  check(box:GetChecked() == true and MurkyJourneyDB.flight.autoOpen == true, "open on takeoff is on by default")

  -- a run is going when the window is closed
  Game:Show()
  Game:StartGame()
  win:Hide()
  check(engine.state == "paused", "closed during a run")
  local h0 = win._h

  -- pick Ironforge on the flight map, then the taxi leaves
  taxi.nodes = { { "Stormwind, Elwynn", "CURRENT" }, { "Ironforge, Dun Morogh", "REACHABLE" } }
  TakeTaxiNode(2)
  check(Game.picked and Game.picked.from == "Stormwind" and Game.picked.to == "Ironforge", "the hook reads the route")
  taxi.on = true
  FireEvent("PLAYER_CONTROL_LOST")
  local bar = Game.flightBar
  check(win:IsShown() and Game.menu.pause:IsShown(), "takeoff opens the window as it was left (paused run)")
  check(Game.window.flight:IsShown() and win._h == h0 + MJ.MainWindow.FLIGHT_H, "the flight bar shows and the window grows")
  check(bar.mount._tex and bar.mount._tex:find("mount_gryphon"), "Alliance flies a gryphon")
  check(bar.route._text == L.FLIGHT_ROUTE:format("Stormwind", "Ironforge"), "route on the bar")
  check(bar.eta._text == L.FLIGHT_NEW:format("0:00") and bar.button._alpha == 0.4, "a new route counts up; no ETA to share")

  -- fly: nothing is created on the way
  local made = created.textures + created.frames + created.fontstrings
  for _ = 1, 62 do
    Advance(1)
    Frame(win, 1)
  end
  check(created.textures + created.frames + created.fontstrings == made, "no objects created while flying")
  check(bar.eta._text == L.FLIGHT_NEW:format("1:02"), "time in flight counts")
  inGroup = true
  bar.button._scripts.OnClick(bar.button)
  check(#chatSent == 0, "no ETA without a known route")

  -- landing keeps the time
  taxi.on = false
  FireEvent("PLAYER_CONTROL_GAINED")
  check(MurkyJourneyDB.flight.routes["Stormwind>Ironforge"] == 62, "the route's time is kept on landing")
  check(not Game.window.flight:IsShown() and win._h == h0, "the bar goes away on landing")

  -- the same route again, in a group, with the window open and a run going
  Game:Resume()
  TakeTaxiNode(2)
  taxi.on = true
  FireEvent("PLAYER_CONTROL_LOST")
  check(engine.state == "playing", "an open window keeps playing on takeoff")
  Advance(20)
  Frame(win, 1 / 60)
  check(bar.eta._text == L.FLIGHT_ETA:format("0:42") and bar.button._alpha == 1, "known route: time left and ETA button on")
  check(math.abs(bar.fill:GetWidth() - (bar.barW - 8) * 20 / 62) < 0.01, "the fill follows the progress")
  bar.button._scripts.OnClick(bar.button)
  check(#chatSent == 1 and chatSent[1].channel == "PARTY" and chatSent[1].msg == L.ETA_MESSAGE:format("Ironforge", "42 s"),
    "ETA sent to the party")
  inGroup = false
  Advance(1)
  Frame(win, 1 / 60)
  check(bar.button._alpha == 0.4, "ETA button off out of a group")
  -- landing seen by the window (the event is missed)
  Advance(41)
  taxi.on = false
  Frame(win, 1 / 60)
  check(Game.flight == nil and engine.state == "paused" and Game.menu.pause:IsShown(), "landing pauses the run")
  check(MurkyJourneyDB.flight.routes["Stormwind>Ironforge"] == 62, "a landing seen late does not change the time")

  -- Horde: a wind rider
  _G.UnitFactionGroup = function() return "Horde" end
  taxi.on = true
  FireEvent("PLAYER_CONTROL_LOST")
  check(bar.mount._tex:find("mount_windrider") and bar.route._text == L.FLIGHT_IN_FLIGHT, "Horde flies a wind rider; unknown route")
  taxi.on = false
  FireEvent("PLAYER_CONTROL_GAINED")
  _G.UnitFactionGroup = nil
  check(MurkyJourneyDB.flight.routes["Stormwind>Ironforge"] == 62 and Game.flight == nil, "an unknown route is not kept")

  -- landing at the next stop -------------------------------------------------
  -- Stormwind -> Thelsamar -> Menethil Harbor; Thelsamar lies at 40% of the way
  taxi.nodes = { { "Stormwind", "CURRENT", 0, 0 }, { "Thelsamar, Loch Modan", "REACHABLE", 0, 0.4 },
    { "Menethil Harbor, Wetlands", "REACHABLE", 0, 1 } }
  taxi.routes = { [3] = { 2, 3 } }
  local routes = MurkyJourneyDB.flight.routes
  TaxiRequestEarlyLanding()
  check(Game.flight == nil, "asking to land with no flight does nothing")

  -- a route with no known time: we can't tell the stop
  TakeTaxiNode(3)
  check(Game.picked.stops[1] == "Thelsamar" and Game.picked.stops[2] == "Menethil Harbor" and #Game.picked.points == 3,
    "the hook reads the stops and their places")
  taxi.on = true
  FireEvent("PLAYER_CONTROL_LOST")
  Advance(10)
  TaxiRequestEarlyLanding()
  Frame(win, 1 / 60)
  check(bar.route._text == L.FLIGHT_ROUTE_EARLY:format("Stormwind", L.FLIGHT_NEXT_STOP) and bar.eta._text == L.FLIGHT_NEW:format("0:10"),
    "unknown stop: the bar says next stop, no ETA")
  Advance(20)
  taxi.on = false
  FireEvent("PLAYER_CONTROL_GAINED")
  check(routes["Stormwind>Menethil Harbor"] == nil and routes["Stormwind>Thelsamar"] == nil, "an unknown early landing keeps no time")

  -- the whole route's time is known: the stop's time comes from its distance
  routes["Stormwind>Menethil Harbor"] = 100
  inGroup = true
  TakeTaxiNode(3)
  taxi.on = true
  FireEvent("PLAYER_CONTROL_LOST")
  Advance(20)
  Frame(win, 1 / 60)
  check(bar.eta._text == L.FLIGHT_ETA:format("1:20"), "on the way to Menethil Harbor")
  TaxiRequestEarlyLanding()
  Frame(win, 1 / 60)
  check(bar.route._text == L.FLIGHT_ROUTE_EARLY:format("Stormwind", "Thelsamar") and bar.eta._text == L.FLIGHT_ETA:format("0:20"),
    "landing early: the bar heads for Thelsamar, 40% of 100 s")
  bar.button._scripts.OnClick(bar.button)
  check(chatSent[#chatSent].msg == L.ETA_MESSAGE:format("Thelsamar", "20 s"), "the ETA names the next stop")
  Advance(21)
  taxi.on = false
  FireEvent("PLAYER_CONTROL_GAINED")
  check(routes["Stormwind>Thelsamar"] == 41 and routes["Stormwind>Menethil Harbor"] == 100,
    "the real time to the stop is kept, the whole route's is not touched")

  -- past the last stop, the next stop is the destination: nothing changes
  TakeTaxiNode(3)
  taxi.on = true
  FireEvent("PLAYER_CONTROL_LOST")
  Advance(50)
  TaxiRequestEarlyLanding()
  Frame(win, 1 / 60)
  check(Game.flight.to == "Menethil Harbor" and bar.route._text == L.FLIGHT_ROUTE:format("Stormwind", "Menethil Harbor")
    and bar.eta._text == L.FLIGHT_ETA:format("0:50"), "past Thelsamar: still Menethil Harbor")
  Advance(50)
  taxi.on = false
  FireEvent("PLAYER_CONTROL_GAINED")
  check(routes["Stormwind>Menethil Harbor"] == 100, "the whole route's time again")
  inGroup = false

  -- a new route on a client with map positions: the bar follows the player along it
  routes["Stormwind>Menethil Harbor"], routes["Stormwind>Thelsamar"] = nil, nil
  taxi.map, taxi.pos = 1415, { 0, 0.001 }
  inGroup = true
  TakeTaxiNode(3)
  check(Game.picked.map == 1415 and #Game.picked.path == 3, "the hook reads the route on the flight map")
  taxi.on = true
  FireEvent("PLAYER_CONTROL_LOST")
  Frame(win, 1 / 60)
  check(bar.fill._alpha == 1 and bar.fill:GetWidth() == 1, "a new route starts empty, not pulsing")
  taxi.pos = { 0, 0.25 }
  Advance(30)
  Frame(win, 1 / 60)
  check(math.abs(bar.fill:GetWidth() - (bar.barW - 8) * 0.25) < 0.01, "the fill follows the distance flown")
  check(bar.eta._text == L.FLIGHT_ETA_ABOUT:format("1:30") and bar.button._alpha == 1,
    "approximate time left, and the ETA button on")
  bar.button._scripts.OnClick(bar.button)
  check(chatSent[#chatSent].msg == L.ETA_MESSAGE_ABOUT:format("Menethil Harbor", "1 min 30 s"),
    "an estimate is shared as approximate")
  taxi.pos = { 0, 0.2 }
  Advance(1)
  Frame(win, 1 / 60)
  check(math.abs(bar.fill:GetWidth() - (bar.barW - 8) * 0.25) < 0.01, "the bar never goes back")
  TaxiRequestEarlyLanding()
  Frame(win, 1 / 60)
  check(Game.flight.to == "Thelsamar" and #Game.flight.path == 2
    and bar.route._text == L.FLIGHT_ROUTE_EARLY:format("Stormwind", "Thelsamar"), "landing early on a new route: Thelsamar")
  taxi.pos = { 0, 0.3 }
  Advance(1)
  Frame(win, 1 / 60)
  check(math.abs(bar.fill:GetWidth() - (bar.barW - 8) * 0.75) < 0.01, "the bar now measures the way to Thelsamar")
  Advance(10)
  taxi.on = false
  FireEvent("PLAYER_CONTROL_GAINED")
  check(routes["Stormwind>Thelsamar"] == 42, "the new stop's time is kept")
  inGroup = false

  -- first-time routes: secret or empty positions, errors, no C_TaxiMap, learned pace, live rate
  local function takeoff()
    TakeTaxiNode(3)
    taxi.on = true
    FireEvent("PLAYER_CONTROL_LOST")
    Frame(win, 1 / 60)
  end
  local function land()
    taxi.on = false
    FireEvent("PLAYER_CONTROL_GAINED")
  end
  local function fillAt(p) return math.abs(bar.fill:GetWidth() - (bar.barW - 8) * p) < 0.01 end
  local function reset()
    routes["Stormwind>Menethil Harbor"], routes["Stormwind>Thelsamar"] = nil, nil
    MurkyJourneyDB.flight.pace = {}
  end
  reset()
  taxi.map = 1415
  local made2 = created.textures + created.frames + created.fontstrings

  -- (a) a secret value, or (0, 0), does not move the bar
  local oldSecret = _G.issecretvalue
  _G.issecretvalue = function(v) return v == 0.5 end
  taxi.pos = { 0, 0.5 }
  takeoff()
  Advance(2)
  check(pcall(Frame, win, 1 / 60), "a secret position raises no error")
  check(Game.flight.along == nil and bar.fill._alpha ~= 1, "a secret position does not move the bar")
  taxi.pos = { 0, 0.25 }
  Advance(1)
  Frame(win, 1 / 60)
  check(fillAt(0.25), "the bar moves once the position is plain")
  land()
  _G.issecretvalue = oldSecret
  reset()
  taxi.pos = { 0, 0 }
  takeoff()
  Advance(2)
  check(pcall(Frame, win, 1 / 60) and Game.flight.along == nil and bar.fill._alpha ~= 1, "(0, 0) is no position")
  land()
  reset()

  -- (b) a position read that errors is swallowed
  local oldGet = C_Map.GetPlayerMapPosition
  C_Map.GetPlayerMapPosition = function() error("secret") end
  takeoff()
  Advance(2)
  check(pcall(Frame, win, 1 / 60) and Game.flight.along == nil, "an erroring position read is swallowed")
  C_Map.GetPlayerMapPosition = function() return { GetXY = function() error("secret") end } end
  Advance(1)
  check(pcall(Frame, win, 1 / 60) and Game.flight.along == nil, "an erroring GetXY is swallowed")
  C_Map.GetPlayerMapPosition = oldGet
  land()
  reset()

  -- (c) a Forever-style client: no C_TaxiMap, the path from the taxi coordinates
  local oldTaxiMap = _G.C_TaxiMap
  _G.C_TaxiMap = nil
  local function nodeXY(slot, hop, k) return taxi.nodes[taxi.routes[slot][hop]][k] end
  _G.TaxiGetSrcX = function() return taxi.nodes[1][3] end
  _G.TaxiGetSrcY = function() return taxi.nodes[1][4] end
  _G.TaxiGetDestX = function(slot, hop) return nodeXY(slot, hop, 3) end
  _G.TaxiGetDestY = function(slot, hop) return nodeXY(slot, hop, 4) end
  taxi.pos = { 0, 0.001 }
  takeoff()
  check(Game.picked == nil and Game.flight.map == 1415 and #Game.flight.path == 3 and Game.flight.path[3][2] == 1,
    "no C_TaxiMap: the path comes from the taxi coordinates")
  taxi.pos = { 0, 0.25 }
  Advance(30)
  Frame(win, 1 / 60)
  check(fillAt(0.25) and bar.eta._text == L.FLIGHT_ETA_ABOUT:format("1:30"), "no C_TaxiMap: the bar fills")
  land()
  reset()
  -- a missing coordinate: no path, no error
  _G.TaxiGetDestY = function(slot, hop) if hop == 2 then return nil end return nodeXY(slot, hop, 4) end
  check(pcall(TakeTaxiNode, 3) and Game.picked.path == nil and Game.picked.map == nil, "no C_TaxiMap: a missing coordinate gives no path")
  _G.TaxiGetDestY = function() error("boom") end
  check(pcall(TakeTaxiNode, 3) and Game.picked.path == nil, "no C_TaxiMap: an erroring taxi call is swallowed")
  _G.TaxiGetSrcX, _G.TaxiGetSrcY, _G.TaxiGetDestX, _G.TaxiGetDestY = nil, nil, nil, nil
  _G.C_TaxiMap = oldTaxiMap
  reset()

  -- (d) learned pace: a later new route on the same map shows an estimate from the start
  taxi.pos = nil
  takeoff()
  check(bar.eta._text == L.FLIGHT_NEW:format("0:00"), "no pace known: only the time in flight")
  Advance(100)
  land()
  check(routes["Stormwind>Menethil Harbor"] == 100 and MurkyJourneyDB.flight.pace[1415] == 100, "the flight's pace is kept for the map")
  routes["Stormwind>Menethil Harbor"] = nil
  inGroup = true
  takeoff()
  Advance(20)
  Frame(win, 1 / 60)
  check(Game.flight.expected == nil and fillAt(0.2) and bar.eta._text == L.FLIGHT_ETA_ABOUT:format("1:20"),
    "learned pace: an approximate time left with no position")
  check(bar.button._alpha == 1, "learned pace: the ETA can be shared")
  land()
  inGroup = false
  reset()

  -- (e) live rate: after 4 samples the time left follows the speed
  inGroup = false
  taxi.pos = { 0, 0.1 }
  takeoff()
  for t = 1, 3 do
    Advance(1)
    taxi.pos = { 0, 0.1 + 0.02 * t }
    Frame(win, 1 / 60)
  end
  check(Game.flight.rateN == 3 and bar.eta._text == L.FLIGHT_ETA_ABOUT:format("0:16"),
    "under 4 samples: the first-second estimate (3 * 0.84 / 0.16)")
  for t = 4, 6 do
    Advance(1)
    taxi.pos = { 0, 0.1 + 0.02 * t }
    Frame(win, 1 / 60)
  end
  check(Game.flight.rateN == 6 and math.abs(Game.flight.rate - 0.02) < 1e-9, "the live rate is the speed flown")
  check(bar.eta._text == L.FLIGHT_ETA_ABOUT:format("0:39"), "the time left is (1 - along) / rate")

  -- (f) landing early resets the rate
  TaxiRequestEarlyLanding()
  check(Game.flight.to == "Thelsamar" and Game.flight.rate == nil and Game.flight.rateN == nil,
    "landing early resets the rate")
  Advance(1)
  taxi.pos = { 0, 0.26 }
  Frame(win, 1 / 60)
  check(Game.flight.rateN == 1 and math.abs(Game.flight.rate - 0.1) < 1e-9, "after landing early the rate starts over (0.1 along per second)")
  land()
  reset()

  -- (g) the time left keeps counting down when positions stop coming in
  taxi.pos = { 0, 0.1 }
  takeoff()
  for t = 1, 6 do
    Advance(1)
    taxi.pos = { 0, 0.1 + 0.02 * t }
    Frame(win, 1 / 60)
  end
  taxi.pos = nil
  Advance(10)
  Frame(win, 1 / 60)
  check(bar.eta._text == L.FLIGHT_ETA_ABOUT:format("0:29"), "no new position: the estimate still counts down")
  land()
  reset()

  -- (h) the path's space is checked against the first position
  local nodes = taxi.nodes
  taxi.nodes = { { "Stormwind", "CURRENT", 0.2, 0.1 }, { "Thelsamar, Loch Modan", "REACHABLE", 0.4, 0.3 },
    { "Menethil Harbor, Wetlands", "REACHABLE", 0.6, 0.5 } }
  taxi.pos = { 0.2, 0.9 }          -- the origin, with y counted from the other edge
  takeoff()
  check(Game.flight.flipY == true and Game.flight.path and Game.flight.along == 0, "an upside-down path is read flipped")
  taxi.pos = { 0.4, 0.7 }
  Advance(2)
  Frame(win, 1 / 60)
  check(math.abs(Game.flight.along - 0.5) < 1e-9, "flipped positions follow the route")
  land()
  taxi.pos = { 0.9, 0.9 }          -- nowhere near the route either way
  takeoff()
  check(Game.flight.path == nil and Game.flight.along == nil and bar.fill._alpha ~= 1,
    "a path in another space is dropped: the bar pulses")
  land()
  taxi.nodes = nodes
  reset()
  check(created.textures + created.frames + created.fontstrings == made2, "no objects created by the position tests")
  taxi.map, taxi.pos = nil, nil
  taxi.routes = {}

  -- the option off: takeoff leaves the game closed
  box:SetChecked(false)
  box._scripts.OnClick(box)
  check(MurkyJourneyDB.flight.autoOpen == false, "the options checkbox turns it off")
  win:Hide()
  taxi.on = true
  FireEvent("PLAYER_CONTROL_LOST")
  check(not win:IsShown() and Game.flight and not Game.flight.bar, "no window on takeoff when off")
  taxi.on = false
  FireEvent("PLAYER_CONTROL_GAINED")
  SlashCmdList.MURKYJOURNEY("flight on")
  check(MurkyJourneyDB.flight.autoOpen == true, "/murkyjourney flight on")
  Game:ShowMainMenu()
end

-- "/reload": load everything again with the same SavedVariables table
local saved = MurkyJourneyDB
created = { frames = 0, textures = 0, fontstrings = 0 }
_G.MurkyJourneyFrame = nil
MJ = LoadAddon(120107)
check(MurkyJourneyDB == saved and MurkyJourneyDB.best.score == record, "record kept after /reload")
check(#MurkyJourneyDB.scores == 1 and MurkyJourneyDB.scores[1].score == record, "High Scores kept after /reload")
SlashCmdList.MURKYJOURNEY("")
check(MJ.Game.menu.startRecord._text and MJ.Game.menu.startRecord._text:find("Record"), "start screen shows the record")

do  -- a /reload in the air: the bar goes on where it was
  local db = MurkyJourneyDB
  local total = db.flight.routes["Stormwind>Ironforge"]
  taxi.nodes = { { "Stormwind, Elwynn", "CURRENT" }, { "Ironforge, Dun Morogh", "REACHABLE" } }
  TakeTaxiNode(2)
  taxi.on = true
  FireEvent("PLAYER_CONTROL_LOST")
  check(db.flight.active == MJ.Game.flight and db.flight.active.to == "Ironforge", "the flight in progress is saved")
  db.flight.active.at = db.flight.active.at - 31           -- 31 s in the air (API.Now is os.time here)
  -- the takeoff checks of earlier loads (hooks left on the mock TakeTaxiNode) must not run after the reload
  for i = #timers, 1, -1 do timers[i] = nil end
  created = { frames = 0, textures = 0, fontstrings = 0 }
  _G.MurkyJourneyFrame = nil
  MJ = LoadAddon(120107)
  FireEvent("PLAYER_ENTERING_WORLD")
  local bar = MJ.Game.flightBar
  local eta = bar.eta._text
  check(MJ.Game.flight and bar.route._text == MJ.L.FLIGHT_ROUTE:format("Stormwind", "Ironforge")
    and (eta == MJ.L.FLIGHT_ETA:format(MJ.Flight.Clock(total - 31)) or eta == MJ.L.FLIGHT_ETA:format(MJ.Flight.Clock(total - 32))),
    "after the reload the bar keeps the route and the time left (" .. tostring(eta) .. ")")
  check(bar.fill._w < bar.barW * 0.6, "and is not shown full")
  Advance(total - 31)
  taxi.on = false
  FireEvent("PLAYER_CONTROL_GAINED")
  check(db.flight.active == nil and db.flight.routes["Stormwind>Ironforge"] == total, "landing clears it and keeps the time")
  db.flight.active = { at = 0, from = "Stormwind" }
  FireEvent("PLAYER_ENTERING_WORLD")
  check(db.flight.active == nil and MJ.Game.flight == nil, "a saved flight is dropped when we log in on the ground")
  MJ.Game:ShowMainMenu()
end

-- /murky resetstory, in the middle of an Arcade run with Pepe
do
  local Game, db = MJ.Game, MurkyJourneyDB
  local menu, engine, r = Game.menu, Game.engine, Game.renderer
  db.story = { done = 10, best = { 100 }, seen = true, tips = true }
  Game:ShowMainMenu()
  check(menu.artPepe:IsShown() and menu.art._w == 130, "Pepe on Murky's head in the main menu")
  Game:StartGame()
  check(engine.rescue and r.pepeFree, "and in Arcade")
  engine.score.targets = 120
  local games, scores = db.best.games, #db.scores
  SlashCmdList.MURKYJOURNEY("resetstory")
  r:Draw(engine, 1 / 60)
  check(db.story.done == 0 and next(db.story.best) == nil and not db.story.seen and not db.story.tips, "resetstory clears the story")
  check(engine.state == "menu" and not engine.rescue and r.zoneIndex == 1 and not r.pepe:IsShown(), "the run is dropped, Pepe is gone")
  check(menu.start:IsShown() and not menu.artPepe:IsShown() and menu.art._w == 150 and menu.continueButton._alpha == 0.4,
    "the main menu without Pepe")
  check(db.best.games == games and #db.scores == scores, "the record and the High Scores are kept")
  Game:StartGame(2)
  check(engine.state == "menu" and menu.story.intro:IsShown(), "the story begins with its introduction")
  Game:ShowMainMenu()
end

SlashCmdList.MURKYJOURNEY("resetrecord")
check(MurkyJourneyDB.best.score == 0 and #MurkyJourneyDB.scores == 0, "resetrecord clears the record and the High Scores")
SlashCmdList.MURKYJOURNEY("scores")
check(MJ.Game.menu.highScores:IsShown() and MJ.Game.menu.hsEmpty:IsShown(), "/murkyjourney scores")

-- Forever client detection ----------------------------------------------------
_G.MurkyJourneyDB = nil
created = { frames = 0, textures = 0, fontstrings = 0 }
MJ = LoadAddon(16001)
check(MJ.Client.flavor == "forever" and MJ.Client.IsSupported(), "forever detected")
check(optionPanels[#optionPanels].name == "Murky's Journey", "options panel on the older options API")
SlashCmdList.MURKYJOURNEY("")
MJ.Game:StartGame()
for _ = 1, 120 do Frame(_G.MurkyJourneyFrame, 1 / 60) end
check(MJ.Game.engine.state == "playing", "plays on forever")
do  -- names have a surname there, with or without a realm (a shard) behind it
  local Social, unitName = MJ.Social, _G.UnitName
  _G.UnitName = function() return "Silver", "Kitty" end
  guild.name, guild.total = "Los Pantanosos", nil
  guild.members = { "Rama Seca", "Silver Kitty-Shard2" }
  Advance(20)
  FireEvent("GUILD_ROSTER_UPDATE")
  local function Best(score, sender)
    FireEvent("CHAT_MSG_ADDON", "MurkyJ", Ver("B\t" .. score .. "\t9\telwynn\t\t1799000000\t"), "GUILD", sender)
  end
  Best(100, "Rama Seca")
  Best(200, "Rama Seca-Shard1")
  Best(900, "Silver Kitty-Shard1")
  Best(900, "Trusted Individual")
  local rows = Social.Rows("guild")
  check(Social.PlayerName() == "Silver Kitty", "forever: our name has the surname")
  check(#rows == 1 and rows[1].name == "Rama Seca" and rows[1].score == 200, "forever: guildmates with a surname are listed once")
  check(not MurkyJourneyDB.guild["Silver Kitty"] and not MurkyJourneyDB.guild["Trusted Individual"],
    "forever: our own echo and the stand-in are dropped")
  _G.UnitName = function() return "Silver", "Realm" end
  _G.GetNormalizedRealmName = function() return "Realm" end
  check(Social.PlayerName() == "Silver", "forever: a realm is not taken for a surname")
  _G.UnitName, _G.GetNormalizedRealmName = unitName, nil
  guild.name = nil
end

-- With no skin picked, each character gets its faction's
do
  local function skinOf(faction, db)
    _G.UnitFactionGroup = function() return faction end
    _G.MurkyJourneyDB = db
    MJ = LoadAddon(120107)
    return MJ.Skins.Current().id
  end
  check(skinOf("Alliance") == "alliance" and skinOf("Horde") == "horde" and skinOf("Neutral") == "alliance", "the faction's skin by default")
  check(MurkyJourneyDB.skin == nil, "and it is not saved: another character gets its own")
  check(skinOf("Horde", { dbVersion = 4, skin = "alliance" }) == "horde", "the old default was never picked")
  check(skinOf("Horde", { dbVersion = 5, skin = "alliance" }) == "alliance" and skinOf("Alliance", { dbVersion = 4, skin = "violet" }) == "violet",
    "a picked skin stays")
  check(skinOf("Horde", { dbVersion = 5, skin = "dragon", story = { done = 9 } }) == "horde"
    and skinOf("Horde", { dbVersion = 5, skin = "dragon", story = { done = 10 } }) == "dragon", "the dragon's needs the story finished")
  -- the faction arrives after the addon has loaded
  skinOf(nil)
  _G.UnitFactionGroup = function() return "Horde" end
  MJ.Game:Show()
  check(MJ.Skins.Current().id == "horde", "a faction known later is used when the window opens")
  MJ.Game:Hide()
  skinOf(nil)
  _G.UnitFactionGroup = function() return "Horde" end
  MJ.Game:ShowFlight({ from = "A", to = "B", start = 0, bar = true }, 0)
  check(MJ.Skins.Current().id == "horde", "and when a flight opens it")
  _G.UnitFactionGroup = nil
end

-- The progress made on the betas is deleted once; after that a version change keeps everything
do
  local function Received(text)
    MurkyJourneyDB.guild.Glubglub = nil
    FireEvent("CHAT_MSG_ADDON", "MurkyJ", text, "GUILD", "Glubglub")
    return MurkyJourneyDB.guild.Glubglub ~= nil
  end
  local function Saved(date, extra)
    local db = {
      dbVersion = 5, skin = "horde", best = { score = 500, height = 40, bestHeight = 40, games = 4, date = date },
      scores = { { score = 500, height = 40, zone = "elwynn", date = date } },
      guild = { Old = { score = 9, height = 1, zone = "elwynn", date = 1798000000 }, New = { score = 9, height = 1, zone = "elwynn", date = 1799000000 } },
      friends = { Ann = { score = 9, height = 1, zone = "elwynn" } },
      story = { done = 3, best = { 100, 200, 300 }, seen = true }, flight = { routes = { ["A>B"] = 60 } },
    }
    for k, v in pairs(extra or {}) do db[k] = v end
    return db
  end
  local function Load(version, db)
    addonVersion, _G.__lastChat, _G.MurkyJourneyDB = version, nil, db
    MJ = LoadAddon(120107)
    return MurkyJourneyDB
  end
  local function Kept(db)
    return db.best.score == 500 and db.best.games == 4 and #db.scores == 1 and db.story.done == 3 and db.story.best[3] == 300 and db.story.seen
  end
  for name, old in pairs({
    ["0.7.0-beta"] = Saved(1798000000, { scoresVersion = "0.7.0-beta" }),
    ["an old beta"] = Saved(1798000000, { dbVersion = 4 }),
    ["an old beta, then 1.0.0"] = Saved(1798000000),
    ["a beta, with a new record in 1.0.0"] = Saved(1799000000, { scoresVersion = "0.7.0-beta" }),
    ["a beta, only the story"] = Saved(0, { dbVersion = 4, scores = {}, best = {} }),
  }) do
    local db = Load("1.0.1", old)
    check(db.best.score == 0 and db.best.games == 0 and #db.scores == 0 and db.story.done == 0 and #db.story.best == 0 and not db.story.seen,
      "starts from zero: " .. name)
    check(db.skin == "horde" and db.flight.routes["A>B"] == 60, "options and flight times stay: " .. name)
    check(not db.guild.Old and not db.friends.Ann and db.guild.New, "only final records stay in the lists: " .. name)
    check(_G.__lastChat and _G.__lastChat:find("zero"), "and it says so: " .. name)
  end
  check(Kept(Load("1.0.1", Saved(1799000000))) and not _G.__lastChat, "who started in 1.0.0 keeps everything")
  Load("1.0.1", nil)
  check(not _G.__lastChat and MurkyJourneyDB.betaCleared, "a new player sees nothing")
  -- once cleared nothing is deleted again, not even with a clock that is years behind
  for _, version in ipairs({ "1.0.1", "1.0.2", "1.1.0", "2.0.0-beta", "2.0.0" }) do
    local db = Load(version, Saved(1000000000, { betaCleared = true }))
    check(Kept(db) and db.guild.Old and db.friends.Ann and not _G.__lastChat, version .. " keeps everything")
  end
  local new, old = "B\t200\t20\telwynn\tMAGE\t1799000000\t\t", "B\t200\t20\telwynn\tMAGE\t1798000000\t\t"
  check(Received(new .. "1.0.0") and Received(new .. "1.0.2"), "records from any final version count")
  check(not Received(new .. "0.7.0-beta") and not Received(new) and not Received(old .. "1.0.0"), "those made on a beta don't")
  -- the scores of 1.0.2 (a whelp doubled everything) become pearls, once
  local huge, now = 1.48441101805703e21, 1799000000
  local saved = Saved(now, { betaCleared = true, story = { done = 2, best = { 547720, huge }, seen = true } })
  saved.best.score, saved.scores[1].score, saved.guild.New.score = huge, huge, huge
  local db = Load("1.1.0", saved)
  local score = db.best.score
  check(MJ.ScoreManager.Split(score) == 23 and db.scores[1].score == score and db.guild.New.score == score
    and db.story.best[1] == 547720 and db.story.best[2] == score, "old scores are converted everywhere")
  check(db.scores[1].oldScore == huge and db.story.oldBest[2] == huge and _G.__lastChat == MJ.L.PEARLS_CONVERTED, "the old ones are kept, and it says so")
  Load("1.1.1", db)
  check(db.best.score == score and db.scores[1].oldScore == huge and not _G.__lastChat, "only once")
  local function Got(text) return Received(text) and MurkyJourneyDB.guild.Glubglub.score end
  local wire = "B\t%.0f\t20\telwynn\tMAGE\t1799000000\t\t"
  check(Got(wire:format(huge) .. "1.0.2") == score, "a record from 1.0.2 is converted, however big")
  check(Got(wire:format(score) .. "1.1.0\t2") == score, "one from now is not")
  check(not Got(wire:format(huge) .. "1.1.0\t2") and not Got("B\tnan\t20\telwynn\tMAGE\t1799000000\t\t1.0.2")
    and not Got("B\t1e999\t20\telwynn\tMAGE\t1799000000\t\t1.0.2") and not Got("B\tx\t20\telwynn\tMAGE\t1799000000\t\t1.0.2"), "bad scores are refused")
  addonVersion = "9.9.9"
end

-- What's new: after an update, until it is ticked
do
  local tocVersion
  for line in io.lines(ADDON .. ".toc") do
    tocVersion = tocVersion or line:match("^## Version: (%S+)")
  end
  local function Load(version, db)
    addonVersion, timers, _G.MurkyJourneyDB = version, {}, db
    MJ = LoadAddon(120107)
    FireEvent("PLAYER_ENTERING_WORLD", true, false)
    return MJ.Game
  end
  local function Open(game) return game.built and game.window.frame:IsShown() and game.menu.news.frame:IsShown() or false end
  local function Old() return { dbVersion = 5, betaCleared = true, pearls = true, best = { score = 500 }, story = { done = 2, seen = true } } end

  local game = Load(tocVersion, nil)
  Advance(10)
  check(not Open(game) and MurkyJourneyDB.newsSeen == tocVersion, "a new player sees no news")

  local entry
  for i, e in ipairs(MJ.News) do
    if e.version == tocVersion then entry = e end
    check(#e.en > 0 and #e.en == #e.es, "news in both languages: " .. e.version)
    check(i == 1 or e.date, "only the next version has no date: " .. e.version)
  end
  check(entry and entry.date and MJ.NewsScreen.Has(tocVersion), "the TOC's version has its news, with a date (News.lua)")

  game = Load(tocVersion, Old())
  check(not Open(game), "not right at the login")
  inCombat = true
  Advance(4)
  check(not Open(game), "nor in combat")
  inCombat = false
  Advance(5)
  check(Open(game), "but after it, with no version seen yet")
  local news, shown = game.menu.news, 0
  for _, t in ipairs(news.texts) do
    if t[1]._text:find("^Version ") then shown = shown + 1 end
  end
  check(shown == math.min(3, #MJ.News), "only the last three versions (" .. shown .. ")")
  check(not news.check:GetChecked() and MurkyJourneyDB.best.score == 500 and MurkyJourneyDB.story.done == 2, "nothing else changes")
  -- it scrolls when it doesn't fit, and only as far as its end
  local full = game.window.full
  local h = full._h
  full:SetHeight(300)
  news:Layout()
  check(news.range > 0 and news.more:IsShown(), "more news below")
  for _ = 1, 100 do news.scroll._scripts.OnMouseWheel(news.scroll, -1) end
  check(news.scroll._scroll == news.range and not news.more:IsShown(), "down to the end")
  for _ = 1, 100 do news.scroll._scripts.OnMouseWheel(news.scroll, 1) end
  check(news.scroll._scroll == 0, "and back to the top")
  full:SetHeight(h)
  news.closeButton._scripts.OnClick(news.closeButton)
  check(not game.window.frame:IsShown(), "closing it closes the window it opened")
  game:Show()
  check(game.menu.start:IsShown() and not Open(game), "and the game opens on the main menu")
  game:ShowOptions()
  game.menu.newsButton._scripts.OnClick(game.menu.newsButton)
  check(Open(game), "it opens from the options")
  news.check:SetChecked(true)
  news.check._scripts.OnClick(news.check)
  news.closeButton._scripts.OnClick(news.closeButton)
  check(game.window.frame:IsShown() and game.menu.start:IsShown(), "and closing it there goes to the main menu")

  game = Load(tocVersion, MurkyJourneyDB)
  Advance(10)
  check(not Open(game), "once ticked it does not come back")
  SlashCmdList.MURKYJOURNEY("changelog")
  check(Open(game) and game.menu.news.check:GetChecked(), "but the command opens it")
  local db = Old()
  db.newsSeen = "0.0.1"
  game = Load(tocVersion, db)
  Advance(10)
  check(Open(game), "until the next update")
  game = Load("9.9.9", Old())
  Advance(10)
  check(not Open(game), "a version with no news opens nothing")
end

-- A release has no test mode: no check button, and off even if a beta left it on ------
do
  local db = MurkyJourneyDB
  db.testMode = true
  for _, release in ipairs({ false, true }) do
    MJ = LoadAddon(120107, release)
    MJ.OptionsPanel.panel._scripts.OnShow(MJ.OptionsPanel.panel)
    MJ.Game:Show()
    MJ.Game:StartGame()
    check((MJ.OptionsPanel.testCheck and true or false) == not release, "the test mode check button, release: " .. tostring(release))
    check(MJ.Game.engine.testMode == not release, "test mode, release: " .. tostring(release))
    check(MJ.OptionsPanel.soundCheck:GetChecked() == true, "the other options stay, release: " .. tostring(release))
  end
  db.testMode = false
end

-- Unsupported clients warn once -------------------------------------------------
_G.__lastChat = nil
MJ = LoadAddon(11507)
check(MJ.Client.flavor == "classic_era" and not MJ.Client.IsSupported(), "classic era detected as untested")
check(_G.__lastChat and _G.__lastChat:find("not been tested"), "untested client warning")

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
  error("addon tests failed")
end
