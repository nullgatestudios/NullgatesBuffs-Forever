-- Copied from NullgatesMageIntellect-Forever (Core.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Mage Intellect: saved data, events, sync, the announcement, the Arcane Powder warning and slash commands.
local addonName, ns = ...; if ns.Module then ns = ns.Module("mage"); if not ns then return end end

local L = ns.L

ns.DEFAULTS = {
    locked = false,
    hideWhenFresh = true,               -- hide the bar until a buff is under the warning time
    scale = 1,
    showTopUp = true,
    buffs = { intellect = true, amplify = false, dampen = false }, -- the buffs you keep up (shared with other mages)
    armor = "auto",                     -- the armor you keep up: "auto" (the best you know), "mage", "ice" or "frost"
    warnMinutes = 5,                    -- red when a buff is missing or under this
    topUpMinutes = 10,                  -- Top Up refreshes buffs under this
    powderWarning = 10,                 -- warn below this much Arcane Powder in a raid (0 = off)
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
    print("|cff00c0ffMage Intellect:|r " .. tostring(text))
end

-- Secure rows and the macro only change out of combat (the kit's queue).
local safe = NullgateBuffKit.NewSafeQueue()
ns.WhenSafe = safe.Run

-- --- Announce -----------------------------------------------------------------------------

-- One line per mage: "Frosty: Party Intellect" or "Frosty: Group 1 Intellect, Group 2 Intellect".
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

-- --- Arcane Powder ---------------------------------------------------------------------------
local powderWarned = false
local function CheckPowder()
    local state = ns.Buttons.State()
    if not state or state.mode ~= "raid" or #state.targets == 0 or (ns.db.powderWarning or 0) <= 0 then
        powderWarned = false
        return
    end
    local item, count = ns.Plan.Reagent()
    if not item then return end
    local low = count < ns.db.powderWarning
    if low and not powderWarned then ns.Print(string.format(L["Low on Arcane Powder: %d left."], count)) end
    powderWarned = low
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
        CheckPowder()
    end)
end

BINDING_HEADER_NULLGATESMAGEINTELLECT = "Nullgate's Mage Intellect"

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...)
    local arg1 = ...
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            if type(NullgatesMageIntellectDB) ~= "table" then NullgatesMageIntellectDB = {} end
            Merge(NullgatesMageIntellectDB, ns.DEFAULTS)
            ns.db = NullgatesMageIntellectDB
            ns.SetLanguage(ns.db.language)
            if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(ns.Group.PREFIX) end
            _G["BINDING_NAME_CLICK NullgatesMageIntellectTopUp:LeftButton"] = L["Top Up your buffs"]
            _G["BINDING_NAME_CLICK NullgatesMageIntellectArmor:LeftButton"] = L["Put on your armor"]
        end
        if arg1 == addonName or arg1 == "NullgatesAddonConfig-Forever" then ns.Options.RegisterHub() end
    elseif event == "PLAYER_LOGIN" then
        local _, class = UnitClass("player")
        active = class == "MAGE"
        if active then
            ns.Buttons.Create()
            C_Timer.NewTicker(5, ns.Buttons.UpdateTimers)
        end
        ns.Group.Hello()
    elseif event == "PLAYER_LOGOUT" then
        -- When the settings were last saved: Nullgate's Buffs keeps whichever copy is newer.
        if ns.db then ns.db.savedAt = time() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        safe.Flush()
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
        -- a level-up can make a buff reachable (Arcane Brilliance from level 46)
        if arg1 == "target" then ns.Macro.Update() end
        if arg1 == "player" or (arg1 and (arg1:match("^party%d") or arg1:match("^raid%d"))) then ns.Refresh() end
    elseif event == "BAG_UPDATE_DELAYED" then
        ns.Refresh() -- Arcane Powder decides between Arcane Brilliance and single buffs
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
    print("  /nmage - " .. L["show or hide the buff plan"])
    print("  /nmage announce - " .. L["post the plan to group chat"])
    print("  /nmage config - " .. L["open the settings"])
    print("  /nmage lock | unlock - " .. L["lock or unlock the bar"])
    print("  /nmage reset - " .. L["reset the bar's position"])
    print("  /nmage macro - " .. L["make the smart buff macro and put it on your cursor"])
    print("  /nmage check - " .. L["test the addon in this client and open a bug report to copy"])
end

SLASH_NULLGATESMAGEINTELLECT1 = "/nmage"
SLASH_NULLGATESMAGEINTELLECT2 = "/mageintellect"
SlashCmdList["NULLGATESMAGEINTELLECT"] = function(msg)
    local command = string.lower((msg or ""):match("^%s*(%S*)") or "")
    if command == "check" then
        ns.Check.Run()
    elseif command == "help" then
        Help()
    elseif not active then
        ns.Print(L["This addon is for mages; only /nmage check works on other classes."])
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
