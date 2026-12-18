--[[
  MurkyJourney - Core/ScoreManager.lua

  Score, statistics and personal record (no WoW API).

  - The n-th target hit is worth n * TARGET_POINTS_STEP points (10, 20, 30, ...),
    so the score grows faster the higher you climb.
  - A whelp doubles the accumulated score (x2).
  - The record lives in the SavedVariables table passed to CommitRecord.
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
