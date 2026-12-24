--[[
  MurkyJourney - Core/Camera.lua

  Vertical camera (no WoW API). camera.y is the world height shown at the
  bottom edge of the play field, so screenY = worldY - camera.y.

  - Rests on the last target Murky hit: that target sits at CAMERA_BASE
    of the field height, so the next targets above it are always in view and
    the target you fall back onto never leaves the screen (bounces are high).
  - Before the first target it follows Murky (CAMERA_ANCHOR).
  - Never lets Murky leave through the top edge (CAMERA_TOP_MARGIN).
  - Can only drop CAMERA_MAX_DROP of a field below the highest point it has
    reached: a Murky that misses its targets falls out of the bottom of the
    view and the game ends.
]]
local _, MJ = ...
local C = MJ.Config

local Camera = {}
MJ.Camera = Camera

local exp = math.exp

function Camera.New()
  return { y = 0, highest = 0 }
end

function Camera.Reset(cam)
  cam.y = 0
  cam.highest = 0
end

-- murkyY: Murky height; baseY: height of the last target hit (nil before the first).
function Camera.Update(cam, murkyY, dt, baseY)
  local H = C.FIELD_H
  local desired
  if baseY then
    desired = baseY - H * C.CAMERA_BASE
  else
    desired = murkyY - H * C.CAMERA_ANCHOR
  end
  local floor = cam.highest - H * C.CAMERA_MAX_DROP
  -- the camera can always come back to the last target hit (e.g. after a whelp
  -- threw Murky higher than its targets)
  if baseY and floor > baseY - H * C.CAMERA_BASE then
    floor = baseY - H * C.CAMERA_BASE
  end
  if desired < floor then
    desired = floor
  end
  cam.y = cam.y + (desired - cam.y) * (1 - exp(-C.CAMERA_FOLLOW * dt))

  local minY = murkyY - H * C.CAMERA_TOP_MARGIN
  if cam.y < minY then
    cam.y = minY
  end
  if cam.y < 0 then
    cam.y = 0
  end
  if cam.y > cam.highest then
    cam.highest = cam.y
  end
end

-- After losing: follow the falling Murky closely all the way down.
-- vy: its speed; the camera moves along with it, so it does not lag behind.
function Camera.FollowFall(cam, murkyY, vy, dt)
  local H = C.FIELD_H
  cam.y = cam.y + vy * dt
  local desired = murkyY - H * C.FALL_CAMERA
  cam.y = cam.y + (desired - cam.y) * (1 - exp(-10 * dt))
  -- keep Murky inside the view while the camera catches up
  if cam.y > murkyY - 20 then
    cam.y = murkyY - 20
  end
  if cam.y < 0 then
    cam.y = 0
  end
end

-- While Pepe carries Murky: down after it, and up to where the camera rests with
-- the target at baseY as the last one hit.
function Camera.FollowSave(cam, murkyY, baseY, dt)
  local H = C.FIELD_H
  local desired = math.min(murkyY - H * 0.3, baseY - H * C.CAMERA_BASE)
  cam.y = math.max(cam.y + (desired - cam.y) * (1 - exp(-9 * dt)), 0)
  if cam.y > cam.highest then
    cam.highest = cam.y
  end
end

-- Is a world height (with a margin) inside the visible window?
function Camera.IsVisible(cam, y, margin)
  margin = margin or 0
  return y > cam.y - margin and y < cam.y + C.FIELD_H + margin
end
