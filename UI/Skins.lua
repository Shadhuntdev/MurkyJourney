--[[
  MurkyJourney - UI/Skins.lua

  The window's skins: the colors of every surface and text, and which of the
  frame textures (made by scripts/ui-skins.py, see Assets/README.md) each one
  uses. Every widget registers a restyle function with Skins.Register; switching
  skin calls them all, which only changes texture files and colors (nothing is
  created), so a skin can be switched at any moment.

    alliance  Azul Alianza: gold bevel and buttons on royal blue, parchment sheets
    horde     Rojo Horda: iron bevel, blood-red ribbon and buttons, bone sheets
    violet    Violeta Arcano: purple bevel, turquoise accents
    dragon    Black Dragon Scale: dark metal, gold trim and gems, red buttons
    classic   Classic: Peg'gul's look on WoW Forever (dark metal, bronze, rock,
              red bars), drawn by the addon (no art of the client's)

  Until the player picks one, each character gets its faction's. The dragon's is
  the prize for finishing the story.
]]
local _, MJ = ...
local API = MJ.API

local Skins = {}
MJ.Skins = Skins

Skins.ORDER = { "alliance", "horde", "violet", "dragon", "classic" }

local PARCH = { 0.97, 0.9, 0.75 }
local NAVY = { 0.07, 0.13, 0.24 }

-- Shared by the three "logo" skins; each overrides what differs.
local function LogoSkin(o)
  local s = {
    rounded = true,           -- panel corners are round (filled with the corner mask)
    rock = false,             -- ground and dialogs are flat colors, not the rock tile
    ribbon = true,            -- the title sits on the ribbon texture
    band = nil,               -- no title band under it
    sheetLight = true,        -- the scoreboard sheet is light (parchment): dark text, dark class colors
    -- surfaces: { r, g, b, a }
    ground = { 0.05, 0.09, 0.19, 0.97 },
    side = { 0.08, 0.17, 0.32, 1 },
    card = { 0.09, 0.19, 0.37, 0.98 },
    plaque = { PARCH[1], PARCH[2], PARCH[3], 1 },
    sheet = { 0.96, 0.88, 0.71, 1 },
    slot = { 0.05, 0.09, 0.19, 0.85 },
    tabOff = { 0.18, 0.44, 0.7, 1 },
    tabOn = { PARCH[1], PARCH[2], PARCH[3], 1 },
    headerRow = { 0, 0, 0, 0 },
    rowAlt = { 1, 1, 1, 0.3 },
    rowAltDark = { 1, 1, 1, 0.04 },
    rowMe = { 0.25, 0.83, 0.74, 0.35 },
    dim = { 0.03, 0.06, 0.14 },
    -- text: { r, g, b }
    title = { 1, 0.95, 0.79 },
    text = { 0.9, 0.94, 1 },
    muted = { 0.56, 0.64, 0.77 },
    gold = { 1, 0.82, 0.25 },
    value = { 1, 1, 1 },
    sheetText = NAVY,
    sheetMuted = { 0.48, 0.35, 0.16 },
    plaqueText = NAVY,
    plaqueMuted = { 0.48, 0.35, 0.16 },
    tabOffText = { 0.86, 0.93, 1 },
    tabOnText = NAVY,
    btnText = { 1, 0.95, 0.79 },
    highlight = { 0.45, 1, 0.75 },
  }
  for k, v in pairs(o) do s[k] = v end
  return s
end

local DATA = {
  alliance = LogoSkin({
    nameKey = "SKIN_ALLIANCE",
    ground = { 0.04, 0.07, 0.19, 0.97 },
    side = { 0.06, 0.12, 0.31, 1 },
    card = { 0.07, 0.14, 0.35, 0.98 },
    slot = { 0.03, 0.06, 0.17, 0.85 },
    tabOff = { 0.15, 0.28, 0.6, 1 },
    dim = { 0.02, 0.05, 0.16 },
    rowMe = { 1, 0.8, 0.3, 0.4 },
    title = { 1, 0.86, 0.45 },
    muted = { 0.62, 0.69, 0.86 },
  }),
  horde = LogoSkin({
    nameKey = "SKIN_HORDE",
    ground = { 0.075, 0.045, 0.035, 0.97 },
    side = { 0.15, 0.1, 0.08, 1 },
    card = { 0.17, 0.11, 0.09, 0.98 },
    slot = { 0.06, 0.035, 0.03, 0.85 },
    tabOff = { 0.42, 0.1, 0.06, 1 },
    dim = { 0.09, 0.03, 0.02 },
    plaque = { 0.91, 0.86, 0.78, 1 },
    sheet = { 0.89, 0.84, 0.76, 1 },
    tabOn = { 0.91, 0.86, 0.78, 1 },
    sheetText = { 0.16, 0.07, 0.05 },
    sheetMuted = { 0.42, 0.3, 0.24 },
    plaqueText = { 0.45, 0.08, 0.04 },
    plaqueMuted = { 0.42, 0.3, 0.24 },
    tabOnText = { 0.16, 0.07, 0.05 },
    rowMe = { 0.8, 0.2, 0.12, 0.3 },
    muted = { 0.72, 0.65, 0.59 },
    tabOffText = { 0.97, 0.9, 0.82 },
    btnText = { 0.98, 0.94, 0.87 },
    title = { 0.97, 0.92, 0.84 },
  }),
  violet = LogoSkin({
    nameKey = "SKIN_VIOLET",
    ground = { 0.07, 0.04, 0.14, 0.97 },
    side = { 0.15, 0.09, 0.29, 1 },
    card = { 0.17, 0.11, 0.32, 0.98 },
    slot = { 0.09, 0.05, 0.17, 0.85 },
    tabOff = { 0.42, 0.23, 0.71, 1 },
    dim = { 0.07, 0.03, 0.14 },
    muted = { 0.71, 0.64, 0.84 },
    tabOffText = { 0.94, 0.89, 1 },
    btnText = { 1, 1, 1 },
    title = { 0.96, 1, 0.99 },
  }),
}

-- The two metal skins: rock, square corners, gold text, a dark sheet.
local function MetalSkin(o)
  local s = {
    rounded = false,
    rock = true,
    rockTint = { 1, 1, 1 },
    ribbon = true,
    band = nil,
    sheetLight = false,
    ground = { 0.1, 0.1, 0.09, 1 },
    side = { 0, 0, 0, 0.92 },
    card = { 0.1, 0.1, 0.09, 1 },
    plaque = { 0.1, 0.1, 0.09, 1 },
    sheet = { 0, 0, 0, 0.55 },
    slot = { 0, 0, 0, 0.65 },
    tabOff = { 0.12, 0.11, 0.1, 1 },
    tabOn = { 0.22, 0.2, 0.18, 1 },
    headerRow = { 0.23, 0.18, 0.09, 1 },
    rowAlt = { 1, 1, 1, 0.05 },
    rowAltDark = { 1, 1, 1, 0.05 },
    rowMe = { 1, 0.82, 0, 0.14 },
    dim = { 0, 0, 0 },
    title = { 1, 0.82, 0 },
    text = { 1, 1, 1 },
    muted = { 0.62, 0.62, 0.62 },
    gold = { 1, 0.82, 0 },
    value = { 1, 0.82, 0 },
    sheetText = { 1, 1, 1 },
    sheetMuted = { 0.62, 0.62, 0.62 },
    plaqueText = { 1, 0.82, 0 },
    plaqueMuted = { 0.74, 0.74, 0.74 },
    tabOffText = { 1, 0.82, 0 },
    tabOnText = { 1, 1, 1 },
    btnText = { 1, 0.82, 0 },
    highlight = { 0.45, 1, 0.45 },
  }
  for k, v in pairs(o) do s[k] = v end
  return s
end

DATA.dragon = MetalSkin({ nameKey = "SKIN_DRAGON", rockTint = { 0.75, 0.75, 0.8 } })
-- Classic: a title band in place of the ribbon, as Peg'gul's window
DATA.classic = MetalSkin({ nameKey = "SKIN_CLASSIC", ribbon = false, band = { 0.13, 0.12, 0.11, 1 } })

for id, s in pairs(DATA) do
  s.id = id
end

local current = DATA.alliance
local restylers = {}

function Skins.Valid(id)
  return DATA[id] ~= nil
end

-- story: MurkyJourneyDB.story.
function Skins.IsLocked(id, story)
  return id == "dragon" and not MJ.Story.IsFinished(story)
end

-- The skin to show: the one picked (nil: none yet), or the character's faction's.
function Skins.Choose(picked, story)
  if DATA[picked or ""] and not Skins.IsLocked(picked, story) then
    return picked
  end
  return API.PlayerFaction() == "Horde" and "horde" or "alliance"
end

function Skins.Get(id)
  return DATA[id] or current
end

function Skins.Current()
  return current
end

-- Path of one of the current skin's pieces (win_corner, pan_edge, btn1h_cap, ribbon...).
function Skins.Tex(piece, skin)
  return API.Asset("skin_" .. (skin or current).id .. "_" .. piece)
end

-- fn(skin) is called now and on every skin change.
function Skins.Register(fn)
  restylers[#restylers + 1] = fn
  fn(current)
end

function Skins.Apply(id)
  current = DATA[id]
  for _, fn in ipairs(restylers) do
    fn(current)
  end
end

-- A class's color from the client (RAID_CLASS_COLORS), darker on a light sheet; nil if unknown.
local FALLBACK_CLASS = {
  WARRIOR = { 0.78, 0.61, 0.43 }, PALADIN = { 0.96, 0.55, 0.73 }, HUNTER = { 0.67, 0.83, 0.45 },
  ROGUE = { 1, 0.96, 0.41 }, PRIEST = { 1, 1, 1 }, SHAMAN = { 0, 0.44, 0.87 }, MAGE = { 0.25, 0.78, 0.92 },
  WARLOCK = { 0.53, 0.53, 0.93 }, DRUID = { 1, 0.49, 0.04 }, DEATHKNIGHT = { 0.77, 0.12, 0.23 },
  MONK = { 0, 1, 0.6 }, DEMONHUNTER = { 0.64, 0.19, 0.79 }, EVOKER = { 0.2, 0.58, 0.5 },
}
function Skins.ClassColor(class, light)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  local r, g, b
  if type(c) == "table" and c.r then
    r, g, b = c.r, c.g, c.b
  elseif class and FALLBACK_CLASS[class] then
    r, g, b = FALLBACK_CLASS[class][1], FALLBACK_CLASS[class][2], FALLBACK_CLASS[class][3]
  else
    return nil
  end
  if light then
    -- on parchment the bright class colors do not read: darker, same hue
    if class == "PRIEST" then return 0.35, 0.35, 0.35 end
    return r * 0.62, g * 0.62, b * 0.62
  end
  return r, g, b
end
