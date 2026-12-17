-------------------------------------------------------------------------------
-- PremadeCompass - minimap button (own implementation, no library)
-- left click: settings | right click: filter on/off | drag: move around the minimap
-------------------------------------------------------------------------------
local ADDON, ns = ...
local L = ns.L

local button

local function Place()
    if not button then return end
    local angle = math.rad(ns.db.minimapAngle or 215)
    local radius = (Minimap:GetWidth() / 2) + 5
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function OnDrag(self)
    local mx, my = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    local px, py = GetCursorPosition()
    ns.db.minimapAngle = math.deg(math.atan2(py / scale - my, px / scale - mx)) % 360
    Place()
end

local function Create()
    if button or not Minimap then return end
    button = CreateFrame("Button", "PremadeCompassMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\AddOns\\PremadeCompass\\icon")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 0)
    button.icon = icon

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", 0, 0)

    button:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            ns.db.filterEnabled = not ns.db.filterEnabled
            ns.OnSettingChanged()
        elseif ns.ToggleConfig then
            ns.ToggleConfig()
        end
    end)
    button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", OnDrag) end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("PremadeCompass")
        GameTooltip:AddLine(L["Left click: settings"], 1, 1, 1)
        GameTooltip:AddLine(L["Right click: filter on/off"], 1, 1, 1)
        GameTooltip:AddLine(L["Drag: move button"], 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Place()
end

-- show or hide according to the setting; called after every setting change
function ns.UpdateMinimap()
    if not ns.db then return end
    if ns.db.minimapShow == false then
        if button then button:Hide() end
    else
        Create()
        if button then Place(); button:Show() end
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", ns.Safe and ns.Safe(function() ns.UpdateMinimap() end) or function() ns.UpdateMinimap() end)
