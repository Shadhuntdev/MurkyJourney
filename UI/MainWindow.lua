--[[
  MurkyJourney - UI/MainWindow.lua

  The game window (745 x 700):

    +------------------------------------------------+
    | [icon] MurkyJourney              [Restart] [X]   |  header (drag to move)
    | Score   Height   Targets   Whelps  Best          |  HUD
    | +--------------------------------------------+ |
    | |                                            | |
    | |              play field 725 x 628          | |  clipped area
    | |                                            | |
    | +--------------------------------------------+ |
    +------------------------------------------------+

  The window is a normal (non-protected) frame: it can be shown, hidden and
  moved in combat, and it never touches Blizzard's UI. Its position and scale
  are stored in MurkyJourneyDB, not in the interface layout.
]]
local _, MJ = ...
local C = MJ.Config
local API = MJ.API
local Widgets = MJ.Widgets
local L = MJ.L

local MainWindow = {}
MJ.MainWindow = MainWindow

local HEADER_H = 34
local HUD_H = 28
local PAD = 10
local WINDOW_W = C.FIELD_W + PAD * 2
local WINDOW_H = HEADER_H + HUD_H + C.FIELD_H + PAD

MainWindow.FRAME_NAME = "MurkyJourneyFrame"

-- game: controller (MurkyJourney.lua) with OnRestartClicked(), Hide(), SavePosition().
function MainWindow.Create(game)
  local db = game.db
  local frame = CreateFrame("Frame", MainWindow.FRAME_NAME, UIParent)
  frame:SetSize(WINDOW_W, WINDOW_H)
  frame:SetFrameStrata("HIGH")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)       -- clicks on the window never reach the 3D world
  frame:Hide()
  API.DontSavePosition(frame)
  API.CloseOnEscape(MainWindow.FRAME_NAME)

  -- Window chrome
  Widgets.AddBackground(frame, { 0.02, 0.04, 0.1, 0.97 }, { 0.05, 0.09, 0.2, 0.97 })
  Widgets.AddBorder(frame, 0.55, 0.78, 1.0, 0.9, 2)
  Widgets.AddBorder(frame, 0.2, 0.32, 0.5, 0.8, 1, "BORDER", 3)

  -- Header (drag handle)
  local header = CreateFrame("Frame", nil, frame)
  header:SetPoint("TOPLEFT", 2, -2)
  header:SetPoint("TOPRIGHT", -2, -2)
  header:SetHeight(HEADER_H - 2)
  header:EnableMouse(true)
  header:RegisterForDrag("LeftButton")
  header:SetScript("OnDragStart", function() frame:StartMoving() end)
  header:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    game:SavePosition()
  end)
  Widgets.AddBackground(header, { 0.06, 0.16, 0.28, 1 }, { 0.12, 0.28, 0.44, 1 })

  local icon = header:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(API.Asset("icon"))
  icon:SetSize(30, 30)
  icon:SetPoint("LEFT", 6, 0)

  local title = Widgets.Font(header, 18, "OVERLAY", 0.75, 0.95, 1)
  title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
  title:SetText(L.TITLE)

  local close = Widgets.CloseButton(header, function() game:Hide() end)
  close:SetPoint("RIGHT", -6, 0)

  local restart = Widgets.Button(header, L.RESTART, 86, 22, function() game:OnRestartClicked() end, 12)
  restart:SetPoint("RIGHT", close, "LEFT", -6, 0)

  -- HUD strip
  local hud = CreateFrame("Frame", nil, frame)
  hud:SetPoint("TOPLEFT", PAD, -HEADER_H)
  hud:SetPoint("TOPRIGHT", -PAD, -HEADER_H)
  hud:SetHeight(HUD_H)

  -- Play field
  local field = CreateFrame("Frame", nil, frame)
  field:SetSize(C.FIELD_W, C.FIELD_H)
  field:SetPoint("BOTTOM", 0, PAD)
  local clipped = API.EnableClipping(field)
  local fieldBorder = CreateFrame("Frame", nil, frame)
  fieldBorder:SetPoint("TOPLEFT", field, -1, 1)
  fieldBorder:SetPoint("BOTTOMRIGHT", field, 1, -1)
  fieldBorder:SetFrameLevel(field:GetFrameLevel() + 30)
  Widgets.AddBorder(fieldBorder, 0.35, 0.55, 0.8, 0.9, 1, "OVERLAY")

  local window = {
    frame = frame,
    header = header,
    hud = hud,
    field = field,
    clipped = clipped,
    restartButton = restart,
  }

  MainWindow.ApplyLayout(window, db)
  return window
end

-- Position and scale from the SavedVariables.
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
end
