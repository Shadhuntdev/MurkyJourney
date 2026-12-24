--[[
  MurkyJourney - UI/Widgets.lua

  The addon's own widget kit (no Blizzard templates), drawn with the current
  skin (UI/Skins.lua): fonts, the window frame, panels, buttons, tabs, the
  title ribbon and the ranking badges. Every widget registers with
  Skins.Register, so a skin change only re-colors and re-textures what exists.

  Frame pieces ("nine parts"): a corner and an edge texture per skin; the
  other three corners and edges are the same art turned with SetTexCoord.
]]
local _, MJ = ...
local API = MJ.API
local Skins = MJ.Skins

local W = {}
MJ.Widgets = W

W.COLORS = {
  ice = { 0.62, 0.84, 1.0 },
  gold = { 1.0, 0.82, 0.25 },
  teal = { 0.31, 0.82, 0.77 },
  orange = { 1.0, 0.6, 0.2 },
  muted = { 0.62, 0.7, 0.85 },
}

local WIN_CORNER = 32       -- window corner, on screen
local PAN_CORNER = 16       -- panel corner, on screen
local ROCK = 128            -- the rock tile, on screen
W.WIN_BORDER = 16           -- how thick the window border is
W.PAN_BORDER = 4            -- how thick a panel border is

-- FontString with the standard game font at a custom size.
function W.Font(parent, size, layer, r, g, b, flags)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFont(API.GetFontPath(), size, flags or "OUTLINE")
  fs:SetTextColor(r or 1, g or 1, b or 1)
  fs:SetShadowOffset(1, -1)
  fs:SetShadowColor(0, 0, 0, 0.7)
  return fs
end

-- A FontString whose color is a skin role (title, text, muted, gold, value,
-- sheetText, sheetMuted, plaqueText, plaqueMuted, btnText...). Text on a light
-- sheet or plaque has no outline.
local LIGHT_ROLES = { sheetText = "sheetLight", sheetMuted = "sheetLight", plaqueText = "rounded", plaqueMuted = "rounded", tabOnText = "rounded" }
local roles = setmetatable({}, { __mode = "k" })   -- FontString -> its role
local stylers = setmetatable({}, { __mode = "k" }) -- FontString -> its restyle function

function W.Text(parent, size, role, layer, flags)
  local fs = W.Font(parent, size, layer)
  roles[fs] = role
  local function style(skin)
    local r = roles[fs]
    local light = LIGHT_ROLES[r] and skin[LIGHT_ROLES[r]]
    fs:SetFont(API.GetFontPath(), size, light and "" or (flags or "OUTLINE"))
    fs:SetShadowColor(0, 0, 0, light and 0 or 0.7)
    if r then                       -- (a nil role: the caller keeps its own color)
      local c = skin[r] or skin.text
      fs:SetTextColor(c[1], c[2], c[3])
    end
  end
  stylers[fs] = style
  Skins.Register(style)
  return fs
end

-- Gives a skinned FontString another role (nil: the caller sets its color) and restyles it now
-- (outline too: dark text on a light tab or sheet must lose its black outline).
function W.SetRole(fs, role)
  roles[fs] = role
  if role then stylers[fs](Skins.Current()) end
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

----------------------------------------------------------------- frame pieces

-- texcoords that turn the top-left corner / top edge art into each piece
local CORNER_COORDS = {
  TL = { 0, 1, 0, 1 }, TR = { 1, 0, 0, 1 }, BL = { 0, 1, 1, 0 }, BR = { 1, 0, 1, 0 },
}
local EDGE_COORDS = {
  T = { 0, 1, 0, 1 },
  B = { 0, 1, 1, 0 },
  L = { 0, 0, 1, 0, 0, 1, 1, 1 },   -- turned a quarter: the art's outer side on the left
  R = { 0, 1, 1, 1, 0, 0, 1, 0 },
}

local function Coords(tex, c)
  if #c == 8 then
    tex:SetTexCoord(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8])
  else
    tex:SetTexCoord(c[1], c[2], c[3], c[4])
  end
end

-- The eight border pieces round `frame`. kind: "win" or "pan". openBottom: no
-- bottom corners and edge (a tab joined to what is under it).
local function NewNine(frame, size, layer, openBottom)
  local n = {}
  for _, k in ipairs({ "TL", "TR", "BL", "BR", "T", "B", "L", "R" }) do
    n[k] = frame:CreateTexture(nil, layer or "BORDER")
  end
  n.TL:SetPoint("TOPLEFT"); n.TL:SetSize(size, size)
  n.TR:SetPoint("TOPRIGHT"); n.TR:SetSize(size, size)
  n.BL:SetPoint("BOTTOMLEFT"); n.BL:SetSize(size, size)
  n.BR:SetPoint("BOTTOMRIGHT"); n.BR:SetSize(size, size)
  n.T:SetPoint("TOPLEFT", size, 0); n.T:SetPoint("TOPRIGHT", -size, 0); n.T:SetHeight(size)
  n.B:SetPoint("BOTTOMLEFT", size, 0); n.B:SetPoint("BOTTOMRIGHT", -size, 0); n.B:SetHeight(size)
  n.L:SetPoint("TOPLEFT", 0, -size); n.L:SetWidth(size)
  n.R:SetPoint("TOPRIGHT", 0, -size); n.R:SetWidth(size)
  if openBottom then
    n.L:SetPoint("BOTTOMLEFT", 0, 0)
    n.R:SetPoint("BOTTOMRIGHT", 0, 0)
    n.BL:Hide(); n.BR:Hide(); n.B:Hide()
  else
    n.L:SetPoint("BOTTOMLEFT", 0, size)
    n.R:SetPoint("BOTTOMRIGHT", 0, size)
  end
  for k, c in pairs(CORNER_COORDS) do Coords(n[k], c) end
  for k, c in pairs(EDGE_COORDS) do Coords(n[k], c) end
  return n
end

local function SkinNine(n, kind, skin)
  local corner, edge = Skins.Tex(kind .. "_corner", skin), Skins.Tex(kind .. "_edge", skin)
  for _, k in ipairs({ "TL", "TR", "BL", "BR" }) do n[k]:SetTexture(corner) end
  for _, k in ipairs({ "T", "B", "L", "R" }) do n[k]:SetTexture(edge) end
  -- (SetTexture keeps the texcoords set once in NewNine)
end

-- A fill texture: a flat color, or the rock tile repeated over `w` x `h`.
local function PaintFill(tex, color, skin, rockW, rockH)
  if skin.rock and rockW then
    tex:SetTexture(API.Asset("skin_rock"), "REPEAT", "REPEAT")
    tex:SetTexCoord(0, rockW / ROCK, 0, rockH / ROCK)
    local t = skin.rockTint
    tex:SetVertexColor(t[1] * color[1] / 0.1, t[2] * color[2] / 0.1, t[3] * color[3] / 0.09, color[4] or 1)
  else
    tex:SetVertexColor(1, 1, 1, 1)
    API.SetColor(tex, color[1], color[2], color[3], color[4] or 1)
  end
end

-- A panel: a skinned border with a fill. role: the skin's fill color key
-- (side, card, plaque, sheet, slot, tabOff...), or nil for a border only.
-- opts: { openBottom = true, w = , h = (size for the rock tile) }
-- Returns the panel object: :SetRole(role) changes the fill.
function W.Panel(frame, role, opts)
  opts = opts or {}
  local p = { frame = frame, role = role }
  p.nine = NewNine(frame, PAN_CORNER, "BORDER", opts.openBottom)
  if role then
    -- fill: a middle band, two side strips and four round corners (the corner mask)
    local c = PAN_CORNER
    local mid = frame:CreateTexture(nil, "BACKGROUND")
    mid:SetPoint("TOPLEFT", c, -1)
    mid:SetPoint("BOTTOMRIGHT", -c, opts.openBottom and 0 or 1)
    local left = frame:CreateTexture(nil, "BACKGROUND")
    left:SetPoint("TOPLEFT", 1, -c)
    left:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", c, opts.openBottom and 0 or c)
    local right = frame:CreateTexture(nil, "BACKGROUND")
    right:SetPoint("TOPRIGHT", -1, -c)
    right:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", -c, opts.openBottom and 0 or c)
    p.fills = { mid, left, right }
    p.masks = {}
    for k, coords in pairs(CORNER_COORDS) do
      if not (opts.openBottom and (k == "BL" or k == "BR")) then
        local m = frame:CreateTexture(nil, "BACKGROUND")
        m:SetSize(c, c)
        m:SetPoint(k == "TL" and "TOPLEFT" or k == "TR" and "TOPRIGHT" or k == "BL" and "BOTTOMLEFT" or "BOTTOMRIGHT")
        m.coords = coords
        p.masks[#p.masks + 1] = m
      end
    end
    if opts.openBottom then
      -- the bottom corners' room is filled square: the tab runs on into the sheet
      for _, a in ipairs({ "LEFT", "RIGHT" }) do
        local sq = frame:CreateTexture(nil, "BACKGROUND")
        sq:SetSize(c, c)
        sq:SetPoint("BOTTOM" .. a)
        p.fills[#p.fills + 1] = sq
      end
    end
  end
  local w, h = opts.w or 256, opts.h or 128
  function p:Restyle(skin)
    SkinNine(self.nine, "pan", skin)
    if not self.fills then return end
    local color = skin[self.role] or { 0, 0, 0, 0 }
    for _, t in ipairs(self.fills) do
      PaintFill(t, color, skin, w, h)
    end
    for _, m in ipairs(self.masks) do
      if skin.rounded then
        m:SetTexture(API.Asset("skin_pan_mask"))
        Coords(m, m.coords)
        m:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
      else
        PaintFill(m, color, skin, PAN_CORNER, PAN_CORNER)
      end
    end
  end
  function p:SetRole(r)
    self.role = r
    self:Restyle(Skins.Current())
  end
  Skins.Register(function(skin) p:Restyle(skin) end)
  return p
end

-- The window frame: the thick border, the ground inside it and (Classic) the title band.
-- bandHeight: height of the title band under the top border.
function W.WindowFrame(frame, bandHeight)
  local wf = { frame = frame }
  wf.nine = NewNine(frame, WIN_CORNER, "BORDER")
  local ground = frame:CreateTexture(nil, "BACKGROUND")
  ground:SetPoint("TOPLEFT", 10, -10)
  ground:SetPoint("BOTTOMRIGHT", -10, 10)
  wf.ground = ground
  local band = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
  band:SetPoint("TOPLEFT", W.WIN_BORDER - 2, -(W.WIN_BORDER - 2))
  band:SetPoint("TOPRIGHT", -(W.WIN_BORDER - 2), -(W.WIN_BORDER - 2))
  band:SetHeight(bandHeight)
  wf.band = band
  local bandLine = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
  bandLine:SetPoint("TOPLEFT", band, "BOTTOMLEFT")
  bandLine:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT")
  bandLine:SetHeight(1)
  wf.bandLine = bandLine
  Skins.Register(function(skin)
    SkinNine(wf.nine, "win", skin)
    PaintFill(ground, skin.ground, skin, 1024, 768)
    if skin.band then
      API.SetColor(band, skin.band[1], skin.band[2], skin.band[3], skin.band[4])
      API.SetColor(bandLine, 0.29, 0.27, 0.25, 1)
      band:Show(); bandLine:Show()
    else
      band:Hide(); bandLine:Hide()
    end
  end)
  return wf
end

-------------------------------------------------------------------- buttons

-- Pill button with the skin's art: a cap at each end and a middle strip.
-- variant: "primary" (btn1) or "secondary" (btn2). icon: a texture (Assets/) in place of the text.
function W.Button(parent, text, width, height, onClick, fontSize, variant, icon)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width, height)
  local disabled, lit = false, false
  variant = variant or "secondary"

  local capW = math.floor(height / 2 + 0.5)
  local left = b:CreateTexture(nil, "BACKGROUND")
  left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(capW)
  local right = b:CreateTexture(nil, "BACKGROUND")
  right:SetPoint("TOPRIGHT"); right:SetPoint("BOTTOMRIGHT"); right:SetWidth(capW)
  right:SetTexCoord(1, 0, 0, 1)
  local mid = b:CreateTexture(nil, "BACKGROUND")
  mid:SetPoint("TOPLEFT", capW, 0); mid:SetPoint("BOTTOMRIGHT", -capW, 0)

  local label
  if icon then
    label = b:CreateTexture(nil, "OVERLAY")
    label:SetSize(height * 0.75, height * 0.75)
    label:SetTexture(API.Asset(icon))
    Skins.Register(function(skin)
      label:SetVertexColor(skin.btnText[1], skin.btnText[2], skin.btnText[3])
    end)
    b.icon = label
  else
    label = W.Text(b, fontSize or 14, "btnText")
    label:SetText(text)
    b.label = label
  end
  label:SetPoint("CENTER", 0, 0)

  local function paint()
    local which = (variant == "primary" and "btn1" or "btn2") .. (lit and not disabled and "h" or "")
    left:SetTexture(Skins.Tex(which .. "_cap"))
    right:SetTexture(Skins.Tex(which .. "_cap"))
    mid:SetTexture(Skins.Tex(which .. "_mid"))
  end
  Skins.Register(paint)

  b:SetScript("OnEnter", function()
    if not disabled then lit = true; paint() end
    if b.tooltip and GameTooltip then
      GameTooltip:SetOwner(b, "ANCHOR_TOP")
      GameTooltip:SetText(b.tooltip, 1, 1, 1, 1, true)
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function()
    lit = false
    paint()
    label:SetPoint("CENTER", 0, 0)
    if b.tooltip and GameTooltip then GameTooltip:Hide() end
  end)
  b:SetScript("OnMouseDown", function()
    if disabled then return end
    label:SetPoint("CENTER", 1, -1)
  end)
  b:SetScript("OnMouseUp", function()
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

  function b:SetVariant(v)
    variant = v
    paint()
  end

  -- A disabled button is dimmed and ignores clicks (a plain flag: works the
  -- same on every client).
  function b:SetEnabled(enabled)
    disabled = not enabled
    b:SetAlpha(enabled and 1 or 0.4)
    lit = false
    paint()
  end

  return b
end

-- Small round (or square, on the metal skins) button with a drawn icon: a font's glyph
-- is small and never quite centered.
function W.IconButton(parent, icon, onClick, variant)
  return W.Button(parent, nil, 24, 24, onClick, nil, variant, icon)
end

-- Small close button with an "X".
function W.CloseButton(parent, onClick)
  return W.IconButton(parent, "skin_icon_close", onClick, "primary")
end

-- A tab: a panel with round top corners, joined to what is under it; the
-- selected one takes the skin's tabOn colors. :SetSelected(on).
function W.Tab(parent, text, width, height, onClick, fontSize)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width, height)
  local panel = W.Panel(b, "tabOff", { openBottom = true, w = width, h = height })
  local label = W.Text(b, fontSize or 13, "tabOffText")
  label:SetPoint("CENTER", 0, -1)
  label:SetText(text)
  b.label = label
  b.panel = panel
  local selected = false
  function b:SetSelected(on)
    selected = on and true or false
    panel:SetRole(selected and "tabOn" or "tabOff")
    W.SetRole(label, selected and "tabOnText" or "tabOffText")
  end
  function b:IsSelected() return selected end
  function b:SetLabel(t) label:SetText(t) end
  b:SetScript("OnClick", function()
    API.PlayClick()
    onClick()
  end)
  b:SetScript("OnEnter", function() label:SetPoint("CENTER", 0, 0) end)
  b:SetScript("OnLeave", function() label:SetPoint("CENTER", 0, -1) end)
  return b
end

----------------------------------------------------------------- ribbon / badge

-- The title ribbon (logo skins) or, on Classic, gold text over a bronze line.
function W.Ribbon(parent, text, width, height, fontSize)
  local r = CreateFrame("Frame", nil, parent)
  r:SetSize(width, height)
  local tex = r:CreateTexture(nil, "ARTWORK")
  tex:SetAllPoints()
  local line = r:CreateTexture(nil, "ARTWORK")
  line:SetPoint("BOTTOMLEFT", 20, 2)
  line:SetPoint("BOTTOMRIGHT", -20, 2)
  line:SetHeight(1)
  API.SetColor(line, 0.54, 0.43, 0.23, 1)
  local label = W.Text(r, fontSize or 18, "title", "OVERLAY", "THICKOUTLINE")
  label:SetPoint("CENTER", 0, height * 0.06)
  label:SetText(text)
  r.label = label
  Skins.Register(function(skin)
    if skin.ribbon then
      tex:SetTexture(Skins.Tex("ribbon", skin))
      tex:Show()
      line:Hide()
    else
      tex:Hide()
      line:Show()
    end
  end)
  function r:SetText(t) label:SetText(t) end
  return r
end

-- A ranking badge: a disc in gold, silver, bronze or the skin's neutral color, with the rank on it.
local MEDALS = { { 1, 0.82, 0.25 }, { 0.81, 0.85, 0.9 }, { 0.82, 0.54, 0.29 } }
function W.Badge(parent, size)
  local disc = parent:CreateTexture(nil, "ARTWORK")
  disc:SetSize(size, size)
  disc:SetTexture(API.Asset("skin_badge"))
  local num = W.Font(parent, math.max(8, math.floor(size * 0.55)), "OVERLAY", 0.07, 0.13, 0.24, "")
  num:SetPoint("CENTER", disc, "CENTER", 0, 0)
  num:SetShadowColor(0, 0, 0, 0)
  local badge = { disc = disc, num = num }
  function badge:Set(rank)
    if not rank then
      disc:Hide(); num:Hide()
      return
    end
    local c = MEDALS[rank] or { 0.5, 0.5, 0.52 }
    disc:SetVertexColor(c[1], c[2], c[3])
    num:SetText(rank)
    disc:Show(); num:Show()
  end
  function badge:SetPoint(...) disc:SetPoint(...) end
  return badge
end
