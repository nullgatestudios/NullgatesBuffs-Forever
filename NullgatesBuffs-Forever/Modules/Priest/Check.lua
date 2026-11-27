-- Copied from NullgatesFortitude-Forever (Check.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Fortitude: /nfort check, the in-game self test. It records what the addon depends on in
-- this client (calls, the buff ranks you know, candles, the group and the plan) to chat and to
-- NullgatesFortitudeDB.check, then opens the bug report window every Nullgate addon shares.
local _, ns = ...; if ns.Module then ns = ns.Module("priest"); if not ns then return end end

local Check = {}
ns.Check = Check

local LOG_LIMIT = 400

local function Log(text)
    local db = NullgatesFortitudeDB
    if db then
        db.check = db.check or {}
        local log = db.check
        if #log >= LOG_LIMIT then table.remove(log, 1) end
        log[#log + 1] = text
    end
    print("|cff00c0ffNullgate's Fortitude check:|r " .. text)
    if NullgateReport then NullgateReport.Update("fortitude") end
end
Check.Log = Log

function Check.ShowReport()
    local L = ns.L
    return NullgateReport.Show({
        slug = "fortitude", name = "Nullgate's Fortitude", addon = "NullgatesFortitude-Forever", command = "/nfort check",
        lines = function() return NullgatesFortitudeDB and NullgatesFortitudeDB.check end,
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
    if NullgatesFortitudeDB then NullgatesFortitudeDB.check = {} end
    local _, class = UnitClass("player")
    Log(string.format("client %s, build %s, interface %s; class %s, level %s; data build %s",
        tostring(GetBuildInfo and select(1, GetBuildInfo())), tostring(GetBuildInfo and select(2, GetBuildInfo())),
        tostring(GetBuildInfo and select(4, GetBuildInfo())), tostring(class), tostring(UnitLevel("player")),
        tostring(ns.BUFF_DATA_BUILD)))
    local calls = {}
    for _, name in ipairs({ "C_SpellBook.IsSpellKnown", "IsSpellKnown", "C_Spell.GetSpellName", "C_Spell.GetSpellSubtext",
        "C_UnitAuras.GetAuraDataByIndex", "C_Secrets.ShouldUnitAuraIndexBeSecret", "issecretvalue", "C_Item.GetItemCount",
        "C_ChatInfo.SendAddonMessage", "UnitInRange", "CreateMacro", "EditMacro" }) do
        calls[#calls + 1] = name .. "=" .. (Exists(name) and "yes" or "no")
    end
    Log("calls: " .. table.concat(calls, " "))
    for _, b in ipairs(ns.BUFFS) do
        local single = ns.Engine.Rank(b.single, 99, ns.Group.IsKnown)
        local prayer = ns.Engine.Rank(b.greater, 99, ns.Group.IsKnown)
        Log(string.format("%s: best single %s, best Prayer %s (candle %s: %d)", b.key, single and single[1] or "none",
            prayer and prayer[1] or "none", prayer and prayer[4] or "-", prayer and ns.Plan.Count(prayer[4]) or 0))
    end
    local state = ns.Plan.Build()
    local names = {}
    for _, p in ipairs(state.priests) do names[#names + 1] = p.name end
    Log(string.format("%s; priests running the addon: %s; your rows: %d", state.mode, table.concat(names, ", "), #state.targets))
    for _, t in ipairs(state.targets) do
        local spell = ns.Plan.Spell(t)
        Log(string.format("  %s: %s %s, %s left, spell %s%s", t.label, t.key, t.greater and "(Prayer)" or "",
            t.remaining == math.huge and "no limit" or math.floor(t.remaining) .. "s", tostring(spell), #t.units == 0 and ", out of range" or ""))
    end
    Check.ShowReport()
end
