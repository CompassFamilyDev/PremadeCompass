-------------------------------------------------------------------------------
-- PremadeCompass - applicant list (people applying to MY group): hide / auto-decline by language
-------------------------------------------------------------------------------
local ADDON, ns = ...

local declined = {} -- applicantIDs already declined by us (avoid repeating the call)

-- true if the (first) member of this applicant speaks a language the user wants to avoid
local function IsUnwanted(applicantID)
    local db = ns.db
    if not next(db.appHiddenLangs) then return false end
    local info = C_LFGList.GetApplicantInfo(applicantID)
    if not ns.AccessibleTable(info) then return false end
    -- only open applications; invited / declined / timed out entries stay as they are
    if info.applicationStatus ~= "applied" then return false end
    local name = C_LFGList.GetApplicantMemberInfo(applicantID, 1)
    local lang = ns.LanguageOf(name)
    return lang ~= nil and db.appHiddenLangs[lang] == true
end

local function OnUpdateResultList(viewer)
    local db = ns.db
    if db.appMode == "off" or type(viewer.applicants) ~= "table" then return end
    if ns.IsRestricted() then return end

    local keep, changed = {}, false
    for _, id in ipairs(viewer.applicants) do
        if IsUnwanted(id) then
            changed = true
            if db.appMode == "decline" and not declined[id] then
                declined[id] = true
                C_LFGList.DeclineApplicant(id)
            end
        else
            keep[#keep + 1] = id
        end
    end
    if changed then
        viewer.applicants = keep
        LFGListApplicationViewer_UpdateResults(viewer)
    end
end

-- re-run after a setting change
function ns.RefreshApplicants()
    local viewer = LFGListFrame and LFGListFrame.ApplicationViewer
    if viewer and (not viewer.IsVisible or viewer:IsVisible()) and LFGListApplicationViewer_UpdateResultList then
        LFGListApplicationViewer_UpdateResultList(viewer)
        -- redraw from the (possibly unfiltered) list, so people hidden earlier come back
        if LFGListApplicationViewer_UpdateResults then LFGListApplicationViewer_UpdateResults(viewer) end
    end
end

ns.OnReady(function()
    if not (LFGListApplicationViewer_UpdateResultList and LFGListApplicationViewer_UpdateResults) then
        ns.Debug("applicant viewer functions not found - applicant filter disabled")
        return
    end
    hooksecurefunc("LFGListApplicationViewer_UpdateResultList", ns.Safe(OnUpdateResultList))
end)
