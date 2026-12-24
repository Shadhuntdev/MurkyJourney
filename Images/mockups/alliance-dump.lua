-- Vuelca las pantallas reales del addon (API simulada de tests/addon_test.lua) a JSON.
-- Se ejecuta detras de la cabecera de ese test. Lo usa alliance-build.py.
local seq = 0
local plainNew = NewObject
local function str(s) return '"' .. tostring(s):gsub('[\\"]', "\\%0"):gsub("\n", "\\n") .. '"' end
local function list(t) local o = {} for i, v in ipairs(t) do o[i] = string.format("%.4g", v) end return "[" .. table.concat(o, ",") .. "]" end
local T, F, R = Methods.Texture, Methods.FontString, Methods.Frame
local all = {}
local function track(o, layer, sub) seq = seq + 1; o._id = seq; o._layer = layer or "ARTWORK"; o._sub = sub or 0; all[seq] = o; return o end
local setTex = T.SetTexture
T.SetTexture = function(s, p, wrap) setTex(s, p); s._color = nil; s._rep = wrap and true or nil end
T.SetColorTexture = function(s, r, g, b, a) s._color = { r, g, b, a or 1 }; s._tex = nil end
T.SetVertexColor = function(s, r, g, b, a) s._vc = { r, g, b, a or 1 }; s._red = r end
T.SetGradient = function(s, _, c1, c2) s._grad = { c1.r, c1.g, c1.b, c1.a, c2.r, c2.g, c2.b, c2.a } end
T.SetBlendMode = function(s, m) s._add = m == "ADD" end
F.SetFont = function(s, _, size, flags) s._fontSize = size; s._flags = flags end
F.SetTextColor = function(s, r, g, b) s._vc = { r, g, b, 1 } end
F.SetJustifyH = function(s, j) s._just = j end
F.SetSpacing = function(s, v) s._gap = v end
for _, k in ipairs({ "Frame", "Button", "CheckButton" }) do
  Methods[k].CreateTexture = function(s, _, layer, _, sub) return track(plainNew("Texture", s), layer, sub) end
  Methods[k].CreateFontString = function(s, _, layer) return track(plainNew("FontString", s), layer or "OVERLAY") end
end
track(UIParent)
local setup = SetupGlobals
SetupGlobals = function(toc)
  setup(toc)
  local make = _G.CreateFrame
  _G.CreateFrame = function(...) return track(make(...)) end
  _G.GetLocale = function() return "esES" end
  _G.UnitFactionGroup = function() return SKIN == "horde" and "Horde" or "Alliance" end
end
addonVersion = "0.5.0-beta"

local function dump(root)
  local out = {}
  local function inside(o) local shown = true while o do if not o._shown then shown = false end if o == root then return true, shown end o = o._parent end end
  for id = 1, seq do
    local o = all[id]
    local mine, shown = false, false
    if o then mine, shown = inside(o) end
    if mine then
      local pts = {}
      for p, a in pairs(o._points) do
        if a == true then pts[#pts + 1] = '["ALL"]'
        else
          local rel, rp, x, y = o._parent, p, 0, 0
          local i = 1
          if type(a[1]) == "table" then rel = a[1]; i = 2 end
          if type(a[i]) == "string" then rp = a[i]; i = i + 1 end
          x, y = a[i] or 0, a[i + 1] or 0
          pts[#pts + 1] = string.format('["%s",%d,"%s",%.3f,%.3f]', p, rel._id or 1, rp, x, y)
        end
      end
      local f = { '"id":' .. id, '"k":"' .. o._kind .. '"', '"p":' .. (o._parent and o._parent._id or 0), '"w":' .. o._w, '"h":' .. o._h,
        '"lv":' .. (o._level or 0), '"a":' .. (o._alpha or 1), '"pt":[' .. table.concat(pts, ",") .. "]" }
      if o._layer then f[#f + 1] = '"ly":"' .. o._layer .. '","sb":' .. o._sub end
      if not shown then f[#f + 1] = '"hid":1' end          -- (puede ser el ancla de otro)
      if o._clips then f[#f + 1] = '"clip":1' end
      if o._tex then f[#f + 1] = '"tex":"' .. o._tex:match("([%w_]+)$") .. '"' end
      if o._rep then f[#f + 1] = '"rep":1' end
      if o._add then f[#f + 1] = '"add":1' end
      for k, n in pairs({ _color = "c", _vc = "v", _grad = "g", _coords = "uv" }) do if o[k] then f[#f + 1] = '"' .. n .. '":' .. list(o[k]) end end
      if o._text then f[#f + 1] = '"t":' .. str(o._text) .. ',"fs":' .. o._fontSize .. ',"fl":"' .. (o._flags or "") .. '","gap":' .. (o._gap or 0) .. ',"j":"' .. (o._just or "CENTER") .. '"' end
      out[#out + 1] = "{" .. table.concat(f, ",") .. "}"
    end
  end
  return "[" .. table.concat(out, ",") .. "]"
end

local screens = {}
local function screen(name, skin, after, done, open)
  local scores = {}
  for i, s in ipairs({ 24750, 18060, 13860, 9100, 5460 }) do scores[i] = { score = s, height = s / 9, targets = 90 - i * 9, whelps = 5 - i, zone = SKIN == "horde" and "durotar" or "elwynn", date = 1766000000 - i * 90000 } end
  _G.MurkyJourneyDB = { dbVersion = 4, scoresVersion = "0.5.0-beta", skin = skin, scores = scores,
    best = { score = 24750, height = 2750, targets = 81, whelps = 4, date = 1766000000, bestHeight = 2750, games = 5 },
    story = { done = done, best = {}, seen = true } }
  -- la paleta propuesta, antes de que se cree nada
  _G.__after = after and AFTER or nil
  local MJ = LoadAddon(120107)
  if after then
    for k, v in pairs(AFTER) do MJ.Skins.Get(SKIN)[k] = v end
    MJ.L.STORY_REWARD = "Premio: Pepe te acompaña en Arcade\ny consigues la skin Black Dragon Scale"
    MJ.Skins.Apply(skin)
  end
  local Game = MJ.Game
  Game:Show()
  for _ = 1, 60 * 8 do Frame(Game.window.frame, 1 / 60) end      -- el nombre de la zona se desvanece
  open(Game, MJ)
  screens[#screens + 1] = '"' .. name .. '":' .. dump(Game.window.frame)
end

local function menu() end
local function scoresheet(G) G:ShowHighScores() end
local function play(G)
  G:StartGame(); Click(G)
  for _ = 1, 420 do SetCursorFieldX(BotX(G.engine)); Frame(G.window.frame, 1 / 60) end
end
local function options(locked)
  return function(G, MJ)
    G:ShowOptions()
    if not locked then return end
    local b = G.menu.skinButtons.dragon
    b:SetAlpha(0.4)
    local card = b._parent
    local cage = card:CreateTexture(nil, "OVERLAY")
    cage:SetTexture(MJ.API.Asset("pepe_cage")); cage:SetSize(30, 30); cage:SetPoint("LEFT", b, "RIGHT", 6, 0)
    local why = MJ.Widgets.Text(card, 11, "gold")
    why:SetPoint("LEFT", cage, "RIGHT", 4, 0); why:SetText("Rescata a Pepe\nde Onyxia"); why:SetJustifyH("LEFT")
  end
end
local function ending(G, MJ)
  G.menu:HideAll(); G.menu.story:ShowEnd()
  for _, o in pairs(all) do if o._text == MJ.L.STORY_REWARD then o:SetPoint("TOP", 0, -185) end end
end
screen("menu0", SKIN, false, 6, menu)
screen("menu1", SKIN, true, 6, menu)
screen("play0", SKIN, false, 6, play)
screen("play1", SKIN, true, 6, play)
screen("scores0", SKIN, false, 6, scoresheet)
screen("scores1", SKIN, true, 6, scoresheet)
if SKIN == "alliance" then
screen("locked", "alliance", true, 6, options(true))
screen("ending", "alliance", true, 10, ending)
screen("unlocked", "dragon", true, 10, options(false))
end
return "{" .. table.concat(screens, ",") .. "}"
