--[[
  MurkyJourney - Core/Story.lua

  Progress of the story mode (no WoW API): Murky climbs the zones of the
  route, one per chapter, to rescue Pepe from Onyxia's Lair.

  save: SavedVariables table { done, best, seen, tips }
    done  the highest chapter completed (0..COUNT): the story goes on from the next
    best  chapter -> best score completing it
    seen  the introduction was shown
    tips  the card on Pepe's tricks in Arcade was shown
  Only the completed chapters and the next one can be played, also in test mode.
]]
local _, MJ = ...

local Story = {}
MJ.Story = Story

Story.COUNT = #MJ.Config.ZONE_ROUTES.Alliance   -- (both routes have the same length)

-- The highest chapter that can be played.
function Story.Open(save)
  if save.done >= Story.COUNT then
    return Story.COUNT
  end
  return save.done + 1
end

function Story.IsFinished(save)
  return save.done >= Story.COUNT
end

-- Back to the start: no chapters, no introduction or Pepe's tricks seen.
function Story.Reset(save)
  save.done, save.best, save.seen, save.tips = 0, {}, false, false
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
