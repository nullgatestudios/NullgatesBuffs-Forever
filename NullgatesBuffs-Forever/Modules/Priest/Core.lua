-- Copied from NullgatesFortitude-Forever (Core.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Fortitude: saved data, events, sync, the announcement, the candle warning and slash commands.
local addonName, ns = ...; ns = ns.Module("priest"); if not ns then return end

local L = ns.L

ns.DEFAULTS = {
    locked = false,
    hideWhenFresh = true,               -- hide the bar until a buff is under the warning time
    scale = 1,
    showTopUp = true,
    buffs = { fortitude = true, spirit = true, shadow = false }, -- the buffs you keep up (shared with other priests)
    fearWard = false,                   -- Fear Ward on the tank
    innerFire = true,                   -- remind you to renew Inner Fire
    warnMinutes = 5,                    -- red when a buff is missing or under this
    topUpMinutes = 10,                  -- Top Up refreshes buffs under this
    candleWarning = 10,                 -- warn below this many candles in a raid (0 = off)
    language = "auto",
}

-- Fills in missing settings; a missing table setting gets a copy of its default.
local function Merge(target, defaults)
    for key, value in pairs(defaults) do
        if target[key] == nil or (type(value) == "table" and type(target[key]) ~= "table") then
            if type(value) == "table" then
                local copy = {}
                for k, v in pairs(value) do copy[k] = v end
                target[key] = copy
            elseif target[key] == nil then
                target[key] = value
            end
        elseif type(value) == "table" then
            for k, v in pairs(value) do if target[key][k] == nil then target[key][k] = v end end
        end
    end
end

function ns.Print(text)
    print("|cff00c0ffFortitude:|r " .. tostring(text))
end

local pending = {}
function ns.WhenSafe(key, fn)
    if InCombatLockdown() then
        pending[key] = fn
        return false
    end
    pending[key] = nil
    fn()
    return true
end

-- --- Announce -----------------------------------------------------------------------------

-- One line per priest: "Holyman: Party Fort/Spirit" or "Holyman: Group 1 Fort, Group 2 Spirit".
function ns.AnnounceLines(state)
    local lines, names = {}, {}
    for name in pairs(state.plan) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local parts = {}
        for _, slot in ipairs(state.slots) do
            local keys = state.plan[name][slot.id]
            if keys then parts[#parts + 1] = ns.PlanWindow.ColumnName(slot) .. " " .. ns.PlanWindow.Keys(keys) end
        end
        if #parts > 0 then lines[#lines + 1] = name .. ": " .. table.concat(parts, ", ") end
    end
    return lines
end

function ns.Announce()
    local channel = IsInRaid() and "RAID" or (GetNumSubgroupMembers() > 0 and "PARTY") or nil
    local lines = ns.AnnounceLines(ns.Plan.Build())
    if #lines == 0 then
        ns.Print(L["Nothing to announce yet."])
        return
    end
    for _, line in ipairs(lines) do
        if channel then SendChatMessage(line, channel) else ns.Print(line) end
    end
end

-- --- Candles ---------------------------------------------------------------------------------
local candleWarned = false
local function CheckCandles()
    local state = ns.Buttons.State()
    if not state or state.mode ~= "raid" or #state.targets == 0 or (ns.db.candleWarning or 0) <= 0 then
        candleWarned = false
        return
    end
    local item, count = ns.Plan.Candles()
    if not item then return end
    local low = count < ns.db.candleWarning
    if low and not candleWarned then ns.Print(string.format(L["Low on candles: %d left."], count)) end
    candleWarned = low
end

-- --- Events (refresh at most every half second) --------------------------------------------
local queued, active = false, false
function ns.Refresh()
    if queued then return end
    queued = true
    C_Timer.After(0.5, function()
        queued = false
        ns.Buttons.Update()
        ns.Macro.Update()
        ns.PlanWindow.Draw()
        CheckCandles()
    end)
end

BINDING_HEADER_NULLGATESFORTITUDE = "Nullgate's Fortitude"

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...)
    local arg1 = ...
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            if type(NullgatesFortitudeDB) ~= "table" then NullgatesFortitudeDB = {} end
            Merge(NullgatesFortitudeDB, ns.DEFAULTS)
            ns.db = NullgatesFortitudeDB
            ns.SetLanguage(ns.db.language)
            if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(ns.Group.PREFIX) end
            _G["BINDING_NAME_CLICK NullgatesFortitudeTopUp:LeftButton"] = L["Top Up your buffs"]
            _G["BINDING_NAME_CLICK NullgatesFortitudeFearWard:LeftButton"] = L["Fear Ward on the tank"]
        end
        if arg1 == addonName or arg1 == "NullgatesAddonConfig-Forever" then ns.Options.RegisterHub() end
    elseif event == "PLAYER_LOGIN" then
        local _, class = UnitClass("player")
        active = class == "PRIEST"
        if active then
            ns.Buttons.Create()
            C_Timer.NewTicker(5, ns.Buttons.UpdateTimers)
        end
        ns.Group.Hello()
    elseif event == "PLAYER_LOGOUT" then
        -- When the settings were last saved: Nullgate's Buffs keeps whichever copy is newer.
        if ns.db then ns.db.savedAt = time() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        for key, fn in pairs(pending) do
            pending[key] = nil
            fn()
        end
        if active then ns.Refresh() end
    elseif event == "CHAT_MSG_ADDON" then
        if ns.Group.OnMessage(...) and active then ns.Refresh() end
    elseif event == "GROUP_ROSTER_UPDATE" then
        ns.Group.Hello()
        if active then ns.Refresh() end
    elseif not active then
        return
    elseif event == "UNIT_AURA" then
        if arg1 == "player" or arg1 == "target" or (arg1 and (arg1:match("^party%d") or arg1:match("^raid%d"))) then ns.Refresh() end
    elseif event == "PLAYER_TARGET_CHANGED" then
        ns.Macro.Update()
    elseif event == "UNIT_LEVEL" then
        -- a level-up can make a buff reachable (Divine Spirit from level 20)
        if arg1 == "target" then ns.Macro.Update() end
        if arg1 == "player" or (arg1 and (arg1:match("^party%d") or arg1:match("^raid%d"))) then ns.Refresh() end
    elseif event == "BAG_UPDATE_DELAYED" then
        ns.Refresh() -- candles decide between Prayer and single buffs
    else -- spells or talents changed
        ns.Group.Hello()
        ns.Refresh()
    end
end)
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_REGEN_ENABLED", "CHAT_MSG_ADDON",
    "GROUP_ROSTER_UPDATE", "UNIT_AURA", "SPELLS_CHANGED", "CHARACTER_POINTS_CHANGED", "PLAYER_TARGET_CHANGED",
    "UNIT_LEVEL", "BAG_UPDATE_DELAYED" }) do
    events:RegisterEvent(event)
end

local function Help()
    ns.Print(L["commands:"])
    print("  /nfort - " .. L["show or hide the buff plan"])
    print("  /nfort announce - " .. L["post the plan to group chat"])
    print("  /nfort config - " .. L["open the settings"])
    print("  /nfort lock | unlock - " .. L["lock or unlock the bar"])
    print("  /nfort reset - " .. L["reset the bar's position"])
    print("  /nfort macro - " .. L["make the smart buff macro and put it on your cursor"])
    print("  /nfort check - " .. L["test the addon in this client and open a bug report to copy"])
end

SLASH_NULLGATESFORTITUDE1 = "/nfort"
SLASH_NULLGATESFORTITUDE2 = "/fortitude"
SlashCmdList["NULLGATESFORTITUDE"] = function(msg)
    local command = string.lower((msg or ""):match("^%s*(%S*)") or "")
    if command == "check" then
        ns.Check.Run()
    elseif command == "help" then
        Help()
    elseif not active then
        ns.Print(L["This addon is for priests; only /nfort check works on other classes."])
    elseif command == "" or command == "plan" then
        ns.PlanWindow.Toggle()
    elseif command == "announce" then
        ns.Announce()
    elseif command == "config" or command == "options" then
        ns.Options.Open()
    elseif command == "lock" or command == "unlock" then
        ns.db.locked = command == "lock"
        ns.Buttons.Update()
    elseif command == "reset" then
        ns.Buttons.ResetPosition()
    elseif command == "macro" then
        ns.Macro.Make()
    else
        Help()
    end
end
