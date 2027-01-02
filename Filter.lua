-------------------------------------------------------------------------------
-- PremadeCompass - group list filter (UI filters, seller/spam filter)
--
-- NOTE: Blizzard protects group names/comments, so no text matching here:
-- the seller filter uses a leader block list, one-listing-per-leader, etc.
-------------------------------------------------------------------------------
local ADDON, ns = ...
local L = ns.L

local raw = {}                 -- unfiltered result ids of the last search
local missed                   -- a search came in while restricted: raw is outdated
ns.stats = { before = 0, after = 0, blocked = 0, spam = 0, activity = 0, full = 0 }

-- helpers ---------------------------------------------------------------------
local function MyRole()
    local spec = GetSpecialization and GetSpecialization()
    return spec and GetSpecializationRole(spec) or nil
end

-- roles I need places for: my whole party (e.g. 1 tank + 1 dps), or just my own role when solo
local function PartyRoles()
    local need = { TANK = 0, HEALER = 0, DAMAGER = 0 }
    local mine = MyRole()
    if IsInGroup() then
        local prefix, n = "party", GetNumSubgroupMembers()
        if IsInRaid() then prefix, n = "raid", GetNumGroupMembers() end
        local total = 1
        for i = 1, n do
            local unit = prefix .. i
            if UnitExists(unit) and not UnitIsUnit(unit, "player") then
                local r = UnitGroupRolesAssigned(unit)
                if need[r] then need[r] = need[r] + 1 end
                total = total + 1
            end
        end
        local me = UnitGroupRolesAssigned("player")
        if not need[me] then me = mine end
        if need[me] then need[me] = need[me] + 1 end
    elseif mine and need[mine] then
        need[mine] = 1
    else
        return nil
    end
    return need
end

local ROLE_REMAINING = { TANK = "TANK_REMAINING", HEALER = "HEALER_REMAINING", DAMAGER = "DAMAGER_REMAINING" }

local DECLINED_STATES = { declined = true, declined_delisted = true, declined_full = true }

local function IsDeclined(resultID, info)
    local _, status = C_LFGList.GetApplicationInfo(resultID)
    if DECLINED_STATES[status] then return true end
    local guid = info.partyGUID
    local remembered = LFGListFrame and LFGListFrame.declines
    return remembered ~= nil and guid ~= nil and ns.Accessible(guid) and remembered[guid] ~= nil
end

-- true if I applied to / was invited by this group
local function IsApplication(resultID)
    local _, status, pending = C_LFGList.GetApplicationInfo(resultID)
    return pending == true or (status ~= nil and status ~= "none")
end

-- activity of a search result (first entry of activityIDs, or the old single activityID)
function ns.ActivityOf(info)
    local ids = info.activityIDs
    if ns.AccessibleTable(ids) then
        local a = ids[1]
        if type(a) == "number" and ns.Accessible(a) then return a end
    end
    local a = info.activityID
    if type(a) == "number" and ns.Accessible(a) then return a end
    return nil
end

-- raid difficulty of an activity: 14 normal, 15 heroic, 16 mythic (nil if it cannot be told)
local DIFF_BY_NAME
local function DifficultyNames()
    if DIFF_BY_NAME then return DIFF_BY_NAME end
    DIFF_BY_NAME = { normal = 14, heroic = 15, mythic = 16 }
    if GetDifficultyInfo then
        for _, id in ipairs({ 14, 15, 16 }) do
            local name = GetDifficultyInfo(id)
            if type(name) == "string" and ns.Accessible(name) then DIFF_BY_NAME[name:lower()] = id end
        end
    end
    return DIFF_BY_NAME
end

function ns.RaidDifficulty(ai)
    if type(ai) ~= "table" then return nil end
    local d = ai.difficultyID
    if d == 14 or d == 15 or d == 16 then return d end
    if ai.isMythicActivity then return 16 end
    if type(ai.fullName) == "string" then
        local suffix = ai.fullName:match("%((.-)%)%s*$")
        if suffix then return DifficultyNames()[suffix:lower()] end
    end
    return nil
end

-- group with no free place: member count reached the maximum, or no role has a place left
local function IsFull(resultID, info, ai)
    local maxPlayers, members = ai.maxNumPlayers, info.numMembers
    if type(maxPlayers) == "number" and maxPlayers > 0 and type(members) == "number" and members >= maxPlayers then
        return true
    end
    local counts = C_LFGList.GetSearchResultMemberCounts(resultID)
    if ns.AccessibleTable(counts) then
        local t, h, d = counts.TANK_REMAINING, counts.HEALER_REMAINING, counts.DAMAGER_REMAINING
        if type(t) == "number" and type(h) == "number" and type(d) == "number" and t + h + d == 0 then return true end
    end
    return false
end

-- places per role in a dungeon group
local DUNGEON_PLACES = { TANK = 1, HEALER = 1, DAMAGER = 3 }

-- true if the group's members per role are inside the chosen ranges. need = places I need in a dungeon
-- (only with "free slot for my role"): a minimum that can never leave these places free is ignored,
-- otherwise the list would always be empty.
local function RolesMatch(resultID, roles, need)
    local counts
    for role, r in pairs(roles) do
        if r.on and (r.min or r.max) then
            counts = counts or C_LFGList.GetSearchResultMemberCounts(resultID)
            if not ns.AccessibleTable(counts) then return true end
            local n = counts[role]
            if type(n) == "number" and ns.Accessible(n) then
                local mine = need and need[role] or 0
                local impossible = mine > 0 and r.min and r.min + mine > DUNGEON_PLACES[role]
                if r.min and n < r.min and not impossible then return false end
                if r.max and n > r.max then return false end
            end
        end
    end
    return true
end

-- main predicate ---------------------------------------------------------------------
local function ShouldKeep(resultID, info, ctx)
    local db = ns.db
    if IsApplication(resultID) and not IsDeclined(resultID, info) then return true end

    -- groups that were taken off the list ("removed from the list") are of no use
    if ns.Accessible(info.isDelisted) and info.isDelisted then return false end

    local act = ns.ActivityOf(info)
    local ai = act and C_LFGList.GetActivityInfoTable(act)
    local isDungeon = ai and ai.categoryID == ns.DUNGEON_CATEGORY
    local isRaid = ai and ai.categoryID == ns.RAID_CATEGORY
    local c = ns.Cat(ai and ai.categoryID) -- seller / language settings of this category

    local leader = info.leaderName
    local leaderOk = type(leader) == "string" and ns.Accessible(leader)

    -- seller / spam
    if c.hideBlocked and leaderOk and db.blocked[leader] then
        ctx.stats.blocked = ctx.stats.blocked + 1
        return false
    end
    if c.dedupeLeader and leaderOk and ctx.newestByLeader[leader] ~= resultID then
        ctx.stats.spam = ctx.stats.spam + 1
        return false
    end
    if c.hideExpert and Enum.LFGEntryGeneralPlaystyle
       and info.generalPlaystyle == Enum.LFGEntryGeneralPlaystyle.Expert then
        return false
    end

    -- dungeons: only the chosen season dungeons, whatever the difficulty
    if next(db.dungeonShow) and isDungeon then
        if not db.dungeonShow[ns.PlainName(ai.fullName)] then
            ctx.stats.activity = ctx.stats.activity + 1
            return false
        end
    end

    -- raids: chosen raid(s), difficulty and number of bosses already killed
    if isRaid then
        if next(db.raidShow) and not db.raidShow[ns.GroupKey(act, ai)] then
            ctx.stats.activity = ctx.stats.activity + 1
            return false
        end
        if next(db.raidDiff) then
            local d = ns.RaidDifficulty(ai)
            if d and not db.raidDiff[d] then
                ctx.stats.activity = ctx.stats.activity + 1
                return false
            end
        end
        if db.bossFresh or db.bossMin > 0 or db.bossMax > 0 then
            local killed = C_LFGList.GetSearchResultEncounterInfo(resultID)
            if killed == nil then killed = {} end
            if ns.AccessibleTable(killed) then
                local n = #killed
                if db.bossFresh and n > 0 then return false end
                if db.bossMin > 0 and n < db.bossMin then return false end
                if db.bossMax > 0 and n > db.bossMax then return false end
            end
        end
    end

    -- full groups (all places taken)
    if db.hideFull and ai and IsFull(resultID, info, ai) then
        ctx.stats.full = ctx.stats.full + 1
        return false
    end

    -- how many tanks / healers / damage dealers the group already has
    if (isDungeon or isRaid) and not RolesMatch(resultID, c.roles, isDungeon and db.needMyRole and ctx.need) then
        return false
    end

    -- regular filters
    if db.hideDeclined and IsDeclined(resultID, info) then return false end
    if db.minScore > 0 and isDungeon and (info.leaderOverallDungeonScore or 0) < db.minScore then return false end
    if db.maxAge > 0 and (info.age or 0) > db.maxAge * 60 then return false end
    if db.needVoice and (info.voiceChat == nil or info.voiceChat == "") then return false end
    if db.autoAcceptOnly and not info.autoAccept then return false end
    if db.ilvlOk and (info.requiredItemLevel or 0) > ctx.myIlvl then return false end
    if db.needMyRole and ctx.need then
        local counts = C_LFGList.GetSearchResultMemberCounts(resultID)
        if ns.AccessibleTable(counts) then
            for role, n in pairs(ctx.need) do
                if n > 0 and (counts[ROLE_REMAINING[role]] or 0) < n then return false end
            end
        end
    end
    if next(c.hiddenLangs) and leaderOk then
        local lang = ns.LanguageOf(leader)
        if lang and c.hiddenLangs[lang] then return false end
    end

    return true
end

local function GetInfo(resultID)
    if type(resultID) ~= "number" or not ns.Accessible(resultID) then return nil end
    if not C_LFGList.HasSearchResultInfo(resultID) then return nil end
    local info = C_LFGList.GetSearchResultInfo(resultID)
    if not ns.AccessibleTable(info) then return nil end
    return info
end

local function FilterList(list)
    local db = ns.db
    local ctx = {
        role = MyRole(),
        need = PartyRoles(),
        myIlvl = select(2, GetAverageItemLevel()) or 0,
        newestByLeader = {},
        stats = { blocked = 0, spam = 0, activity = 0, full = 0 },
    }
    local infos = {}
    for _, id in ipairs(list) do
        local info = GetInfo(id)
        if info then
            infos[id] = info
            local l = info.leaderName
            if type(l) == "string" and ns.Accessible(l) and type(info.age) == "number" then
                local cur = ctx.newestByLeader[l]
                if not cur or info.age < infos[cur].age then ctx.newestByLeader[l] = id end
            end
        end
    end

    local out = {}
    for _, id in ipairs(list) do
        local info = infos[id]
        local keep = true
        if info then
            local ok, res = pcall(ShouldKeep, id, info, ctx)
            if ok then keep = res else ns.Debug("filter error", res) end
        end
        if keep then out[#out + 1] = id end
    end

    if db.sortMode == "newest" then
        table.sort(out, function(a, b)
            local ia, ib = infos[a], infos[b]
            local x, y = ia and ia.age or 0, ib and ib.age or 0
            if x ~= y then return x < y end
            return a < b
        end)
    elseif db.sortMode == "score" then
        table.sort(out, function(a, b)
            local ia, ib = infos[a], infos[b]
            local x, y = ia and ia.leaderOverallDungeonScore or 0, ib and ib.leaderOverallDungeonScore or 0
            if x ~= y then return x > y end
            return a < b
        end)
    end
    ns.stats.blocked, ns.stats.spam, ns.stats.activity, ns.stats.full = ctx.stats.blocked, ctx.stats.spam, ctx.stats.activity, ctx.stats.full
    return out
end

-- hand the filtered list to Blizzard's list and redraw it
local function Publish(results)
    local panel = LFGListFrame.SearchPanel
    -- Blizzard's redraw needs these; they only exist once a search has run
    if type(panel.results) ~= "table" or type(panel.applications) ~= "table" then return end
    local shown = {}
    for _, id in ipairs(results) do shown[id] = true end
    local count = #results
    for _, id in ipairs(panel.applications or {}) do
        if not shown[id] then count = count + 1 end -- pending applications stay listed
    end
    panel.results = results
    panel.totalResults = count
    ns.touchedList = true
    LFGListSearchPanel_UpdateResults(panel)
    if ns.UpdateStatus then ns.UpdateStatus() end
end

function ns.Refilter()
    if not ns.db or not LFGListFrame or not LFGListFrame.SearchPanel then return end
    if ns.IsRestricted() then return end
    if missed then
        local src = LFGListFrame.SearchPanel.results
        if ns.AccessibleTable(src) then
            raw, missed = {}, false
            for i, id in ipairs(src) do raw[i] = id end
        end
    end
    if #raw == 0 and type(LFGListFrame.SearchPanel.applications) ~= "table" then return end
    local list = {}
    for _, id in ipairs(raw) do
        if C_LFGList.HasSearchResultInfo(id) then list[#list + 1] = id end
    end
    ns.stats.before = #list
    if not ns.db.filterEnabled then
        ns.stats.after = #list
        Publish(list)
        return
    end
    local out = FilterList(list)
    ns.stats.after = #out
    Publish(out)
end

local function OnUpdateResultList(panel)
    if not ns.db then return end
    if ns.IsRestricted() then missed = true return end
    local src = panel.results
    if type(src) ~= "table" then return end
    missed = false
    raw = {}
    for i, id in ipairs(src) do raw[i] = id end
    ns.stats.before = #raw
    if not ns.db.filterEnabled or #raw == 0 then
        ns.stats.after = #raw
        if ns.UpdateStatus then ns.UpdateStatus() end
        return
    end
    local out = FilterList(raw)
    ns.stats.after = #out
    Publish(out)
end

-- Shift+Alt+click toggles the block state of a leader
local handledAt -- time of the last click done through Blizzard's row (so the fallback below skips it)

local function ToggleBlock(resultID)
    local leader = ns.LeaderOf(resultID)
    if not leader then return end
    local db = ns.db
    if db.blocked[leader] then
        db.blocked[leader] = nil
        ns.Print(L["unblocked:"], leader)
    else
        db.blocked[leader] = true
        ns.Print(L["blocked:"], leader)
    end
    ns.OnSettingChanged()
end

local function OnEntryClick(self)
    if not (IsShiftKeyDown() and IsAltKeyDown()) then return end
    handledAt = GetTime()
    ToggleBlock(self.resultID)
end

-- Replacement group lists (EllesmereUI Group Finder) draw their own rows and never call Blizzard's click handler.
-- Their rows carry the search result ID, so a Shift+Alt mouse release over such a row blocks its leader as well.
local function MouseFrame()
    if GetMouseFoci then
        local t = GetMouseFoci()
        return type(t) == "table" and t[1] or nil
    end
    return GetMouseFocus and GetMouseFocus() or nil
end

local function SetupReplacementListClicks()
    if not (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUIGroupFinder")) then return end
    local f = CreateFrame("Frame")
    f:RegisterEvent("GLOBAL_MOUSE_UP")
    f:SetScript("OnEvent", ns.Safe(function(_, _, button)
        if button ~= "LeftButton" or not (IsShiftKeyDown() and IsAltKeyDown()) then return end
        local t0 = GetTime()
        C_Timer.After(0, function()
            if handledAt == t0 or (handledAt and math.abs(handledAt - t0) < 0.05) then return end
            local fr = MouseFrame()
            for _ = 1, 3 do
                if not fr then return end
                local id = type(fr) == "table" and fr.resultID
                if type(id) == "number" then handledAt = GetTime(); ToggleBlock(id); return end
                fr = fr.GetParent and fr:GetParent() or nil
            end
        end)
    end))
end

-- a group that fills up or is removed after the search ran: filter again (once, a moment after the last change)
local pendingRefilter
local function QueueRefilter()
    if pendingRefilter then return end
    pendingRefilter = true
    C_Timer.After(0.4, function()
        pendingRefilter = false
        if ns.db and ns.db.filterEnabled then ns.Refilter() end
    end)
end

-- Rows that were drawn by add-on code are "tainted". When Blizzard updates such a row while search data is
-- secret (boss fight, running keystone, PvP match), its own code errors. So take those rows away just
-- before such a restriction starts, and filter again when it is over.
local SECRET_KINDS = { "Encounter", "ChallengeMode", "PvPMatch" }
local dropped

local function SearchDataRestricted()
    local api, kinds, states = C_RestrictedActions, Enum.AddOnRestrictionType, Enum.AddOnRestrictionState
    if not (api and api.GetAddOnRestrictionState and kinds and states) then return false end
    for _, name in ipairs(SECRET_KINDS) do
        if kinds[name] and api.GetAddOnRestrictionState(kinds[name]) ~= states.Inactive then return true end
    end
    return false
end

local function DropRows()
    local panel = LFGListFrame and LFGListFrame.SearchPanel
    if not (ns.touchedList and panel and panel.ScrollBox and panel.ScrollBox.RemoveDataProvider) then return end
    panel.ScrollBox:RemoveDataProvider()
    -- a selected group is checked without a row: Blizzard would read its secret data as well
    if panel.selectedResult ~= nil then panel.selectedResult = nil end
    ns.touchedList, dropped = false, true
end

local function OnRestriction(_, event, kind, state)
    if event == "ADDON_RESTRICTION_STATE_CHANGED" then
        local states = Enum.AddOnRestrictionState
        for _, name in ipairs(SECRET_KINDS) do
            if Enum.AddOnRestrictionType[name] == kind and state ~= states.Inactive then DropRows() return end
        end
    end
    -- over (the Combat restriction may end a moment later, so PLAYER_REGEN_ENABLED tries again)
    if dropped and not SearchDataRestricted() and not ns.IsRestricted() then
        dropped = false
        ns.Refilter()
    end
end

ns.OnReady(function()
    local watch = CreateFrame("Frame")
    pcall(watch.RegisterEvent, watch, "ADDON_RESTRICTION_STATE_CHANGED")
    watch:RegisterEvent("PLAYER_REGEN_ENABLED")
    watch:SetScript("OnEvent", ns.Safe(OnRestriction))
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("LFG_LIST_SEARCH_RESULT_UPDATED")
    ev:RegisterEvent("GROUP_ROSTER_UPDATE")
    ev:RegisterEvent("PLAYER_ROLES_ASSIGNED")
    ev:SetScript("OnEvent", ns.Safe(QueueRefilter))
    SetupReplacementListClicks()
    hooksecurefunc("LFGListSearchPanel_UpdateResultList", ns.Safe(OnUpdateResultList))
    if LFGListSearchEntry_OnClick then
        hooksecurefunc("LFGListSearchEntry_OnClick", ns.Safe(OnEntryClick))
    end
end)


-- content lists ----------------------------------------------------------------------------
ns.DUNGEON_CATEGORY = _G.GROUP_FINDER_CATEGORY_ID_DUNGEONS or 2
ns.RAID_CATEGORY = _G.GROUP_FINDER_CATEGORY_ID_RAIDS or 3

-- "Nalorakks Bau (Heroisch)" -> "Nalorakks Bau"
function ns.PlainName(fullName)
    return (fullName:gsub("%s*%b()%s*$", ""))
end

-- a dungeon / raid identity that does not depend on the difficulty
function ns.GroupKey(activityID, ai)
    local gid = ai and ai.groupFinderActivityGroupID
    return (type(gid) == "number" and gid > 0) and gid or -activityID
end

local function ActivitiesOf(categoryID, filter)
    local ok, list = pcall(C_LFGList.GetAvailableActivities, categoryID, nil, filter, "")
    return (ok and type(list) == "table") and list or {}
end

-- Mythic+ dungeons of the current season: { name = ... } sorted by name.
-- Season pool = keystone activities whose dungeon is in Blizzard's current challenge-mode map list.
function ns.SeasonDungeons()
    local season = {}
    local function Add(mapID)
        if C_ChallengeMode and C_ChallengeMode.GetMapUIInfo then
            local name = C_ChallengeMode.GetMapUIInfo(mapID)
            if type(name) == "string" and ns.Accessible(name) then season[#season + 1] = name:lower() end
        end
    end
    -- 1st choice: the season list shipped with the addon (SeasonData.lua, kept up to date by the repo's season check)
    -- unless the game already runs another season (none of the shipped dungeons is in its list)
    local shipped = ns.SEASON and ns.SEASON.dungeons or {}
    local live = {}
    for _, id in ipairs(C_ChallengeMode and C_ChallengeMode.GetMapTable and C_ChallengeMode.GetMapTable() or {}) do
        live[id] = true
    end
    local outdated = next(live) ~= nil
    for _, d in ipairs(shipped) do if live[d.id] then outdated = false end end
    if not outdated then
        for _, d in ipairs(shipped) do Add(d.id) end
    end
    -- fallback: the game's own current map list
    if #season == 0 and C_ChallengeMode and C_ChallengeMode.GetMapTable then
        for _, mapID in ipairs(C_ChallengeMode.GetMapTable() or {}) do Add(mapID) end
    end
    local function InSeason(plain)
        plain = plain:lower()
        for _, s in ipairs(season) do
            if s == plain or s:find(plain, 1, true) or plain:find(s, 1, true) then return true end
        end
        return false
    end
    local seen, all, matched = {}, {}, {}
    for _, id in ipairs(ActivitiesOf(ns.DUNGEON_CATEGORY, 0)) do
        local ai = C_LFGList.GetActivityInfoTable(id)
        if ai and ai.isMythicPlusActivity and type(ai.fullName) == "string" then
            local plain = ns.PlainName(ai.fullName)
            if not seen[plain] then
                seen[plain] = true
                all[#all + 1] = { name = plain }
                if InSeason(plain) then matched[#matched + 1] = { name = plain } end
            end
        end
    end
    local out = (#matched > 0) and matched or all
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Names (lower-case) of the raids of the newest expansion, from the Adventure Guide data.
-- The guide's tier selection is restored afterwards.
function ns.JournalRaidNames()
    if not EJ_GetNumTiers and C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "Blizzard_EncounterJournal") end
    if not (EJ_GetNumTiers and EJ_SelectTier and EJ_GetInstanceByIndex) then return nil end
    local previous = EJ_GetCurrentTier and EJ_GetCurrentTier()
    local names, tierName = {}, nil
    local ok = pcall(function()
        local tier = EJ_GetNumTiers()
        EJ_SelectTier(tier)
        tierName = select(1, EJ_GetTierInfo and EJ_GetTierInfo(tier))
        for i = 1, 40 do
            local id, name = EJ_GetInstanceByIndex(i, true)
            if not id then break end
            if type(name) == "string" and ns.Accessible(name) then names[#names + 1] = name:lower() end
        end
    end)
    if previous then pcall(EJ_SelectTier, previous) end
    return ok and names or nil, tierName
end

local function NameMatches(list, plain)
    plain = plain:lower()
    for _, n in ipairs(list) do
        if n == plain or n:find(plain, 1, true) or plain:find(n, 1, true) then return true end
    end
    return false
end

local function RaidGroupName(key, ai)
    if key > 0 and C_LFGList.GetActivityGroupInfo then
        local ok, n = pcall(C_LFGList.GetActivityGroupInfo, key)
        if ok and type(n) == "string" then return n end
    end
    return ns.PlainName(ai.fullName)
end

-- Raids of the current expansion: the raids of the newest Adventure Guide tier that have a group finder
-- entry. Fallbacks: raids flagged "current" by Blizzard, then Blizzard's recommended raids.
-- Returns { { key =, name = }, ... }
function ns.CurrentRaidGroups()
    local allIDs = ActivitiesOf(ns.RAID_CATEGORY, 0)
    local groups, order = {}, {}
    for _, id in ipairs(allIDs) do
        local ai = C_LFGList.GetActivityInfoTable(id)
        if ai and ai.categoryID == ns.RAID_CATEGORY and type(ai.fullName) == "string" then
            local key = ns.GroupKey(id, ai)
            if not groups[key] then
                groups[key] = { key = key, name = RaidGroupName(key, ai), flagged = false }
                order[#order + 1] = groups[key]
            end
            if ai.isCurrentRaidActivity then groups[key].flagged = true end
        end
    end

    -- world bosses share the raid category but are not a raid
    local WORLD = { "world boss", "weltboss", "jefe de mundo", "boss mondial", "boss mondiale", "chefe mundial", "мировой босс", "월드 보스", "世界首领", "世界王" }
    for _, g in ipairs(order) do
        local n = g.name:lower()
        for _, w in ipairs(WORLD) do if n:find(w, 1, true) then g.skip = true end end
    end
    local out = {}
    -- raid names from SeasonData.lua (journal IDs; names come from the client) ...
    local static = {}
    for _, r in ipairs(ns.SEASON and ns.SEASON.raids or {}) do
        local name = EJ_GetInstanceInfo and select(1, EJ_GetInstanceInfo(r.id))
        if type(name) ~= "string" or not ns.Accessible(name) then name = r.name and r.name[GetLocale()] end
        if type(name) == "string" and name ~= "" then static[#static + 1] = name:lower() end
    end
    -- ... and the Adventure Guide's current-season tier. If both exist, only raids found in BOTH are shown,
    -- so a too wide static list can never bring old raids back.
    local guide = ns.JournalRaidNames() or {}
    local journal = static
    if #static > 0 and #guide > 0 then
        journal = {}
        for _, n in ipairs(guide) do if NameMatches(static, n) then journal[#journal + 1] = n end end
        if #journal == 0 then journal = guide end
    elseif #static == 0 then
        journal = guide
    end
    if journal and #journal > 0 then
        for _, g in ipairs(order) do if not g.skip and NameMatches(journal, g.name) then out[#out + 1] = g end end
    end
    if #out == 0 then
        for _, g in ipairs(order) do if g.flagged and not g.skip then out[#out + 1] = g end end
    end
    if #out == 0 then
        local rec = {}
        for _, id in ipairs(ActivitiesOf(ns.RAID_CATEGORY, (Enum.LFGListFilter and Enum.LFGListFilter.Recommended) or 1)) do
            local ai = C_LFGList.GetActivityInfoTable(id)
            if ai then rec[ns.GroupKey(id, ai)] = true end
        end
        for _, g in ipairs(order) do if rec[g.key] and not g.skip then out[#out + 1] = g end end
    end
    table.sort(out, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.key < b.key end)
    return out
end

-- /pc raids: shows how the raid list was derived, for troubleshooting
function ns.DebugRaids()
    local names, tier = ns.JournalRaidNames()
    ns.Print("Adventure Guide tier:", tostring(tier), "raids:", names and #names or "n/a")
    for _, n in ipairs(names or {}) do ns.Print("  guide:", n) end
    local shown = ns.CurrentRaidGroups()
    ns.Print("shown in the Content tab:", #shown)
    for _, g in ipairs(shown) do ns.Print("  list:", g.name, g.key) end
    local flagged = 0
    for _, id in ipairs(ActivitiesOf(ns.RAID_CATEGORY, 0)) do
        local ai = C_LFGList.GetActivityInfoTable(id)
        if ai and ai.isCurrentRaidActivity then flagged = flagged + 1 end
    end
    ns.Print("activities flagged as current raid by Blizzard:", flagged)
end
