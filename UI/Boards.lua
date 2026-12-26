--[[
  MurkyJourney - UI/Boards.lua

  What the sidebar and the scoreboard show for each tab:
    me       your High Scores (your 10 best games)
    guild    the best game of each guildmate who runs MurkyJourney, yours included
    friends  the best game of each friend who runs MurkyJourney, yours included
  The guild and friends rows come from Social/Social.lua (ranked by
  Core/Leaderboard.lua).
]]
local _, MJ = ...
local L = MJ.L
local HUD = MJ.HUD

local Boards = {}
MJ.Boards = Boards

Boards.SCOPES = { "me", "guild", "friends" }
Boards.TAB_KEYS = { me = "TAB_ME", guild = "TAB_GUILD", friends = "TAB_FRIENDS" }

-- Rows for a scope: { rank, score, height, zone, targets, date, name, class, own }.
function Boards.Rows(scope, db)
  if scope == "me" then
    local rows = {}
    for i, e in ipairs(db.scores) do
      rows[i] = {
        rank = i, score = e.score or 0, height = e.height or 0, zone = e.zone,
        targets = e.targets, date = e.date,
      }
    end
    return rows
  end
  return MJ.Social.Rows(scope)
end

function Boards.ZoneName(id)
  return id and MJ.Zones.Get(id).name or "-"
end

-- Text shown in place of an empty list, or nil.
function Boards.EmptyText(scope, rows)
  if scope == "me" then
    return #rows == 0 and L.NO_SCORES or nil
  end
  local reason = MJ.Social.EmptyReason(scope, rows)
  return reason and L[reason] or nil
end

-- The line under a list.
function Boards.Footer(scope, db)
  if scope == "me" then
    return L.GAMES_PLAYED:format(db.best.games or 0)
  end
  local n = MJ.Social.Count(scope)
  if scope == "guild" then
    return L.GUILD_COUNT:format(n)
  end
  return L.FRIENDS_COUNT:format(n)
end

-- The rows that fit in `count` lines: the first ones, and our own row in the
-- last line when it ranks lower (rank shown on it).
function Boards.Visible(rows, count)
  local own
  for _, row in ipairs(rows) do
    if row.own then own = row break end
  end
  local out = {}
  for i = 1, math.min(count, #rows) do
    out[i] = rows[i]
  end
  if own and own.rank > count then
    out[count] = own
  end
  return out
end

-- A score: "48,210", or its pearls and points.
Boards.Number = function(n) return HUD.FormatScore(n or 0) end

-- Our rank in the guild and friends lists, for the main menu ("Guild #4 of 9").
function Boards.RankLine()
  local parts = {}
  for _, scope in ipairs({ "guild", "friends" }) do
    local rows = MJ.Social.Rows(scope)
    for _, row in ipairs(rows) do
      if row.own and #rows > 1 then
        parts[#parts + 1] = L.RANK_OF:format(L[Boards.TAB_KEYS[scope]], row.rank, #rows)
      end
    end
  end
  return table.concat(parts, "     ")
end
