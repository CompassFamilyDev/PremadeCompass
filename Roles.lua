-------------------------------------------------------------------------------
-- PremadeCompass - saved role: preset it in the sign-up dialog and in the group's role check,
-- and (if wished) confirm both automatically. Holding Shift leaves the dialog open.
-------------------------------------------------------------------------------
local ADDON, ns = ...
local L = ns.L

local refused = false -- Blizzard blocked an automatic confirm: stay manual for this session

-- the role to sign up with as tank, healer, dps (nil = no saved role, or this class cannot play it)
local function SavedRole(activityID)
    local ai = activityID and C_LFGList.GetActivityInfoTable(activityID)
    if not ns.AccessibleTable(ai) then return nil end
    -- only dungeons and raids; PvP, quests and custom groups stay untouched
    local area = (ai.categoryID == ns.DUNGEON_CATEGORY and "Dungeon") or (ai.categoryID == ns.RAID_CATEGORY and "Raid")
    local role = area and ns.char and ns.char["role" .. area]
    if role == "spec" then
        local spec = GetSpecialization and GetSpecialization()
        role = spec and GetSpecializationRole(spec) or nil
    end
    if role ~= "TANK" and role ~= "HEALER" and role ~= "DAMAGER" then return nil end
    local tank, healer, dps = C_LFGList.GetAvailableRoles()
    local can = { TANK = tank, HEALER = healer, DAMAGER = dps }
    if not can[role] then return nil end
    return role == "TANK", role == "HEALER", role == "DAMAGER", area
end

local function Store(tank, healer, dps)
    local leader = GetLFGRoles()
    SetLFGRoles(leader, tank, healer, dps)
end

-- own sign-up ("Sign Up" on a group): this runs inside the player's click, so no timer here
local function OnApplicationDialog(dialog)
    local tank, healer, dps, area = SavedRole(dialog.activityID)
    if tank == nil then return end
    Store(tank, healer, dps)
    dialog.TankButton.CheckButton:SetChecked(tank)
    dialog.HealerButton.CheckButton:SetChecked(healer)
    dialog.DamagerButton.CheckButton:SetChecked(dps)
    if LFGListApplicationDialog_UpdateValidState then LFGListApplicationDialog_UpdateValidState(dialog) end
    if not ns.char["autoSolo" .. area] or refused or IsShiftKeyDown() then return end
    if dialog.SignUpButton:IsEnabled() then dialog.SignUpButton:Click() end
end

-- the group leader signs the party up: every member gets a role check
local function OnRoleCheck()
    -- only for premade groups; dungeon finder and battleground queues stay untouched
    local isPremade, activityID = C_LFGList.GetRoleCheckInfo()
    if not isPremade then return end
    local tank, healer, dps, area = SavedRole(activityID)
    if tank == nil then return end
    Store(tank, healer, dps)
    for button, on in pairs({ [LFDRoleCheckPopupRoleButtonTank] = tank, [LFDRoleCheckPopupRoleButtonHealer] = healer,
                              [LFDRoleCheckPopupRoleButtonDPS] = dps }) do
        if button.checkButton then button.checkButton:SetChecked(on) end
    end
    if LFDRoleCheckPopup_UpdateAcceptButton then LFDRoleCheckPopup_UpdateAcceptButton() end
    if not ns.char["autoGroup" .. area] or refused or IsShiftKeyDown() then return end
    if CompleteLFGRoleCheck(true) then StaticPopupSpecial_Hide(LFDRoleCheckPopup) end
end

ns.OnReady(function()
    local watch = CreateFrame("Frame")
    watch:RegisterEvent("ADDON_ACTION_BLOCKED")
    watch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    watch:SetScript("OnEvent", ns.Safe(function(_, _, addon, func)
        func = tostring(func)
        if addon == ADDON and (func:find("ApplyToGroup") or func:find("CompleteLFGRoleCheck") or func:find("SetLFGRoles")) then
            refused = true
            ns.Print(L["Blizzard blocked the automatic sign-up. Please confirm by hand."], func)
        end
    end))
    if LFGListApplicationDialog then LFGListApplicationDialog:HookScript("OnShow", ns.Safe(OnApplicationDialog)) end
    if LFDRoleCheckPopup then LFDRoleCheckPopup:HookScript("OnShow", ns.Safe(OnRoleCheck)) end
end)
