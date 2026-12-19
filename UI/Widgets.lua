--[[
  MurkyJourney - UI/Widgets.lua

  Small widget kit with the addon's own look (no Blizzard templates), so the
  window looks the same on every client: fonts, borders, panels and buttons.
]]
local _, MJ = ...
local API = MJ.API

local W = {}
MJ.Widgets = W

W.COLORS = {
  ice = { 0.62, 0.84, 1.0 },
  gold = { 1.0, 0.82, 0.25 },
  teal = { 0.31, 0.82, 0.77 },
  orange = { 1.0, 0.6, 0.2 },
  muted = { 0.62, 0.7, 0.85 },
}

-- FontString with the standard game font at a custom size.
function W.Font(parent, size, layer, r, g, b, flags)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFont(API.GetFontPath(), size, flags or "OUTLINE")
  fs:SetTextColor(r or 1, g or 1, b or 1)
  fs:SetShadowOffset(1, -1)
  fs:SetShadowColor(0, 0, 0, 0.7)
  return fs
end

-- 1-pixel style border made of four textures.
function W.AddBorder(frame, r, g, b, a, size, layer, inset)
  size = size or 1
  inset = inset or 0
  layer = layer or "BORDER"
  local edges = {}
  local function edge()
    local t = frame:CreateTexture(nil, layer)
    API.SetColor(t, r, g, b, a)
    edges[#edges + 1] = t
    return t
  end
  local top = edge()
  top:SetPoint("TOPLEFT", inset, -inset)
  top:SetPoint("TOPRIGHT", -inset, -inset)
  top:SetHeight(size)
  local bottom = edge()
  bottom:SetPoint("BOTTOMLEFT", inset, inset)
  bottom:SetPoint("BOTTOMRIGHT", -inset, inset)
  bottom:SetHeight(size)
  local left = edge()
  left:SetPoint("TOPLEFT", inset, -inset)
  left:SetPoint("BOTTOMLEFT", inset, inset)
  left:SetWidth(size)
  local right = edge()
  right:SetPoint("TOPRIGHT", -inset, -inset)
  right:SetPoint("BOTTOMRIGHT", -inset, inset)
  right:SetWidth(size)
  return edges
end

-- Flat background with an optional vertical gradient.
function W.AddBackground(frame, bottom, top, layer)
  local t = frame:CreateTexture(nil, layer or "BACKGROUND")
  t:SetAllPoints()
  API.SetColor(t, 1, 1, 1, 1)
  if top then
    API.SetVerticalGradient(t, bottom, top)
  else
    API.SetColor(t, bottom[1], bottom[2], bottom[3], bottom[4] or 1)
  end
  return t
end

-- Rounded-looking ice button: gradient body, light border, hover/pressed states.
function W.Button(parent, text, width, height, onClick, fontSize)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width, height)
  local disabled = false

  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  API.SetColor(bg, 1, 1, 1, 1)
  local shine = b:CreateTexture(nil, "ARTWORK")
  shine:SetPoint("TOPLEFT", 1, -1)
  shine:SetPoint("TOPRIGHT", -1, -1)
  shine:SetHeight(height * 0.45)
  API.SetColor(shine, 1, 1, 1, 0.07)
  W.AddBorder(b, 0.62, 0.84, 1.0, 0.85, 1)

  local label = W.Font(b, fontSize or 14)
  label:SetPoint("CENTER", 0, 0)
  label:SetText(text)
  b.label = label

  local function paint(state)
    if state == "hover" then
      API.SetVerticalGradient(bg, { 0.12, 0.38, 0.5, 1 }, { 0.22, 0.56, 0.7, 1 })
      label:SetTextColor(1, 1, 1)
    elseif state == "down" then
      API.SetVerticalGradient(bg, { 0.05, 0.18, 0.28, 1 }, { 0.08, 0.26, 0.38, 1 })
    else
      API.SetVerticalGradient(bg, { 0.07, 0.22, 0.34, 1 }, { 0.14, 0.4, 0.54, 1 })
      label:SetTextColor(0.9, 0.97, 1)
    end
  end
  paint("normal")

  b:SetScript("OnEnter", function()
    if not disabled then paint("hover") end
  end)
  b:SetScript("OnLeave", function()
    paint("normal")
    label:SetPoint("CENTER", 0, 0)
  end)
  b:SetScript("OnMouseDown", function()
    if disabled then return end
    paint("down")
    label:SetPoint("CENTER", 1, -1)
  end)
  b:SetScript("OnMouseUp", function()
    paint(b:IsMouseOver() and "hover" or "normal")
    label:SetPoint("CENTER", 0, 0)
  end)
  b:SetScript("OnClick", function()
    if disabled then return end
    API.PlayClick()
    onClick()
  end)

  function b:SetLabel(t)
    label:SetText(t)
  end

  -- A disabled button is dimmed and ignores clicks (a plain flag: works the
  -- same on every client).
  function b:SetEnabled(enabled)
    disabled = not enabled
    b:SetAlpha(enabled and 1 or 0.4)
    paint("normal")
  end

  return b
end

-- Small square close button with an "X".
function W.CloseButton(parent, onClick)
  local b = W.Button(parent, "", 22, 22, onClick)
  local x = W.Font(b, 15)
  x:SetPoint("CENTER", 0, 0)
  x:SetText("X")
  return b
end
