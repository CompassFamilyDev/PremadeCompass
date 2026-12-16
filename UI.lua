-------------------------------------------------------------------------------
-- PremadeCompass - settings window (flat CompassFamily skin), header button, demo
-------------------------------------------------------------------------------
local ADDON, ns = ...
local unpack = unpack or table.unpack

local function T(en, de) return (GetLocale() == "deDE") and de or en end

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
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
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
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h or 22)
    Flat(b, C.control)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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
    box:SetTextInsets(7, 7, 0, 0)
    box:SetAutoFocus(false)
    box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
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
    local fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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
local function Number(parent, label, key, x, y, boxX)
    Text(parent, label, x, y - 4, C.text)
    local box = FlatEdit(parent, 56)
    box:SetPoint("TOPLEFT", x + (boxX or 190), y)
    box:SetNumeric(true)
    box:SetMaxLetters(5)
    local function commit(self) ns.db[key] = tonumber(self:GetText()) or 0; ns.OnSettingChanged() end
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
    local function upd() b.label:SetText(label .. ": |cff55a0ff" .. (values[get()] or tostring(get())) .. "|r") end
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

-- pages -------------------------------------------------------------------------------
local W = 488 -- usable page width

local function BuildFilterPage(p)
    Section(p, T("Show only groups …", "Nur Gruppen zeigen …"), 0)
    Check(p, T("with a free slot for my role", "mit freiem Platz für meine Rolle"), "needMyRole", 0, -24)
    Check(p, T("with required item level ≤ mine", "mit benötigtem ilvl ≤ meinem"), "ilvlOk", 0, -48)
    Check(p, T("with voice chat", "mit Voice-Chat"), "needVoice", 0, -72)
    Check(p, T("with auto-accept", "mit Auto-Annahme"), "autoAcceptOnly", 0, -96)
    Check(p, T("hide full groups", "volle Gruppen ausblenden"), "hideFull", 244, -24)
    Check(p, T("hide groups that declined me", "abgelehnte Gruppen ausblenden"), "hideDeclined", 244, -48)

    Section(p, T("Limits", "Grenzen"), -150)
    Number(p, T("Min. M+ score (0 = off)", "Min. M+-Wertung (0 = aus)"), "minScore", 0, -172)
    Number(p, T("Max. listing age in min. (0 = off)", "Max. Alter in Min. (0 = aus)"), "maxAge", 0, -200)
    Cycle(p, T("Sorting", "Sortierung"), 0, -234, 230,
        { default = T("default", "Standard"), newest = T("newest first", "neueste zuerst"), score = T("highest score", "höchste Wertung") },
        { "default", "newest", "score" },
        function() return ns.db.sortMode end, function(v) ns.db.sortMode = v end)

end

local blockRows = {}
local function BuildSellerPage(p)
    Section(p, T("Seller & spam", "Seller & Spam"), 0)
    Check(p, T("hide blocked leaders", "geblockte Leiter ausblenden"), "hideBlocked", 0, -24)
    Check(p, T("only the newest listing per leader (anti-spam)", "nur das neueste Listing pro Leiter (Anti-Spam)"), "dedupeLeader", 0, -48)
    Check(p, T("hide playstyle \"Expert\"", "Spielstil \"Experte\" ausblenden"), "hideExpert", 0, -72)
    Text(p, T("Group titles are hidden from add-ons by Blizzard, so sellers are blocked by leader: Shift+Alt+click on a group blocks (or unblocks) its leader.",
              "Gruppentitel sind für Addons von Blizzard gesperrt, deshalb werden Seller über den Leiter geblockt: Shift+Alt+Klick auf eine Gruppe blockt (oder entblockt) ihren Leiter."),
        0, -102, C.dim, W, "GameFontDisableSmall")

    Section(p, T("Blocked leaders", "Geblockte Leiter"), -150)
    p.blockCount = Text(p, "", 130, -150, C.dim, nil, "GameFontDisableSmall")
    local clear = FlatButton(p, T("Clear all", "Alle entfernen"), 110, 20)
    clear:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, -146)
    clear:SetScript("OnClick", function() wipe(ns.db.blocked); ns.OnSettingChanged() end)

    for i = 1, 7 do
        local r = FlatButton(p, "", W, 20)
        r:SetPoint("TOPLEFT", 0, -172 - (i - 1) * 22)
        r.label:ClearAllPoints()
        r.label:SetPoint("LEFT", 8, 0)
        r.x = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.x:SetPoint("RIGHT", -8, 0)
        r.x:SetText("×")
        r.x:SetTextColor(unpack(C.danger))
        r:SetScript("OnClick", function(self) if self.name then ns.db.blocked[self.name] = nil; ns.OnSettingChanged() end end)
        blockRows[i] = r
    end
    p.more = Text(p, "", 0, -172 - 7 * 22 - 2, C.dim, W, "GameFontDisableSmall")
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
        p.more:SetText(#names > 7 and string.format(T("… and %d more (/pc list)", "… und %d weitere (/pc list)"), #names - 7) or
            (#names == 0 and T("Nobody blocked yet.", "Noch niemand geblockt.") or ""))
    end
end

local LANGS = ns.LANG_ORDER
local function LangGrid(p, y0, dbKey)
    for i, lang in ipairs(LANGS) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local names = ns.COUNTRYNAMES
        local loc = names and (names[GetLocale()] or names.enUS)
        local label = ns.FlagMarkup(lang) .. "  " .. ((loc and loc[lang]) or lang)
        Check(p, label, nil, col * 236, y0 - row * 26,
            function() return ns.db[dbKey][lang] end,
            function(v) ns.db[dbKey][lang] = v or nil end)
    end
end

local function BuildFlagsPage(p)
    Section(p, T("Show flags", "Flaggen anzeigen"), 0)
    Check(p, T("in the group list", "in der Gruppenliste"), "flagList", 0, -24)
    Check(p, T("in the group tooltip", "im Gruppen-Tooltip"), "flagTooltip", 0, -48)
    Check(p, T("for applicants", "bei Bewerbern"), "flagApplicants", 0, -72)
    Check(p, T("in player tooltips", "in Spieler-Tooltips"), "flagUnit", 0, -96)
    Check(p, T("country name in tooltip", "Ländername im Tooltip"), "flagName", 236, -24)
    Check(p, T("US time zone in tooltip", "US-Zeitzone im Tooltip"), "flagTimezone", 236, -48)
    Check(p, T("only foreign languages", "nur fremde Sprachen"), "flagForeignOnly", 236, -72)
    Cycle(p, T("Region", "Region"), 236, -94, 220,
        { auto = "auto", europe = "Europe", america = "America/Oceania" }, { "auto", "europe", "america" },
        function() return ns.db.region end, function(v) ns.db.region = v end)

    Section(p, T("Hide leaders speaking …", "Leiter ausblenden, die … sprechen"), -140)
    LangGrid(p, -166, "hiddenLangs")
end

local function BuildApplicantsPage(p)
    Section(p, T("Applicants to my group", "Bewerber für meine Gruppe"), 0)
    Cycle(p, T("Unwanted languages", "Unerwünschte Sprachen"), 0, -24, 300,
        { off = T("off", "aus"), hide = T("hide", "ausblenden"), decline = T("decline automatically", "automatisch ablehnen") },
        { "off", "hide", "decline" },
        function() return ns.db.appMode end, function(v) ns.db.appMode = v end)
    Text(p, T("Applies only to open applications. \"hide\" just removes them from your list; \"decline\" declines them for you.",
              "Gilt nur für offene Bewerbungen. \"ausblenden\" nimmt sie nur aus deiner Liste; \"ablehnen\" lehnt sie für dich ab."),
        0, -54, C.dim, W, "GameFontDisableSmall")
    Section(p, T("Applicants speaking …", "Bewerber, die … sprechen"), -90)
    LangGrid(p, -116, "appHiddenLangs")
end

-- "Content" tab: season dungeons, season raids, bosses killed ------------------------------------------
local dungeonChecks, raidChecks = {}, {}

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
        cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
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

local function BuildContentPage(p)
    -- three stacked blocks; the first two grow with the number of entries
    local dBox = CreateFrame("Frame", nil, p)
    dBox:SetPoint("TOPLEFT", 0, 0); dBox:SetSize(W, 60)
    local rBox = CreateFrame("Frame", nil, p)
    rBox:SetPoint("TOPLEFT", dBox, "BOTTOMLEFT", 0, -10); rBox:SetSize(W, 60)
    local bBox = CreateFrame("Frame", nil, p)
    bBox:SetPoint("TOPLEFT", rBox, "BOTTOMLEFT", 0, -10); bBox:SetSize(W, 140)

    Section(dBox, T("Mythic+ dungeons of the season", "Mythic+-Dungeons der Season"), 0)
    Text(dBox, T("Only the ticked dungeons are shown, whatever the difficulty. Nothing ticked = all dungeons.",
                 "Es werden nur die angehakten Dungeons gezeigt, egal welche Schwierigkeit. Nichts angehakt = alle Dungeons."),
        0, -20, C.dim, W, "GameFontDisableSmall")
    dungeonChecks = DynChecks(dBox, 12, -44)
    dBox.empty = Text(dBox, T("No season dungeons found – open the dungeon search once and come back.",
                              "Keine Season-Dungeons gefunden – einmal die Dungeonsuche öffnen und wiederkommen."),
        0, -44, C.dim, W, "GameFontDisableSmall")

    Section(rBox, T("Raids of the season", "Schlachtzüge der Season"), 0)
    raidChecks = DynChecks(rBox, 6, -24)
    rBox.empty = Text(rBox, T("No current raids found – open the raid search once and come back.",
                              "Keine aktuellen Raids gefunden – einmal die Schlachtzugsuche öffnen und wiederkommen."),
        0, -24, C.dim, W, "GameFontDisableSmall")

    Section(bBox, T("Bosses already killed (raids)", "Bereits besiegte Bosse (Raids)"), 0)
    Check(bBox, T("fresh ID only (0 bosses killed)", "nur frische ID (0 Bosse besiegt)"), "bossFresh", 0, -24)
    Number(bBox, T("at least this many bosses (0 = any)", "mindestens so viele Bosse (0 = egal)"), "bossMin", 0, -52, 270)
    Number(bBox, T("at most this many bosses (0 = any)", "höchstens so viele Bosse (0 = egal)"), "bossMax", 0, -80, 270)
    Text(bBox, T("Example: min 1, max 3 shows groups that have killed 1 to 3 bosses.",
                 "Beispiel: mindestens 1, höchstens 3 zeigt Gruppen mit 1 bis 3 besiegten Bossen."),
        0, -112, C.dim, W, "GameFontDisableSmall")

    p:SetScript("OnShow", function()
        local dungeons = ns.SeasonDungeons()
        dBox.empty:SetShown(#dungeons == 0)
        local rows = FillChecks(dungeonChecks, dungeons,
            function(e) return ns.db.dungeonShow[e.name] end,
            function(e, v) ns.db.dungeonShow[e.name] = v end)
        dBox:SetHeight(44 + math.max(rows, 1) * 24)

        local raids = ns.CurrentRaidGroups()
        rBox.empty:SetShown(#raids == 0)
        rows = FillChecks(raidChecks, raids,
            function(e) return ns.db.raidShow[e.key] end,
            function(e, v) ns.db.raidShow[e.key] = v end)
        rBox:SetHeight(24 + math.max(rows, 1) * 24)
    end)
end

local TABS = {
    { key = "filter", label = T("Filter", "Filter"),   build = BuildFilterPage },
    { key = "seller", label = T("Seller", "Seller"),   build = BuildSellerPage },
    { key = "flags",  label = T("Flags", "Flaggen"),   build = BuildFlagsPage },
    { key = "apps",   label = T("Applicants", "Bewerber"), build = BuildApplicantsPage },
    { key = "content", label = T("Content", "Inhalte"), build = BuildContentPage },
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
    frame = CreateFrame("Frame", "PremadeCompassConfig", UIParent)
    frame:SetSize(520, 500)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:Hide()
    Flat(frame, C.bg)
    tinsert(UISpecialFrames, "PremadeCompassConfig")

    -- header
    local h = CreateFrame("Frame", nil, frame)
    h:SetPoint("TOPLEFT", 1, -1)
    h:SetPoint("TOPRIGHT", -1, -1)
    h:SetHeight(28)
    h.t = h:CreateTexture(nil, "ARTWORK")
    h.t:SetAllPoints()
    h.t:SetColorTexture(unpack(C.header))
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() frame:StartMoving() end)
    h:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    local title = h:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("LEFT", 10, 0)
    title:SetText("PremadeCompass")
    local ver = h:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    ver:SetPoint("LEFT", title, "RIGHT", 8, -1)
    ver:SetText("CompassFamily")
    local accent = frame:CreateTexture(nil, "ARTWORK")
    accent:SetPoint("TOPLEFT", h, "BOTTOMLEFT")
    accent:SetPoint("TOPRIGHT", h, "BOTTOMRIGHT")
    accent:SetHeight(1)
    accent:SetColorTexture(unpack(C.accent))
    local close = CreateFrame("Button", nil, h)
    close:SetSize(28, 28)
    close:SetPoint("RIGHT")
    local x = close:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    x:SetPoint("CENTER", 0, 1); x:SetText("×"); x:SetTextColor(unpack(C.dim))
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
    local sl = sw:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sl:SetPoint("LEFT", sw, "RIGHT", 6, 0)
    sl:SetText(T("Filter active", "Filter aktiv"))
    sw:SetScript("OnClick", function(self) ns.db.filterEnabled = self:GetChecked() and true or false; ns.OnSettingChanged() end)
    refreshers[#refreshers + 1] = function() sw:SetChecked(ns.db.filterEnabled) end

    -- tabs
    local x0 = 12
    for i, t in ipairs(TABS) do
        local b = CreateFrame("Button", nil, frame)
        b:SetSize(98, 26)
        b:SetPoint("TOPLEFT", x0 + (i - 1) * 100, -36)
        b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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
    sep:SetPoint("TOPLEFT", 1, -62); sep:SetPoint("TOPRIGHT", -1, -62); sep:SetHeight(1)
    sep:SetColorTexture(1, 1, 1, 0.08)

    for _, t in ipairs(TABS) do
        local p = CreateFrame("Frame", nil, frame)
        p:SetPoint("TOPLEFT", 16, -76)
        p:SetPoint("BOTTOMRIGHT", -16, 14)
        p:Hide()
        pages[t.key] = p
        t.build(p)
    end

    frame:SetScript("OnShow", function()
        for _, f in ipairs(refreshers) do f() end
        for _, f in ipairs(live) do f() end
    end)
    SelectTab("filter")
end

function ns.RefreshUI()
    if frame and frame:IsShown() then for _, f in ipairs(live) do f() end end
end

function ns.ToggleConfig(tab, forceOpen)
    if not frame then Build() end
    if tab and pages[tab] then SelectTab(tab) end
    if forceOpen then
        frame:Show()
    elseif frame:IsShown() then
        frame:Hide()
    else
        frame:Show()
    end
end

-- header button pinned to the Dungeons & Raids window ---------------------------------------
local btn
function ns.UpdateStatus()
    if not btn then return end
    local s = ns.stats
    if ns.db.filterEnabled then
        btn.label:SetText(string.format("PremadeCompass  |cff55a0ff%d|r/%d", s.after or 0, s.before or 0))
        btn.label:SetTextColor(unpack(C.text))
    else
        btn.label:SetText("PremadeCompass  " .. T("off", "aus"))
        btn.label:SetTextColor(unpack(C.dim))
    end
    btn:SetWidth(math.max(90, btn.label:GetStringWidth() + 18))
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
    Flat(btn, C.header)
    EdgeColor(btn, C.accent)
    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.label:SetPoint("CENTER")
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            ns.db.filterEnabled = not ns.db.filterEnabled
            ns.OnSettingChanged()
        else
            ns.ToggleConfig()
        end
    end)
    btn:SetScript("OnEnter", function(self)
        self.bg:SetColorTexture(unpack(C.hover))
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:AddLine("PremadeCompass")
        GameTooltip:AddLine(T("Left click: settings", "Linksklick: Einstellungen"), 1, 1, 1)
        GameTooltip:AddLine(T("Right click: filter on/off", "Rechtsklick: Filter an/aus"), 1, 1, 1)
        local s = ns.stats
        GameTooltip:AddLine(string.format(T("Hidden: %d blocked, %d duplicates", "Ausgeblendet: %d geblockt, %d doppelt"),
            s.blocked or 0, s.spam or 0), 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function(self) self.bg:SetColorTexture(unpack(C.header)); GameTooltip:Hide() end)
    ns.UpdateStatus()
end

ns.OnReady(function()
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
