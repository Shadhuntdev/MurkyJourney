--[[
  MurkyJourney - tests/play_test.lua

  The desktop player's Lua side (scripts/play.lua) with a host that draws nothing: every
  mode is played by a bot, and everything drawn must be valid and use existing assets.

  Run from the addon folder:   lua tests/play_test.lua
]]
local passed, failed = 0, 0
local function check(cond, msg)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. msg) end
end

local known = {}
local function Exists(path, extension)
  local file = "Assets/" .. path:match("[^\\]+$") .. extension
  if known[file] == nil then
    local f = io.open(file, "rb")
    known[file] = f and true or false
    if f then f:close() end
    check(f, "missing asset " .. file)
  end
end

local function Number(...)
  for i = 1, select("#", ...) do
    local n = select(i, ...)
    if type(n) ~= "number" or n ~= n then return false end
  end
  return true
end

local function Run(name, options, seconds)
  local bad, textures, texts, sounds = 0, 0, 0, 0
  local host = {
    drawTexture = function(path, _, ...)
      textures = textures + 1
      if path then Exists(path, ".tga") end
      if not Number(select(1, ...), select(2, ...), select(3, ...), select(4, ...), select(5, ...),
        select(6, ...), select(7, ...), (select(8, ...))) then bad = bad + 1 end
    end,
    drawText = function(text, ...)
      texts = texts + 1
      if type(text) ~= "string" or not Number(...) then bad = bad + 1 end
    end,
    textSize = function(text, size) return #text * size * 0.5, size end,
    playSound = function(path) sounds = sounds + 1; Exists(path, "") end,
  }
  math.randomseed(7)
  local play = assert(loadfile("scripts/play.lua"))(options, host)
  local engine = play.engine
  for _ = 1, seconds * 60 do
    -- like core_test's bot: the lowest target above the last one hit
    if engine:IsWaitingForJump() then play.Click() end
    local best
    for _, t in ipairs(engine.targets.active) do
      if t.state == "idle" and t.y > (engine.lastTargetY or 0) and (not best or t.y < best.y) then best = t end
    end
    play.Frame(1 / 60, best and best.cx or engine.murky.x)
    if engine.state ~= "playing" then break end
  end
  check(bad == 0, name .. ": " .. bad .. " invalid draws")
  check(textures > 0 and texts > 0 and sounds > 0, name .. ": nothing drawn or played")
  check(engine.score.targets > 0, name .. ": no target hit")
  check(play.Status():find(options.english and "Targets: " or "Objetivos: "), name .. ": status in its language")
  return play, engine
end

local play, engine = Run("arcade", {}, 20)
if engine.state == "playing" then
  play.TogglePause()
  check(engine.state == "paused", "pause")
  play.TogglePause()
  check(engine.state == "playing", "resume")
end
-- to the end of the run
for _ = 1, 60 * 60 do
  if engine.state == "gameover" then break end
  play.Frame(1 / 60, 0)
end
check(engine.state == "gameover", "the run ends")

play, engine = Run("pepe", { pepe = true }, 5)
check(engine.rescue, "Pepe comes along")
for _ = 1, 60 * 60 do
  if engine.saved then break end
  play.Frame(1 / 60, 0)
end
check(engine.saved, "Pepe saves Murky")
_, engine = Run("chapter", { chapter = 10, test = true, horde = true, english = true }, 60)
check(engine.state == "won", "the chapter is finished")

print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then error("tests failed") end
