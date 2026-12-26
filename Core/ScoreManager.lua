--[[
  MurkyJourney - Core/ScoreManager.lua

  Score, statistics and personal record (no WoW API).

  - The n-th target hit is worth n * TARGET_POINTS_STEP points (10, 20, 30, ...),
    so the score grows faster the higher you climb.
  - The score fills pearls: the first costs PEARL_COST points and each one costs
    PEARL_COST_STEP more. It is one number (all the points ever made), so a higher
    score always means more pearls, or the same and more points toward the next.
  - A whelp doubles the points toward the next pearl (x2), not the pearls.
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

-- Points that the first n pearls cost together.
local function PearlsCost(n)
  return n * C.PEARL_COST + C.PEARL_COST_STEP * n * (n - 1) / 2
end

-- score -> pearls, points toward the next one.
function SM.Split(score)
  if score < C.PEARL_COST then
    return 0, score
  end
  local half = C.PEARL_COST_STEP / 2
  local b = C.PEARL_COST - half
  local n = floor((math.sqrt(b * b + 4 * half * score) - b) / (2 * half))
  -- (the square root can be off by a hair)
  if PearlsCost(n) > score then n = n - 1 elseif PearlsCost(n + 1) <= score then n = n + 1 end
  return n, score - PearlsCost(n)
end

-- A score made up to 1.0.2, when a whelp doubled everything, as a score of today. The order
-- is kept; the curve gives about what a run with as many targets and whelps makes now.
function SM.FromDoubling(score)
  if not (score and score >= C.PEARL_COST) then
    return score
  end
  local k = math.log(score / C.PEARL_COST) / math.log(2)
  local pearls = 1 + 0.34 * k + 0.002 * k * k
  local n = floor(pearls)
  return floor(PearlsCost(n) + (pearls - n) * (PearlsCost(n + 1) - PearlsCost(n)))
end

-- Adds points. Returns whether they completed a pearl.
local function Add(sm, points)
  local had = sm.pearls
  sm.score = sm.score + points
  sm.pearls, sm.points = SM.Split(sm.score)
  return sm.pearls > had
end

function SM.Reset(sm)
  sm.score = 0
  sm.pearls = 0
  sm.points = 0
  sm.targets = 0
  sm.whelps = 0
  sm.maxHeight = 0
end

-- Returns the points given by this target, and whether they completed a pearl.
function SM.AddTarget(sm)
  sm.targets = sm.targets + 1
  local points = sm.targets * C.TARGET_POINTS_STEP
  return points, Add(sm, points)
end

-- Returns the new score, and whether it completed a pearl.
function SM.ApplyWhelp(sm)
  sm.whelps = sm.whelps + 1
  local pearl = Add(sm, sm.points)
  return sm.score, pearl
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
