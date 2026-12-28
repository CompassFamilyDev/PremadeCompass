-------------------------------------------------------------------------------
-- PremadeCompass - settings window (flat CompassFamily skin), header button, demo
-------------------------------------------------------------------------------
local ADDON, ns = ...
local unpack = unpack or table.unpack

local L = ns.L

-- Skin: same palette as the other CompassFamily add-ons
local C = {
    bg      = { 0.06, 0.065, 0.08, 0.97 },
    header  = { 0.10, 0.11, 0.14, 1 },
    panel   = { 0.035, 0.04, 0.05, 0.9 },
    control = { 0.14, 0.15, 0.19, 1 },
    hover   = { 0.20, 0.22, 0.28, 1 },
    edge    = { 0, 0, 0, 1 },
    accent  = { 0.33, 0.62, 1.00, 1 },
    text    = { 0.92, 0.92, 0.94 },
    own     = { 0.62, 0.66, 0.72 },
    dim     = { 0.45, 0.47, 0.52 },
    danger  = { 1.00, 0.35, 0.35 },
    good    = { 0.40, 0.85, 0.50 },
}

local D = {}
for k, v in pairs(C) do D[k] = v end   -- the dark default; also used by the header button

local SKINS = {
    dark = D,
    midnight = {
        bg = { 0.03, 0.05, 0.10, 0.97 }, header = { 0.06, 0.09, 0.17, 1 }, panel = { 0.02, 0.03, 0.07, 0.9 },
        control = { 0.09, 0.13, 0.24, 1 }, hover = { 0.14, 0.20, 0.36, 1 }, accent = { 0.45, 0.75, 1.00, 1 },
    },
    light = {
        bg = { 0.86, 0.86, 0.88, 0.98 }, header = { 0.76, 0.77, 0.80, 1 }, panel = { 0.96, 0.96, 0.97, 0.95 },
        control = { 0.80, 0.81, 0.84, 1 }, hover = { 0.70, 0.72, 0.78, 1 }, edge = { 0.40, 0.40, 0.45, 1 },
        accent = { 0.10, 0.35, 0.80, 1 }, text = { 0.08, 0.08, 0.10 }, own = { 0.25, 0.27, 0.32 },
        dim = { 0.42, 0.44, 0.50 }, danger = { 0.80, 0.15, 0.15 },
    },
    classic = { -- the old WoW look: parchment dialog, gold
        classic = true,
        bg = { 0, 0, 0, 1 }, header = { 0, 0, 0, 0 }, panel = { 0, 0, 0, 0.55 },
        control = { 0.22, 0.16, 0.07, 1 }, hover = { 0.40, 0.30, 0.12, 1 }, edge = { 0.45, 0.35, 0.15, 1 },
        accent = { 1.00, 0.82, 0.00, 1 }, text = { 0.96, 0.92, 0.82 }, own = { 0.80, 0.70, 0.50 },
        dim = { 0.58, 0.52, 0.40 },
    },
}
local SKIN_ORDER = { "dark", "midnight", "light", "classic" }

local function ApplySkin(name)
    for k in pairs(C) do C[k] = nil end
    for k, v in pairs(D) do C[k] = v end
    for k, v in pairs(SKINS[name] or D) do C[k] = v end
end

local function AccHex()
    return string.format("|cff%02x%02x%02x", C.accent[1] * 255, C.accent[2] * 255, C.accent[3] * 255)
end

-- fonts: each client ships its own files; the sets below only use files that carry that client's letters
local FONT_SETS = {
    default = { { "arial", "Arial Narrow", "Fonts\\ARIALN.TTF" }, { "friz", "Friz Quadrata", "Fonts\\FRIZQT__.TTF" },
                { "skurri", "Skurri", "Fonts\\skurri.ttf" }, { "morpheus", "Morpheus", "Fonts\\MORPHEUS.TTF" } },
    ruRU = { { "arial", "Arial Narrow", "Fonts\\ARIALN.TTF" }, { "friz", "Friz Quadrata", "Fonts\\FRIZQT___CYR.TTF" },
             { "skurri", "Skurri", "Fonts\\SKURRI_CYR.TTF" }, { "morpheus", "Morpheus", "Fonts\\MORPHEUS_CYR.TTF" } },
    koKR = { { "arial", "2002", "Fonts\\2002.TTF" }, { "friz", "2002 Bold", "Fonts\\2002B.TTF" },
             { "skurri", "K Damage", "Fonts\\K_Damage.TTF" }, { "morpheus", "K Pagetext", "Fonts\\K_Pagetext.TTF" } },
    zhCN = { { "arial", "ARHei", "Fonts\\ARHei.ttf" }, { "friz", "ARKai T", "Fonts\\ARKai_T.ttf" },
             { "skurri", "ARKai C", "Fonts\\ARKai_C.ttf" } },
    zhTW = { { "arial", "bHEI00M", "Fonts\\bHEI00M.ttf" }, { "friz", "bHEI01B", "Fonts\\bHEI01B.ttf" },
             { "skurri", "bLEI00D", "Fonts\\bLEI00D.ttf" }, { "morpheus", "arheiuhk", "Fonts\\arheiuhk_bd.ttf" } },
}
local FONTSET = FONT_SETS[GetLocale()] or FONT_SETS.default
local FONT_PATH, FONT_NAME, FONT_ORDER = {}, {}, { "default" }
for _, f in ipairs(FONTSET) do
    FONT_PATH[f[1]], FONT_NAME[f[1]] = f[3], f[2]
    FONT_ORDER[#FONT_ORDER + 1] = f[1]
end

local function StyleFont(fs)
    local cfg = ns.db and ns.db.ui
    if not cfg then return end
    local path, size, flags = fs:GetFont()
    if not (path and size) then return end
    local want = FONT_PATH[cfg.font]
    if want and fs:SetFont(want, size, flags) then return end -- file missing: SetFont fails, keep the game font
    fs:SetFont(path, size, flags)
end

local function NewFS(parent, template)
    local fs = parent:CreateFontString(nil, "OVERLAY", template)
    StyleFont(fs)
    if template:find("^GameFontHighlight") then fs:SetTextColor(unpack(C.text))
    elseif template:find("^GameFontDisable") then fs:SetTextColor(unpack(C.dim)) end
    return fs
end

local frame, pages, tabs = nil, {}, {}
local refreshers = {}  -- full refresh when the window opens
local live = {}        -- cheap refresh after every setting change

-- building blocks ---------------------------------------------------------------
local function Flat(f, bg, edge)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(unpack(bg))
    f.edges = {}
    for i = 1, 4 do
        local t = f:CreateTexture(nil, "BORDER")
        t:SetColorTexture(unpack(edge or C.edge))
        f.edges[i] = t
    end
    local e = f.edges
    e[1]:SetPoint("TOPLEFT") e[1]:SetPoint("TOPRIGHT") e[1]:SetHeight(1)
    e[2]:SetPoint("BOTTOMLEFT") e[2]:SetPoint("BOTTOMRIGHT") e[2]:SetHeight(1)
    e[3]:SetPoint("TOPLEFT") e[3]:SetPoint("BOTTOMLEFT") e[3]:SetWidth(1)
    e[4]:SetPoint("TOPRIGHT") e[4]:SetPoint("BOTTOMRIGHT") e[4]:SetWidth(1)
end

local function EdgeColor(f, c)
    for i = 1, 4 do f.edges[i]:SetColorTexture(c[1], c[2], c[3], c[4] or 1) end
end

local function Text(parent, str, x, y, color, width, font)
    local fs = NewFS(parent, font or "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetJustifyH("LEFT")
    fs:SetTextColor(unpack(color or C.own))
    if width then fs:SetWidth(width) end
    fs:SetText(str)
    return fs
end

local function Section(parent, str, y)
    local fs = Text(parent, str:upper(), 0, y, C.accent, nil, "GameFontNormalSmall")
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetPoint("LEFT", fs, "RIGHT", 8, 0)
    line:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    line:SetHeight(1)
    line:SetColorTexture(1, 1, 1, 0.08)
end

local function FlatButton(parent, label, w, h)
    if C.classic then -- Blizzard's own red/gold button, like the group finder uses
        local ok, pb = pcall(CreateFrame, "Button", nil, parent, "UIPanelButtonTemplate")
        if ok and pb then
            pb:SetSize(w, h or 22)
            pb.label = pb:GetFontString()
            pb.label:SetText(label)
            StyleFont(pb.label)
            return pb
        end
    end
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h or 22)
    Flat(b, C.control)
    b.label = NewFS(b, "GameFontHighlightSmall")
    b.label:SetPoint("CENTER")
    b.label:SetText(label)
    b:SetScript("OnEnter", function(self) self.bg:SetColorTexture(unpack(C.hover)); EdgeColor(self, C.accent) end)
    b:SetScript("OnLeave", function(self) self.bg:SetColorTexture(unpack(C.control)); EdgeColor(self, C.edge) end)
    return b
end

local function FlatEdit(parent, w, placeholder)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetSize(w, 22)
    Flat(box, C.panel)
    box:SetFontObject(ChatFontNormal)
    StyleFont(box)
    box:SetTextColor(unpack(C.text))
    box:SetTextInsets(7, 7, 0, 0)
    box:SetAutoFocus(false)
    box.hint = NewFS(box, "GameFontDisableSmall")
    box.hint:SetPoint("LEFT", 8, 0)
    box.hint:SetText(placeholder or "")
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    box:SetScript("OnEditFocusGained", function(self) EdgeColor(self, C.accent) end)
    box:SetScript("OnEditFocusLost", function(self) EdgeColor(self, C.edge) end)
    box:HookScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "") end)
    return box
end

-- checkbox bound to ns.db[key] (or custom getter/setter)
local function Check(parent, label, key, x, y, get, set)
    local cb = CreateFrame("CheckButton", nil, parent)
    cb:SetSize(14, 14)
    cb:SetPoint("TOPLEFT", x, y)
    Flat(cb, C.panel, C.hover)
    cb:SetCheckedTexture("Interface\\Buttons\\WHITE8x8")
    local tex = cb:GetCheckedTexture()
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", 3, -3)
    tex:SetPoint("BOTTOMRIGHT", -3, 3)
    tex:SetVertexColor(C.accent[1], C.accent[2], C.accent[3])
    local fs = NewFS(cb, "GameFontHighlightSmall")
    fs:SetPoint("LEFT", cb, "RIGHT", 7, 0)
    fs:SetText(label)
    fs:SetTextColor(unpack(C.text))
    cb:SetHitRectInsets(0, -(fs:GetStringWidth() + 10), -3, -3)
    get = get or function() return ns.db[key] end
    set = set or function(v) ns.db[key] = v end
    cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false); ns.OnSettingChanged() end)
    refreshers[#refreshers + 1] = function() cb:SetChecked(get()) end
    return cb
end

-- number field bound to ns.db[key]
local function Number(parent, label, key, x, y, boxX, onChange)
    Text(parent, label, x, y - 4, C.text)
    local box = FlatEdit(parent, 56)
    box:SetPoint("TOPLEFT", x + (boxX or 190), y)
    box:SetNumeric(true)
    box:SetMaxLetters(5)
    local function commit(self)
        local old, new = ns.db[key], tonumber(self:GetText()) or 0
        ns.db[key] = new
        if onChange and new ~= old then onChange(new) end
        ns.OnSettingChanged()
    end
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:HookScript("OnEditFocusLost", commit)
    refreshers[#refreshers + 1] = function() box:SetText(tostring(ns.db[key] or 0)) end
    return box
end

-- text field bound to ns.db[key], committed on Enter / focus loss
local function TextField(parent, label, key, x, y, w, hint, onCommit)
    Text(parent, label, x, y, C.text)
    local box = FlatEdit(parent, w, hint)
    box:SetPoint("TOPLEFT", x, y - 16)
    box:SetMaxLetters(300)
    box:HookScript("OnEditFocusLost", function(self)
        if (ns.db[key] or "") ~= self:GetText() then
            ns.db[key] = self:GetText()
            if onCommit then onCommit() end
            ns.OnSettingChanged()
        end
    end)
    refreshers[#refreshers + 1] = function() box:SetText(ns.db[key] or ""); box:SetCursorPosition(0) end
    return box
end

-- button that cycles through values
local function Cycle(parent, label, x, y, w, values, order, get, set)
    local b = FlatButton(parent, "", w, 22)
    b:SetPoint("TOPLEFT", x, y)
    local function upd() b.label:SetText(label .. ": " .. AccHex() .. "" .. (values[get()] or tostring(get())) .. "|r") end
    b:SetScript("OnClick", function()
        local cur, idx = get(), 1
        for i, k in ipairs(order) do if k == cur then idx = i end end
        set(order[(idx % #order) + 1])
        upd()
        ns.OnSettingChanged()
    end)
    refreshers[#refreshers + 1] = upd
    return b
end

-- drop-down menus (own implementation: one shared popup, closes on any click outside) --------------------
local menu, catcher
local function CloseMenu()
    if menu then menu:Hide() end
    if catcher then catcher:Hide() end
end

local function MenuRow(i)
    local r = CreateFrame("Button", nil, menu)
    r:SetHeight(22)
    r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 22)
    r:SetPoint("RIGHT", menu, "RIGHT", -4, 0)
    r.hl = r:CreateTexture(nil, "BACKGROUND")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(unpack(C.hover))
    r.hl:Hide()
    r.box = r:CreateTexture(nil, "ARTWORK")
    r.box:SetSize(12, 12)
    r.box:SetPoint("LEFT", 6, 0)
    r.box:SetColorTexture(unpack(C.panel))
    r.fill = r:CreateTexture(nil, "OVERLAY")
    r.fill:SetSize(8, 8)
    r.fill:SetPoint("CENTER", r.box)
    r.fill:SetColorTexture(unpack(C.accent))
    r.text = NewFS(r, "GameFontHighlightSmall")
    r.text:SetPoint("LEFT", r.box, "RIGHT", 8, 0)
    r.text:SetTextColor(unpack(C.text))
    r:SetScript("OnEnter", function(self) self.hl:Show() end)
    r:SetScript("OnLeave", function(self) self.hl:Hide() end)
    r:SetScript("OnClick", function(self)
        local it = self.item
        if not it then return end
        it.func()
        if it.keep then
            for _, row in ipairs(menu.rows) do
                if row:IsShown() and row.item then row.fill:SetShown(row.item.get()) end
            end
        else
            CloseMenu()
        end
    end)
    return r
end

-- items: { { text =, get = function() -> bool, func = function(), keep = bool }, ... }
local function OpenMenu(anchor, items)
    if not menu then
        catcher = CreateFrame("Button", nil, UIParent)
        catcher:SetAllPoints(UIParent)
        catcher:SetFrameStrata("FULLSCREEN")
        catcher:Hide()
        catcher:SetScript("OnClick", CloseMenu)
        menu = CreateFrame("Frame", "PremadeCompassMenu", UIParent)
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        menu:Hide()
        Flat(menu, C.header, C.accent)
        menu.rows = {}
    end
    if menu:IsShown() and menu.anchor == anchor then CloseMenu() return end
    menu.anchor = anchor
    menu:SetScale(frame and frame:GetScale() or 1)
    for i, it in ipairs(items) do
        local r = menu.rows[i]
        if not r then r = MenuRow(i); menu.rows[i] = r end
        r.item = it
        r.text:SetText(it.text)
        r.fill:SetShown(it.get())
        r:Show()
    end
    for i = #items + 1, #menu.rows do menu.rows[i]:Hide(); menu.rows[i].item = nil end
    menu:SetSize(math.max(anchor:GetWidth(), 210), #items * 22 + 8)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    catcher:Show()
    menu:Show()
end

-- single choice: button that opens a list of the values
local function Dropdown(parent, label, x, y, w, values, order, get, set)
    local b = FlatButton(parent, "", w, 22)
    b:SetPoint("TOPLEFT", x, y)
    local function upd() b.label:SetText(label .. ": " .. AccHex() .. "" .. (values[get()] or tostring(get())) .. "|r") end
    b:SetScript("OnClick", function(self)
        local items = {}
        for _, k in ipairs(order) do
            items[#items + 1] = { text = values[k], get = function() return get() == k end,
                func = function() set(k); upd(); ns.OnSettingChanged() end }
        end
        OpenMenu(self, items)
    end)
    refreshers[#refreshers + 1] = upd
    return b
end

local LANGS = ns.LANG_ORDER
local function LangLabel(lang)
    local names = ns.COUNTRYNAMES
    local loc = names and (names[GetLocale()] or names.enUS)
    return ns.FlagMarkup(lang) .. "  " .. ((loc and loc[lang]) or lang)
end

-- several choices: ticked language = shown / wanted. hidden() returns the table of the UNticked languages
local function LangDropdown(parent, label, x, y, w, hidden)
    local b = FlatButton(parent, "", w, 22)
    b:SetPoint("TOPLEFT", x, y)
    local function upd()
        local n, set = 0, hidden()
        for _, lang in ipairs(LANGS) do if not set[lang] then n = n + 1 end end
        local txt = (n == #LANGS and L["all"]) or (n == 0 and L["none"]) or (n .. "/" .. #LANGS)
        b.label:SetText(label .. ": " .. AccHex() .. "" .. txt .. "|r")
    end
    b:SetScript("OnClick", function(self)
        local items = {}
        for _, lang in ipairs(LANGS) do
            items[#items + 1] = { text = LangLabel(lang), keep = true,
                get = function() return not hidden()[lang] end,
                func = function()
                    local set = hidden()
                    if set[lang] then set[lang] = nil else set[lang] = true end
                    upd(); ns.OnSettingChanged()
                end }
        end
        OpenMenu(self, items)
    end)
    refreshers[#refreshers + 1] = upd
    return b
end

-- pages -------------------------------------------------------------------------------
local W = 488 -- usable page width

local blockRows = {}
local BLOCK_ROWS = 4
local function BuildBlockList(p, y)
    Section(p, L["Blocked leaders"], y)
    p.blockCount = Text(p, "", 130, y, C.dim, nil, "GameFontDisableSmall")
    local clear = FlatButton(p, L["Clear all"], 110, 20)
    clear:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, y + 4)
    clear:SetScript("OnClick", function() wipe(ns.db.blocked); ns.OnSettingChanged() end)
    Text(p, L["Group titles are hidden from add-ons by Blizzard, so sellers are blocked by leader: Shift+Alt+click on a group blocks (or unblocks) its leader."],
        0, y - 20, C.dim, W, "GameFontDisableSmall")
    for i = 1, BLOCK_ROWS do
        local r = FlatButton(p, "", W, 20)
        r:SetPoint("TOPLEFT", 0, y - 54 - (i - 1) * 22)
        r.label:ClearAllPoints()
        r.label:SetPoint("LEFT", 8, 0)
        r.x = NewFS(r, "GameFontHighlightSmall")
        r.x:SetPoint("RIGHT", -8, 0)
        r.x:SetText("×")
        r.x:SetTextColor(unpack(C.danger))
        r:SetScript("OnClick", function(self) if self.name then ns.db.blocked[self.name] = nil; ns.OnSettingChanged() end end)
        blockRows[i] = r
    end
    p.more = Text(p, "", 0, y - 54 - BLOCK_ROWS * 22 - 2, C.dim, W, "GameFontDisableSmall")
    live[#live + 1] = function()
        local names = {}
        for n in pairs(ns.db.blocked) do names[#names + 1] = n end
        table.sort(names)
        p.blockCount:SetText("(" .. #names .. ")")
        for i, r in ipairs(blockRows) do
            r.name = names[i]
            r:SetShown(names[i] ~= nil)
            if names[i] then r.label:SetText(names[i]) end
        end
        p.more:SetText(#names > BLOCK_ROWS and string.format(L["… and %d more (/pc list)"], #names - BLOCK_ROWS) or
            (#names == 0 and L["Nobody blocked yet."] or ""))
    end
end

local function BuildGeneralPage(p)
    Section(p, L["Show only groups …"], 0)
    Check(p, L["with a free slot for my role"], "needMyRole", 0, -24)
    Check(p, L["with required item level ≤ mine"], "ilvlOk", 0, -48)
    Check(p, L["with voice chat"], "needVoice", 0, -72)
    Check(p, L["with auto-accept"], "autoAcceptOnly", 0, -96)
    Check(p, L["hide full groups"], "hideFull", 244, -24)
    Check(p, L["hide groups that declined me"], "hideDeclined", 244, -48)

    Section(p, L["Other"], -128)
    Check(p, L["Show minimap button"], "minimapShow", 0, -152)
    Check(p, L["M+ score in the group list"], "scoreList", 244, -152)
    Check(p, L["Open the settings together with the group list"], "autoOpen", 0, -176)
    Number(p, L["Max. listing age in min. (0 = off)"], "maxAge", 0, -200, 214)
    Cycle(p, L["Sorting"], 290, -200, 198,
        { default = L["default"], newest = L["newest first"], score = L["highest score"] },
        { "default", "newest", "score" },
        function() return ns.db.sortMode end, function(v) ns.db.sortMode = v end)

    Section(p, L["Show flags"], -234)
    Check(p, L["in the group list"], "flagList", 0, -258)
    Check(p, L["in the group tooltip"], "flagTooltip", 0, -282)
    Check(p, L["for applicants"], "flagApplicants", 0, -306)
    Check(p, L["in player tooltips"], "flagUnit", 0, -330)
    Check(p, L["country name in tooltip"], "flagName", 244, -258)
    Check(p, L["US time zone in tooltip"], "flagTimezone", 244, -282)
    Check(p, L["only foreign languages"], "flagForeignOnly", 244, -306)
    Cycle(p, L["Region"], 244, -328, 220,
        { auto = "auto", europe = L["Europe"], america = L["America/Oceania"] }, { "auto", "europe", "america" },
        function() return ns.db.region end, function(v) ns.db.region = v end)

    BuildBlockList(p, -364)
end

-- one role filter: [x] name [min] - [max]. An empty field means no limit; typing a number ticks the box.
local function RoleRange(parent, label, x, y, get)
    local cb = Check(parent, label, nil, x, y - 4,
        function() return get().on end, function(v) get().on = v end)
    cb:SetHitRectInsets(0, -66, -3, -3) -- the label must not reach into the fields
    local function Field(key, fx)
        local box = FlatEdit(parent, 30)
        box:SetPoint("TOPLEFT", x + fx, y)
        box:SetNumeric(true)
        box:SetMaxLetters(2)
        box:HookScript("OnEditFocusLost", function(self)
            local r, new = get(), tonumber(self:GetText())
            if r[key] == new then return end
            r[key] = new
            if new then r.on = true; cb:SetChecked(true) end
            ns.OnSettingChanged()
        end)
        refreshers[#refreshers + 1] = function() box:SetText(tostring(get()[key] or "")) end
    end
    Field("min", 84)
    Text(parent, "-", x + 118, y - 4, C.text)
    Field("max", 126)
end

-- shared blocks of the dungeon and raid tabs: first everything about searching groups,
-- below it everything about people applying to my own group
local function BuildCategoryBlocks(anchor, category)
    local cfg = function() return ns.db.cat[category] end
    local dungeon = category == "dungeon"

    local sBox = CreateFrame("Frame", nil, anchor:GetParent())
    sBox:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -10)
    Section(sBox, L["Group search"], 0)
    local y = -24
    if dungeon then
        Number(sBox, L["Min. M+ score (0 = off)"], "minScore", 0, y)
        y = y - 28
    end
    for i, role in ipairs({ "TANK", "HEALER", "DAMAGER" }) do
        local name = (role == "DAMAGER" and "DPS") or _G[role] or role
        RoleRange(sBox, name, (i - 1) * 164, y, function() return cfg().roles[role] end)
    end
    y = y - 28
    LangDropdown(sBox, L["Group languages"], 0, y, 300, function() return cfg().hiddenLangs end)
    y = y - 30
    Check(sBox, L["hide blocked leaders"], nil, 0, y, function() return cfg().hideBlocked end, function(v) cfg().hideBlocked = v end)
    Check(sBox, L["only the newest listing per leader (anti-spam)"], nil, 0, y - 22, function() return cfg().dedupeLeader end, function(v) cfg().dedupeLeader = v end)
    Check(sBox, L["hide playstyle \"Expert\""], nil, 0, y - 44, function() return cfg().hideExpert end, function(v) cfg().hideExpert = v end)
    sBox:SetSize(W, 58 - y)

    local aBox = CreateFrame("Frame", nil, anchor:GetParent())
    aBox:SetPoint("TOPLEFT", sBox, "BOTTOMLEFT", 0, -10)
    Section(aBox, L["Applicants to your group"], 0)
    y = -24
    if dungeon then
        -- a minimum does nothing while unwanted applicants are "off": switch to "hide" (never to "decline")
        Number(aBox, L["Min. applicant score (0 = off)"], "appMinScore", 0, y, nil, function(v)
            local c = cfg()
            if v > 0 and c.appMode == "off" then
                c.appMode = "hide"
                for _, f in ipairs(refreshers) do f() end
            end
        end)
        y = y - 28
    end
    LangDropdown(aBox, L["Applicant languages"], 0, y, 300, function() return cfg().appHiddenLangs end)
    Dropdown(aBox, L["Unwanted applicants"], 0, y - 28, 300,
        { off = L["off"], hide = L["hide"], decline = L["decline by button"] },
        { "off", "hide", "decline" },
        function() return cfg().appMode end, function(v) cfg().appMode = v end)
    Check(aBox, L["chat message"], nil, 316, y - 32, function() return ns.db.appMessages end, function(v)
        ns.db.appMessages = v
        for _, f in ipairs(refreshers) do f() end -- the same switch is on the other list tab
    end)
    local hint = dungeon
        and L["The score is Blizzard's M+ rating (not Raider.IO) and counts only for your own Mythic+ group; every member of an application must reach it. \"hide\" removes unwanted applicants from your list, \"decline\" also shows a button that declines them."]
        or L["Ticked languages are wanted. \"hide\" removes unwanted applicants from your list, \"decline\" also shows a button that declines them."]
    Text(aBox, hint, 0, y - 58, C.dim, W, "GameFontDisableSmall")
    aBox:SetSize(W, 96 - y)
    return aBox
end

-- pool of check boxes whose labels are filled in later
local function DynChecks(parent, count, y0)
    local pool = {}
    for i = 1, count do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local cb = CreateFrame("CheckButton", nil, parent)
        cb:SetSize(14, 14)
        cb:SetPoint("TOPLEFT", col * 244, y0 - row * 24)
        Flat(cb, C.panel, C.hover)
        cb:SetCheckedTexture("Interface\\Buttons\\WHITE8x8")
        local tex = cb:GetCheckedTexture()
        tex:ClearAllPoints(); tex:SetPoint("TOPLEFT", 3, -3); tex:SetPoint("BOTTOMRIGHT", -3, 3)
        tex:SetVertexColor(C.accent[1], C.accent[2], C.accent[3])
        cb.text = NewFS(cb, "GameFontHighlightSmall")
        cb.text:SetPoint("LEFT", cb, "RIGHT", 7, 0)
        cb.text:SetTextColor(unpack(C.text))
        cb:Hide()
        pool[i] = cb
    end
    return pool
end

local function FillChecks(pool, entries, isOn, setOn)
    for i, cb in ipairs(pool) do
        local e = entries[i]
        cb.entry = e
        cb:SetShown(e ~= nil)
        if e then
            cb.text:SetText(e.name)
            cb:SetChecked(isOn(e))
            cb:SetHitRectInsets(0, -(cb.text:GetStringWidth() + 10), -3, -3)
            cb:SetScript("OnClick", function(self) setOn(self.entry, self:GetChecked() and true or nil); ns.OnSettingChanged() end)
        end
    end
    return math.ceil(math.min(#entries, #pool) / 2)
end

-- refresh button inside the settings: a secure click on Blizzard's own refresh button
-- (Search() is protected, so addon code must not call it)
local function RefreshButton(page)
    local rb = CreateFrame("Button", nil, page, "SecureActionButtonTemplate")
    rb:SetSize(W, 24)
    rb:SetPoint("BOTTOMLEFT", page, "TOPLEFT", 0, 8)
    Flat(rb, C.panel, C.hover)
    EdgeColor(rb, C.accent)
    rb.label = NewFS(rb, "GameFontHighlightSmall")
    rb.label:SetPoint("CENTER")
    rb.label:SetText(L["Refresh the list now"])
    rb:RegisterForClicks("AnyUp")
    rb:SetAttribute("useOnKeyDown", false)
    -- only usable while a result list is open (otherwise Blizzard's search has no category to search)
    local usable
    local function bind()
        local sp = LFGListFrame and LFGListFrame.SearchPanel
        local ok = sp and sp.RefreshButton and sp:IsVisible() and sp.categoryID and sp.filters ~= nil and true or false
        if ok ~= usable and not InCombatLockdown() then
            usable = ok
            rb:SetAttribute("type", ok and "click" or nil)
            rb:SetAttribute("clickbutton", ok and sp.RefreshButton or nil)
            rb:SetAlpha(ok and 1 or 0.45)
        end
    end
    bind()
    rb:HookScript("OnShow", bind)
    local acc = 0
    rb:SetScript("OnUpdate", function(_, dt)
        acc = acc + dt
        if acc > 0.3 then acc = 0; bind() end
    end)
    rb:SetScript("OnEnter", function(self) self.bg:SetColorTexture(unpack(C.hover)) end)
    rb:SetScript("OnLeave", function(self) self.bg:SetColorTexture(unpack(C.panel)) end)
    return rb
end

local dungeonChecks, raidChecks = {}, {}

local function BuildDungeonsPage(p)
    RefreshButton(p)
    local dBox = CreateFrame("Frame", nil, p)
    dBox:SetPoint("TOPLEFT", 0, 0); dBox:SetSize(W, 60)
    Section(dBox, L["Mythic+ dungeons of the season"], 0)
    Text(dBox, L["Only the ticked dungeons are shown, whatever the difficulty. Nothing ticked = all dungeons."],
        0, -20, C.dim, W, "GameFontDisableSmall")
    dungeonChecks = DynChecks(dBox, 12, -44)
    dBox.empty = Text(dBox, L["No season dungeons found – open the dungeon search once and come back."],
        0, -44, C.dim, W, "GameFontDisableSmall")

    BuildCategoryBlocks(dBox, "dungeon")

    p:SetScript("OnShow", function()
        local dungeons = ns.SeasonDungeons()
        dBox.empty:SetShown(#dungeons == 0)
        local rows = FillChecks(dungeonChecks, dungeons,
            function(e) return ns.db.dungeonShow[e.name] end,
            function(e, v) ns.db.dungeonShow[e.name] = v end)
        dBox:SetHeight(44 + math.max(rows, 1) * 24)
    end)
end

local function BuildRaidsPage(p)
    RefreshButton(p)
    local rBox = CreateFrame("Frame", nil, p)
    rBox:SetPoint("TOPLEFT", 0, 0); rBox:SetSize(W, 60)
    Section(rBox, L["Raids of the season"], 0)
    raidChecks = DynChecks(rBox, 6, -24)
    rBox.empty = Text(rBox, L["No current raids found – open the raid search once and come back."],
        0, -24, C.dim, W, "GameFontDisableSmall")

    local dBox = CreateFrame("Frame", nil, p)
    dBox:SetPoint("TOPLEFT", rBox, "BOTTOMLEFT", 0, -10); dBox:SetSize(W, 50)
    Section(dBox, L["Difficulty"], 0)
    for i, id in ipairs({ 14, 15, 16 }) do
        local name = GetDifficultyInfo and GetDifficultyInfo(id) or tostring(id)
        Check(dBox, name, nil, (i - 1) * 160, -24,
            function() return ns.db.raidDiff[id] end,
            function(v) ns.db.raidDiff[id] = v or nil end)
    end

    local bBox = CreateFrame("Frame", nil, p)
    bBox:SetPoint("TOPLEFT", dBox, "BOTTOMLEFT", 0, -10); bBox:SetSize(W, 108)
    Section(bBox, L["Bosses already killed (raids)"], 0)
    Check(bBox, L["fresh ID only (0 bosses killed)"], "bossFresh", 0, -24)
    Number(bBox, L["at least this many bosses (0 = any)"], "bossMin", 0, -48, 270)
    Number(bBox, L["at most this many bosses (0 = any)"], "bossMax", 0, -76, 270)

    BuildCategoryBlocks(bBox, "raid")

    p:SetScript("OnShow", function()
        local raids = ns.CurrentRaidGroups()
        rBox.empty:SetShown(#raids == 0)
        local rows = FillChecks(raidChecks, raids,
            function(e) return ns.db.raidShow[e.key] end,
            function(e, v) ns.db.raidShow[e.key] = v end)
        rBox:SetHeight(24 + math.max(rows, 1) * 24)
    end)
end

-- appearance tab: scale, font, size, skin ------------------------------------------------------
-- slider 60-150 %, scales the window live. The slider sits inside the window that gets scaled, so the
-- mouse is mapped from where the drag started and the window is re-anchored to keep the slider in place.
local function ScaleSlider(parent, x, y, w)
    local label = NewFS(parent, "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", x, y - 4)
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(w, 18)
    s:SetPoint("TOPLEFT", x, y - 24)
    s:EnableMouse(true)
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(4)
    track:SetColorTexture(unpack(C.control))
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(10, 18)
    thumb:SetColorTexture(unpack(C.accent))
    local MIN, MAX = 60, 150
    local value = 100
    local function snap(v) return math.max(MIN, math.min(MAX, math.floor(v / 5 + 0.5) * 5)) end
    local function show()
        label:SetText(L["Scale"] .. ": " .. AccHex() .. value .. " %|r")
        thumb:ClearAllPoints()
        thumb:SetPoint("CENTER", s, "LEFT", (value - MIN) / (MAX - MIN) * w, 0)
    end
    local function apply(v)
        if v == value then return end
        value = v
        ns.db.ui.scale = v
        if frame then
            local es = frame:GetEffectiveScale()
            local sl, st = s:GetLeft() * es, s:GetTop() * es
            frame:SetScale(v / 100)
            es = frame:GetEffectiveScale()
            local nl, nt = s:GetLeft() * es, s:GetTop() * es
            local point, rel, relPoint, px, py = frame:GetPoint()
            if point then
                frame:ClearAllPoints()
                frame:SetPoint(point, rel, relPoint, px + (sl - nl) / es, py + (st - nt) / es)
            end
        end
        show()
    end
    local drag
    s:SetScript("OnMouseDown", function(self)
        local es = self:GetEffectiveScale()
        local cx = GetCursorPosition()
        -- a click on the bar jumps there first
        local f = math.max(0, math.min(1, (cx - self:GetLeft() * es) / (w * es)))
        drag = { x0 = cx, px = w * es, f0 = f }
        apply(snap(MIN + f * (MAX - MIN)))
    end)
    s:SetScript("OnMouseUp", function() drag = nil end)
    s:SetScript("OnUpdate", function()
        if not drag then return end
        if not IsMouseButtonDown("LeftButton") then drag = nil return end
        local f = math.max(0, math.min(1, drag.f0 + (GetCursorPosition() - drag.x0) / drag.px))
        apply(snap(MIN + f * (MAX - MIN)))
    end)
    refreshers[#refreshers + 1] = function() value = snap(ns.db.ui.scale or 100); show() end
    return s
end

local function BuildAppearancePage(p)
    local ui = function() return ns.db.ui end
    local function rebuild() C_Timer.After(0, function() ns.RebuildUI() end) end

    Section(p, L["Window"], 0)
    ScaleSlider(p, 0, -24, 238)
    Dropdown(p, L["Skin"], 250, -28, 238,
        { dark = L["Dark"], midnight = L["Midnight blue"], light = L["Light"], classic = L["Classic (old WoW look)"] },
        SKIN_ORDER,
        function() return ui().skin end, function(v) ui().skin = v; rebuild() end)

    Section(p, L["Text"], -76)
    local fontValues = { default = L["Game default"] }
    for k, n in pairs(FONT_NAME) do fontValues[k] = n end
    Dropdown(p, L["Font"], 0, -100, 238, fontValues, FONT_ORDER,
        function() return FONT_PATH[ui().font] and ui().font or "default" end, function(v) ui().font = v; rebuild() end)

    local reset = FlatButton(p, L["Reset appearance"], 200, 22)
    reset:SetPoint("TOPLEFT", 0, -146)
    reset:SetScript("OnClick", function()
        ns.db.ui.scale, ns.db.ui.font, ns.db.ui.skin = 100, "default", "dark"
        rebuild()
    end)
end

local TABS = {
    { key = "general",  label = L["General"],  build = BuildGeneralPage },
    { key = "dungeons", label = L["Dungeons"], build = BuildDungeonsPage },
    { key = "raids",    label = L["Raids"],    build = BuildRaidsPage },
    { key = "look",     label = L["Appearance"], build = BuildAppearancePage },
}

local function SelectTab(key)
    for i, t in ipairs(TABS) do
        local on = (t.key == key)
        pages[t.key]:SetShown(on)
        tabs[i].line:SetShown(on)
        tabs[i].label:SetTextColor(unpack(on and C.text or C.dim))
    end
    frame.current = key
end

local function Build()
    local cfg = ns.db.ui
    ApplySkin(cfg.skin)
    local blizz
    if C.classic then -- the standard Blizzard window (gold-grey frame, dark inset), same look as the group finder
        local ok, f = pcall(CreateFrame, "Frame", "PremadeCompassConfig", UIParent, "BasicFrameTemplateWithInset")
        if ok and f then frame, blizz = f, true end
    end
    frame = frame or CreateFrame("Frame", "PremadeCompassConfig", UIParent, "BackdropTemplate")
    frame:SetScale(math.max(0.5, math.min(2, (cfg.scale or 100) / 100)))
    frame:SetSize(520, 650)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:Hide()
    local inset = 1
    if blizz then
        inset = 3
    elseif C.classic then
        inset = 4
        frame:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 32, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
    else
        Flat(frame, C.bg)
    end
    tinsert(UISpecialFrames, "PremadeCompassConfig")

    -- header
    local h = CreateFrame("Frame", nil, frame)
    h:SetPoint("TOPLEFT", inset, -inset)
    h:SetPoint("TOPRIGHT", blizz and -26 or -inset, -inset)
    h:SetHeight(blizz and 22 or 28) -- sits exactly in the Blizzard title bar
    h.t = h:CreateTexture(nil, "ARTWORK")
    h.t:SetAllPoints()
    h.t:SetColorTexture(unpack(C.header))
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() frame:StartMoving() end)
    h:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    local title = NewFS(h, "GameFontHighlight")
    title:SetPoint("LEFT", 10, 0)
    title:SetText("PremadeCompass")
    local ver = NewFS(h, "GameFontDisableSmall")
    ver:SetPoint("LEFT", title, "RIGHT", 8, -1)
    ver:SetText("CompassFamily")
    local accent = frame:CreateTexture(nil, "ARTWORK")
    accent:SetPoint("TOPLEFT", h, "BOTTOMLEFT")
    accent:SetPoint("TOPRIGHT", h, "BOTTOMRIGHT")
    accent:SetHeight(1)
    accent:SetColorTexture(unpack(C.accent))
    if blizz then accent:Hide() end -- the Blizzard frame has its own title bar
    local close = CreateFrame("Button", nil, h)
    close:SetSize(28, 28)
    close:SetPoint("RIGHT")
    local x = NewFS(close, "GameFontHighlightLarge")
    x:SetPoint("CENTER", 0, 1); x:SetText("×"); x:SetTextColor(unpack(C.dim))
    if blizz then close:Hide() end -- the Blizzard frame brings its own close button
    close:SetScript("OnEnter", function() x:SetTextColor(unpack(C.danger)) end)
    close:SetScript("OnLeave", function() x:SetTextColor(unpack(C.dim)) end)
    close:SetScript("OnClick", function() frame:Hide() end)

    -- master switch in the header
    local sw = CreateFrame("CheckButton", nil, h)
    sw:SetSize(14, 14)
    sw:SetPoint("RIGHT", close, "LEFT", -92, 0)
    Flat(sw, C.panel, C.hover)
    sw:SetCheckedTexture("Interface\\Buttons\\WHITE8x8")
    local st = sw:GetCheckedTexture()
    st:ClearAllPoints(); st:SetPoint("TOPLEFT", 3, -3); st:SetPoint("BOTTOMRIGHT", -3, 3)
    st:SetVertexColor(C.accent[1], C.accent[2], C.accent[3])
    local sl = NewFS(sw, "GameFontHighlightSmall")
    sl:SetPoint("LEFT", sw, "RIGHT", 6, 0)
    sl:SetText(L["Filter active"])
    sw:SetScript("OnClick", function(self) ns.db.filterEnabled = self:GetChecked() and true or false; ns.OnSettingChanged() end)
    refreshers[#refreshers + 1] = function() sw:SetChecked(ns.db.filterEnabled) end

    -- tabs
    local x0 = 12
    for i, t in ipairs(TABS) do
        local b = CreateFrame("Button", nil, frame)
        b:SetSize(120, 26)
        b:SetPoint("TOPLEFT", x0 + (i - 1) * 124, -36)
        b.label = NewFS(b, "GameFontHighlight")
        b.label:SetPoint("CENTER")
        b.label:SetText(t.label)
        b.line = b:CreateTexture(nil, "OVERLAY")
        b.line:SetPoint("BOTTOMLEFT"); b.line:SetPoint("BOTTOMRIGHT"); b.line:SetHeight(2)
        b.line:SetColorTexture(unpack(C.accent))
        b:SetScript("OnClick", function() SelectTab(t.key) end)
        b:SetScript("OnEnter", function(self) if frame.current ~= t.key then self.label:SetTextColor(unpack(C.text)) end end)
        b:SetScript("OnLeave", function(self) if frame.current ~= t.key then self.label:SetTextColor(unpack(C.dim)) end end)
        tabs[i] = b
    end
    local sep = frame:CreateTexture(nil, "ARTWORK")
    sep:SetPoint("TOPLEFT", inset, -62); sep:SetPoint("TOPRIGHT", -inset, -62); sep:SetHeight(1)
    sep:SetColorTexture(1, 1, 1, 0.08)

    for _, t in ipairs(TABS) do
        local p = CreateFrame("Frame", nil, frame)
        p:SetPoint("TOPLEFT", 16, t.key == "general" and -76 or -108) -- list tabs leave room for the refresh button
        p:SetPoint("BOTTOMRIGHT", -16, 14)
        p:Hide()
        pages[t.key] = p
        t.build(p)
    end

    frame:SetScript("OnHide", CloseMenu)
    frame:SetScript("OnShow", function()
        for _, f in ipairs(refreshers) do f() end
        for _, f in ipairs(live) do f() end
    end)
    SelectTab("general")
end

-- rebuild the window (skin / font / scale are applied while it is built)
function ns.RebuildUI()
    if not frame then return end
    CloseMenu()
    local shown, cur = frame:IsShown(), frame.current
    local point, _, relPoint, px, py = frame:GetPoint()
    frame:Hide()
    frame:SetParent(nil)
    for i, name in ipairs(UISpecialFrames) do
        if name == "PremadeCompassConfig" then table.remove(UISpecialFrames, i) break end
    end
    _G.PremadeCompassConfig = nil
    frame, pages, tabs, refreshers, live = nil, {}, {}, {}, {}
    if menu then menu:Hide(); menu = nil end
    Build()
    frame:ClearAllPoints()
    frame:SetPoint(point or "CENTER", UIParent, relPoint or "CENTER", px or 0, py or 0)
    SelectTab(cur or "look")
    if shown then frame:Show() end
end

function ns.RefreshUI()
    if frame and frame:IsShown() then for _, f in ipairs(live) do f() end end
end

-- tab that fits what the group finder is showing right now (nil = no preference)
function ns.ContextTab()
    local sp = LFGListFrame and LFGListFrame.SearchPanel
    if sp and sp.IsVisible and sp:IsVisible() then
        local cat = sp.categoryID
        if cat == (_G.GROUP_FINDER_CATEGORY_ID_RAIDS or 3) then return "raids" end
        if cat == (_G.GROUP_FINDER_CATEGORY_ID_DUNGEONS or 2) then return "dungeons" end
    end
    return nil
end

function ns.ToggleConfig(tab, forceOpen)
    if not frame then Build() end
    if not tab and not frame:IsShown() then tab = ns.ContextTab() end
    if tab and pages[tab] then SelectTab(tab) end
    if forceOpen then
        frame:Show()
    elseif frame:IsShown() then
        frame:Hide()
    else
        frame:Show()
    end
end

-- follows the group finder: open on its list (if wished) and switch to the dungeon / raid tab
local function FollowGroupFinder()
    local tab = ns.ContextTab()
    if frame and frame:IsShown() then
        if tab and pages[tab] then SelectTab(tab) end
    elseif ns.db and ns.db.autoOpen then
        ns.ToggleConfig(tab, true)
    end
end

-- header button pinned to the Dungeons & Raids window ---------------------------------------
local btn
function ns.UpdateStatus()
    if not btn then return end
    local s = ns.stats
    if ns.db.filterEnabled then
        btn.label:SetText(string.format("PremadeCompass  |cff55a0ff%d|r/%d", s.after or 0, s.before or 0))
        btn.label:SetTextColor(unpack(D.text))
    else
        btn.label:SetText("PremadeCompass  " .. L["off"])
        btn.label:SetTextColor(unpack(D.dim))
    end
    btn:SetWidth(math.max(90, btn.label:GetStringWidth() + 18))
end

-- same look as the header button, for other small buttons above the window (applicant decline)
function ns.HeaderStyle(b)
    Flat(b, D.header)
    EdgeColor(b, D.accent)
    b:SetScript("OnEnter", function(self) self.bg:SetColorTexture(unpack(D.hover)) end)
    b:SetScript("OnLeave", function(self) self.bg:SetColorTexture(unpack(D.header)) end)
end

local function CreateButton()
    if btn then return end
    local host = PVEFrame
    if not host then return end
    btn = CreateFrame("Button", "PremadeCompassButton", host)
    btn:SetHeight(20)
    btn:SetFrameStrata("HIGH")
    btn:SetClampedToScreen(true) -- stays visible even if the window sits at the screen top
    -- pinned to the top edge of the Dungeons & Raids window
    btn:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", -4, 1)
    Flat(btn, D.header)
    EdgeColor(btn, D.accent)
    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.label:SetPoint("CENTER")
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    ns.headerButton = btn
    btn:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            ns.db.filterEnabled = not ns.db.filterEnabled
            ns.OnSettingChanged()
        else
            ns.ToggleConfig()
        end
    end)
    btn:SetScript("OnEnter", function(self)
        self.bg:SetColorTexture(unpack(D.hover))
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:AddLine("PremadeCompass")
        GameTooltip:AddLine(L["Left click: settings"], 1, 1, 1)
        GameTooltip:AddLine(L["Right click: filter on/off"], 1, 1, 1)
        local s = ns.stats
        GameTooltip:AddLine(string.format(L["Hidden: %d blocked, %d duplicates"],
            s.blocked or 0, s.spam or 0), 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function(self) self.bg:SetColorTexture(unpack(D.header)); GameTooltip:Hide() end)
    ns.UpdateStatus()

end

ns.OnReady(function()
    local function later() C_Timer.After(0, FollowGroupFinder) end
    -- close the settings again when the group finder goes away (only with "open together")
    local function closeWith()
        C_Timer.After(0, function()
            if ns.db and ns.db.autoOpen and frame and frame:IsShown()
                and not (LFGListFrame and LFGListFrame:IsVisible()) then
                frame:Hide()
            end
        end)
    end
    pcall(function()
        if LFGListFrame then LFGListFrame:HookScript("OnHide", closeWith) end
        if PVEFrame then PVEFrame:HookScript("OnHide", closeWith) end
        if LFGListFrame then
            LFGListFrame:HookScript("OnShow", later)
            local sp = LFGListFrame.SearchPanel
            if sp then sp:HookScript("OnShow", later) end
        end
        if LFGListSearchPanel_SetCategory then
            hooksecurefunc("LFGListSearchPanel_SetCategory", later)
        end
    end)
    local ok, err = pcall(CreateButton)
    if not ok then ns.Print("button error:", err) end
    if not btn and LFGListFrame then
        -- PVEFrame did not exist yet: retry as soon as the group finder is shown
        LFGListFrame:HookScript("OnShow", function()
            local ok2, err2 = pcall(CreateButton)
            if not ok2 then ns.Print("button error:", err2) end
        end)
    end
end)
