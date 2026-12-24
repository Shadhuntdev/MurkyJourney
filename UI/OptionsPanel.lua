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
    Sound
    [x] Sound effects
        (what it does)
    Testing                          (not in a release: MJ.TESTING)
    [ ] Test mode
        (what it does)
]]
local _, MJ = ...
local API = MJ.API
local Widgets = MJ.Widgets
local L = MJ.L

local OptionsPanel = {}
MJ.OptionsPanel = OptionsPanel

-- game: controller with db and SetFlightAutoOpen(on), SetSound(on), SetTestMode(on).
function OptionsPanel.Create(game)
  local panel = CreateFrame("Frame")

  local title = Widgets.Font(panel, 20, "ARTWORK", 1, 0.82, 0)
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText(L.TITLE)
  local version = Widgets.Font(panel, 11, "ARTWORK", 0.65, 0.65, 0.65)
  version:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
  version:SetText(L.OPTIONS_VERSION:format(API.AddonVersion() or "?"))

  -- a heading, a check button and what it does, under `above` (dx: from its left edge)
  local function option(above, dx, heading, text, help, onClick)
    local head = Widgets.Font(panel, 14, "ARTWORK", 1, 0.82, 0)
    head:SetPoint("TOPLEFT", above, "BOTTOMLEFT", dx, -22)
    head:SetText(heading)
    local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    check:SetSize(26, 26)
    check:SetPoint("TOPLEFT", head, "BOTTOMLEFT", -4, -8)
    check:SetScript("OnClick", function(b) onClick(b:GetChecked() and true or false) end)
    local label = Widgets.Font(panel, 13, "ARTWORK")
    label:SetPoint("LEFT", check, "RIGHT", 4, 1)
    label:SetText(text)
    local tip = Widgets.Font(panel, 11, "ARTWORK", 0.65, 0.65, 0.65, "")
    tip:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -5)
    tip:SetWidth(480)
    tip:SetJustifyH("LEFT")
    tip:SetText(help)
    return check, tip
  end
  local check, tip = option(version, 0, L.OPTIONS_FLIGHTS, L.OPTIONS_AUTO_OPEN, L.OPTIONS_AUTO_OPEN_TIP,
    function(on) game:SetFlightAutoOpen(on) end)
  -- (-26: the tip starts after the check button)
  local soundCheck, soundTip = option(tip, -26, L.OPTIONS_SOUND, L.OPTIONS_EFFECTS, L.OPTIONS_EFFECTS_TIP,
    function(on) game:SetSound(on) end)
  local testCheck = MJ.TESTING and option(soundTip, -26, L.OPTIONS_TESTING, L.TEST_MODE, L.TEST_MODE_TIP,
    function(on) game:SetTestMode(on) end)

  panel:SetScript("OnShow", function()
    check:SetChecked(game.db.flight.autoOpen)
    soundCheck:SetChecked(game.db.sound)
    if testCheck then testCheck:SetChecked(game.db.testMode) end
  end)
  OptionsPanel.check = check
  OptionsPanel.soundCheck = soundCheck
  OptionsPanel.testCheck = testCheck
  OptionsPanel.panel = panel
  return API.AddOptionsPanel(panel, L.TITLE)
end
