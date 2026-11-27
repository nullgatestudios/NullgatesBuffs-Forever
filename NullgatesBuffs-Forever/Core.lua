-- Nullgate's Buffs: the hub's saved data, events and slash commands. Each class module brings its
-- own commands (/nbless for the paladin module), exactly as its class addon does.
local addonName, ns = ...

local L = ns.L
local Hub = ns.Hub

function ns.Print(text)
    print("|cff00c0ffNullgate's Buffs:|r " .. tostring(text))
end

-- One line per module that matters to you: running here, or handled by its class addon.
function Hub.StatusLines()
    local lines = {}
    local mine = Hub.MyModule()
    if not mine then
        lines[1] = L["Your class has no module in Nullgate's Buffs yet. More classes are coming."]
        return lines
    end
    local state = Hub.state[mine.key]
    if state == "active" then
        lines[1] = string.format(L["%s is running inside Nullgate's Buffs."], mine.name)
    elseif state == "standalone" then
        lines[1] = string.format(L["%s is installed and running, so it handles your buffs. Your settings are shared with it."], mine.name)
    end
    return lines
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        if type(NullgatesBuffsDB) ~= "table" then NullgatesBuffsDB = {} end
        ns.db = NullgatesBuffsDB
        Hub.ShareSettings()
    elseif event == "PLAYER_LOGOUT" then
        if ns.db then ns.db.savedAt = time() end
    end
end)
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGOUT")

local function Help()
    ns.Print(L["commands:"])
    print("  /nbuffs - " .. L["show which class module is running"])
    print("  /nbuffs check - " .. L["test the addon in this client and open a bug report to copy"])
end

SLASH_NULLGATESBUFFS1 = "/nbuffs"
SLASH_NULLGATESBUFFS2 = "/nullgatebuffs"
SlashCmdList["NULLGATESBUFFS"] = function(msg)
    local command = string.lower((msg or ""):match("^%s*(%S*)") or "")
    if command == "check" then
        ns.Check.Run()
    elseif command == "" or command == "status" then
        for _, line in ipairs(Hub.StatusLines()) do ns.Print(line) end
    else
        Help()
    end
end
