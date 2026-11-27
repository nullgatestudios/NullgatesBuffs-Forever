-- Copied from NullgatesFortitude-Forever (Options.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Fortitude: settings. Options.Build(container) lays out every setting and is used both by
-- the addon's own window and by Nullgate's Addon Config when installed (in a scroll frame there).
local addonName, ns = ...; if ns.Module then ns = ns.Module("priest"); if not ns then return end end

local L = ns.L
local Options = {}
ns.Options = Options

local FULL_TITLE = "Nullgate's Fortitude - Forever"
local window

local K = NullgateBuffKit
local W = K.Widgets(function() if ns.Refresh then ns.Refresh() end end)
local Header, Check, Stepper = W.Header, W.Check, W.Stepper
local function Button(parent, text, x, y, width, onClick) return W.Button(parent, text, x, y, width, onClick) end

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
    window = K.ShowWindow("NullgatesFortitudeOptions", FULL_TITLE, 400, Options.Build, window)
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
        buildUI = function(container) K.BuildScrolling(container, Options.Build) end,
        toggleMovers = function(state) ns.db.locked = not state; ns.Buttons.Update() end,
        resetMovers = function() ns.Buttons.ResetPosition() end,
        isMoversUnlocked = function() return not ns.db.locked end,
    })
    Options.registered = true
end
