-- Copied from NullgatesDruidWild-Forever (Options.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Druid Wild: settings. Options.Build(container) lays out every setting and is used both by the
-- addon's own window and by Nullgate's Addon Config when installed (in a scroll frame there).
local addonName, ns = ...; if ns.Module then ns = ns.Module("druid"); if not ns then return end end

local L = ns.L
local K = NullgateBuffKit
local Options = {}
ns.Options = Options

local FULL_TITLE = "Nullgate's Druid Wild - Forever"
local window
local W = K.Widgets(function() if ns.Refresh then ns.Refresh() end end)

-- Lays out every setting inside container; returns the height used.
function Options.Build(container)
    local db = ns.db
    local y = -12
    y = W.Header(container, L["Bar"], y)
    y = W.Check(container, L["Lock the bar (unlock to drag it)"], function() return db.locked end, function(v) db.locked = v end, y)
    y = W.Check(container, L["Hide the bar while every buff is fresh"], function() return db.hideWhenFresh end, function(v) db.hideWhenFresh = v end, y)
    y = W.Stepper(container, L["Bar scale"], function() return db.scale end, function(v) db.scale = v end, 0.5, 2, 0.1, "%.1f", y)
    y = W.Check(container, L["Show the Top Up button"], function() return db.showTopUp end, function(v) db.showTopUp = v end, y)
    W.Button(container, L["Reset bar position"], 16, y, 170, function() ns.Buttons.ResetPosition() end)
    W.Button(container, L["Show the plan"], 196, y, 170, function() ns.PlanWindow.Show() end)
    y = y - 36

    if #ns.ARMORS > 0 then
    y = W.Header(container, L["Armor"], y)
    W.Dropdown(container, 16, y, 230, function()
        local items = { { value = "auto", text = L["The best one you know"] } }
        for _, a in ipairs(ns.ARMORS) do
            items[#items + 1] = { value = a.key, text = ns.Group.SpellName(a.ranks[1][1]) or a.key }
        end
        return items
    end, function() return db.armor end, function(key) db.armor = key; if ns.Refresh then ns.Refresh() end end)
    y = y - 32
    end

    y = W.Header(container, L["Buffs"], y)
    -- The game's own spell names, in the player's language.
    for _, b in ipairs(ns.BUFFS) do
        local key = b.key
        y = W.Check(container, ns.Group.SpellName(b.single[1][1]) or key, function() return db.buffs[key] end,
            function(v) db.buffs[key] = v; ns.Group.Hello() end, y)
    end
    y = W.Check(container, L["Thorns on melee too (always on tanks)"], function() return db.thornsMelee end, function(v) db.thornsMelee = v end, y)
    y = W.Note(container, L["Druids running the addon share these out: each takes some buffs, or some raid groups."], y, 34)

    y = W.Header(container, L["Smart macro"], y)
    y = W.Note(container, L["One action-bar button: it casts the right buff on your friendly target, or tops up your group when you have no friendly target. It updates out of combat."],
        y, 44, "GameFontHighlightSmall")
    W.Button(container, L["Make the smart macro"], 16, y, 200, function() ns.Macro.Make() end)
    y = y - 36

    y = W.Header(container, L["Warnings"], y)
    y = W.Stepper(container, L["Red when under (minutes)"], function() return db.warnMinutes end, function(v) db.warnMinutes = v end, 1, 30, 1, "%d", y)
    y = W.Stepper(container, L["Top Up refreshes under (minutes)"], function() return db.topUpMinutes end, function(v) db.topUpMinutes = v end, 1, 30, 1, "%d", y)
    y = W.Stepper(container, L["Warn below this many Gift of the Wild reagents (0 = off)"], function() return db.reagentWarning end,
        function(v) db.reagentWarning = v end, 0, 40, 5, "%d", y)
    y = y - 8

    y = W.Header(container, L["Language"], y)
    W.Dropdown(container, 16, y, 230, function()
        local items = { { value = "auto", text = L["Automatic (game language)"] } }
        for _, entry in ipairs(ns.LANGUAGES) do items[#items + 1] = { value = entry.code, text = entry.name } end
        return items
    end, function() return db.language end, function(code)
        db.language = code
        ns.Print(L["The language changes after you type /reload."])
    end)
    y = y - 32

    y = W.Note(container, L["Commands: /ndruid (plan), /ndruid announce, /ndruid config, /ndruid macro, /ndruid check. Key bindings are under Key Bindings > AddOns."], y - 8, 0)
    return -y + 40
end

local function OwnWindow()
    window = K.ShowWindow("NullgatesDruidWildOptions", FULL_TITLE, 400, Options.Build, window)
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
        sidebarName = "Druid Wild",
        author = "Nullgate Studios",
        isNullgate = true,
        description = L["Druid buffs: Mark of the Wild shared between druids, and Thorns on the tanks."],
        db = ns.db,
        buildUI = function(container) K.BuildScrolling(container, Options.Build) end,
        toggleMovers = function(state) ns.db.locked = not state; ns.Buttons.Update() end,
        resetMovers = function() ns.Buttons.ResetPosition() end,
        isMoversUnlocked = function() return not ns.db.locked end,
    })
    Options.registered = true
end
