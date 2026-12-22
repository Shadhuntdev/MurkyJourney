--[[
  MurkyJourney - Core/Story.lua

  Progress of the story mode (no WoW API): Murky climbs the zones of the
  route, one per chapter, to rescue Pepe from Onyxia's Lair.

  save: SavedVariables table { done, best, seen }
    done  chapters completed in a row from the first (0..COUNT)
    best  chapter -> best score completing it
    seen  the introduction was shown
  In test mode every chapter is open; the caller does not save it.
]]
local _, MJ = ...

local Story = {}
MJ.Story = Story

Story.COUNT = #MJ.Config.ZONE_ROUTES.Alliance   -- (both routes have the same length)

-- The highest chapter that can be played.
function Story.Open(save, testMode)
  if testMode or save.done >= Story.COUNT then
    return Story.COUNT
  end
  return save.done + 1
end

function Story.IsFinished(save)
  return save.done >= Story.COUNT
end

-- Keeps a completed chapter. Returns true if the score is the best in it.
function Story.Complete(save, chapter, score)
  if chapter > save.done then
    save.done = chapter
  end
  if score > (save.best[chapter] or 0) then
    save.best[chapter] = score
    return true
  end
  return false
end
