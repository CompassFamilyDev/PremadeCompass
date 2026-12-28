-------------------------------------------------------------------------------
-- PremadeCompass - applicant list (people applying to MY group): hide / auto-decline by language or M+ score
--
-- Rule: never write into Blizzard's frames or functions here (no viewer.applicants, no replaced C_LFGList
-- functions, no calls to the viewer's update functions). Any of that taints the group finder, and Blizzard's
-- own code then errors on secret values. Rows are only hidden with widget calls.
-------------------------------------------------------------------------------
local ADDON, ns = ...
local L = ns.L

local declined = {} -- applicantIDs already declined by us (avoid repeating the call)
local told = {}     -- applicantID .. mode already announced in chat
local covers = {}   -- row -> our own frame that swallows clicks while the row is hidden

-- the row is only invisible, its buttons would still react: put a click catcher on top
local function Cover(row, hide)
    local c = covers[row]
    if not c then
        if not hide or not row.GetFrameLevel then return end
        c = CreateFrame("Frame", nil, row)
        c:SetAllPoints()
        c:EnableMouse(true)
        covers[row] = c
    end
    if hide then c:SetFrameLevel(row:GetFrameLevel() + 20) end
    c:SetShown(hide and true or false)
end

-- DeclineApplicant only works straight from a click (the game blocks it from events and timers), so it is
-- called in one place: our button. One applicant per click.
local refused = false
local watch = CreateFrame("Frame")
watch:RegisterEvent("ADDON_ACTION_BLOCKED")
watch:SetScript("OnEvent", function(_, _, addon, func)
    if addon == ADDON and tostring(func):find("DeclineApplicant") then refused = true end
end)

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
    Cover(row, hide)
    if hide then Announce(applicantID, "hide") end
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

-- EllesmereUI draws its own applicant list on top of Blizzard's (frames with .applicantID and .lines).
-- Those are EllesmereUI's frames, so hiding them cannot taint the group finder. Only rows we hid are
-- switched back, so EllesmereUI's own fading of rows stays as it is.
local hidden, hooked = {}, {}
local function FilterBlock(block)
    local db, id = ns.db, block.applicantID
    local hide = db and type(id) == "number" and ns.AppCfg().appMode ~= "off" and not ns.IsRestricted() and IsUnwanted(id)
    if hide then
        hidden[block] = true
        block:SetAlpha(0)
        Cover(block, true)
        Announce(id, "hide")
    elseif hidden[block] then
        hidden[block] = nil
        block:SetAlpha(1)
        Cover(block, false)
    end
end

local function SweepBlocks(frame, depth)
    if type(frame.lines) == "table" and (type(frame.applicantID) == "number" or hidden[frame]) then
        if not hooked[frame] then
            hooked[frame] = true
            -- EllesmereUI ends every repaint with SetShown: filter again right then, without a flicker
            hooksecurefunc(frame, "SetShown", ns.Safe(FilterBlock))
        end
        FilterBlock(frame)
    elseif depth < 4 and frame.GetChildren then
        for _, child in ipairs({ frame:GetChildren() }) do SweepBlocks(child, depth + 1) end
    end
end

-- unwanted applicants that still wait for an answer (empty unless the mode is "decline")
local function Waiting()
    local out, db = {}, ns.db
    if not db or ns.AppCfg().appMode ~= "decline" or ns.IsRestricted() then return out end
    if LFGListUtil_IsEntryEmpowered and not LFGListUtil_IsEntryEmpowered() then return out end
    local ids = C_LFGList.GetApplicants and C_LFGList.GetApplicants()
    if not ns.AccessibleTable(ids) then return out end
    for _, id in ipairs(ids) do
        if type(id) == "number" and not declined[id] and IsUnwanted(id) then out[#out + 1] = id end
    end
    return out
end

local button
local function UpdateButton()
    if not button then return end
    local n = #Waiting()
    button.label:SetText(string.format(L["Decline unwanted (%d)"], n))
    button:SetWidth((button.label:GetStringWidth() or 150) + 20)
    -- left of the PremadeCompass button above the window: covers nothing of the list
    button:ClearAllPoints()
    if ns.headerButton then
        button:SetPoint("RIGHT", ns.headerButton, "LEFT", -4, 0)
    else
        button:SetPoint("BOTTOMRIGHT", PVEFrame or button:GetParent(), "TOPRIGHT", -4, 1)
    end
    button:SetShown(n > 0)
end

local function OnClick()
    local id = Waiting()[1]
    if not id then UpdateButton() return end
    Announce(id, "decline")
    -- mark first: the game fires the applicant event inside the call
    declined[id] = true
    refused = false
    C_LFGList.DeclineApplicant(id)
    if refused then declined[id] = nil end
    UpdateButton()
end

local function CreateButton(viewer)
    button = CreateFrame("Button", "PremadeCompassDecline", viewer) -- shows and hides with the applicant list
    button:SetSize(170, 20)
    button:SetFrameStrata("HIGH")
    button:SetClampedToScreen(true)
    ns.HeaderStyle(button)
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.label:SetPoint("CENTER")
    button:SetScript("OnClick", ns.Safe(OnClick))
    button:Hide()
end

-- announce from the API list, so applicants scrolled out of view are reported too
local function Process()
    local db = ns.db
    if db and ns.AppCfg().appMode ~= "off" and not ns.IsRestricted() then
        local ids = C_LFGList.GetApplicants and C_LFGList.GetApplicants()
        if ns.AccessibleTable(ids) then
            for _, id in ipairs(ids) do
                if type(id) == "number" and not declined[id] and IsUnwanted(id) then Announce(id, "hide") end
            end
        end
    end
    UpdateButton()
end

-- one frame later, after Blizzard has drawn its rows
local queued = false
local function Queue()
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        local viewer = LFGListFrame and LFGListFrame.ApplicationViewer
        if viewer then SweepRows(viewer) end
    end)
end

-- /pc applicants: shows how each applicant is judged, for troubleshooting
function ns.DebugApplicants()
    local viewer = LFGListFrame and LFGListFrame.ApplicationViewer
    local ids = (C_LFGList.GetApplicants and C_LFGList.GetApplicants()) or {}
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

-- re-run after a setting change
function ns.RefreshApplicants()
    Process()
    Queue()
end

ns.OnReady(function()
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("LFG_LIST_ACTIVE_ENTRY_UPDATE")
    ev:RegisterEvent("LFG_LIST_APPLICANT_LIST_UPDATED")
    ev:RegisterEvent("LFG_LIST_APPLICANT_UPDATED")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED") -- hides the button while fighting
    -- nothing is filtered while restricted (combat, boss, keystone): catch up as soon as that ends
    for _, name in ipairs({ "PLAYER_REGEN_ENABLED", "ENCOUNTER_END", "CHALLENGE_MODE_COMPLETED", "ADDON_RESTRICTION_STATE_CHANGED" }) do
        pcall(ev.RegisterEvent, ev, name) -- an unknown event name would raise
    end
    ev:SetScript("OnEvent", ns.Safe(function(_, event)
        if event == "LFG_LIST_ACTIVE_ENTRY_UPDATE" then
            -- applicant IDs start again with every new listing: forget the old ones when mine is gone
            if not C_LFGList.HasActiveEntryInfo() then wipe(declined); wipe(told) end
            return
        end
        Process()
        Queue()
    end))
    if LFGListApplicationViewer_UpdateResultList then
        hooksecurefunc("LFGListApplicationViewer_UpdateResultList", ns.Safe(function() Process(); Queue() end))
    end
    local viewer = LFGListFrame and LFGListFrame.ApplicationViewer
    if viewer then CreateButton(viewer) end
    if viewer and C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUIGroupFinder") then
        -- runs only while the viewer is visible; EllesmereUI builds its rows a frame after the events
        local watcher, wait = CreateFrame("Frame", nil, viewer), 0
        watcher:SetScript("OnUpdate", ns.Safe(function(_, elapsed)
            wait = wait + elapsed
            if wait < 0.1 then return end
            wait = 0
            SweepBlocks(viewer, 0)
        end))
    end
    -- redraws of the list (opening, sorting, scrolling is covered by the member hook in Flags.lua)
    if LFGListApplicationViewer_UpdateResults then
        hooksecurefunc("LFGListApplicationViewer_UpdateResults", ns.Safe(Queue))
    end
end)
