--[[
  MurkyJourney - Compatibility/ClientDetection.lua

  Identifies the game client from GetBuildInfo() and WOW_PROJECT_ID.

  Interface numbers (TOC):
    Retail (Midnight 12.x) ... 120000+      verified target
    WoW Forever (1.60.x) ..... 16001        verified target (same ids as TooltipExtraData)
    Classic Era (1.15.x) ..... 11500-11599  not verified
    Progression (2.x-5.x) .... 20000-59999  not verified

  Only Retail and Forever are declared in the TOC. Other flavors are detected
  so the addon can warn once if it is force-loaded ("Load out of date AddOns").
]]
local _, MJ = ...

local Client = {}
MJ.Client = Client

local version, build, date, toc = GetBuildInfo()
toc = tonumber(toc) or 0

Client.version = version
Client.build = build
Client.toc = toc
Client.projectId = WOW_PROJECT_ID

if toc >= 100000 then
  Client.flavor = "retail"
elseif toc >= 16000 and toc < 17000 then
  -- Checked before the generic Classic ranges: Forever reports a 1.x version
  Client.flavor = "forever"
elseif toc >= 11000 and toc < 16000 then
  Client.flavor = "classic_era"
elseif toc >= 20000 and toc < 100000 then
  Client.flavor = "classic_progression"
else
  Client.flavor = "unknown"
end

-- Flavors that were actually verified in a real client.
Client.SUPPORTED = { retail = true, forever = true }

function Client.IsSupported()
  return Client.SUPPORTED[Client.flavor] == true
end

function Client.Describe()
  return string.format("%s %s (build %s, interface %d)", Client.flavor, tostring(version), tostring(build), toc)
end
