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

-- dust: color of the cloud Murky raises when it crashes on the ground
local SNOW = { 0.93, 0.96, 1 }
local WINTER = { dust = SNOW, sky = "bg_sky", far = "trees_far", ground = "ground", snow = true }

local function Drawn(id, r, g, b)
  return { dust = { r, g, b }, sky = id .. "_sky", far = id .. "_far", ground = id .. "_ground", snow = false }
end

-- id -> textures; "snow" turns the falling snow on.
local DEFS = {
  elwynn = Drawn("elwynn", 0.73, 0.62, 0.42),
  durotar = Drawn("durotar", 0.80, 0.46, 0.28),
  westfall = Drawn("westfall", 0.82, 0.66, 0.40),
  duskwood = Drawn("duskwood", 0.42, 0.42, 0.46),
  barrens = Drawn("barrens", 0.82, 0.62, 0.36),
  thousandneedles = Drawn("thousandneedles", 0.86, 0.60, 0.40),
  stranglethorn = Drawn("stranglethorn", 0.56, 0.46, 0.32),
  tanaris = Drawn("tanaris", 0.94, 0.80, 0.52),
  ungoro = Drawn("ungoro", 0.58, 0.50, 0.34),
  burningsteppes = Drawn("burningsteppes", 0.46, 0.36, 0.34),
  plaguelands = Drawn("plaguelands", 0.62, 0.58, 0.44),
  onyxia = Drawn("onyxia", 0.59, 0.44, 0.41),
  winterspring = { sky = "winterspring_sky", far = "winterspring_far", ground = "winterspring_ground",
    snow = true, wind = true, dust = SNOW },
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
    dust = def.dust,
  }
  return cache[id]
end

-- Route (list of zone ids) for a faction ("Alliance" or "Horde").
function Zones.Route(faction)
  return C.ZONE_ROUTES[faction] or C.ZONE_ROUTES.Alliance
end
