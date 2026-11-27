-- Nullgate's Buffs: /nbuffs check. Records which modules run, which class addons are loaded and
-- whose saved settings were kept, then opens the bug report window every Nullgate addon shares.
-- A module's own check (e.g. /nbless check) tests the class itself.
local _, ns = ...

local Check = {}
ns.Check = Check

local function Lines()
    return NullgatesBuffsDB and NullgatesBuffsDB.check
end

local function Log(text)
    local db = NullgatesBuffsDB
    if db then
        db.check = db.check or {}
        db.check[#db.check + 1] = text
    end
    print("|cff00c0ffNullgate's Buffs check:|r " .. text)
    if NullgateReport then NullgateReport.Update("buffs") end
end
Check.Log = Log

function Check.ShowReport()
    local L = ns.L
    return NullgateReport.Show({
        slug = "buffs", name = "Nullgate's Buffs", addon = "NullgatesBuffs-Forever", command = "/nbuffs check",
        lines = Lines,
        title = L["Bug report"], selectAll = L["Select all"], selectLink = L["Select link"],
        help = L["Press Ctrl+C to copy this report, then paste it into a new report at the link below, with a few words on what happened."],
    })
end

function Check.Run()
    local Hub = ns.Hub
    if NullgatesBuffsDB then NullgatesBuffsDB.check = {} end
    Log(string.format("client %s, build %s, interface %s; locale %s; class %s",
        tostring(GetBuildInfo and select(1, GetBuildInfo())), tostring(GetBuildInfo and select(2, GetBuildInfo())),
        tostring(GetBuildInfo and select(4, GetBuildInfo())), tostring(GetLocale and GetLocale()), tostring(Hub.playerClass)))
    for _, m in ipairs(Hub.MODULES) do
        local v = Hub.MODULE_VERSIONS and Hub.MODULE_VERSIONS[m.key]
        Log(string.format("module %s (from %s %s): %s%s", m.key, m.addon, v and v.version or "?", Hub.state[m.key],
            Hub.source[m.key] and (", settings kept from the " .. Hub.source[m.key] .. " copy") or ""))
    end
    for _, line in ipairs(Hub.StatusLines()) do Log(line) end
    Check.ShowReport()
end
