-------------------------------------------------------------------------------
-- PremadeCompass - flags (list, tooltips, applicants, unit tooltips)
-------------------------------------------------------------------------------
local ADDON, ns = ...
local L = ns.L

local ICON_PATH = "|TInterface\\AddOns\\PremadeCompass\\Flags\\"
local ICON_SIZE = ":9:12|t"

-- Realm names are compared lower-case, without spaces, hyphens and apostrophes.
-- Only plain ASCII characters are touched: string.lower / %s / %u depend on the client's C locale
-- and can corrupt the bytes of UTF-8 names (e.g. Cyrillic realms).
local function Normalize(realm)
    realm = realm:gsub("\226\128\153", "")            -- typographic apostrophe
    realm = realm:gsub("[ \t\r\n%-']", "")
    return (realm:gsub("[A-Z]", function(c) return string.char(c:byte() + 32) end))
end
ns.NormalizeRealm = Normalize

function ns.GetRegion()
    local r = ns.db.region
    if r == "europe" or r == "america" then return r end
    local id = GetCurrentRegion and GetCurrentRegion() or 3
    if id == 1 then return "america" end
    if id == 3 then return "europe" end
    return nil -- KR / TW / CN: no data
end

local function LanguageTable()
    local r = ns.GetRegion()
    if r and ns.REALM_LANG then return ns.REALM_LANG[r], r end
end

local ownRealm
local function OwnRealm()
    if not ownRealm then
        ownRealm = Normalize((GetNormalizedRealmName and GetNormalizedRealmName()) or GetRealmName())
    end
    return ownRealm
end

--- "Name-Realm" or "Name" -> languageKey, realm (nil if unknown or inaccessible)
function ns.LanguageOf(fullName)
    if type(fullName) ~= "string" or not ns.Accessible(fullName) then return nil end
    local tbl = LanguageTable()
    if not tbl then return nil end
    local realm = fullName:match("^[^%-]+%-(.+)$")
    realm = realm and Normalize(realm) or OwnRealm()
    return tbl[realm], realm
end

function ns.FlagMarkup(lang)
    return lang and (ICON_PATH .. lang .. ICON_SIZE) or ""
end

local function CountryName(lang)
    local names = ns.COUNTRYNAMES
    local loc = names and (names[GetLocale()] or names.enUS)
    return (loc and loc[lang]) or lang
end

local function IsForeign(lang)
    local own = ns.LanguageOf(UnitName("player"))
    return own ~= lang
end

local function BuildLine(lang, realm)
    local db = ns.db
    local parts = {}
    if db.flagTooltip then parts[#parts + 1] = ns.FlagMarkup(lang) end
    if db.flagName then parts[#parts + 1] = "|cffffffff" .. CountryName(lang) .. "|r" end
    local line = table.concat(parts, " - ")
    local zone = ns.GetRegion() == "america" and ns.REALM_TZ and realm and ns.REALM_TZ[Normalize(realm)]
    if db.flagTimezone and zone then
        line = line .. " |cffffffff(" .. zone .. ")|r"
    end
    return line
end

local function ShouldShow(lang)
    if not lang then return false end
    if ns.db.flagForeignOnly and not IsForeign(lang) then return false end
    return true
end

-- Leader name of a search result, nil when not accessible
function ns.LeaderOf(resultID)
    if type(resultID) ~= "number" or not ns.Accessible(resultID) then return nil end
    if not C_LFGList.HasSearchResultInfo(resultID) then return nil end
    local info = C_LFGList.GetSearchResultInfo(resultID)
    if not ns.AccessibleTable(info) then return nil end
    local leader = info.leaderName
    if type(leader) == "string" and ns.Accessible(leader) then return leader, info end
    return nil, info
end

-- 1) flag next to the group name in the search list ---------------------------
local function OnSearchEntryUpdate(self)
    if self.PHFlag then self.PHFlag:SetText("") end
    if not ns.db.flagList then return end
    local leader = ns.LeaderOf(self.resultID)
    if not leader then return end
    local lang = ns.LanguageOf(leader)
    if not ShouldShow(lang) then return end
    if not self.PHFlag then
        self.PHFlag = self:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        self.PHFlag:SetPoint("LEFT", self.Name, "RIGHT", 2, 0)
    end
    self.PHFlag:SetText(ns.FlagMarkup(lang))
    -- keep the group name from running into the flag
    if self.Name and self.Name.GetWidth and ns.Accessible(self.Name:GetWidth()) and self.Name:GetWidth() > 159 then
        self.Name:SetWidth(159)
    end
end

-- leader's M+ score shown in the row itself (no hover needed)
local function ScoreOfEntry(resultID)
    if type(resultID) ~= "number" or not ns.Accessible(resultID) then return nil end
    if not C_LFGList.HasSearchResultInfo(resultID) then return nil end
    local info = C_LFGList.GetSearchResultInfo(resultID)
    if not ns.AccessibleTable(info) then return nil end
    local s = info.leaderOverallDungeonScore
    if type(s) == "number" and ns.Accessible(s) and s > 0 then return s end
end

local function OnSearchEntryScore(self)
    if self.PHScore then self.PHScore:SetText("") end
    if not ns.db.scoreList then return end
    local score = ScoreOfEntry(self.resultID)
    if not score then return end
    if not self.PHScore then
        -- bottom right corner of the row: free space (no title text), clear of the member icons
        self.PHScore = self:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        self.PHScore:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -10, 5)
        self.PHScore:SetJustifyH("RIGHT")
        self.PHScore:SetShadowColor(0, 0, 0, 1)
        self.PHScore:SetShadowOffset(1, -1)
    end
    local r, g, b = 1, 1, 1
    if C_ChallengeMode and C_ChallengeMode.GetDungeonScoreRarityColor then
        local col = C_ChallengeMode.GetDungeonScoreRarityColor(score)
        if col and col.GetRGB then r, g, b = col:GetRGB() end
    end
    self.PHScore:SetTextColor(r, g, b)
    self.PHScore:SetText(tostring(score))
end

-- 2) tooltip of a group in the search list --------------------------------------
local function OnSearchTooltip(tooltip, resultID)
    local db = ns.db
    local leader = ns.LeaderOf(resultID)
    if not leader then return end
    if db.flagTooltip or db.flagName then
        local lang, realm = ns.LanguageOf(leader)
        if ShouldShow(lang) then
            tooltip:AddLine(" ")
            tooltip:AddLine(BuildLine(lang, realm))
        end
    end
    if db.blocked[leader] then
        tooltip:AddLine("|cffff4040[PremadeCompass] " .. L["leader is blocked"] .. "|r")
    end
    tooltip:AddLine("|cff999999" .. L["Shift+Alt+click: block / unblock leader"] .. "|r")
    tooltip:Show()
end

-- 3) applicant viewer ------------------------------------------------------------
local function OnApplicantMember(member, appID, memberIdx)
    if ns.RowFilter then ns.RowFilter(member, appID) end
    if member.PHFlag then member.PHFlag:SetText("") end
    if not ns.db.flagApplicants then return end
    local name = C_LFGList.GetApplicantMemberInfo(appID, memberIdx)
    local lang = ns.LanguageOf(name)
    if not ShouldShow(lang) then return end
    if not member.PHFlag then
        member.PHFlag = member:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        member.PHFlag:SetPoint("LEFT", member.Name, "RIGHT", -10, 0)
    end
    member.PHFlag:SetText(ns.FlagMarkup(lang))
end

-- 4) unit tooltips ---------------------------------------------------------------
local function OnUnitTooltip(tooltip)
    if tooltip ~= GameTooltip or not ns.db.flagUnit then return end
    if not tooltip:IsTooltipType(Enum.TooltipDataType.Unit) then return end
    local data = tooltip:GetPrimaryTooltipData()
    if not ns.AccessibleTable(data) then return end
    local guid = data.guid
    if type(guid) ~= "string" or not ns.Accessible(guid) then return end
    local unit = UnitTokenFromGUID and UnitTokenFromGUID(guid)
    if not unit or not ns.Accessible(unit) or not UnitIsPlayer(unit) then return end
    local name, realm = UnitName(unit)
    if not ns.Accessible(name) or not ns.Accessible(realm) or not name then return end
    if realm == nil or realm == "" then realm = OwnRealm() end
    local lang = ns.LanguageOf(name .. "-" .. realm)
    if ShouldShow(lang) then
        tooltip:AddLine(BuildLine(lang, realm))
        tooltip:Show()
    end
end

function ns.RefreshList()
    local panel = LFGListFrame and LFGListFrame.SearchPanel
    if panel and panel:IsVisible() and LFGListSearchPanel_UpdateResults and not ns.IsRestricted() then
        ns.touchedList = true
        LFGListSearchPanel_UpdateResults(panel)
    end
end

ns.OnReady(function()
    hooksecurefunc("LFGListSearchEntry_Update", ns.Safe(OnSearchEntryUpdate))
    hooksecurefunc("LFGListSearchEntry_Update", ns.Safe(OnSearchEntryScore))
    hooksecurefunc("LFGListUtil_SetSearchEntryTooltip", ns.Safe(OnSearchTooltip))
    if LFGListApplicationViewer_UpdateApplicantMember then
        hooksecurefunc("LFGListApplicationViewer_UpdateApplicantMember", ns.Safe(OnApplicantMember))
    end
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, ns.Safe(OnUnitTooltip))
    end
end)
