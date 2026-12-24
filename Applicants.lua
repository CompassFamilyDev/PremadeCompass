-------------------------------------------------------------------------------
-- PremadeCompass - applicant list (people applying to MY group): hide / auto-decline by language or M+ score
-------------------------------------------------------------------------------
local ADDON, ns = ...
local L = ns.L

local declined = {} -- applicantIDs already declined by us (avoid repeating the call)
local told = {}     -- applicantID .. mode already announced in chat

-- name and score of the first member below the score (nil if none). A missing or secret score never counts.
local function BelowScore(applicantID, info, min)
    local n = info.numMembers
    if type(n) ~= "number" or not ns.Accessible(n) then return nil end
    for i = 1, n do
        local name, _, _, _, _, _, _, _, _, _, _, score = C_LFGList.GetApplicantMemberInfo(applicantID, i)
        -- no name yet = member data not loaded
        if ns.Accessible(name) and name ~= nil and ns.Accessible(score) and type(score) == "number" and score < min then
            return name, score
        end
    end
    return nil
end

local function LanguageName(lang)
    local names = ns.COUNTRYNAMES
    local loc = names and (names[GetLocale()] or names.enUS)
    return (loc and loc[lang]) or lang
end

-- true if this applicant is unwanted: the (first) member speaks a language the user wants to avoid,
-- or (Mythic+ listings) a member is below the minimum score.
-- Returns false, or true plus the member's name and the reason.
local function IsUnwanted(applicantID)
    local c = ns.AppCfg()
    local min = ns.AppMinScore()
    if not next(c.appHiddenLangs) and min == 0 then return false end
    local info = C_LFGList.GetApplicantInfo(applicantID)
    if not ns.AccessibleTable(info) then return false end
    -- only open applications; invited / declined / timed out entries stay as they are
    if info.applicationStatus ~= "applied" then return false end
    if next(c.appHiddenLangs) then
        local name = C_LFGList.GetApplicantMemberInfo(applicantID, 1)
        local lang = ns.LanguageOf(name)
        if lang ~= nil and c.appHiddenLangs[lang] == true then
            return true, name, string.format(L["language %s"], LanguageName(lang))
        end
    end
    if min > 0 then
        local name, score = BelowScore(applicantID, info, min)
        if name then return true, name, string.format(L["M+ score %d < %d"], score, min) end
    end
    return false
end

-- one chat line per applicant and action
local function Announce(applicantID, mode)
    local key = applicantID .. mode
    if not ns.db.appMessages or told[key] then return end
    local unwanted, name, reason = IsUnwanted(applicantID)
    if not unwanted then return end
    told[key] = true
    local text = mode == "decline" and L["Declining %s: %s"] or L["Hiding %s: %s"]
    ns.Print(string.format(text, ns.Accessible(name) and tostring(name) or "?", reason))
end

-- Second safety net, independent of the list/redraw logic: every applicant row that Blizzard draws is
-- made invisible (alpha 0, no mouse) if its applicant is unwanted, and restored otherwise (rows are reused).
local function FindRow(frame, applicantID)
    local p = frame
    for _ = 1, 4 do
        if not p then break end
        if p.applicantID == applicantID then return p end
        p = p.GetParent and p:GetParent() or nil
    end
    return frame -- fallback: direct parent of the member frame
end

local function HideRow(row, applicantID)
    local db = ns.db
    local mode = db and ns.AppCfg().appMode
    local hide = db and mode ~= "off" and not ns.IsRestricted() and IsUnwanted(applicantID)
    row:SetAlpha(hide and 0 or 1)
    if row.EnableMouse then row:EnableMouse(not hide) end
    if hide then Announce(applicantID, mode) end
    if hide and mode == "decline" and not declined[applicantID] then
        declined[applicantID] = true
        C_LFGList.DeclineApplicant(applicantID)
    end
    return hide
end

function ns.RowFilter(member, applicantID)
    local frame = member and member.GetParent and member:GetParent()
    if not frame then return end
    local row = FindRow(frame, applicantID)
    if not row.SetAlpha then return end
    local hide = HideRow(row, applicantID)
    if ns.db and ns.db.debug then
        ns.Print("row check (member hook):", applicantID, "hidden:", tostring(hide))
    end
end

-- Sweep: walk the rows the viewer's scroll box currently shows and hide the unwanted ones.
-- Does not depend on which Blizzard function drew them.
local function SweepRows(viewer)
    local box = viewer and viewer.ScrollBox
    if type(box) ~= "table" or type(box.ForEachFrame) ~= "function" then return end
    local n, found, hidden = 0, 0, 0
    box:ForEachFrame(function(frame)
        n = n + 1
        local id = frame.applicantID
        if not id and frame.GetElementData then
            local d = frame:GetElementData()
            if type(d) == "table" then id = d.applicantID or d.id or d[1] else id = d end
        end
        if type(id) == "number" and frame.SetAlpha then
            found = found + 1
            if HideRow(frame, id) then hidden = hidden + 1 end
        elseif ns.db and ns.db.debug and not ns.sweepDumped then
            ns.sweepDumped = true
            local keys = {}
            for k in pairs(frame) do if type(k) == "string" then keys[#keys + 1] = k end end
            table.sort(keys)
            ns.Print("row without applicant id; fields:", table.concat(keys, ",", 1, math.min(#keys, 25)))
        end
    end)
    if ns.db and ns.db.debug then ns.Print("sweep: rows", n, "with id", found, "hidden", hidden) end
end
ns.SweepRows = SweepRows

local busy = false

-- remove unwanted applicants from viewer.applicants and redraw; returns true if the list changed
local function Apply(viewer)
    local db = ns.db
    if busy or not db or ns.AppCfg().appMode == "off" or type(viewer.applicants) ~= "table" then return end
    if ns.IsRestricted() then return end
    local keep, changed = {}, false
    ns.Debug("applicant filter: checking", #viewer.applicants)
    for _, id in ipairs(viewer.applicants) do
        if IsUnwanted(id) then
            changed = true
            Announce(id, ns.AppCfg().appMode)
            if ns.AppCfg().appMode == "decline" and not declined[id] then
                declined[id] = true
                C_LFGList.DeclineApplicant(id)
            end
        else
            keep[#keep + 1] = id
        end
    end
    if changed then
        viewer.applicants = keep
        busy = true
        local ok, err = pcall(LFGListApplicationViewer_UpdateResults, viewer)
        busy = false -- never stay locked, even if the redraw fails
        if C_Timer and C_Timer.After then C_Timer.After(0, function() SweepRows(viewer) end) end
        if not ok and not ns.redrawReported then
            ns.redrawReported = true
            ns.Print("applicant redraw failed:", tostring(err))
        end
    end
end

-- redraws that did not come through UpdateResultList (status events): check again one frame later,
-- outside of Blizzard's own call, then filter and redraw
local function Recheck(viewer)
    if busy or not ns.db or ns.AppCfg().appMode == "off" or type(viewer.applicants) ~= "table" then return end
    if C_Timer and C_Timer.After then C_Timer.After(0, function() SweepRows(viewer) end) end
    for _, id in ipairs(viewer.applicants) do
        if IsUnwanted(id) then
            C_Timer.After(0, function() Apply(viewer) end)
            return
        end
    end
end

-- /pc applicants: shows how each applicant is judged, for troubleshooting
function ns.DebugApplicants()
    local viewer = LFGListFrame and LFGListFrame.ApplicationViewer
    local ids = (ns.RawGetApplicants or C_LFGList.GetApplicants or function() return {} end)() or {}
    ns.Print("mode:", ns.AppCfg().appMode, "restricted:", tostring(ns.IsRestricted()), "list size:",
        viewer and type(viewer.applicants) == "table" and #viewer.applicants or "n/a", "api size:", #ids)
    for _, id in ipairs(ids) do
        local info = C_LFGList.GetApplicantInfo(id)
        local ok = ns.AccessibleTable(info)
        local name = ok and C_LFGList.GetApplicantMemberInfo(id, 1)
        local lang = type(name) == "string" and ns.LanguageOf(name) or nil
        local score = ok and select(12, C_LFGList.GetApplicantMemberInfo(id, 1))
        ns.Print(id, "status:", ok and tostring(info.applicationStatus) or "no access", "pending:",
            ok and tostring(info.pendingApplicationStatus) or "-", "name:", ok and ns.Accessible(name) and tostring(name) or "?",
            "lang:", tostring(lang), "score:", ns.Accessible(score) and tostring(score) or "?",
            "min:", ns.AppMinScore(), "unwanted:", tostring(IsUnwanted(id)))
    end
end

-- Replacement group finder lists (EllesmereUI) build their applicant list straight from C_LFGList.GetApplicants()
-- and hide Blizzard's rows, so nothing done to Blizzard's rows reaches the player. Only when such an addon is loaded
-- the API call itself hands back the list without the unwanted applicants. Anything unexpected (secret values,
-- restricted state, no table) returns the original result untouched.
local function InstallApplicantsApiFilter()
    if ns.RawGetApplicants or not (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUIGroupFinder")) then return end
    local raw = C_LFGList and C_LFGList.GetApplicants
    if type(raw) ~= "function" then return end
    ns.RawGetApplicants = raw
    C_LFGList.GetApplicants = function(...)
        local ids = raw(...)
        local db = ns.db
        if type(ids) ~= "table" or not db or ns.AppCfg().appMode == "off" or not ns.AccessibleTable(ids) then return ids end
        if ns.IsRestricted() then return ids end
        local ok, out = pcall(function()
            local keep = {}
            for _, id in ipairs(ids) do
                if type(id) ~= "number" then return ids end
                if IsUnwanted(id) then
                    Announce(id, ns.AppCfg().appMode)
                    if ns.AppCfg().appMode == "decline" and not declined[id] then
                        declined[id] = true
                        C_LFGList.DeclineApplicant(id)
                    end
                else
                    keep[#keep + 1] = id
                end
            end
            return keep
        end)
        if ok and type(out) == "table" then return out end
        return ids
    end
    ns.Debug("applicant list: EllesmereUI Group Finder detected, C_LFGList.GetApplicants filtered")
end

-- re-run after a setting change
function ns.RefreshApplicants()
    if ns.RawGetApplicants and C_LFGList.RefreshApplicants then pcall(C_LFGList.RefreshApplicants) end
    local viewer = LFGListFrame and LFGListFrame.ApplicationViewer
    if viewer and (not viewer.IsVisible or viewer:IsVisible()) and LFGListApplicationViewer_UpdateResultList then
        LFGListApplicationViewer_UpdateResultList(viewer)
        -- redraw from the (possibly unfiltered) list, so people hidden earlier come back
        if LFGListApplicationViewer_UpdateResults then LFGListApplicationViewer_UpdateResults(viewer) end
        SweepRows(viewer)
    end
end

ns.OnReady(function()
    -- applicant IDs start again with every new listing: forget the old ones when mine is gone
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    ev:SetScript("OnEvent", ns.Safe(function()
        if not C_LFGList.HasActiveEntryInfo() then wipe(declined); wipe(told) end
    end))
    InstallApplicantsApiFilter()
    if not (LFGListApplicationViewer_UpdateResultList and LFGListApplicationViewer_UpdateResults) then
        ns.Debug("applicant viewer functions not found - applicant filter disabled")
        return
    end
    hooksecurefunc("LFGListApplicationViewer_UpdateResultList", ns.Safe(function(v) Apply(v); if C_Timer and C_Timer.After then C_Timer.After(0, function() SweepRows(v) end) end end))
    -- also catch redraws that do not go through UpdateResultList (applicant status events)
    hooksecurefunc("LFGListApplicationViewer_UpdateResults", ns.Safe(Recheck))
end)
