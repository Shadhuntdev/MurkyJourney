--[[
  MurkyJourney - Core/Leaderboard.lua

  Guild and friends rankings (no WoW API): the records other players send,
  checked and kept, and the ranked rows shown in the sidebar and the
  scoreboard.

  A record is one player's best game:
    { score, height, zone, class, date, id, time }
  score, height  whole numbers; zone a known zone id (Config.ZONE_ROUTES);
  class          a class file name ("MAGE"), or nil;
  date           when the game was played (unix time), or nil;
  id             the sender's install id: the same for every character on one
                 account, so a player's alts show as one row; or nil;
  time           when it was received (kept to break ties, never sent).

  Records arrive from other players, so everything is checked: a bad field
  drops the record (a NaN would break the sort, a made-up zone would sit in
  everyone's SavedVariables).

  On the wire a record is "score<TAB>height<TAB>zone<TAB>class<TAB>date<TAB>id"
  (class, date and id may be empty).
]]
local _, MJ = ...
local C = MJ.Config

local LB = {}
MJ.Leaderboard = LB

local TAB = "\t"
local floor = math.floor

LB.MAX_SCORE = 2 ^ 53    -- whelps double the score; above this Lua numbers lose digits
LB.MAX_HEIGHT = 1e7

local knownZone = {}
for _, route in pairs(C.ZONE_ROUTES) do
  for _, id in ipairs(route) do
    knownZone[id] = true
  end
end

local function whole(v, max)
  v = tonumber(v)
  if not v or v ~= v or v < 0 or v > max then
    return nil
  end
  return floor(v)
end

-- WoW Forever names have a surname ("Silver Kitty"); set by Social/Social.lua.
LB.surnames = false

-- A player name as kept: one word, or two where characters have surnames. The
-- client can hand over the stand-in "Trusted Individual" for a hidden name.
function LB.ValidName(name)
  if type(name) ~= "string" or #name > 48 or name:find("|", 1, true) or name == "Trusted Individual" then
    return false
  end
  return name:find("^%S+$") ~= nil or (LB.surnames and name:find("^%S+ %S+$") ~= nil)
end

function LB.ValidId(id)
  if type(id) ~= "string" or #id < 6 or #id > 16 or not id:match("^%w+$") then
    return nil
  end
  return id
end

-- The record a message's fields give (strings), or nil if any field is bad.
function LB.Check(score, height, zone, class, date, id)
  score = whole(score, LB.MAX_SCORE)
  height = whole(height, LB.MAX_HEIGHT)
  if not score or score < 1 or not height then
    return nil
  end
  if type(zone) ~= "string" or not knownZone[zone] then
    return nil
  end
  if type(class) ~= "string" or #class > 16 or not class:match("^%u+$") then
    class = nil
  end
  date = whole(date, 4e9)
  if date and date < 1e9 then
    date = nil
  end
  return { score = score, height = height, zone = zone, class = class, date = date, id = LB.ValidId(id) }
end

function LB.Encode(r)
  return table.concat({
    ("%.0f"):format(floor(r.score or 0)), ("%.0f"):format(floor(r.height or 0)), r.zone or "",
    r.class or "", r.date and ("%.0f"):format(floor(r.date)) or "", r.id or "",
  }, TAB)
end

-- Fields from position i of a split message -> record or nil.
function LB.Decode(fields, i)
  i = i or 1
  return LB.Check(fields[i], fields[i + 1], fields[i + 2], fields[i + 3], fields[i + 4], fields[i + 5])
end

function LB.Split(text)
  local fields = {}
  if type(text) ~= "string" then
    return fields
  end
  local start = 1
  while true do
    local s, e = text:find(TAB, start, true)
    if not s then
      fields[#fields + 1] = text:sub(start)
      break
    end
    fields[#fields + 1] = text:sub(start, s - 1)
    start = e + 1
    if #fields >= 16 then break end
  end
  return fields
end

-- Rows of other names with the same install id are one player's alts: only
-- the better row stays, under its own name. A record is never moved to another
-- name, so a copied install id cannot take over someone else's row.
-- Returns true if a row was dropped.
local function MergeAlts(store, name, id)
  local changed = false
  for other, r in pairs(store) do
    local mine = store[name]
    if not mine then break end
    if other ~= name and type(r) == "table" and r.id == id then
      if (r.score or 0) > (mine.score or 0) then
        store[name] = nil
      else
        store[other] = nil
      end
      changed = true
    end
  end
  return changed
end

-- Keeps `record` for `name` in `store` if it beats the one held, or is a later
-- game with the same install id (the sender reset their record), or the held
-- one has the same score and lacks details. myId: our own install id (a
-- record with it is one of our own characters and is not kept). now: time.
-- Returns true if the store changed.
function LB.Remember(store, name, record, myId, now)
  if not (record and LB.ValidName(name)) then
    return false
  end
  if record.id and record.id == myId then
    local had = store[name] ~= nil
    store[name] = nil
    return had
  end
  local held = type(store[name]) == "table" and store[name] or nil
  local changed = false
  local reset = held and record.id and held.id == record.id and (record.date or 0) > (held.date or math.huge)
  if not held or record.score > (held.score or 0) or reset then
    store[name] = {
      score = record.score, height = record.height, zone = record.zone,
      class = record.class, date = record.date, id = record.id, time = now,
    }
    changed = true
  elseif record.score == held.score then
    if not held.id and record.id then held.id = record.id; changed = true end
    if record.class and held.class ~= record.class then held.class = record.class; changed = true end
  end
  if record.id and MergeAlts(store, name, record.id) then
    changed = true
  end
  return changed
end

-- Ranked: higher score first; a tie goes to whoever played it first, then by name.
local function Before(a, b)
  if a.score ~= b.score then return a.score > b.score end
  local da, db = a.date or math.huge, b.date or math.huge
  if da ~= db then return da < db end
  return a.name < b.name
end
LB.Before = Before

-- Ranked rows of a store, our own best included.
--   me     our name (rows with it in the store are dropped: our own record is `own`)
--   own    our best { score, height, zone, class, date } or nil
--   shown  optional function(name) -> false to leave a row out
-- Returns rows { name, score, height, zone, class, date, rank, own }.
function LB.Rows(store, me, own, shown)
  local rows = {}
  for name, r in pairs(store) do
    if name ~= me and type(r) == "table" and type(r.score) == "number" and r.score == r.score
      and LB.ValidName(name) and (not shown or shown(name)) then
      rows[#rows + 1] = {
        name = name, score = r.score, height = r.height, zone = r.zone, class = r.class, date = r.date,
      }
    end
  end
  if own and (own.score or 0) > 0 and me then
    rows[#rows + 1] = {
      name = me, score = own.score, height = own.height, zone = own.zone,
      class = own.class, date = own.date, own = true,
    }
  end
  table.sort(rows, Before)
  for i, row in ipairs(rows) do
    row.rank = i
  end
  return rows
end

-- The row that is ours, or nil.
function LB.OwnRow(rows)
  for _, row in ipairs(rows) do
    if row.own then return row end
  end
  return nil
end

-- How many other players a store holds (shown ones only, if `shown` is given).
function LB.Count(store, me, shown)
  local n = 0
  for name, r in pairs(store) do
    if name ~= me and type(r) == "table" and (not shown or shown(name)) then n = n + 1 end
  end
  return n
end
