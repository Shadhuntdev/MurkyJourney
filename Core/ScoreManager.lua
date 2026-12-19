--[[
  MurkyJourney - Core/ScoreManager.lua

  Score, statistics and personal record (no WoW API).

  - The n-th target hit is worth n * TARGET_POINTS_STEP points (10, 20, 30, ...),
    so the score grows faster the higher you climb.
  - A whelp doubles the accumulated score (x2).
  - The record lives in the SavedVariables table passed to CommitRecord.
  - The High Scores list (best games first) is kept by AddHighScore.
]]
local _, MJ = ...
local C = MJ.Config

local SM = {}
MJ.ScoreManager = SM

local floor = math.floor

function SM.New()
  local sm = {}
  SM.Reset(sm)
  return sm
end

function SM.Reset(sm)
  sm.score = 0
  sm.targets = 0
  sm.whelps = 0
  sm.maxHeight = 0
end

-- Returns the points given by this target.
function SM.AddTarget(sm)
  sm.targets = sm.targets + 1
  local points = sm.targets * C.TARGET_POINTS_STEP
  sm.score = sm.score + points
  return points
end

-- Returns the new score.
function SM.ApplyWhelp(sm)
  sm.whelps = sm.whelps + 1
  sm.score = sm.score * 2
  return sm.score
end

function SM.UpdateHeight(sm, height)
  if height > sm.maxHeight then
    sm.maxHeight = height
  end
end

-- Height converted to the displayed unit (yards).
function SM.ToYards(height)
  if height <= 0 then return 0 end
  return floor(height / C.HEIGHT_UNIT)
end

function SM.Results(sm)
  return {
    score = sm.score,
    targets = sm.targets,
    whelps = sm.whelps,
    height = SM.ToYards(sm.maxHeight),
  }
end

-- best: SavedVariables table { score, height, targets, whelps, date, bestHeight, games }.
-- Returns isNewRecord (score), isNewHeight.
function SM.CommitRecord(best, results, timestamp)
  best.games = (best.games or 0) + 1
  local newHeight = false
  if results.height > (best.bestHeight or 0) then
    best.bestHeight = results.height
    newHeight = true
  end
  if results.score > (best.score or 0) then
    best.score = results.score
    best.height = results.height
    best.targets = results.targets
    best.whelps = results.whelps
    best.date = timestamp
    return true, newHeight
  end
  return false, newHeight
end

-- list: SavedVariables array of { score, height, targets, whelps, zone, date },
-- best score first. Adds a copy of results if they make the top max (C.HIGH_SCORES_MAX by default) and drops the rest.
-- A tie goes below the older game. Returns the rank (1..max) or nil.
function SM.AddHighScore(list, results, timestamp, zone, max)
  max = max or C.HIGH_SCORES_MAX
  if (results.score or 0) <= 0 then
    return nil
  end
  local rank = #list + 1
  for i = 1, #list do
    if results.score > (list[i].score or 0) then
      rank = i
      break
    end
  end
  if rank > max then
    return nil
  end
  table.insert(list, rank, {
    score = results.score,
    height = results.height,
    targets = results.targets,
    whelps = results.whelps,
    zone = zone,
    date = timestamp,
  })
  for i = #list, max + 1, -1 do
    list[i] = nil
  end
  return rank
end
