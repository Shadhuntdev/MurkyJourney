--[[
  MurkyJourney - Social/Social.lua

  Shares each player's best game with their guild and their friends who also
  run MurkyJourney, as hidden addon messages (never in chat). The rankings
  themselves are kept by Core/Leaderboard.lua.

  Messages (prefix "MurkyJ"; a record is Leaderboard.Encode's six fields plus
  the addon version and the scoring rules, which older versions ignore):
    guild channel
      "B<TAB>record"        my best game
      "R"                   asks everyone for theirs (answered once a minute at most)
    whisper to a character friend / Battle.net game data to a Battle.net
    friend playing the same game
      "FR"                  asks for the receiver's best (and says the sender runs the addon)
      "FB<TAB>record"       my best game

  What is sent, and when:
    - 15 s after login: "R" and my best to the guild; "FR" to each friend online.
    - A friend coming online is asked once ("FR").
    - A new record goes to the guild and to the friends online who answered.
    - Nothing is sent in combat (it waits), nor when sharing is off (Options).
  Records made on a beta don't count: those a beta sends, and those of games played
  before 1.0.0 (1.0.0 kept them). Any final version's count: those up to 1.0.2, when a
  whelp doubled everything, are converted (ScoreManager.FromDoubling).
  Only records from guildmates (guild channel) and from players on my friends
  lists are kept, and only current guildmates and friends are shown. A player's
  alts are one row (the install id). Players are kept by name with their realm
  when it is not ours ("Name-Realm"), so namesakes on connected realms differ.

  The client may hand over hidden ("secret") values in combat or instances:
  they are never compared or stored.
]]
local _, MJ = ...
local LB = MJ.Leaderboard

local Social = {}
MJ.Social = Social

local FOREVER = MJ.Client.flavor == "forever"
LB.surnames = FOREVER

local PREFIX = "MurkyJ"
local TAB = "\t"
local LOGIN_DELAY = 15        -- s after login before the first messages
local REPLY_EVERY = 60        -- s between answers to the same request
local GAP_GUILD = 0.3         -- s between messages on the guild channel
local GAP_WHISPER = 1         -- s between whispers / Battle.net messages
local RESCAN_DELAY = 2        -- friends list events come in bursts
local SHARE_EVERY = 30        -- s between two manual shares
local MAX_LEN = 250
local RULES = "2"             -- how scores are counted: with pearls (up to 1.0.2 nothing was sent)

local db                      -- MurkyJourneyDB
local game                    -- the controller (MJ.Game)
local started = false
local lastGuildReply = -math.huge
local lastFriendReply = {}    -- name -> time
local asked = {}              -- name -> true: "FR" sent this session
local listeners = {}          -- name -> true: answered this session (they run the addon)
local lastShare = -math.huge  -- time of the last manual share
local roster = { listed = {}, online = {}, byBnet = {}, read = false }
local guildRoster = { names = {}, read = false }   -- current guildmates

------------------------------------------------------------------ helpers

local function plain(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

local function str(v)
  v = plain(v)
  return type(v) == "string" and v ~= "" and v or nil
end

local function Now()
  return GetTime and GetTime() or 0
end

local function After(seconds, fn)
  if C_Timer and C_Timer.After then
    C_Timer.After(seconds, fn)
  else
    fn()
  end
end

-- A player's key: the name, plus "-Realm" when the realm is not ours. On Forever
-- it is "Name Surname" alone: its realms are shards that change between sessions.
local function Key(name)
  name = str(name)
  if not name then return nil end
  if FOREVER then
    name = name:match("^[^%-]+") or name
  elseif Ambiguate then
    local ok, key = pcall(Ambiguate, name, "none")
    if ok and type(key) == "string" then name = key end
  else
    name = name:match("^[^%-]+") or name
  end
  return LB.ValidName(name) and name or nil
end

function Social.PlayerName()
  if not UnitName then return nil end
  local name, surname = UnitName("player")
  name, surname = str(name), FOREVER and str(surname)
  -- without a surname, Forever may give the realm there
  if name and surname and surname ~= (GetRealmName and plain(GetRealmName()))
    and surname ~= (GetNormalizedRealmName and plain(GetNormalizedRealmName())) then
    name = name .. " " .. surname
  end
  return Key(name)
end

function Social.PlayerClass()
  if not UnitClass then return nil end
  local _, class = UnitClass("player")
  return str(class)
end

local function InGuild()
  return IsInGuild and plain(IsInGuild()) and true or false
end

local function GuildName()
  if not GetGuildInfo then return nil end
  return str((GetGuildInfo("player")))
end
Social.GuildName = GuildName

local function InCombat()
  return InCombatLockdown and InCombatLockdown() and true or false
end

-- Share toggles (Options); on unless switched off.
function Social.Sharing(scope)
  return db and db.share and db.share[scope] ~= false
end

-- Our install id: one per SavedVariables (account), made the first time.
function Social.InstallId()
  if not LB.ValidId(db.installId) then
    local chars, id = "abcdefghijklmnopqrstuvwxyz0123456789", {}
    for i = 1, 12 do
      local k = math.random(1, #chars)
      id[i] = chars:sub(k, k)
    end
    db.installId = table.concat(id)
  end
  return db.installId
end

-- Our best game as a record (the first High Score: it carries the zone).
function Social.OwnRecord()
  local top = db and db.scores and db.scores[1]
  if not top or (top.score or 0) <= 0 or not top.zone then
    return nil
  end
  return {
    score = top.score, height = top.height or 0, zone = top.zone,
    class = Social.PlayerClass(), date = top.date, id = Social.InstallId(),
  }
end

local function EncodeOwn(own)
  return LB.Encode(own) .. TAB .. (MJ.API.AddonVersion() or "") .. TAB .. RULES
end

-- The record in a split message, or nil (bad, or made on a beta; the oldest give no version).
local function Received(fields)
  if fields[9] ~= RULES then
    fields[2] = MJ.ScoreManager.FromDoubling(tonumber(fields[2]))
  end
  local version, record = fields[8] or "", LB.Decode(fields, 2)
  if version == "" or version:find("beta", 1, true) or not record or (record.date or 0) < LB.FINAL_SINCE then
    return nil
  end
  return record
end

------------------------------------------------------------------ sending

local queue, draining = {}, false

local function SendNow(m)
  if m.channel == "BN" then
    local fn = (C_BattleNet and C_BattleNet.SendGameData) or BNSendGameData
    if fn then pcall(fn, m.target, PREFIX, m.text) end
  elseif C_ChatInfo and C_ChatInfo.SendAddonMessage then
    pcall(C_ChatInfo.SendAddonMessage, PREFIX, m.text, m.channel, m.target)
  elseif SendAddonMessage then
    pcall(SendAddonMessage, PREFIX, m.text, m.channel, m.target)
  end
end

local function Drain()
  local m = queue[1]
  if not m then
    draining = false
    return
  end
  if InCombat() then
    -- nothing goes out in combat: try again later (with no timer, at the next Send)
    if C_Timer and C_Timer.After then After(5, Drain) else draining = false end
    return
  end
  table.remove(queue, 1)
  -- (sharing may have been turned off, or the guild left, while it waited)
  if Social.Sharing(m.channel == "GUILD" and "guild" or "friends") and (m.channel ~= "GUILD" or InGuild()) then
    SendNow(m)
  end
  if queue[1] then
    After(m.channel == "GUILD" and GAP_GUILD or GAP_WHISPER, Drain)
  else
    draining = false
  end
end

local function Send(text, channel, target)
  if #text > MAX_LEN then return end
  queue[#queue + 1] = { text = text, channel = channel, target = target }
  if not draining then
    draining = true
    Drain()
  end
end
Social.queue = queue

------------------------------------------------------------------ guild

local function SendBestToGuild()
  local own = Social.OwnRecord()
  if own and InGuild() and Social.Sharing("guild") then
    Send("B" .. TAB .. EncodeOwn(own), "GUILD")
  end
end

-- A different guild than the records were heard in: they go.
local function CheckGuild()
  local name = GuildName()
  if name and db.guildName ~= name then
    db.guildName = name
    for k in pairs(db.guild) do db.guild[k] = nil end
    guildRoster.names, guildRoster.read = {}, false
  end
end

-- Reads the guild roster. Only a complete read is used (a client may list
-- only the members online), so nobody is hidden by mistake.
local function ScanGuild()
  if not (GetNumGuildMembers and GetGuildRosterInfo) then return end
  local n = tonumber(plain((GetNumGuildMembers()))) or 0
  local names = {}
  for i = 1, n do
    local name = Key((GetGuildRosterInfo(i)))
    if not name then return end
    names[name] = true
  end
  if n > 0 then guildRoster.names, guildRoster.read = names, true end
end

local function RequestGuildRoster()
  local fn = (C_GuildInfo and C_GuildInfo.GuildRoster) or GuildRoster
  if fn then pcall(fn) end
end

-- A guildmate's record shows while they are in the guild (all of them before the roster is read).
function Social.GuildShown(name)
  return not guildRoster.read or guildRoster.names[name] == true
end

local function OnGuildMessage(text, sender)
  if not Social.Sharing("guild") then return end
  local name = Key(sender)
  if not name or name == Social.PlayerName() then return end
  local fields = LB.Split(text)
  local kind = fields[1]
  if kind == "B" then
    CheckGuild()
    if LB.Remember(db.guild, name, Received(fields), Social.InstallId(), MJ.API.Now()) then
      Social.Changed()
    end
  elseif kind == "R" and Now() - lastGuildReply > REPLY_EVERY then
    lastGuildReply = Now()
    After(1 + math.random() * 3, SendBestToGuild)
  end
end

------------------------------------------------------------------ friends

-- The game this client is, as Battle.net reports it for our own account (nil if unknown).
local ownProject
local function OwnProject()
  if ownProject then return ownProject end
  if C_BattleNet and C_BattleNet.GetGameAccountInfoByGUID and UnitGUID then
    local guid = plain(UnitGUID("player"))
    local ok, info = pcall(C_BattleNet.GetGameAccountInfoByGUID, guid)
    local id = ok and type(info) == "table" and plain(info.wowProjectID)
    if type(id) == "number" and id > 0 then ownProject = id end
  end
  return ownProject
end

local function ScanCharacters(me)
  if not (C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex) then return end
  local n = tonumber(plain(C_FriendList.GetNumFriends())) or 0
  if n > 0 then roster.read = true end
  for i = 1, n do
    local f = C_FriendList.GetFriendInfoByIndex(i)
    local full = type(f) == "table" and str(f.name)
    local name = Key(full)
    if name and name ~= me then
      roster.listed[name] = true
      if plain(f.connected) == true then
        roster.online[name] = { channel = "WHISPER", target = full }
      end
    end
  end
end

local function ScanBattleNet(me)
  if not (BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo) then return end
  local n = tonumber(plain((BNGetNumFriends()))) or 0
  if n > 0 then roster.read = true end
  local mine = OwnProject()
  for i = 1, n do
    local ok, a = pcall(C_BattleNet.GetFriendAccountInfo, i)
    local g = ok and type(a) == "table" and type(a.gameAccountInfo) == "table" and a.gameAccountInfo
    if g and plain(g.isOnline) ~= false then
      local client = plain(g.clientProgram)
      local project = plain(g.wowProjectID)
      local id = plain(g.gameAccountID)
      local char, realm = str(g.characterName), str(g.realmName)
      local name = Key(char and realm and (char .. "-" .. realm:gsub("[%s%-]", "")) or char)
      local sameGame = not (type(project) == "number" and project > 0 and mine and project ~= mine)
      if (client == (BNET_CLIENT_WOW or "WoW")) and sameGame and name and name ~= me and type(id) == "number" then
        roster.listed[name] = true
        roster.online[name] = { channel = "BN", target = id }
        roster.byBnet[id] = name
      end
    end
  end
end

local function SendFriend(name, text)
  local how = roster.online[name]
  if how then Send(text, how.channel, how.target) end
end

local function SendBestToFriend(name)
  local own = Social.OwnRecord()
  if own and Social.Sharing("friends") then
    lastFriendReply[name] = Now()
    SendFriend(name, "FB" .. TAB .. EncodeOwn(own))
  end
end

-- Reads both friends lists, then asks each friend online who was not asked yet.
function Social.ScanFriends()
  local me = Social.PlayerName()
  if not me then return end
  roster.listed, roster.online, roster.byBnet = {}, {}, {}
  pcall(ScanCharacters, me)
  pcall(ScanBattleNet, me)
  if not Social.Sharing("friends") then return end
  for name in pairs(roster.online) do
    if not asked[name] then
      asked[name] = true
      SendFriend(name, "FR")
    end
  end
  Social.Changed()
end

local scanQueued = false
local function RescanSoon()
  if scanQueued then return end
  scanQueued = true
  After(RESCAN_DELAY, function()
    scanQueued = false
    Social.ScanFriends()
  end)
end

-- A friend's records show while they are on a list (all of them before the lists are read).
function Social.FriendShown(name)
  return not roster.read or roster.listed[name] == true
end

local function OnFriendMessage(text, name)
  if not Social.Sharing("friends") or not name or name == Social.PlayerName() then return end
  local fields = LB.Split(text)
  local kind = fields[1]
  listeners[name] = true
  if kind == "FR" then
    if Now() - (lastFriendReply[name] or -math.huge) >= REPLY_EVERY then
      SendBestToFriend(name)
    end
    if not asked[name] then
      asked[name] = true
      SendFriend(name, "FR")
    end
  elseif kind == "FB" then
    if LB.Remember(db.friends, name, Received(fields), Social.InstallId(), MJ.API.Now()) then
      Social.Changed()
    end
  end
end

local function FromWhisper(sender)
  local name = Key(sender)
  if not name then return nil end
  if not roster.listed[name] then
    RescanSoon()                    -- maybe a friend just added: their next message counts
    return nil
  end
  if not roster.online[name] then
    roster.online[name] = { channel = "WHISPER", target = str(sender) }
  end
  return name
end

------------------------------------------------------------------ public

-- Our best to the guild and to the friends online who run the addon.
-- Returns whether the guild gets it, and how many friends.
local function ShareBest()
  local guild = Social.OwnRecord() ~= nil and InGuild() and Social.Sharing("guild")
  SendBestToGuild()
  local friends = 0
  if Social.Sharing("friends") then
    for name in pairs(listeners) do
      if roster.online[name] then
        SendBestToFriend(name)
        friends = friends + 1
      end
    end
  end
  return guild, friends
end

-- Called when a game ends with a new record.
function Social.OnNewRecord()
  if started then ShareBest() end
end

-- The Share button: our best, now, at most once every SHARE_EVERY seconds.
-- Returns a locale key saying what happened, and the number of friends.
function Social.ShareNow()
  if not started or not Social.OwnRecord() then return "SHARE_NO_RECORD", 0 end
  if not Social.Sharing("guild") and not Social.Sharing("friends") then return "SHARE_ALL_OFF", 0 end
  if Now() - lastShare < SHARE_EVERY then return "SHARE_WAIT", 0 end
  lastShare = Now()
  local guild, friends = ShareBest()
  if InCombat() and (guild or friends > 0) then return "SHARE_AFTER_COMBAT", friends end
  if guild then return "SHARE_DONE_GUILD", friends end
  return friends > 0 and "SHARE_DONE_FRIENDS" or "SHARE_NOBODY", friends
end

-- Something to show changed: the window redraws its lists.
function Social.Changed()
  if game and game.OnSocialChanged then game:OnSocialChanged() end
end

-- Rows for a scope ("guild" or "friends"): ranked, our own best included.
function Social.Rows(scope)
  if not db then return {} end
  local own = Social.OwnRecord()
  local me = Social.PlayerName()
  if scope == "guild" then
    if not InGuild() or not Social.Sharing("guild") then return {} end
    return LB.Rows(db.guild, me, own, Social.GuildShown)
  end
  if not Social.Sharing("friends") then return {} end
  return LB.Rows(db.friends, me, own, Social.FriendShown)
end

-- Why a scope's list is empty, as a locale key; nil when there is nothing to say.
function Social.EmptyReason(scope, rows)
  if scope == "guild" then
    if not Social.Sharing("guild") then return "SHARE_OFF_GUILD" end
    if not InGuild() then return "NO_GUILD" end
  elseif not Social.Sharing("friends") then
    return "SHARE_OFF_FRIENDS"
  end
  local others = 0
  for _, row in ipairs(rows) do
    if not row.own then others = others + 1 end
  end
  if others == 0 then
    return scope == "guild" and "NO_GUILD_SCORES" or "NO_FRIEND_SCORES"
  end
  return nil
end

-- Players in a scope with records (ourselves left out).
function Social.Count(scope)
  if scope == "guild" then
    return InGuild() and LB.Count(db.guild, Social.PlayerName(), Social.GuildShown) or 0
  end
  return LB.Count(db.friends, Social.PlayerName(), Social.FriendShown)
end

function Social.SetSharing(scope, on)
  db.share[scope] = on and true or false
  if on then Social.Start() end
  Social.Changed()
end

local function Announce()
  CheckGuild()
  RequestGuildRoster()
  if InGuild() and Social.Sharing("guild") then
    Send("R", "GUILD")
    SendBestToGuild()
  end
  asked = {}
  Social.ScanFriends()
end

function Social.Start()
  if not db then return end
  if started then
    Announce()
    return
  end
  started = true
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
  elseif RegisterAddonMessagePrefix then
    pcall(RegisterAddonMessagePrefix, PREFIX)
  end
  if C_FriendList and C_FriendList.ShowFriends then pcall(C_FriendList.ShowFriends) end
  After(LOGIN_DELAY, Announce)
end

-- events the controller's event frame forwards here
Social.EVENTS = {
  "CHAT_MSG_ADDON", "BN_CHAT_MSG_ADDON", "PLAYER_GUILD_UPDATE", "GUILD_ROSTER_UPDATE",
  "FRIENDLIST_UPDATE", "BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE", "BN_FRIEND_INFO_CHANGED",
}

function Social.OnEvent(event, prefix, text, channel, sender)
  if not started then return end
  if event == "CHAT_MSG_ADDON" or event == "BN_CHAT_MSG_ADDON" then
    -- hidden values cannot even be compared; other addons' messages go on the prefix alone
    if plain(prefix) ~= PREFIX then return end
    if not (plain(text) and plain(channel) and plain(sender)) or type(text) ~= "string" then return end
    if event == "BN_CHAT_MSG_ADDON" then
      local name = roster.byBnet[sender]
      if name then OnFriendMessage(text, name) else RescanSoon() end
    elseif channel == "GUILD" then
      OnGuildMessage(text, sender)
    elseif channel == "WHISPER" and text:sub(1, 1) == "F" then
      OnFriendMessage(text, FromWhisper(sender))
    end
  elseif event == "PLAYER_GUILD_UPDATE" then
    CheckGuild()
    Social.Changed()
  elseif event == "GUILD_ROSTER_UPDATE" then
    ScanGuild()
    Social.Changed()
  else
    RescanSoon()
  end
end

-- savedDB: MurkyJourneyDB (db.guild, db.friends, db.share, db.installId); controller: MJ.Game.
function Social.Init(savedDB, controller)
  db, game = savedDB, controller
  Social.InstallId()
  Social.Start()
end

Social.roster = roster
Social.PREFIX = PREFIX
