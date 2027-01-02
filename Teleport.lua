-------------------------------------------------------------------------------
-- PremadeCompass - teleport: a popup for the Mythic+ dungeon of the group I just joined (or filled),
-- and a window with all season teleports to choose from
--
-- Casting needs a secure button and a real click. The popup therefore is a frame of its own (never
-- attached to Blizzard's group finder), and it is only changed, shown or hidden outside of combat.
-------------------------------------------------------------------------------
local ADDON, ns = ...
local L = ns.L

-- No spell numbers in here: the teleports are looked up in the spellbook. They sit in flyout menus, and
-- the description of each one names its dungeon.
local FULL_GROUP = 5

local wanted        -- { mapID =, spellID =, name = } the popup should show (nil = hidden)
local last          -- the latest dungeon of this group, for /pc tp
local own           -- dungeon of the group listing I am part of
local announced     -- mapID already announced for this group
local popup
local picker      -- window with all teleports
local pickOpen    -- the window should be shown

local function Known(spellID)
    if C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(spellID) then return true end
    return IsPlayerSpell ~= nil and IsPlayerSpell(spellID) or false
end

local function Inside(mapID)
    return IsInInstance() and select(8, GetInstanceInfo()) == mapID
end

local requested = {}

-- all spells in the spellbook's flyout menus: { id =, text = description (lower case), known = }
local function FlyoutSpells()
    local list = {}
    local api = C_Flyout
    if not (api and api.GetNumFlyouts) then return list end
    for i = 1, api.GetNumFlyouts() do
        local flyoutID = api.GetFlyoutID(i)
        local info = flyoutID and api.GetFlyoutInfo(flyoutID)
        for slot = 1, info and info.numSlots or 0 do
            local s = api.GetFlyoutSlotInfo(flyoutID, slot)
            if s and s.spellID then
                local text = C_Spell.GetSpellDescription(s.spellID)
                if type(text) ~= "string" or text == "" then
                    -- not loaded yet: ask for it, SPELL_TEXT_UPDATE brings us back
                    -- only once: a spell without any description would otherwise be asked for again and again
                    if C_Spell.RequestLoadSpellData and not requested[s.spellID] then
                        requested[s.spellID] = true
                        C_Spell.RequestLoadSpellData(s.spellID)
                    end
                    text = ""
                end
                list[#list + 1] = { id = s.spellID, text = text:lower(), known = s.isKnown, flyout = info.name }
            end
        end
    end
    return list
end

-- words that say nothing about which dungeon is meant
local SKIP = {}
for w in ("the of and der die das den dem des von und le la les de du del el los las il lo di da do"):gmatch("%S+") do SKIP[w] = true end

-- how well a description fits a dungeon name (0 = not at all). Every word of the name has to appear; only
-- its beginning counts, because some languages bend the ending ("Tempel" / "des Tempels").
local function Score(text, name)
    if not name or name == "" then return 0 end
    name = name:lower()
    if text:find(name, 1, true) then return 1000 + #name end
    local score = 0
    for word in name:gmatch("[^%s%-:,]+") do
        if #word >= 3 and not SKIP[word] then
            local stem = word:sub(1, math.max(3, math.min(5, #word - 2)))
            if not text:find(stem, 1, true) then return 0 end
            score = score + #stem
        end
    end
    return score
end

-- the teleport spell for a dungeon (nil if the spellbook has none); names = its possible names
local function FindSpell(spells, names)
    local best, bestScore = nil, 0
    for _, spell in ipairs(spells) do
        local score = 0
        for _, name in pairs(names) do score = math.max(score, Score(spell.text, name)) end
        -- a learned one wins over an unlearned one that fits just as well
        if score > bestScore or (score > 0 and score == bestScore and spell.known and not best.known) then
            best, bestScore = spell, score
        end
    end
    return best and best.id or nil
end

-- the dungeons of the running season: { mapID =, name =, spellID = (may be nil) }
local function SeasonList()
    local ids = C_ChallengeMode and C_ChallengeMode.GetMapTable and C_ChallengeMode.GetMapTable() or {}
    if #ids == 0 then -- the game has not sent it yet: the list shipped with the addon
        ids = {}
        for _, d in ipairs(ns.SEASON and ns.SEASON.dungeons or {}) do ids[#ids + 1] = d.id end
    end
    local spells, list, seen = FlyoutSpells(), {}, {}
    for _, id in ipairs(ids) do
        local title, _, _, _, _, mapID = C_ChallengeMode.GetMapUIInfo(id)
        if mapID and not seen[mapID] then
            seen[mapID] = true
            local zone = GetRealZoneText(mapID)
            local name = (title and title ~= "") and title or zone
            list[#list + 1] = { mapID = mapID, name = name, spellID = FindSpell(spells, { zone, title }) }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list, spells
end

local function Dungeon(activityID)
    if not activityID then return nil end
    local ai = C_LFGList.GetActivityInfoTable(activityID)
    if not ns.AccessibleTable(ai) then return nil end
    local mplus = ai.isMythicPlusActivity
    if not (ns.Accessible(mplus) and mplus) then return nil end
    local mapID, name = ai.mapID, ai.fullName
    if not ns.Accessible(mapID) or type(mapID) ~= "number" then return nil end
    name = (type(name) == "string" and ns.Accessible(name)) and ns.PlainName(name) or GetRealZoneText(mapID)
    local spellID = FindSpell(FlyoutSpells(), { name, GetRealZoneText(mapID) })
    if not spellID then return nil end
    return { mapID = mapID, spellID = spellID, name = name }
end

local function CooldownText(spellID)
    local cd = C_Spell.GetSpellCooldown(spellID)
    if not ns.AccessibleTable(cd) then return "" end
    local start, duration = cd.startTime, cd.duration
    if not (ns.Accessible(start) and ns.Accessible(duration)) or duration <= 2 then return "" end
    local left = math.max(0, math.ceil(start + duration - GetTime()))
    return string.format(L["ready in %d:%02d"], math.floor(left / 3600), math.floor(left / 60) % 60)
end

local Apply

local function Dismiss()
    wanted = nil
    Apply()
end

-- movable window with title and close button; its position is stored in ns.db[posKey]
local function Window(name, width, height, posKey, strata, onClose)
    local popup = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    popup:SetSize(width, height)
    local pos = ns.db[posKey]
    if pos then popup:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else popup:SetPoint("TOP", 0, -160) end
    popup:SetFrameStrata(strata)
    popup:SetClampedToScreen(true)
    popup:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    popup:SetBackdropColor(0.06, 0.065, 0.08, 0.97)
    popup:SetBackdropBorderColor(0.33, 0.62, 1, 1)
    popup:SetMovable(true)
    popup:EnableMouse(true)
    popup:RegisterForDrag("LeftButton")
    popup:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self:StartMoving() end end)
    popup:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint()
        ns.db[posKey] = { point, rel, x, y }
    end)

    popup.title = popup:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    popup.title:SetPoint("TOPLEFT", 10, -9)
    popup.title:SetPoint("RIGHT", -26, 0)
    popup.title:SetJustifyH("LEFT")
    popup.title:SetWordWrap(false)

    local close = CreateFrame("Button", nil, popup, "UIPanelCloseButton")
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", -1, -1)
    close:SetFrameLevel(popup:GetFrameLevel() + 10) -- above the teleport button
    close:SetScript("OnClick", function()
        if InCombatLockdown() then ns.Print(L["The window closes after combat."]) end
        onClose()
    end)
    popup:Hide()
    return popup
end

-- secure spell button with icon; the spell is set with SetAttribute("spell", id)
local function SpellButton(parent, name, size)
    local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    b:SetSize(size, size)
    b:RegisterForClicks("AnyUp") -- on release, so that dragging does not cast
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type", "spell")
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(0.33, 0.62, 1, 0.18)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(size, size)
    b.icon:SetPoint("LEFT")
    b:SetScript("OnEnter", ns.Safe(function(self)
        if not self.spellID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(self.spellID)
        GameTooltip:Show()
    end))
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function SetSpell(button, spellID)
    button.spellID = spellID
    button:SetAttribute("spell", spellID)
    button.icon:SetTexture(spellID and C_Spell.GetSpellTexture(spellID) or 134400)
    button.icon:SetDesaturated(not (spellID and Known(spellID)))
end

local function Create()
    popup = Window("PremadeCompassTeleport", 270, 92, "tpPos", "HIGH", Dismiss)
    -- the whole popup (dungeon name, icon, text) casts; dragging it still moves the window
    local b = SpellButton(popup, "PremadeCompassTeleportButton", 40)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", 4, -4)
    b:SetPoint("BOTTOMRIGHT", -4, 4)
    b.icon:ClearAllPoints()
    b.icon:SetPoint("BOTTOMLEFT", 6, 8)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function() popup:GetScript("OnDragStart")(popup) end)
    b:SetScript("OnDragStop", function() popup:GetScript("OnDragStop")(popup) end)
    popup.button = b

    popup.text = popup:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    popup.text:SetPoint("LEFT", b.icon, "RIGHT", 10, 0)
    popup.text:SetPoint("RIGHT", -10, 0)
    popup.text:SetJustifyH("LEFT")

    local wait = 1
    popup:SetScript("OnUpdate", function(self, elapsed)
        wait = wait + elapsed
        if wait < 1 or not wanted then return end
        wait = 0
        if not Known(wanted.spellID) then
            self.text:SetText(L["Teleport not unlocked yet"])
            return
        end
        local cd = CooldownText(wanted.spellID)
        self.text:SetText(cd ~= "" and cd or L["Click the icon to teleport"])
    end)
end

local function SeasonKey(list)
    local ids = {}
    for _, d in ipairs(list) do ids[#ids + 1] = d.mapID end
    return table.concat(ids, ",")
end

local pickCount = 0

local function CreatePicker(list)
    pickCount = pickCount + 1
    picker = Window("PremadeCompassTeleportPicker", 300, 40 + #list * 38, "tpPickPos", "FULLSCREEN", function()
        pickOpen = false
        Apply()
    end)
    picker.title:SetText(L["Choose teleport"])
    picker.season = SeasonKey(list)
    picker.rows = {}
    for i, d in ipairs(list) do
        local y = -32 - (i - 1) * 38
        local row = { d = d, button = SpellButton(picker, "PremadeCompassTeleportPick" .. (pickCount > 1 and (pickCount .. "_" .. i) or i), 34) }
        row.button:SetSize(284, 36) -- icon and name: the whole row teleports
        row.button:SetPoint("TOPLEFT", 8, y)
        row.name = row.button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 44, -4)
        row.name:SetText(d.name)
        row.info = row.button:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.info:SetPoint("TOPLEFT", 44, -21)
        picker.rows[i] = row
    end
    local wait = 1
    picker:SetScript("OnUpdate", function(_, elapsed)
        wait = wait + elapsed
        if wait < 1 then return end
        wait = 0
        for _, row in ipairs(picker.rows) do
            local id = row.d.spellID
            local text = id and L["Teleport not unlocked yet"] or L["not found"]
            if id and Known(id) then
                text = CooldownText(id)
                if text == "" then text = C_Spell.GetSpellName(id) or "" end
            end
            row.info:SetText(text)
        end
    end)
end

-- bring the popup in line with "wanted"; in combat this waits for PLAYER_REGEN_ENABLED
function Apply()
    if InCombatLockdown() then return end
    if pickOpen then
        local list = SeasonList()
        if picker and picker.season ~= SeasonKey(list) then picker:Hide(); picker = nil end
        if not picker then CreatePicker(list) end
        for i, row in ipairs(picker.rows) do
            row.d = list[i] -- the spell may have been found only now
            SetSpell(row.button, row.d.spellID)
            -- the dungeon of my group stands out
            local mine = last ~= nil and last.mapID == row.d.mapID
            row.name:SetTextColor(mine and 0.33 or 0.92, mine and 0.62 or 0.92, mine and 1 or 0.94)
        end
        picker:Show()
    elseif picker then
        picker:Hide()
    end
    if not wanted then
        if popup then popup:Hide() end
        return
    end
    if not popup then Create() end
    local known = Known(wanted.spellID)
    popup.title:SetText(wanted.name)
    SetSpell(popup.button, wanted.spellID)
    popup.text:SetText(known and L["Click the icon to teleport"] or L["Teleport not unlocked yet"])
    popup:Show()
end

-- show by itself: only with the setting on, a learned teleport and not already inside
local function Announce(d)
    announced, last = d.mapID, d
    if not ns.db.tpPopup or not Known(d.spellID) or Inside(d.mapID) then return end
    wanted = d
    Apply()
end

local function OnEvent(_, event, ...)
    if event == "LFG_LIST_JOINED_GROUP" then
        local info = C_LFGList.GetSearchResultInfo((...))
        if ns.AccessibleTable(info) then
            own = nil -- whatever I listed before is over
            local d = Dungeon(ns.ActivityOf(info))
            if d then Announce(d) end
        end
    elseif event == "LFG_LIST_ACTIVE_ENTRY_UPDATE" then
        -- keep the dungeon after delisting: a full group is usually taken off the list
        if C_LFGList.HasActiveEntryInfo() then
            local entry = C_LFGList.GetActiveEntryInfo()
            own = ns.AccessibleTable(entry) and Dungeon(ns.ActivityOf(entry)) or nil
        elseif not IsInGroup() then
            own = nil -- delisted while still alone
        end
    elseif event == "SPELLS_CHANGED" or event == "SPELL_TEXT_UPDATE" then
        if pickOpen then Apply() end
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        Apply()
        return
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local _, _, spellID = ...
        if not ns.Accessible(spellID) then return end
        if pickOpen and picker then
            for _, row in ipairs(picker.rows) do
                if row.d.spellID == spellID then pickOpen = false; Apply() break end
            end
        end
        if wanted and spellID == wanted.spellID then Dismiss() end
        return
    elseif event == "PLAYER_ENTERING_WORLD" then
        FlyoutSpells() -- the spellbook is there now: ask for the descriptions
        if wanted and Inside(wanted.mapID) then Dismiss() end
    end
    -- my own group: announce once it is full
    if not IsInGroup() then
        if event == "GROUP_ROSTER_UPDATE" then
            announced, last = nil, nil
            if not C_LFGList.HasActiveEntryInfo() then own = nil end
            if wanted then Dismiss() end
        end
    elseif own and announced ~= own.mapID and GetNumGroupMembers() >= FULL_GROUP then
        Announce(own)
    end
end

-- /pc tp scan: what was found in the spellbook, for troubleshooting
function ns.DebugTeleport()
    local list, spells = SeasonList()
    local used, menus = {}, {}
    for _, d in ipairs(list) do
        if d.spellID then used[d.spellID] = true end
        ns.Print(d.name, "->", d.spellID and (C_Spell.GetSpellName(d.spellID) or "?") or L["not found"])
    end
    -- the other spells of the menus that hold a hit: their descriptions show why one is missing
    for _, spell in ipairs(spells) do if used[spell.id] then menus[spell.flyout] = true end end
    local missing = false
    for _, d in ipairs(list) do if not d.spellID then missing = true end end
    ns.Print("flyout spells:", #spells)
    if not missing then return end
    for _, spell in ipairs(spells) do
        if not used[spell.id] and (next(menus) == nil or menus[spell.flyout]) then
            ns.Print(" ", spell.flyout, "–", C_Spell.GetSpellName(spell.id) or "?", "–", spell.text)
        end
    end
end

-- /pc tp and the settings button: open or close the window with all teleports
function ns.ShowTeleport()
    if InCombatLockdown() then ns.Print(L["Not possible in combat."]) return end
    pickOpen = not pickOpen
    Apply()
end

ns.OnReady(function()
    if C_MythicPlus and C_MythicPlus.RequestMapInfo then C_MythicPlus.RequestMapInfo() end
    local ev = CreateFrame("Frame")
    for _, name in ipairs({ "LFG_LIST_JOINED_GROUP", "LFG_LIST_ACTIVE_ENTRY_UPDATE", "GROUP_ROSTER_UPDATE",
                            "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED" }) do
        ev:RegisterEvent(name)
    end
    pcall(ev.RegisterEvent, ev, "SPELL_TEXT_UPDATE")
    FlyoutSpells() -- ask for the descriptions early
    ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    ev:SetScript("OnEvent", ns.Safe(OnEvent))
end)
