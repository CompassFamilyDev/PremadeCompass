-------------------------------------------------------------------------------
-- PremadeCompass - core: namespace, saved variables, helpers, slash commands
-- Copyright (c) 2026 CompassFamilyDev. All rights reserved (see LICENSE).
-- Third-party data/images keep their own licenses, see CREDITS.md.
-------------------------------------------------------------------------------
local ADDON, ns = ...
local L = ns.L
_G.PremadeCompass = ns

ns.defaults = {
    -- flags
    flagList        = true,   -- flag next to the group name in the list
    flagTooltip     = true,   -- flag line in the group tooltip
    flagName        = true,   -- country name next to flag in tooltips
    flagForeignOnly = false,  -- hide flag if same language as my realm
    flagApplicants  = true,   -- flag in the applicant viewer
    flagUnit        = true,   -- flag in player unit tooltips
    flagTimezone    = true,   -- US/Oceania time zone in tooltip
    region          = "auto", -- auto | europe | america

    -- filter
    filterEnabled   = true,
    hideBlocked     = true,   -- hide leaders from the block list
    dedupeLeader    = false,  -- only keep the newest listing per leader (anti spam)
    hideFull        = true,   -- hide groups that are already full
    minimapShow     = true,   -- minimap button
    minimapAngle    = 215,
    hideDeclined    = true,   -- hide groups that declined me
    hideExpert      = false,  -- hide groups with playstyle "Expert / Carry"
    needMyRole      = false,  -- only groups with a free slot for my role
    ilvlOk          = false,  -- only groups whose required ilvl <= mine
    needVoice       = false,
    autoAcceptOnly  = false,
    minScore        = 0,      -- min. leader M+ score
    maxAge          = 0,      -- max. listing age in minutes (0 = off)
    appMode         = "off",  -- applicants of unwanted languages: off | hide | decline
    appHiddenLangs  = {},     -- [langKey] = true
    dungeonShow     = {},     -- [dungeon name] = true -> only these dungeons (empty = all)
    raidShow        = {},     -- [activityGroupKey] = true -> only these raids (empty = all)
    bossFresh       = false,  -- raids: only fresh IDs (0 bosses killed)
    bossMin         = 0,      -- raids: at least this many bosses killed (0 = off)
    bossMax         = 0,      -- raids: at most this many bosses killed (0 = off)
    hiddenLangs     = {},     -- [langKey] = true -> hide leaders of that language
    sortMode        = "default", -- default | newest | score
    blocked         = {},     -- [leaderName] = true
}

local function CopyDefaults(src, dst)
    for k, v in pairs(src) do
        if dst[k] == nil then
            if type(v) == "table" then dst[k] = CopyDefaults(v, {}) else dst[k] = v end
        end
    end
    return dst
end

-- Secret value helpers (Midnight / 12.x). On older clients nothing is secret.
local issecret = issecretvalue or function() return false end
local canaccesstable = canaccesstable or function() return true end
function ns.Accessible(v) return not issecret(v) end
function ns.AccessibleTable(v)
    return not issecret(v) and type(v) == "table" and canaccesstable(v)
end

function ns.Print(...)
    print("|cff55a0ff[PremadeCompass]|r:", ...)
end

function ns.Debug(...)
    if ns.db and ns.db.debug then print("|cff999999PremadeCompass debug|r:", ...) end
end

-- Run a hook without ever raising errors into Blizzard's UI.
function ns.Safe(fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then ns.Debug(err) end
    end
end

-- While Blizzard restricts add-on access (combat, boss encounter, running keystone)
-- we leave the group list completely alone.
local RESTRICTION_KINDS = { "Combat", "Encounter", "ChallengeMode" }
function ns.IsRestricted()
    local api = C_RestrictedActions
    local kinds, states = Enum.AddOnRestrictionType, Enum.AddOnRestrictionState
    if not (api and api.GetAddOnRestrictionState and kinds and states) then return false end
    for _, name in ipairs(RESTRICTION_KINDS) do
        local kind = kinds[name]
        if kind and api.GetAddOnRestrictionState(kind) ~= states.Inactive then return true end
    end
    return false
end

ns.callbacks = {}
function ns.OnSettingChanged() -- called by the UI after every change
    if ns.Refilter then ns.Refilter() end
    if ns.RefreshList then ns.RefreshList() end
    if ns.RefreshApplicants then ns.RefreshApplicants() end
    if ns.RefreshUI then ns.RefreshUI() end
    if ns.UpdateMinimap then ns.UpdateMinimap() end
end

-- Modules register init functions here; they run once the saved variables are
-- loaded AND the Blizzard group finder UI exists.
local readyFns, ready = {}, false
function ns.OnReady(fn) readyFns[#readyFns + 1] = fn end
local function TryReady()
    if ready or not ns.db or not LFGListFrame or not LFGListFrame.SearchPanel then return end
    ready = true
    for _, fn in ipairs(readyFns) do
        local ok, err = pcall(fn)
        if not ok then ns.Print("init error:", err) end
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(_, _, name)
    if name == ADDON then
        -- take over settings of the earlier test versions ("Ausguck" / "PremadeHub") once
        if not PremadeCompassDB then
            local old = (type(AusguckDB) == "table" and AusguckDB) or (type(PremadeHubDB) == "table" and PremadeHubDB)
            if old then PremadeCompassDB = old end
        end
        PremadeCompassDB = CopyDefaults(ns.defaults, PremadeCompassDB or {})
        ns.db = PremadeCompassDB
    end
    TryReady()
    if ready then f:UnregisterEvent("ADDON_LOADED") end
end)

SLASH_PREMADECOMPASS1 = "/premadecompass"
SLASH_PREMADECOMPASS2 = "/pc"
SLASH_PREMADECOMPASS3 = "/ph"
SlashCmdList["PREMADECOMPASS"] = function(msg)
    msg = msg or ""
    local cmd, arg = msg:match("^(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    local db = ns.db
    if cmd == "" or cmd == "config" then
        if ns.ToggleConfig then ns.ToggleConfig() end
    elseif cmd == "block" and arg ~= "" then
        db.blocked[arg] = true; ns.Print(L["blocked:"], arg); ns.OnSettingChanged()
    elseif cmd == "unblock" and arg ~= "" then
        db.blocked[arg] = nil; ns.Print(L["unblocked:"], arg); ns.OnSettingChanged()
    elseif cmd == "list" then
        local n = 0
        for k in pairs(db.blocked) do ns.Print(k); n = n + 1 end
        ns.Print(n, L["blocked leaders"])
    elseif cmd == "region" then
        arg = arg:lower()
        if arg == "eu" then arg = "europe" elseif arg == "us" then arg = "america" end
        if arg == "auto" or arg == "europe" or arg == "america" then
            db.region = arg; ns.Print("region:", arg); ns.OnSettingChanged()
        else
            ns.Print("/pc region auto|eu|us")
        end
    elseif cmd == "minimap" then
        db.minimapShow = not db.minimapShow; ns.OnSettingChanged()
    elseif cmd == "applicants" then
        if ns.DebugApplicants then ns.DebugApplicants() end
    elseif cmd == "raids" then
        if ns.DebugRaids then ns.DebugRaids() end
    elseif cmd == "debug" then
        db.debug = not db.debug; ns.Print("debug", db.debug and "on" or "off")
    elseif cmd == "off" or cmd == "on" then
        db.filterEnabled = (cmd == "on"); ns.Print("filter", cmd); ns.OnSettingChanged()
    else
        ns.Print(L["/pc  – open settings (also /premadecompass, /ph)"])
        ns.Print(L["/pc on|off  – filter on/off"])
        ns.Print(L["/pc block <Name-Realm> | unblock <Name-Realm> | list"])
        ns.Print(L["/pc region auto|eu|us"])
    end
end

-- AddOn compartment (minimap addon menu)
function PremadeCompass_Toggle() if ns.ToggleConfig then ns.ToggleConfig() end end
