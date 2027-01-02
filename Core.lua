-------------------------------------------------------------------------------
-- PremadeCompass - core: namespace, saved variables, helpers, slash commands
-- Copyright (c) 2026 CompassFamilyDev. All rights reserved (see LICENSE).
-------------------------------------------------------------------------------
local ADDON, ns = ...
local L = ns.L
_G.PremadeCompass = ns

ns.defaults = {
    -- flags
    flagList        = true,   -- flag next to the group name in the list
    scoreList       = true,   -- leader's M+ score in the group list rows
    flagTooltip     = true,   -- flag line in the group tooltip
    flagName        = true,   -- country name next to flag in tooltips
    flagForeignOnly = false,  -- hide flag if same language as my realm
    flagApplicants  = true,   -- flag in the applicant viewer
    flagUnit        = true,   -- flag in player unit tooltips
    flagTimezone    = true,   -- US/Oceania time zone in tooltip
    region          = "auto", -- auto | europe | america

    -- filter
    filterEnabled   = true,
    hideFull        = true,   -- hide groups that are already full
    minimapShow     = true,   -- minimap button
    minimapAngle    = 215,
    hideDeclined    = true,   -- hide groups that declined me
    needMyRole      = false,  -- only groups with a free slot for my role
    ilvlOk          = false,  -- only groups whose required ilvl <= mine
    needVoice       = false,
    autoAcceptOnly  = false,
    minScore        = 0,      -- min. leader M+ score
    appMinScore     = 0,      -- min. M+ score of applicants to my Mythic+ listing (0 = off)
    appMessages     = true,   -- chat message when an applicant is hidden or declined
    maxAge          = 0,      -- max. listing age in minutes (0 = off)
    autoOpen        = false,  -- open the settings window together with the group finder list
    dungeonShow     = {},     -- [dungeon name] = true -> only these dungeons (empty = all)
    raidShow        = {},     -- [activityGroupKey] = true -> only these raids (empty = all)
    bossFresh       = false,  -- raids: only fresh IDs (0 bosses killed)
    bossMin         = 0,      -- raids: at least this many bosses killed (0 = off)
    bossMax         = 0,      -- raids: at most this many bosses killed (0 = off)
    raidDiff        = {},     -- [14|15|16] = true -> only these raid difficulties (empty = all)
    ui = { scale = 100, font = "default", skin = "dark", effect = "flat", colors = {} }, -- settings window look
    cat = {                   -- settings that exist once for dungeons and once for raids
        -- roles: how many members of a role a listed group must already have (min / max empty = no limit)
        dungeon = { hideBlocked = true, dedupeLeader = false, hideExpert = false, hiddenLangs = {},
                    appMode = "off", appHiddenLangs = {},
                    roles = { TANK = { on = false }, HEALER = { on = false }, DAMAGER = { on = false } } },
        raid    = { hideBlocked = true, dedupeLeader = false, hideExpert = false, hiddenLangs = {},
                    appMode = "off", appHiddenLangs = {},
                    roles = { TANK = { on = false }, HEALER = { on = false }, DAMAGER = { on = false } } },
    },
    sortMode        = "default", -- default | newest | score
    blocked         = {},     -- [leaderName] = true
    tpPopup         = true,   -- teleport popup when a dungeon group is joined or full
}

-- per character: the saved role and what to confirm automatically
ns.charDefaults = {
    roleDungeon = "off", -- Mythic+ / dungeons: off | spec | TANK | HEALER | DAMAGER
    roleRaid    = "off", -- raids: same values
    -- send my own sign-up at once / confirm the role check when the leader signs up the group
    autoSoloDungeon  = true, autoSoloRaid  = true,
    autoGroupDungeon = true, autoGroupRaid = true,
}

local function CopyDefaults(src, dst)
    for k, v in pairs(src) do
        if dst[k] == nil then
            if type(v) == "table" then dst[k] = CopyDefaults(v, {}) else dst[k] = v end
        elseif type(v) == "table" and type(dst[k]) == "table" then
            CopyDefaults(v, dst[k])
        end
    end
    return dst
end

-- versions before 1.2 had one set of seller / language / applicant settings: both categories start from it
local function CopyTable(t)
    local out = {}
    if type(t) == "table" then for k, v in pairs(t) do out[k] = v end end
    return out
end
local function MigrateCategories(db)
    if type(db.cat) == "table" then return end
    local function old()
        return { hideBlocked = db.hideBlocked ~= false, dedupeLeader = db.dedupeLeader == true,
                 hideExpert = db.hideExpert == true, hiddenLangs = CopyTable(db.hiddenLangs),
                 appMode = db.appMode or "off", appHiddenLangs = CopyTable(db.appHiddenLangs) }
    end
    db.cat = { dungeon = old(), raid = old() }
    for _, k in ipairs({ "hideBlocked", "dedupeLeader", "hideExpert", "hiddenLangs", "appMode", "appHiddenLangs" }) do db[k] = nil end
end

-- settings of a group finder category: raids have their own set, everything else uses the dungeon set
function ns.Cat(categoryID)
    local raid = categoryID ~= nil and categoryID == (_G.GROUP_FINDER_CATEGORY_ID_RAIDS or 3)
    return ns.db.cat[raid and "raid" or "dungeon"]
end

-- activity info of my own listing (nil if I have none or it cannot be read)
local function MyActivity()
    local ok, entry = pcall(C_LFGList.GetActiveEntryInfo)
    if ok and ns.AccessibleTable(entry) then
        local ids = entry.activityIDs
        local a = (ns.AccessibleTable(ids) and ids[1]) or entry.activityID
        if type(a) == "number" and ns.Accessible(a) then
            local ai = C_LFGList.GetActivityInfoTable(a)
            if ns.AccessibleTable(ai) then return ai end
        end
    end
    return nil
end

-- settings for the applicants of MY group: by the category of my own listing
function ns.AppCfg()
    local ai = MyActivity()
    return ns.Cat(ai and ai.categoryID)
end

-- minimum applicant score that applies to my listing: only Mythic+ listings have one (0 = none)
function ns.AppMinScore()
    local min = ns.db.appMinScore
    if min <= 0 then return 0 end
    local ai = MyActivity()
    local mplus = ai and ai.isMythicPlusActivity
    if ns.Accessible(mplus) and mplus then return min end
    return 0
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
local RESTRICTION_KINDS = { "Combat", "Encounter", "ChallengeMode", "PvPMatch" }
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
        PremadeCompassDB = PremadeCompassDB or {}
        MigrateCategories(PremadeCompassDB)
        PremadeCompassDB = CopyDefaults(ns.defaults, PremadeCompassDB)
        -- 1.4.0 had a single "already has a tank" switch: now "at least 1 tank"
        if PremadeCompassDB.hasTank then
            for _, c in pairs(PremadeCompassDB.cat) do c.roles.TANK = { on = true, min = 1 } end
        end
        PremadeCompassDB.hasTank = nil
        -- blocked leaders, anti-spam and "Expert" now have one switch for dungeons and raids
        if not PremadeCompassDB.sharedSearch then
            local d, r = PremadeCompassDB.cat.dungeon, PremadeCompassDB.cat.raid
            for _, k in ipairs({ "hideBlocked", "dedupeLeader", "hideExpert" }) do
                local on = d[k] or r[k]
                d[k], r[k] = on, on
            end
            PremadeCompassDB.sharedSearch = true
        end
        ns.db = PremadeCompassDB
        PremadeCompassCharDB = PremadeCompassCharDB or {}
        -- the first test version had one role for everything
        if PremadeCompassCharDB.role then
            PremadeCompassCharDB.roleDungeon = PremadeCompassCharDB.role
            PremadeCompassCharDB.roleRaid = PremadeCompassCharDB.role
            PremadeCompassCharDB.role = nil
        end
        for _, k in ipairs({ "autoSolo", "autoGroup" }) do
            local old = PremadeCompassCharDB[k]
            if old ~= nil then
                PremadeCompassCharDB[k .. "Dungeon"], PremadeCompassCharDB[k .. "Raid"] = old, old
                PremadeCompassCharDB[k] = nil
            end
        end
        CopyDefaults(ns.charDefaults, PremadeCompassCharDB)
        ns.char = PremadeCompassCharDB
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
    elseif cmd == "tp" then
        if arg:lower() == "scan" then
            if ns.DebugTeleport then ns.DebugTeleport() end
        elseif ns.ShowTeleport then
            ns.ShowTeleport()
        end
    elseif cmd == "role" then
        -- /pc role [m+ / raid] tank / heal / dd / spec / off (without m+/raid: both)
        local roles = { off = "off", spec = "spec", tank = "TANK", heal = "HEALER", healer = "HEALER", dd = "DAMAGER", dps = "DAMAGER" }
        local what, value = arg:lower():match("^(%S*)%s*(%S*)$")
        if value == "" then what, value = "", what end
        local keys = { [""] = { "roleDungeon", "roleRaid" }, ["m+"] = { "roleDungeon" }, raid = { "roleRaid" } }
        local role, targets = roles[value or ""], keys[what or ""]
        if role and targets then
            for _, k in ipairs(targets) do ns.char[k] = role end
            ns.Print("role m+:", ns.char.roleDungeon, "raid:", ns.char.roleRaid)
            ns.OnSettingChanged()
        else
            ns.Print("/pc role [m+ / raid] tank / heal / dd / spec / off")
        end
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
        ns.Print("/pc role [m+ / raid] tank / heal / dd / spec / off")
        ns.Print("/pc tp")
    end
end

-- AddOn compartment (minimap addon menu)
function PremadeCompass_Toggle() if ns.ToggleConfig then ns.ToggleConfig() end end
