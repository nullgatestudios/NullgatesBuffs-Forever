-- Nullgate's Buffs: the hub. Loaded first, it decides which class modules run:
--   "active"     your class, and its class addon isn't loaded: the module runs inside Buffs
--   "standalone" its class addon (e.g. Nullgate's Blessings) is loaded: the class addon runs instead
--   "other"      another class's module: it doesn't load at all
-- Each module file starts with `ns = ns.Module("<key>")`, which gives the module its own namespace
-- or stops the file (tools/sync_modules.py adds that line when it copies the class addon).
--
-- Settings are shared: Buffs saves each class addon's own saved variable (NullgatesBlessingsDB...).
-- When both are loaded, the copy saved most recently wins and both then use that one table.
local _, ns = ...

local Hub = {}
ns.Hub = Hub

-- Must match tools/sync_modules.py.
Hub.MODULES = {
    { key = "paladin", class = "PALADIN", addon = "NullgatesBlessings-Forever", name = "Nullgate's Blessings", db = "NullgatesBlessingsDB" },
    { key = "priest", class = "PRIEST", addon = "NullgatesFortitude-Forever", name = "Nullgate's Fortitude", db = "NullgatesFortitudeDB" },
    { key = "warlock", class = "WARLOCK", addon = "NullgatesWarlockArmors-Forever", name = "Nullgate's Warlock Armors", db = "NullgatesWarlockArmorsDB" },
    { key = "mage", class = "MAGE", addon = "NullgatesMageIntellect-Forever", name = "Nullgate's Mage Intellect", db = "NullgatesMageIntellectDB" },
    { key = "druid", class = "DRUID", addon = "NullgatesDruidWild-Forever", name = "Nullgate's Druid Wild", db = "NullgatesDruidWildDB" },
    { key = "shaman", class = "SHAMAN", addon = "NullgatesTotems-Forever", name = "Nullgate's Totems", db = "NullgatesTotemsDB" },
    { key = "rogue", class = "ROGUE", addon = "NullgatesPoisons-Forever", name = "Nullgate's Poisons", db = "NullgatesPoisonsDB" },
    { key = "warrior", class = "WARRIOR", addon = "NullgatesWarriorShouts-Forever", name = "Nullgate's Warrior Shouts", db = "NullgatesWarriorShoutsDB" },
    { key = "hunter", class = "HUNTER", addon = "NullgatesHunterAspects-Forever", name = "Nullgate's Hunter Aspects", db = "NullgatesHunterAspectsDB" },
}

local function IsLoaded(addon)
    local fn = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return fn ~= nil and fn(addon) and true or false
end

local _, playerClass = UnitClass("player")
Hub.playerClass = playerClass
Hub.state = {}  -- [key] = "active" | "standalone" | "other"
Hub.source = {} -- [key] = "standalone" | "buffs": whose saved copy was kept
local spaces, captured = {}, {}

for _, m in ipairs(Hub.MODULES) do
    if IsLoaded(m.addon) then
        Hub.state[m.key] = "standalone"
        captured[m.key] = _G[m.db] -- the class addon's table, before Buffs' saved copy replaces it
    elseif playerClass and playerClass ~= m.class then
        Hub.state[m.key] = "other"
    else
        Hub.state[m.key] = "active"
    end
end

-- The namespace for a module's files, or nil when the module isn't running.
function ns.Module(key)
    if Hub.state[key] ~= "active" then return nil end
    spaces[key] = spaces[key] or {}
    return spaces[key]
end

function Hub.Space(key) return spaces[key] end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = Copy(v) end
    return out
end

-- Picks the newer of the class addon's table and Buffs' saved copy (by savedAt, written at logout).
-- The class addon keeps using its own table object, so a newer Buffs copy is copied into it.
-- Returns the table to use and which copy won.
function Hub.Resolve(standalone, own)
    if type(standalone) ~= "table" then return own, "buffs" end
    if type(own) ~= "table" or own == standalone then return standalone, "standalone" end
    if (tonumber(own.savedAt) or 0) > (tonumber(standalone.savedAt) or 0) then
        for k in pairs(standalone) do standalone[k] = nil end
        for k, v in pairs(own) do standalone[k] = Copy(v) end
        return standalone, "buffs"
    end
    return standalone, "standalone"
end

-- At Buffs' ADDON_LOADED (its saved copies are loaded by then): share one table with each running
-- class addon, so both save the same settings.
function Hub.ShareSettings()
    for _, m in ipairs(Hub.MODULES) do
        if Hub.state[m.key] == "standalone" then
            local use, source = Hub.Resolve(captured[m.key], _G[m.db])
            _G[m.db] = use
            Hub.source[m.key] = source
        end
    end
end

-- The module for your class, or nil.
function Hub.MyModule()
    for _, m in ipairs(Hub.MODULES) do
        if m.class == playerClass then return m end
    end
end
