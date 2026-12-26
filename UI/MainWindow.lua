--[[
  MurkyJourney - UI/MainWindow.lua

  The game window, drawn with the current skin (UI/Skins.lua):

    +---------------------- (title ribbon) -----------------------+
    | [Main menu] v0.0.0                   [Restart] [<<] [X]     |  title band
    | [Score][Height][Targets][Whelps][Best]  +------------------+ |  HUD slots
    | +------------------------------------+  | your record      | |
    | |                                    |  | Me|Guild|Friends | |
    | |        play field 580 x 628        |  | ranking rows     | |  sidebar (folds away)
    | |                                    |  |                  | |
    | +------------------------------------+  +------------------+ |
    | [ flight bar (UI/FlightBar.lua)  ][ETA]  (only while a flight  |
    |                                           opened the game)     |
    +--------------------------------------------------------------+

  The window is dragged from anywhere but the field, where a click jumps.
  Folding the sidebar narrows the window to the field. The window is a normal
  (non-protected) frame: it can be shown, hidden and moved in combat, and it
  never touches Blizzard's UI. Its position, scale and fold are stored in
  MurkyJourneyDB, not in the interface layout.
]]
local _, MJ = ...
local C = MJ.Config
local API = MJ.API
local Widgets = MJ.Widgets
local Skins = MJ.Skins
local L = MJ.L

local MainWindow = {}
MJ.MainWindow = MainWindow

local BORDER = Widgets.WIN_BORDER     -- 16
local PAD = 8                         -- from the border to the content
local BAND_H = 30                     -- title band
local HUD_H = 30
local HUD_GAP = 6
local SIDE_GAP = 10
MainWindow.SIDEBAR_W = 220

local LEFT = BORDER + PAD                               -- field x
local TOP = BORDER + BAND_H + 4                         -- HUD y
local FIELD_TOP = TOP + HUD_H + HUD_GAP
MainWindow.WINDOW_W_FOLDED = LEFT + C.FIELD_W + PAD + BORDER
MainWindow.WINDOW_W = MainWindow.WINDOW_W_FOLDED + SIDE_GAP + MainWindow.SIDEBAR_W
MainWindow.WINDOW_H = FIELD_TOP + C.FIELD_H + PAD + BORDER
local FLIGHT_GAP = 8
MainWindow.FLIGHT_H = MJ.FlightBar.HEIGHT + FLIGHT_GAP   -- the window grows by this during a flight
local FULL_TOP = BORDER + BAND_H                        -- the big menus start under the title band
local SIDE_H = MainWindow.WINDOW_H - TOP - PAD - BORDER

MainWindow.FRAME_NAME = "MurkyJourneyFrame"

-- game: controller (MurkyJourney.lua) with OnRestartClicked(), Hide(), SavePosition(),
-- ShowMainMenu(), ToggleSidebar().
function MainWindow.Create(game)
  local db = game.db
  local frame = CreateFrame("Frame", MainWindow.FRAME_NAME, UIParent)
  frame:SetSize(MainWindow.WINDOW_W, MainWindow.WINDOW_H)
  frame:SetFrameStrata("HIGH")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:Hide()
  API.DontSavePosition(frame)
  API.CloseOnEscape(MainWindow.FRAME_NAME)

  local chrome = Widgets.WindowFrame(frame, BAND_H)

  local function Draggable(f)
    f:EnableMouse(true)       -- (clicks on the window never reach the 3D world either)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function() frame:StartMoving() end)
    f:SetScript("OnDragStop", function()
      frame:StopMovingOrSizing()
      game:SavePosition()
    end)
  end
  Draggable(frame)            -- borders, HUD, sidebar and flight bar: they take no mouse of their own

  -- Title band
  local header = CreateFrame("Frame", nil, frame)
  header:SetPoint("TOPLEFT", BORDER - 4, -4)
  header:SetPoint("TOPRIGHT", -(BORDER - 4), -4)
  header:SetHeight(BORDER + BAND_H - 4)
  Draggable(header)

  local ribbon = Widgets.Ribbon(frame, L.TITLE, 260, 46, 19)
  ribbon:SetFrameLevel(header:GetFrameLevel() + 2)

  local close = Widgets.CloseButton(header, function() game:Hide() end)
  close:SetPoint("BOTTOMRIGHT", -6, 3)
  local fold = Widgets.IconButton(header, "skin_icon_fold", function() game:ToggleSidebar() end)
  fold:SetPoint("RIGHT", close, "LEFT", -5, 0)
  local restart = Widgets.Button(header, L.RESTART, 86, 24, function() game:OnRestartClicked() end, 12)
  restart:SetPoint("RIGHT", fold, "LEFT", -5, 0)
  local menu = Widgets.Button(header, L.MAIN_MENU, 116, 24, function() game:ShowMainMenu() end, 12)
  menu:SetPoint("BOTTOMLEFT", 6, 3)
  local version = Widgets.Text(header, 10, "muted")
  version:SetPoint("LEFT", menu, "RIGHT", 6, 0)
  version:SetText("v" .. (API.AddonVersion() or "?"))

  -- the ribbon straddles the top border; on Classic the title sits in the band
  Skins.Register(function(skin)
    ribbon:ClearAllPoints()
    if skin.ribbon then
      ribbon:SetPoint("CENTER", frame, "TOP", 0, -6)
    else
      ribbon:SetPoint("CENTER", frame, "TOP", 0, -(BORDER - 2 + BAND_H / 2))
    end
  end)

  -- HUD strip
  local hud = CreateFrame("Frame", nil, frame)
  hud:SetPoint("TOPLEFT", LEFT, -TOP)
  hud:SetSize(C.FIELD_W, HUD_H)

  -- Play field
  local field = CreateFrame("Frame", nil, frame)
  field:SetSize(C.FIELD_W, C.FIELD_H)
  field:SetPoint("TOPLEFT", LEFT, -FIELD_TOP)
  local clipped = API.EnableClipping(field)
  local fieldBorder = CreateFrame("Frame", nil, frame)
  fieldBorder:SetPoint("TOPLEFT", field, -3, 3)
  fieldBorder:SetPoint("BOTTOMRIGHT", field, 3, -3)
  fieldBorder:SetFrameLevel(field:GetFrameLevel() + 30)
  Widgets.Panel(fieldBorder, nil)

  -- Sidebar slot (UI/Sidebar.lua fills it)
  local side = CreateFrame("Frame", nil, frame)
  side:SetPoint("TOPLEFT", LEFT + C.FIELD_W + SIDE_GAP, -TOP)
  side:SetSize(MainWindow.SIDEBAR_W, SIDE_H)

  -- Big menus (Menu.FullOverlay): the whole window under the title band, above everything
  -- but the flight bar. Not a child of the field, which clips its children.
  local full = CreateFrame("Frame", nil, frame)
  full:SetPoint("TOPLEFT", BORDER, -FULL_TOP)
  full:SetHeight(MainWindow.WINDOW_H - FULL_TOP - BORDER)
  full:SetFrameLevel(field:GetFrameLevel() + 40)         -- (the field's border is at + 30)

  -- Flight bar slot (UI/FlightBar.lua fills it), under the field
  local flight = CreateFrame("Frame", nil, frame)
  flight:SetPoint("TOPLEFT", field, "BOTTOMLEFT", 0, -FLIGHT_GAP)
  flight:SetSize(C.FIELD_W, MJ.FlightBar.HEIGHT)
  flight:Hide()

  local window = {
    frame = frame,
    chrome = chrome,
    header = header,
    ribbon = ribbon,
    hud = hud,
    field = field,
    clipped = clipped,
    side = side,
    full = full,
    flight = flight,
    restartButton = restart,
    menuButton = menu,
    version = version,
    foldButton = fold,
    closeButton = close,
  }

  MainWindow.ApplyLayout(window, db)
  return window
end

-- Folds the sidebar away (narrow window) or shows it.
function MainWindow.SetFolded(window, folded)
  local width = folded and MainWindow.WINDOW_W_FOLDED or MainWindow.WINDOW_W
  window.folded = folded
  window.side:SetShown(not folded and not window.covered)
  window.frame:SetWidth(width)
  window.full:SetWidth(width - 2 * BORDER)
  window.foldButton.icon:SetTexCoord(folded and 0 or 1, folded and 1 or 0, 0, 1)   -- the way the window's edge goes: << folds it, >> brings it back
  window.foldButton.tooltip = folded and L.SIDEBAR_SHOW or L.SIDEBAR_HIDE
end

-- A big menu opens or closes: the sidebar, which is taller during a flight, hides under it.
function MainWindow.SetCovered(window, covered)
  window.covered = covered
  window.side:SetShown(not window.folded and not covered)
end

-- Shows the flight bar slot and makes the window (and the sidebar) taller, or the reverse.
function MainWindow.SetFlightBar(window, shown)
  local extra = shown and MainWindow.FLIGHT_H or 0
  window.flight:SetShown(shown)
  window.frame:SetHeight(MainWindow.WINDOW_H + extra)
  window.side:SetHeight(SIDE_H + extra)
end

-- Position, scale and fold from the SavedVariables.
function MainWindow.ApplyLayout(window, db)
  local frame = window.frame
  local w = db.window
  frame:SetScale(w.scale or 1)
  frame:ClearAllPoints()
  if w.point then
    frame:SetPoint(w.point, UIParent, w.relPoint or w.point, w.x or 0, w.y or 0)
  else
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  end
  MainWindow.SetFolded(window, w.folded and true or false)
end
