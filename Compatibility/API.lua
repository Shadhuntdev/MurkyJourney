--[[
  MurkyJourney - Compatibility/API.lua

  Thin wrappers around the WoW UI API calls whose availability or signature
  differs between clients. The rest of the UI only calls these helpers, and
  the game core (Core/) does not use the WoW API at all.

  Every wrapper feature-tests the API instead of trusting the client flavor.
]]
local addonName, MJ = ...

local API = {}
MJ.API = API

API.ASSETS = "Interface\\AddOns\\" .. addonName .. "\\Assets\\"

function API.Asset(name)
  return API.ASSETS .. name
end

-- Solid color texture. SetColorTexture exists since 7.0 (and in every modern
-- Classic client); very old clients used SetTexture(r, g, b, a).
function API.SetColor(tex, r, g, b, a)
  if tex.SetColorTexture then
    tex:SetColorTexture(r, g, b, a or 1)
  else
    tex:SetTexture(r, g, b, a or 1)
  end
end

-- Vertical gradient. 10.0 changed SetGradient to take ColorMixin objects and
-- removed SetGradientAlpha; older clients only have SetGradientAlpha.
function API.SetVerticalGradient(tex, bottom, top)
  if tex.SetGradientAlpha then
    tex:SetGradientAlpha("VERTICAL", bottom[1], bottom[2], bottom[3], bottom[4] or 1,
      top[1], top[2], top[3], top[4] or 1)
  elseif tex.SetGradient and CreateColor then
    tex:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], bottom[4] or 1),
      CreateColor(top[1], top[2], top[3], top[4] or 1))
  end
end

-- Clip child frames to the frame bounds. Returns false if not available; the
-- renderer then also hides sprites that leave the field.
function API.EnableClipping(frame)
  if frame.SetClipsChildren then
    frame:SetClipsChildren(true)
    return true
  end
  return false
end

-- Cursor X inside a frame, in the frame's own (unscaled) coordinates.
-- GetCursorPosition() returns screen pixels; dividing by the frame's effective
-- scale converts them to the frame's coordinate space, which takes the UI
-- scale and any scale set on the window into account.
function API.GetCursorXIn(frame)
  local left = frame:GetLeft()
  if not left then
    return nil
  end
  local x = GetCursorPosition()
  local scale = frame:GetEffectiveScale()
  if not scale or scale == 0 then
    return nil
  end
  return x / scale - left
end

-- We store the window position ourselves; ask the client not to save it in
-- layout-local.txt too (not available everywhere).
function API.DontSavePosition(frame)
  if frame.SetDontSavePosition then
    frame:SetDontSavePosition(true)
  end
end

-- Lets Escape close the window.
function API.CloseOnEscape(frameName)
  if type(UISpecialFrames) == "table" then
    for _, name in ipairs(UISpecialFrames) do
      if name == frameName then
        return
      end
    end
    table.insert(UISpecialFrames, frameName)
  end
end

-- Light UI click; silently does nothing if the sound kit is missing.
function API.PlayClick()
  if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
    pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  end
end

-- Faction of the player's character: "Alliance" or "Horde". A character with
-- no faction yet (a Pandaren before choosing) or a client without
-- UnitFactionGroup gets "Alliance".
function API.PlayerFaction()
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  if faction == "Horde" then
    return "Horde"
  end
  return "Alliance"
end

function API.GetFontPath()
  return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

-- Unix timestamp for the record date.
function API.Now()
  return time and time() or 0
end

function API.FormatDate(ts)
  if not ts or ts == 0 or not date then
    return ""
  end
  return date("%Y-%m-%d", ts)
end
