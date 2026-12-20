--[[
  MurkyJourney - UI/OptionsPanel.lua

  The addon's page in the game's own options (Options > AddOns > Murky's
  Journey). It lives in Blizzard's options window, so it uses the game's look
  (a standard check button) rather than the window skins. Our own frame,
  registered through API.AddOptionsPanel; no Blizzard frame is changed.

    Murky's Journey
    Version 0.4.0-beta · /murky opens the game
    Flights
    [x] Open the game when you take a flight
        (what it does)
]]
local _, MJ = ...
local API = MJ.API
local Widgets = MJ.Widgets
local L = MJ.L

local OptionsPanel = {}
MJ.OptionsPanel = OptionsPanel

-- game: controller with db and SetFlightAutoOpen(on).
function OptionsPanel.Create(game)
  local panel = CreateFrame("Frame")

  local title = Widgets.Font(panel, 20, "ARTWORK", 1, 0.82, 0)
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText(L.TITLE)
  local version = Widgets.Font(panel, 11, "ARTWORK", 0.65, 0.65, 0.65)
  version:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
  version:SetText(L.OPTIONS_VERSION:format(API.AddonVersion() or "?"))

  local head = Widgets.Font(panel, 14, "ARTWORK", 1, 0.82, 0)
  head:SetPoint("TOPLEFT", version, "BOTTOMLEFT", 0, -22)
  head:SetText(L.OPTIONS_FLIGHTS)

  local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
  check:SetSize(26, 26)
  check:SetPoint("TOPLEFT", head, "BOTTOMLEFT", -4, -8)
  check:SetScript("OnClick", function(b)
    game:SetFlightAutoOpen(b:GetChecked() and true or false)
  end)
  local label = Widgets.Font(panel, 13, "ARTWORK")
  label:SetPoint("LEFT", check, "RIGHT", 4, 1)
  label:SetText(L.OPTIONS_AUTO_OPEN)
  local tip = Widgets.Font(panel, 11, "ARTWORK", 0.65, 0.65, 0.65, "")
  tip:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -5)
  tip:SetWidth(480)
  tip:SetJustifyH("LEFT")
  tip:SetText(L.OPTIONS_AUTO_OPEN_TIP)

  panel:SetScript("OnShow", function()
    check:SetChecked(game.db.flight.autoOpen)
  end)
  OptionsPanel.check = check
  OptionsPanel.panel = panel
  return API.AddOptionsPanel(panel, L.TITLE)
end
