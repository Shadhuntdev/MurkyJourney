--[[
  MurkyJourney - UI/NewsScreen.lua

  "What's new": the last versions' news (News.lua), as big as the window. It opens by itself
  after an update (Game:AnnounceNews) until its check button is ticked, and from Options or
  /murky changelog.
]]
local _, MJ = ...
local Widgets = MJ.Widgets
local L = MJ.L

local News = {}
News.__index = News
MJ.NewsScreen = News

local VERSIONS = 3
local SHEET_IN, SHEET_TOP, SHEET_BOTTOM = 10, 32, 94     -- the sheet inside the card
local PAD = 16                                           -- the text inside the sheet
local INDENT = 16
local WHEEL = 40                                         -- px per wheel step

-- Whether there is something to tell about a version.
function News.Has(version)
  for i = 1, math.min(VERSIONS, #MJ.News) do
    if MJ.News[i].version == version then return true end
  end
  return false
end

function News.Create(game)
  local self = setmetatable({}, News)
  self.game = game
  local f = MJ.Menu.FullOverlay(game.window)
  self.frame = f
  local card = MJ.Menu.Card(f, L.NEWS)

  local sheet = CreateFrame("Frame", nil, card)
  sheet:SetPoint("TOPLEFT", SHEET_IN, -SHEET_TOP)
  sheet:SetPoint("BOTTOMRIGHT", -SHEET_IN, SHEET_BOTTOM)
  Widgets.Panel(sheet, "sheet", { w = 576, h = 528 })
  local scroll = CreateFrame("ScrollFrame", nil, sheet)
  scroll:SetPoint("TOPLEFT", PAD, -PAD)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(_, delta) self:Scroll(self.offset - delta * WHEEL) end)
  self.scroll = scroll
  local content = CreateFrame("Frame", nil, scroll)
  scroll:SetScrollChild(content)
  self.content = content
  local more = Widgets.Text(card, 11, "muted")
  more:SetPoint("BOTTOMRIGHT", -SHEET_IN - 6, SHEET_BOTTOM - 22)
  more:SetText(L.NEWS_MORE)
  self.more = more

  -- the texts, from the top down: { font string, indent, room above, its dash }
  self.texts = {}
  local function add(size, role, text, indent, above, dash)
    local fs = Widgets.Text(content, size, role)
    fs:SetJustifyH("LEFT")
    fs:SetSpacing(3)
    fs:SetText(text)
    self.texts[#self.texts + 1] = { fs, indent, above, dash }
  end
  local locale = GetLocale and GetLocale()
  local lang = (locale == "esES" or locale == "esMX") and "es" or "en"
  for i = 1, math.min(VERSIONS, #MJ.News) do
    local entry = MJ.News[i]
    add(i == 1 and 18 or 15, "sheetText", L.NEWS_VERSION:format(entry.version) .. (entry.date and "   " .. entry.date or ""), 0, i == 1 and 0 or 20)
    for _, line in ipairs(entry[lang]) do
      local dash = Widgets.Text(content, 13, "sheetMuted")
      dash:SetText("-")
      add(13, "sheetText", line, INDENT, 8, dash)
    end
  end

  local check = CreateFrame("CheckButton", nil, card, "UICheckButtonTemplate")
  check:SetSize(26, 26)
  check:SetPoint("BOTTOMLEFT", SHEET_IN, 60)
  check:SetScript("OnClick", function(b) game:SetNewsSeen(b:GetChecked() and true or false) end)
  self.check = check
  local label = Widgets.Text(card, 13, "text")
  label:SetPoint("LEFT", check, "RIGHT", 4, 1)
  label:SetText(L.NEWS_HIDE)

  local close = Widgets.Button(card, L.CLOSE, 180, 36, function() game:CloseNews() end, 16, "primary")
  close:SetPoint("BOTTOM", 0, 16)
  self.closeButton = close
  f:SetScript("OnSizeChanged", function() self:Layout() end)
  MJ.Skins.Register(function() self:Layout() end)        -- (an outline changes a text's height)
  return self
end

-- Places the texts for the window's width.
function News:Layout()
  local full = self.game.window.full
  local w = full:GetWidth() - 2 * (SHEET_IN + PAD)
  local h = full:GetHeight() - MJ.Menu.CARD_TOP - SHEET_TOP - SHEET_BOTTOM - 2 * PAD
  local y = 0
  for _, t in ipairs(self.texts) do
    local fs, indent, above, dash = t[1], t[2], t[3], t[4]
    y = y + above
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", indent, -y)
    fs:SetWidth(w - indent)
    if dash then
      dash:ClearAllPoints()
      dash:SetPoint("TOPLEFT", 2, -y)
    end
    y = y + fs:GetStringHeight()
  end
  self.scroll:SetSize(w, h)
  self.content:SetSize(w, math.max(1, y))
  self.range = math.max(0, y - h)
  self:Scroll(self.offset or 0)
end

function News:Scroll(offset)
  self.offset = math.max(0, math.min(self.range, offset))
  self.scroll:SetVerticalScroll(self.offset)
  self.more:SetShown(self.offset < self.range - 1)
end

function News:Show(seen)
  self.check:SetChecked(seen)
  self.offset = 0
  self.frame:Show()
  self:Layout()
end
