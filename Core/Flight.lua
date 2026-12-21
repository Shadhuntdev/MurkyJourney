--[[
  MurkyJourney - Core/Flight.lua

  Flight times for the flight bar, in plain Lua. WoW does not say how long a
  flight takes, so the first flight on each route is timed and kept in the
  SavedVariables (db.flight.routes: "From>To" -> seconds); the next time the
  bar can show the progress and the time left.
]]
local _, MJ = ...

local Flight = {}
MJ.Flight = Flight

-- A timed flight outside these limits is not kept (a reload or a disconnect).
Flight.MIN_TIME = 10
Flight.MAX_TIME = 3600

-- The route's key, or nil if a name is missing.
function Flight.Key(from, to)
  if type(from) ~= "string" or type(to) ~= "string" or from == "" or to == "" then
    return nil
  end
  return from .. ">" .. to
end

-- The known time of a route in seconds, or nil.
function Flight.Expected(routes, key)
  local t = key and routes[key]
  if type(t) == "number" and t >= Flight.MIN_TIME and t <= Flight.MAX_TIME then
    return t
  end
  return nil
end

-- Keeps the time of a flight. Returns true if it was kept.
-- shortcut: keeps the last time flown, so a flight cut short replaces a good time; average them if that happens.
function Flight.Record(routes, key, seconds)
  if key and type(seconds) == "number" and seconds >= Flight.MIN_TIME and seconds <= Flight.MAX_TIME then
    routes[key] = math.floor(seconds + 0.5)
    return true
  end
  return false
end

-- Progress (0..1) and seconds left; nil, nil for a route without a known time.
function Flight.Progress(expected, elapsed)
  if not expected then
    return nil, nil
  end
  local left = expected - elapsed
  if left < 0 then left = 0 end
  local p = elapsed / expected
  if p > 1 then p = 1 end
  if p < 0 then p = 0 end
  return p, left
end

-- Where each stop of a route lies along it, from 0 (the origin) to 1 (the destination).
-- points: { origin, stop 1, ..., destination } as { x, y } map positions. Returns
-- { fraction of stop 1, ..., 1 } or nil (no positions, or a route of length 0).
function Flight.Fractions(points)
  if type(points) ~= "table" or #points < 2 then
    return nil
  end
  local cum, total = {}, 0
  for i = 2, #points do
    local a, b = points[i - 1], points[i]
    if type(a[1]) ~= "number" or type(a[2]) ~= "number" or type(b[1]) ~= "number" or type(b[2]) ~= "number" then
      return nil
    end
    total = total + math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
    cum[i - 1] = total
  end
  if total <= 0 then
    return nil
  end
  for i = 1, #cum do
    cum[i] = cum[i] / total
  end
  return cum
end

-- How far along a route a map position is, from 0 (the origin) to 1 (the destination):
-- the closest point of the route's line { origin, stop 1, ..., destination } to (x, y).
-- Returns nil without a route of some length.
-- shortcut: map coordinates are not square in yards, so the fraction is an estimate; good enough for a "≈" ETA.
function Flight.Along(points, x, y)
  if type(points) ~= "table" or #points < 2 or type(x) ~= "number" or type(y) ~= "number" then
    return nil
  end
  local total, best, bestD = 0, 0, math.huge
  for i = 2, #points do
    local a, b = points[i - 1], points[i]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local len2 = dx * dx + dy * dy
    local len = math.sqrt(len2)
    local t = len2 > 0 and ((x - a[1]) * dx + (y - a[2]) * dy) / len2 or 0
    t = math.max(0, math.min(1, t))
    local px, py = a[1] + dx * t - x, a[2] + dy * t - y
    local d = px * px + py * py
    if d < bestD then
      bestD, best = d, total + len * t
    end
    total = total + len
  end
  if total <= 0 then
    return nil
  end
  return best / total
end

-- Seconds left on a route flown for the first time, from how far along it we are
-- (Flight.Along) and the time so far; nil until the estimate means something.
Flight.MIN_ALONG = 0.05
function Flight.EstimateLeft(along, elapsed)
  if not along or along < Flight.MIN_ALONG or elapsed <= 0 then
    return nil
  end
  if along >= 1 then
    return 0
  end
  return elapsed * (1 - along) / along
end

-- The stop where a landing asked for now ("land at the next stop") puts us down.
-- stops: { stop 1, ..., destination } names; fractions: Flight.Fractions or nil;
-- total: the whole route's known time or nil; elapsed: seconds since takeoff.
-- The time to each stop is the one learned for "from>stop" (a flight that ended
-- there), else that part of the whole route's time by distance.
-- Returns the stop's index and its time from takeoff, or nil if we can't tell.
function Flight.NextStop(routes, from, stops, fractions, total, elapsed)
  local n = type(stops) == "table" and #stops or 0
  if n == 0 then
    return nil
  end
  for i = 1, n - 1 do
    local t = Flight.Expected(routes, Flight.Key(from, stops[i]))
      or (total and fractions and fractions[i] and total * fractions[i])
    if not t then
      return nil
    end
    if t > elapsed then
      return i, t
    end
  end
  return n, total
end

-- Whole seconds, rounded up while counting down (never shows 0:00 before landing).
function Flight.Seconds(seconds)
  return math.max(0, math.ceil(seconds - 0.001))
end

-- "m:ss"
function Flight.Clock(seconds)
  local s = Flight.Seconds(seconds)
  return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end
