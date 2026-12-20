--[[
  MurkyJourney - UI/MinimapButton.lua

  A round button (the logo) on the edge of the minimap that opens and closes
  the game. Click: open or close. Drag: move it around the minimap edge; the
  angle is kept in db.minimap.angle. db.minimap.hide hides it (Options,
  /murkyjourney minimap). It is a child of Minimap but never changes it.
]]
local _, MJ = ...
local API = MJ.API
local L = MJ.L

local MinimapButton = {}
MJ.MinimapButton = MinimapButton

local SIZE = 31
local atan2 = math.atan2 or math.atan
local button

local function Place(angle)
  local r = Minimap:GetWidth() / 2 + 5
  local a = math.rad(angle)
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

-- Angle of the cursor around the minimap's center, in degrees.
local function CursorAngle()
  local mx, my = Minimap:GetCenter()
  local scale = Minimap:GetEffectiveScale()
  local cx, cy = GetCursorPosition()
  return math.deg(atan2(cy / scale - my, cx / scale - mx))
end

function MinimapButton.Create(db, game)
  if button or not Minimap then
    return
  end
  local opts = db.minimap
  button = CreateFrame("Button", "MurkyJourneyMinimapButton", Minimap)
  button:SetSize(SIZE, SIZE)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(Minimap:GetFrameLevel() + 8)

  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  icon:SetTexture(API.Asset("logo_icon"))
  local glow = button:CreateTexture(nil, "OVERLAY")
  glow:SetAllPoints()
  glow:SetTexture(API.Asset("glow"))
  glow:SetBlendMode("ADD")
  glow:Hide()

  button:RegisterForClicks("LeftButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetScript("OnClick", function() game:Toggle() end)
  button:SetScript("OnEnter", function(self)
    glow:Show()
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:SetText("MurkyJourney")
      GameTooltip:AddLine(L.MINIMAP_TIP, 1, 1, 1)
      GameTooltip:Show()
    end
  end)
  button:SetScript("OnLeave", function()
    glow:Hide()
    if GameTooltip then GameTooltip:Hide() end
  end)
  -- follows the cursor only while dragged (never during a game: the window is in front)
  button:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      opts.angle = CursorAngle()
      Place(opts.angle)
    end)
  end)
  button:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
  end)

  Place(opts.angle)
  button:SetShown(not opts.hide)
end

function MinimapButton.SetShown(on)
  if button then
    button:SetShown(on)
  end
end
