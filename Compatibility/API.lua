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

------------------------------------------------------------------ flights

-- The player is on a flight path (taxi).
function API.OnTaxi()
  return UnitOnTaxi and UnitOnTaxi("player") and true or false
end

-- "Thorium Point, Searing Gorge" -> "Thorium Point" (Retail adds the zone).
local function ShortNode(name)
  return type(name) == "string" and name:match("^%s*([^,]+)") or nil
end

local function NodePoint(slot)
  if not TaxiNodePosition then return nil end
  local x, y = TaxiNodePosition(slot)
  return x and y and { x, y } or nil
end

-- The flight map's map id and each node's position on that map, by slot, so the
-- player's position (API.PlayerMapPos) can be compared with the route. nil on
-- clients without C_TaxiMap, C_Map or GetTaxiMapID (the bar then can't estimate).
local function MapNodes()
  if not (GetTaxiMapID and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and C_Map and C_Map.GetPlayerMapPosition) then
    return nil
  end
  local map = GetTaxiMapID()
  local nodes = map and C_TaxiMap.GetAllTaxiNodes(map)
  if type(nodes) ~= "table" then
    return nil
  end
  local bySlot = {}
  for _, node in ipairs(nodes) do
    local pos = node.slotIndex and node.position
    if pos and pos.GetXY then
      local x, y = pos:GetXY()
      if x and y then bySlot[node.slotIndex] = { x, y } end
    end
  end
  return map, bySlot
end

-- The player's position on a map (0..1), or nil (no API, an instance, another continent).
function API.PlayerMapPos(map)
  if not (map and C_Map and C_Map.GetPlayerMapPosition) then
    return nil
  end
  local pos = C_Map.GetPlayerMapPosition(map, "player")
  if pos and pos.GetXY then
    return pos:GetXY()
  end
  return nil
end

-- Calls fn(route) when the player picks a flight on the flight map, with
-- route = { from, to, stops = { stop 1, ..., to }, points = { origin, stop 1, ..., to },
--           map, path = { origin, stop 1, ..., to } }
-- (node names and positions; points is nil without TaxiNodePosition; map and path,
-- the same places on a map the player's position can be read on, nil without MapNodes).
-- A post-hook (hooksecurefunc) only reads TakeTaxiNode's argument and the
-- open flight map after the client ran it: it changes nothing and taints nothing.
-- Returns false if the client lacks the API (the bar then shows no route).
function API.HookTakeTaxi(fn)
  if not (hooksecurefunc and TakeTaxiNode and TaxiNodeName) then
    return false
  end
  hooksecurefunc("TakeTaxiNode", function(slot)
    local fromSlot
    if NumTaxiNodes and TaxiNodeGetType then
      for i = 1, NumTaxiNodes() do
        if TaxiNodeGetType(i) == "CURRENT" then
          fromSlot = i
          break
        end
      end
    end
    local route = {
      from = fromSlot and ShortNode(TaxiNodeName(fromSlot)),
      to = ShortNode(TaxiNodeName(slot)),
      stops = {},
    }
    local points = fromSlot and { NodePoint(fromSlot) }
    local map, onMap = MapNodes()
    local path = fromSlot and onMap and { onMap[fromSlot] }
    -- the hops of the route: each one ends at a stop, the last at the destination
    local hops = (GetNumRoutes and TaxiGetNodeSlot) and GetNumRoutes(slot) or 0
    for i = 1, hops do
      local stop = TaxiGetNodeSlot(slot, i, false)
      route.stops[i] = ShortNode(TaxiNodeName(stop))
      if points then points[i + 1] = NodePoint(stop) end
      if path then path[i + 1] = onMap[stop] end
    end
    if hops == 0 then
      route.stops[1] = route.to
    end
    if points and #points == hops + 1 then
      route.points = points
    end
    if hops == 0 and path then
      path[2] = onMap[slot]
    end
    if path and #path == math.max(hops, 1) + 1 then
      route.map, route.path = map, path
    end
    fn(route)
  end)
  return true
end

-- Calls fn() when the player asks to land at the next stop (the leave-vehicle
-- button during a flight calls TaxiRequestEarlyLanding; no event tells us).
-- Same kind of read-only post-hook as above.
function API.HookEarlyLanding(fn)
  if not (hooksecurefunc and TaxiRequestEarlyLanding) then
    return false
  end
  hooksecurefunc("TaxiRequestEarlyLanding", function() fn() end)
  return true
end

-- Chat channel of the player's group: "INSTANCE_CHAT", "RAID", "PARTY" or nil.
-- Old clients have no IsInGroup: they count party and raid members instead.
function API.GroupChannel()
  if IsInGroup then
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
      and not IsInGroup(LE_PARTY_CATEGORY_HOME) then
      return "INSTANCE_CHAT"
    end
    if IsInRaid and IsInRaid() then
      return "RAID"
    end
    return IsInGroup() and "PARTY" or nil
  end
  if GetNumRaidMembers and GetNumRaidMembers() > 0 then
    return "RAID"
  end
  if GetNumPartyMembers and GetNumPartyMembers() > 0 then
    return "PARTY"
  end
  return nil
end

-- A chat message (11.x moved SendChatMessage to C_ChatInfo). Returns true if sent.
function API.SendChat(msg, channel)
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if not send then
    return false
  end
  return pcall(send, msg, channel) and true or false
end

------------------------------------------------------------------ options

-- Adds a panel to the game's options, under AddOns: the Settings API (Retail
-- 10.0+ and modern Classic clients) or InterfaceOptions_AddCategory (older ones).
function API.AddOptionsPanel(panel, name)
  panel.name = name
  if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, name))
    return true
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
    return true
  end
  return false
end

-- The addon's version from the TOC.
function API.AddonVersion()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  return get and get(addonName, "Version") or nil
end
