--[[
  MurkyJourney - UI/Zones.lua

  The scenery of each zone (original art inspired by WoW Classic zones).
  Core/Config.lua lists the route of each faction; this file maps every zone
  id to its textures and its name.

  A zone has three textures (made by scripts/zones.py, see Assets/README.md):
    sky     the whole background, seen during the climb
    far     the far trees / silhouettes (parallax), only near the ground
    ground  the ground where Murky starts
  Winterspring is drawn by day with a blizzard (snow blown by the wind); an
  unknown id falls back to the old night winter scenery (bg_sky, trees_far, ground).
]]
local _, MJ = ...
local C = MJ.Config
local API = MJ.API
local L = MJ.L

local Zones = {}
MJ.Zones = Zones

local WINTER = { sky = "bg_sky", far = "trees_far", ground = "ground", snow = true }

local function Drawn(id, snow)
  return { sky = id .. "_sky", far = id .. "_far", ground = id .. "_ground", snow = snow }
end

-- id -> textures; "snow" turns the falling snow on.
local DEFS = {
  elwynn = Drawn("elwynn", false),
  durotar = Drawn("durotar", false),
  westfall = Drawn("westfall", false),
  duskwood = Drawn("duskwood", false),
  barrens = Drawn("barrens", false),
  thousandneedles = Drawn("thousandneedles", false),
  stranglethorn = Drawn("stranglethorn", false),
  tanaris = Drawn("tanaris", false),
  ungoro = Drawn("ungoro", false),
  burningsteppes = Drawn("burningsteppes", false),
  plaguelands = Drawn("plaguelands", false),
  onyxia = Drawn("onyxia", false),
  winterspring = { sky = "winterspring_sky", far = "winterspring_far", ground = "winterspring_ground",
    snow = true, wind = true },
}

local cache = {}

-- Scenery of a zone id, with asset paths and its localized name (built once
-- per id and cached, so changing zones during a run creates no tables).
function Zones.Get(id)
  if cache[id] then
    return cache[id]
  end
  local def = DEFS[id] or WINTER
  cache[id] = {
    id = id,
    name = L["ZONE_" .. id] or id,
    sky = API.Asset(def.sky),
    far = API.Asset(def.far),
    ground = API.Asset(def.ground),
    snow = def.snow,
    wind = def.wind,
  }
  return cache[id]
end

-- Route (list of zone ids) for a faction ("Alliance" or "Horde").
function Zones.Route(faction)
  return C.ZONE_ROUTES[faction] or C.ZONE_ROUTES.Alliance
end
