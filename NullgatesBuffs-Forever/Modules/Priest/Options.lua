-- Copied from NullgatesFortitude-Forever (Options.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Fortitude: settings. Options.Build(container) lays out every setting and is used both by
-- the addon's own window and by Nullgate's Addon Config when installed (in a scroll frame there).
local addonName, ns = ...; ns = ns.Module("priest"); if not ns then return end

local L = ns.L
local Options = {}
ns.Options = Options

local FULL_TITLE = "Nullgate's Fortitude - Forever"
local window

local function Apply()
    if ns.Refresh then ns.Refresh() end
end

local function Header(parent, text, y)
    local label = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, y)
    label:SetText(text)
    return y - 28
end

local function Check(parent, text, get, set, y)
    local box = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    box:SetSize(24, 24)
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, y)
    box:SetChecked(get())
    box:SetScript("OnClick", function(self) set(self:GetChecked() and true or false); Apply() end)
    local label = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("LEFT", box, "RIGHT", 4, 0)
    label:SetText(text)
    return y - 28
end

-- A number with - and + buttons (works on every client, unlike slider templates).
local function Stepper(parent, text, get, set, min, max, step, format, y)
    local label = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", 20, y - 4)
    label:SetText(text)
    local value = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    value:SetPoint("TOPLEFT", parent, "TOPLEFT", 300, y - 4)
    local function Show() value:SetText(string.format(format, get())) end
    local function Change(delta)
        local new = math.floor((get() + delta) / step + 0.5) * step
        set(math.max(min, math.min(max, new)))
        Show()
        Apply()
    end
    local minus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    minus:SetSize(24, 20)
    minus:SetPoint("TOPLEFT", parent, "TOPLEFT", 264, y)
    minus:SetText("-")
    minus:SetScript("OnClick", function() Change(-step) end)
    local plus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    plus:SetSize(24, 20)
    plus:SetPoint("TOPLEFT", parent, "TOPLEFT", 340, y)
    plus:SetText("+")
    plus:SetScript("OnClick", function() Change(step) end)
    Show()
    return y - 28
end

local function Button(parent, text, x, y, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 22)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

-- Lays out every setting inside container; returns the height used.
function Options.Build(container)
    local db = ns.db
    local y = -12
    y = Header(container, L["Bar"], y)
    y = Check(container, L["Lock the bar (unlock to drag it)"], function() return db.locked end, function(v) db.locked = v end, y)
    y = Check(container, L["Hide the bar while every buff is fresh"], function() return db.hideWhenFresh end, function(v) db.hideWhenFresh = v end, y)
    y = Stepper(container, L["Bar scale"], function() return db.scale end, function(v) db.scale = v end, 0.5, 2, 0.1, "%.1f", y)
    y = Check(container, L["Show the Top Up button"], function() return db.showTopUp end, function(v) db.showTopUp = v end, y)
    Button(container, L["Reset bar position"], 16, y, 170, function() ns.Buttons.ResetPosition() end)
    Button(container, L["Show the plan"], 196, y, 170, function() ns.PlanWindow.Show() end)
    y = y - 36

    y = Header(container, L["Buffs"], y)
    -- The game's own spell names, in the player's language.
    for _, b in ipairs(ns.BUFFS) do
        local key = b.key
        local text = ns.Group.SpellName(b.single[1][1]) or key
        if key == "spirit" then text = string.format(L["%s (with the talent)"], text) end
        y = Check(container, text, function() return db.buffs[key] end, function(v) db.buffs[key] = v; ns.Group.Hello() end, y)
    end
    y = Check(container, L["Fear Ward on the tank"], function() return db.fearWard end, function(v) db.fearWard = v end, y)
    y = Check(container, L["Remind me to renew Inner Fire"], function() return db.innerFire end, function(v) db.innerFire = v end, y)
    local note = container:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", container, "TOPLEFT", 16, y)
    note:SetWidth(360)
    note:SetJustifyH("LEFT")
    note:SetText(L["Priests running the addon share these out: each takes some buffs, or some raid groups."])
    y = y - 34

    y = Header(container, L["Smart macro"], y)
    local text = container:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    text:SetPoint("TOPLEFT", container, "TOPLEFT", 16, y)
    text:SetWidth(360)
    text:SetJustifyH("LEFT")
    text:SetText(L["One action-bar button: it casts the right buff on your friendly target, or tops up your group when you have no friendly target. It updates out of combat."])
    y = y - 44
    Button(container, L["Make the smart macro"], 16, y, 200, function() ns.Macro.Make() end)
    y = y - 36

    y = Header(container, L["Warnings"], y)
    y = Stepper(container, L["Red when under (minutes)"], function() return db.warnMinutes end, function(v) db.warnMinutes = v end, 1, 30, 1, "%d", y)
    y = Stepper(container, L["Top Up refreshes under (minutes)"], function() return db.topUpMinutes end, function(v) db.topUpMinutes = v end, 1, 30, 1, "%d", y)
    y = Stepper(container, L["Warn below this many candles (0 = off)"], function() return db.candleWarning end, function(v) db.candleWarning = v end, 0, 40, 5, "%d", y)
    y = y - 8

    y = Header(container, L["Language"], y)
    local function LanguageName()
        if db.language == "auto" then return L["Automatic (game language)"] end
        for _, entry in ipairs(ns.LANGUAGES) do
            if entry.code == db.language then return entry.name end
        end
        return db.language
    end
    local picker = Button(container, LanguageName(), 16, y, 230, nil)
    picker:SetScript("OnClick", function(self)
        local nextCode = ns.LANGUAGES[1].code
        if db.language ~= "auto" then
            nextCode = "auto"
            for i, entry in ipairs(ns.LANGUAGES) do
                if entry.code == db.language and ns.LANGUAGES[i + 1] then nextCode = ns.LANGUAGES[i + 1].code end
            end
        end
        db.language = nextCode
        self:SetText(LanguageName())
        ns.Print(L["The language changes after you type /reload."])
    end)
    y = y - 32

    local commands = container:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    commands:SetPoint("TOPLEFT", container, "TOPLEFT", 16, y - 8)
    commands:SetWidth(360)
    commands:SetJustifyH("LEFT")
    commands:SetText(L["Commands: /nfort (plan), /nfort announce, /nfort config, /nfort macro, /nfort check. Key bindings are under Key Bindings > AddOns."])
    return -y + 40
end

local function OwnWindow()
    if not window then
        window = CreateFrame("Frame", "NullgatesFortitudeOptions", UIParent, "BasicFrameTemplateWithInset")
        window:SetSize(400, 700)
        window:SetPoint("CENTER")
        window:SetFrameStrata("DIALOG")
        window:SetToplevel(true)
        window:SetMovable(true)
        window:EnableMouse(true)
        window:SetClampedToScreen(true)
        window:RegisterForDrag("LeftButton")
        window:SetScript("OnDragStart", window.StartMoving)
        window:SetScript("OnDragStop", window.StopMovingOrSizing)
        if type(window.SetTitle) == "function" then window:SetTitle(FULL_TITLE)
        elseif type(window.TitleText) == "table" then window.TitleText:SetText(FULL_TITLE) end
        local content = CreateFrame("Frame", nil, window)
        content:SetPoint("TOPLEFT", window, "TOPLEFT", 4, -26)
        content:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -4, 4)
        window:SetHeight(Options.Build(content) + 30)
        if UISpecialFrames then table.insert(UISpecialFrames, "NullgatesFortitudeOptions") end
    end
    window:Show()
end

function Options.Open(standalone)
    local hub = NullgatesAddonConfigForever
    if not standalone and hub and hub.ShowUI and hub.SelectModule and Options.registered then
        hub:ShowUI()
        hub:SelectModule(addonName)
    else
        OwnWindow()
    end
end

-- Nullgate's Addon Config gives each addon a fixed-height page, so the settings go in a scroll frame
-- there (the hub hides the scroll bar when everything fits).
local function BuildScrolling(container)
    local scroll = CreateFrame("ScrollFrame", nil, container, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -24, 0)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(math.max(300, (container:GetWidth() or 0) - 24), 600)
    scroll:SetScrollChild(child)
    child:SetHeight(Options.Build(child))
    local hub = NullgatesAddonConfigForever
    local ui = hub and hub.UI
    if ui and ui.SetupAutoScroll then ui:SetupAutoScroll(scroll, child) end
end

function Options.RegisterHub()
    local hub = NullgatesAddonConfigForever
    if Options.registered or not (hub and hub.RegisterModule and ns.db) then return end
    hub:RegisterModule(addonName, {
        name = FULL_TITLE,
        sidebarName = "Fortitude",
        author = "Nullgate Studios",
        isNullgate = true,
        description = L["Priest buffs shared between priests: Fortitude, Spirit and Shadow Protection."],
        db = ns.db,
        buildUI = function(container) BuildScrolling(container) end,
        toggleMovers = function(state) ns.db.locked = not state; ns.Buttons.Update() end,
        resetMovers = function() ns.Buttons.ResetPosition() end,
        isMoversUnlocked = function() return not ns.db.locked end,
    })
    Options.registered = true
end
