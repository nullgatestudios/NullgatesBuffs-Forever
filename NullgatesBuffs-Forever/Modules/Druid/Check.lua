-- Copied from NullgatesDruidWild-Forever (Check.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Druid Wild: /ndruid check, the in-game self test. It records what the addon depends on in
-- this client (calls, the buff and armor ranks you know, the group and the plan) to chat and to
-- NullgatesDruidWildDB.check, then opens the bug report window every Nullgate addon shares.
local _, ns = ...; if ns.Module then ns = ns.Module("druid"); if not ns then return end end

local Check = {}
ns.Check = Check

local LOG_LIMIT = 400

local function Log(text)
    local db = NullgatesDruidWildDB
    if db then
        db.check = db.check or {}
        local log = db.check
        if #log >= LOG_LIMIT then table.remove(log, 1) end
        log[#log + 1] = text
    end
    print("|cff00c0ffNullgate's Druid Wild check:|r " .. text)
    if NullgateReport then NullgateReport.Update("druid-wild") end
end
Check.Log = Log

function Check.ShowReport()
    local L = ns.L
    return NullgateReport.Show({
        slug = "druid-wild", name = "Nullgate's Druid Wild", addon = "NullgatesDruidWild-Forever", command = "/ndruid check",
        lines = function() return NullgatesDruidWildDB and NullgatesDruidWildDB.check end,
        title = L["Bug report"], selectAll = L["Select all"], selectLink = L["Select link"],
        help = L["Press Ctrl+C to copy this report, then paste it into a new report at the link below, with a few words on what happened."],
    })
end

local function Exists(path)
    local value = _G
    for part in path:gmatch("[^.]+") do
        if type(value) ~= "table" then return false end
        value = value[part]
    end
    return type(value) == "function"
end

function Check.Run()
    if NullgatesDruidWildDB then NullgatesDruidWildDB.check = {} end
    local _, class = UnitClass("player")
    Log(string.format("client %s, build %s, interface %s; class %s, level %s; data build %s",
        tostring(GetBuildInfo and select(1, GetBuildInfo())), tostring(GetBuildInfo and select(2, GetBuildInfo())),
        tostring(GetBuildInfo and select(4, GetBuildInfo())), tostring(class), tostring(UnitLevel("player")),
        tostring(ns.BUFF_DATA_BUILD)))
    local calls = {}
    for _, name in ipairs({ "C_SpellBook.IsSpellKnown", "IsSpellKnown", "C_Spell.GetSpellName", "C_Spell.GetSpellSubtext",
        "C_UnitAuras.GetAuraDataByIndex", "C_Secrets.ShouldUnitAuraIndexBeSecret", "issecretvalue",         "C_ChatInfo.SendAddonMessage", "UnitInRange", "CreateMacro", "EditMacro" }) do
        calls[#calls + 1] = name .. "=" .. (Exists(name) and "yes" or "no")
    end
    Log("calls: " .. table.concat(calls, " "))
    for _, b in ipairs(ns.BUFFS) do
        local rank = ns.Engine.Rank(b.single, 99, ns.Group.IsKnown)
        local group = ns.Engine.Rank(b.greater, 99, ns.Group.IsKnown)
        Log(string.format("%s: best rank %s, best group version %s (reagent %s: %d)", b.key, rank and rank[1] or "none",
            group and group[1] or "none", group and group[4] or "-", group and ns.Plan.Count(group[4]) or 0))
    end
    for _, a in ipairs(ns.ARMORS) do
        local rank = ns.Engine.Rank(a.ranks, 99, ns.Group.IsKnown)
        Log(string.format("armor %s: best rank %s", a.key, rank and rank[1] or "none"))
    end
    local picked = ns.Plan.Armor()
    Log("armor setting " .. tostring(ns.db.armor) .. ", keeping up " .. tostring(picked and picked.key))
    local state = ns.Plan.Build()
    local names = {}
    for _, p in ipairs(state.casters) do names[#names + 1] = p.name end
    Log(string.format("%s; druids running the addon: %s; your rows: %d", state.mode, table.concat(names, ", "), #state.targets))
    for _, t in ipairs(state.targets) do
        local spell = ns.Plan.Spell(t)
        Log(string.format("  %s: %s%s, %s left, spell %s%s", t.label, t.key, t.greater and " (Gift of the Wild)" or (t.member and t.member ~= t.label and (" on " .. t.member) or ""),
            t.remaining == math.huge and "no limit" or math.floor(t.remaining) .. "s", tostring(spell), #t.units == 0 and ", out of range" or ""))
    end
    Check.ShowReport()
end
