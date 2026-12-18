--[[
  MurkyJourney - Core/Collision.lua

  Axis-aligned bounding box tests (no WoW API). All boxes are given by their
  center and size. With the fixed 1/120 s physics step Murky moves at most
  ~12 px per step, less than the smallest hitbox, so no swept test is needed.
  Each target/whelp switches to the "hit" state on contact, which prevents
  detecting the same collision twice.
]]
local _, MJ = ...

local Collision = {}
MJ.Collision = Collision

local abs = math.abs

function Collision.Overlap(ax, ay, aw, ah, bx, by, bw, bh)
  return abs(ax - bx) * 2 < aw + bw and abs(ay - by) * 2 < ah + bh
end

-- body: Physics body; obj: any table with cx, y, w, h (targets and whelps).
function Collision.BodyHits(body, obj)
  return Collision.Overlap(body.x, body.y, body.w, body.h, obj.cx, obj.y, obj.w, obj.h)
end
