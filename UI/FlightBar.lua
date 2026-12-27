--[[
  MurkyJourney - UI/FlightBar.lua

  The flight bar under the play field, only while a flight opened the game:

    [ Stormwind » Ironforge      (gryphon)       Arriving in 1:16 ] [Share ETA]

  The fill and the mount (gryphon for the Alliance, wind rider for the Horde)
  move with the flight's progress. A route flown for the first time has no
  known time yet: the bar follows where the player is along the route on the
  map (Flight.Along) and shows an approximate time left. Without a position
  (old clients, instances) it pulses and counts the time in flight. The button
  tells the party or raid the time left (MurkyJourney.lua, Game:ShareETA).

  Texts and the button are only refreshed when the shown second changes;
  nothing is created while flying.
]]
local _, MJ = ...
local API = MJ.API
local Widgets = MJ.Widgets
local Skins = MJ.Skins
local Flight = MJ.Flight
local L = MJ.L

local FlightBar = {}
FlightBar.__index = FlightBar
MJ.FlightBar = FlightBar

FlightBar.HEIGHT = 34
local BUTTON_W = 140
local GAP = 8
local INSET = 4
local MOUNT = 46
local READ_EVERY = 0.5    -- seconds between reads of the player's map position
local RATE_SAMPLES = 4    -- pace samples before the live pace gives the time left
local RATE_SAMPLES_PACED = 10  -- more when a learned pace already gives a steadier estimate
-- shortcut: the first position must lie this close to the route (map units, 0..1), else the
-- path's coordinates are taken as another space (old clients' taxi map); check in game.
local OFF_ROUTE = 0.1

-- parent: the window's flight slot (FIELD_W x HEIGHT); game: controller with ShareETA(left, about).
function FlightBar.Create(parent, game)
  local self = setmetatable({}, FlightBar)
  local w = parent:GetWidth() - BUTTON_W - GAP
  self.barW = w

  local bar = CreateFrame("Frame", nil, parent)
  bar:SetPoint("TOPLEFT")
  bar:SetSize(w, FlightBar.HEIGHT)
  Widgets.Panel(bar, "slot", { w = w, h = FlightBar.HEIGHT })
  self.bar = bar

  local fill = bar:CreateTexture(nil, "ARTWORK")
  fill:SetPoint("TOPLEFT", INSET, -INSET)
  fill:SetHeight(FlightBar.HEIGHT - 2 * INSET)
  self.fill = fill
  Skins.Register(function(skin)
    local c = skin.gold
    API.SetColor(fill, 1, 1, 1, 1)
    API.SetVerticalGradient(fill, { c[1] * 0.75, c[2] * 0.6, c[3] * 0.4, 1 }, { c[1], c[2], c[3], 1 })
  end)

  local mount = bar:CreateTexture(nil, "ARTWORK", nil, 2)
  mount:SetSize(MOUNT, MOUNT)
  self.mount = mount

  local route = Widgets.Text(bar, 12, "value")
  route:SetPoint("LEFT", 12, 0)
  route:SetJustifyH("LEFT")
  self.route = route
  local eta = Widgets.Text(bar, 12, "value")
  eta:SetPoint("RIGHT", -12, 0)
  eta:SetJustifyH("RIGHT")
  self.eta = eta

  local button = Widgets.Button(parent, L.ETA_BUTTON, BUTTON_W, FlightBar.HEIGHT, function() game:ShareETA(self.left, self.about) end, 13, "primary")
  button:SetPoint("TOPRIGHT")
  button.tooltip = L.ETA_TIP
  self.button = button
  return self
end

-- A new flight, or the same one with a new destination (landing at the next stop):
-- flight = { from, to, expected, early } (names and time may be nil); elapsed: seconds in flight.
function FlightBar:Start(flight, elapsed)
  self.flight = flight
  self.shown = nil
  self.mount:SetTexture(API.Asset(API.PlayerFaction() == "Horde" and "mount_windrider" or "mount_gryphon"))
  if flight.early then
    self.route:SetText(L.FLIGHT_ROUTE_EARLY:format(flight.from or "?", flight.to or L.FLIGHT_NEXT_STOP))
  elseif flight.to then
    self.route:SetText(L.FLIGHT_ROUTE:format(flight.from or "?", flight.to))
  else
    self.route:SetText(L.FLIGHT_IN_FLIGHT)
  end
  self:Update(elapsed or 0)
end

-- elapsed: seconds since takeoff. Every frame while the bar is shown.
function FlightBar:Update(elapsed)
  local f = self.flight
  local inner = self.barW - 2 * INSET
  local p, left = Flight.Progress(f.expected, elapsed)
  local estimate
  if not p and f.path then
    -- the client makes a new table per position read: twice a second, not every frame
    if not f.readAt or elapsed - f.readAt >= READ_EVERY or elapsed < f.readAt then
      f.readAt = elapsed
      local x, y = API.PlayerMapPos(f.map)
      if x and f.flipY then y = 1 - y end
      local along, off = Flight.Along(f.path, x, y)
      if along and not f.checked then
        -- the first position tells whether the path is in the player's map space:
        -- as is, upside down (taxi maps drawn from the bottom left), or not at all
        f.checked = true
        if off > OFF_ROUTE then
          local flipped, offFlipped = Flight.Along(f.path, x, 1 - y)
          if offFlipped <= OFF_ROUTE then
            f.flipY, along = true, flipped
          else
            f.path, along = nil, nil       -- learned pace or the pulsing bar instead
          end
        end
      end
      if along and along > (f.along or -1) then
        -- live pace: progress per second since the last advance
        if f.prevAt and elapsed > f.prevAt then
          local counted
          f.rate, counted = Flight.SmoothRate(f.rate, (along - f.prevAlong) / (elapsed - f.prevAt))
          if counted then f.rateN = (f.rateN or 0) + 1 end
        end
        f.prevAlong, f.prevAt = along, elapsed
        f.along = along             -- never goes back
      end
    end
    -- until a position is read, the pace learned on this map (if any) drives the fill
    local pp, pleft
    if f.paceTotal then
      pp, pleft = Flight.Progress(f.paceTotal, elapsed)
    end
    p = f.along or pp
    local need = f.paceTotal and RATE_SAMPLES_PACED or RATE_SAMPLES
    left = (f.rateN or 0) >= need and Flight.LeftByRate(f.along, f.rate, elapsed - f.prevAt)
      or pleft or Flight.EstimateLeft(f.along, elapsed)
    estimate = true
  end
  self.left, self.about = left, estimate   -- what the button shares
  local x
  if p then
    self.fill:SetAlpha(1)
    self.fill:SetWidth(math.max(1, inner * p))
    x = INSET + inner * p
  else
    -- no known time yet: a pulsing bar and the mount in the middle
    self.fill:SetAlpha(0.25 + 0.15 * math.sin(elapsed * 3))
    self.fill:SetWidth(inner)
    x = self.barW / 2
  end
  x = math.max(MOUNT / 2 - 6, math.min(self.barW - MOUNT / 2 + 6, x))
  self.mount:SetPoint("CENTER", self.bar, "LEFT", x, 1)

  local second = Flight.Seconds(left or elapsed)
  if second == self.shown then
    return
  end
  self.shown = second
  if not left then
    self.eta:SetText(L.FLIGHT_NEW:format(Flight.Clock(elapsed)))
  elseif second == 0 then
    self.eta:SetText(L.FLIGHT_LANDING)
  else
    self.eta:SetText((estimate and L.FLIGHT_ETA_ABOUT or L.FLIGHT_ETA):format(Flight.Clock(left)))
  end
  self.button:SetEnabled(left ~= nil and f.to ~= nil and second > 0 and API.GroupChannel() ~= nil)
end
