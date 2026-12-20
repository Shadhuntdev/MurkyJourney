--[[
  MurkyJourney - UI/Sidebar.lua

  The sidebar beside the play field (it folds away with the title band's
  arrow): your record on a plaque, a Me / Guild / Friends selector, the
  ranking rows and a button to the full scoreboard. Built once; Refresh only
  sets text and colors (no objects are created while playing).
]]
local _, MJ = ...
local Widgets = MJ.Widgets
local Skins = MJ.Skins
local Boards = MJ.Boards
local API = MJ.API
local L = MJ.L

local Sidebar = {}
Sidebar.__index = Sidebar
MJ.Sidebar = Sidebar

local ROWS, ROW_H = 15, 24
local IN = 10

-- parent: the window's sidebar slot; game: controller with db and ShowHighScores(scope).
function Sidebar.Create(parent, game)
  local self = setmetatable({}, Sidebar)
  self.game = game
  local w, h = parent:GetWidth(), parent:GetHeight()
  self.frame = parent
  Widgets.Panel(parent, "side", { w = w, h = h })

  -- your record
  local plaque = CreateFrame("Frame", nil, parent)
  plaque:SetPoint("TOPLEFT", IN, -IN)
  plaque:SetSize(w - 2 * IN, 74)
  Widgets.Panel(plaque, "plaque", { w = w, h = 74 })
  local cap = Widgets.Text(plaque, 10, "plaqueMuted")
  cap:SetPoint("TOP", 0, -9)
  cap:SetText(L.YOUR_RECORD)
  local big = Widgets.Text(plaque, 24, "plaqueText")
  big:SetPoint("TOP", cap, "BOTTOM", 0, -3)
  local sub = Widgets.Text(plaque, 11, "plaqueMuted")
  sub:SetPoint("TOP", big, "BOTTOM", 0, -3)
  self.recordValue, self.recordSub = big, sub

  -- selector
  self.tabs = {}
  local tabW = math.floor((w - 2 * IN - 4) / 3)
  for i, scope in ipairs(Boards.SCOPES) do
    local tab = Widgets.Tab(parent, L[Boards.TAB_KEYS[scope] .. "_SHORT"], tabW, 24, function()
      self:Select(scope)
    end, 11)
    tab:SetPoint("TOPLEFT", IN + (i - 1) * (tabW + 2), -(IN + 74 + 10))
    self.tabs[scope] = tab
  end

  -- the list, joined to the tabs
  local list = CreateFrame("Frame", nil, parent)
  list:SetPoint("TOPLEFT", IN, -(IN + 74 + 10 + 24))
  list:SetSize(w - 2 * IN, ROWS * ROW_H + 12)
  Widgets.Panel(list, "slot", { w = w, h = ROWS * ROW_H })
  self.rows = {}
  for i = 1, ROWS do
    local y = -6 - (i - 1) * ROW_H
    local bg = list:CreateTexture(nil, "ARTWORK")
    bg:SetPoint("TOPLEFT", 4, y)
    bg:SetPoint("TOPRIGHT", -4, y)
    bg:SetHeight(ROW_H)
    local badge = Widgets.Badge(list, 18)
    badge:SetPoint("LEFT", bg, "LEFT", 4, 0)
    local name = Widgets.Text(list, 12, "text")
    name:SetPoint("LEFT", bg, "LEFT", 28, 0)
    name:SetWidth(w - 2 * IN - 100)
    name:SetJustifyH("LEFT")
    local score = Widgets.Text(list, 12, "value")
    score:SetPoint("RIGHT", bg, "RIGHT", -6, 0)
    score:SetJustifyH("RIGHT")
    self.rows[i] = { bg = bg, badge = badge, name = name, score = score }
  end
  local empty = Widgets.Text(list, 11, "muted")
  empty:SetPoint("TOPLEFT", 10, -12)
  empty:SetWidth(w - 2 * IN - 20)
  empty:SetJustifyH("LEFT")
  self.empty = empty

  local foot = Widgets.Text(parent, 10, "muted")
  foot:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 2, -8)
  foot:SetWidth(w - 2 * IN)
  foot:SetJustifyH("LEFT")
  self.footer = foot

  local open = Widgets.Button(parent, L.HIGH_SCORES, w - 2 * IN, 30, function()
    game:ShowHighScores(self.scope)
  end, 13)
  open:SetPoint("BOTTOM", 0, IN + 2)
  self.openButton = open

  self.scope = game.db.sideScope or "me"
  Skins.Register(function() self:Refresh() end)
  return self
end

function Sidebar:Select(scope)
  self.scope = scope
  self.game.db.sideScope = scope
  self:Refresh()
end

local function NameColor(row, skin)
  if row.own then
    return skin.gold[1], skin.gold[2], skin.gold[3]
  end
  local r, g, b = Skins.ClassColor(row.class, false)
  if r then return r, g, b end
  return skin.text[1], skin.text[2], skin.text[3]
end

function Sidebar:Refresh()
  if not self.rows then return end
  local db = self.game.db
  local skin = Skins.Current()
  for scope, tab in pairs(self.tabs) do
    tab:SetSelected(scope == self.scope)
  end

  -- record plaque
  local best = db.best
  local top = db.scores[1]
  if (best.score or 0) > 0 then
    self.recordValue:SetText(Boards.Number(best.score))
    local zone = top and top.score == best.score and top.zone
    self.recordSub:SetText((zone and (Boards.ZoneName(zone) .. " · ") or "") .. L.YARDS:format(best.height or 0))
  else
    self.recordValue:SetText("-")
    self.recordSub:SetText(L.FIRST_GAME)
  end

  local rows = Boards.Rows(self.scope, db)
  local shown = Boards.Visible(rows, ROWS)
  local alt, me = skin.rowAltDark, skin.rowMe
  for i, line in ipairs(self.rows) do
    local row = shown[i]
    if row then
      line.badge:Set(row.rank)
      if self.scope == "me" then
        line.name:SetText(Boards.ZoneName(row.zone) .. " · " .. L.YARDS:format(row.height or 0))
        line.name:SetTextColor(skin.text[1], skin.text[2], skin.text[3])
      else
        line.name:SetText(row.own and (row.name .. " " .. L.YOU_TAG) or row.name)
        line.name:SetTextColor(NameColor(row, skin))
      end
      line.score:SetText(Boards.Number(row.score))
      line.name:Show(); line.score:Show()
      local c = row.own and me or (i % 2 == 1 and alt) or nil
      if c then
        API.SetColor(line.bg, c[1], c[2], c[3], c[4])
        line.bg:Show()
      else
        line.bg:Hide()
      end
    else
      line.badge:Set(nil)
      line.name:Hide(); line.score:Hide(); line.bg:Hide()
    end
  end
  local emptyText = Boards.EmptyText(self.scope, rows)
  self.empty:ClearAllPoints()
  self.empty:SetPoint("TOPLEFT", 10, -12 - #shown * ROW_H)   -- under our own row, if shown
  self.empty:SetText(emptyText or "")
  self.footer:SetText(Boards.Footer(self.scope, db))
end

-- for tests and tooling
Sidebar.ROWS = ROWS
