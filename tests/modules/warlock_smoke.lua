-- Copied from NullgatesWarlockArmors-Forever (tests/smoke.lua) by tools/sync_modules.py: the same test, run against the
-- module inside Nullgate's Buffs. Edit it there, not here.
-- Nullgate's Warlock Armors: smoke test of the whole addon with stand-in game API.
-- Logs in as a warlock in a party with another warlock (who runs the addon too), a warrior tank and two
-- mages (one level 15), receives the other warlock's hello, and checks the bar follows the shared plan;
-- then the armor (best known, or the one picked), Top Up, combat, the smart macro, a raid, settings and
-- /narmor check.
-- Run from the repository root:  lua tests/smoke.lua

local source = debug.getinfo(1, "S").source or ""
local script = source:match("^@(.*)$") or "tests/smoke.lua"
local scriptDir = script:match("^(.*)[/\\][^/\\]*$") or "."
local repo = scriptDir:match("^(.*)[/\\][^/\\]*$") or "."
repo = repo:match("^(.*)[/\\][^/\\]*$") or "."
local folder = "NullgatesBuffs-Forever"
local root = repo .. "/" .. folder .. "/"

local checks, failures = 0, 0
local function OK(cond, name)
    checks = checks + 1
    if not cond then failures = failures + 1; io.write("FAIL " .. name .. "\n") end
end

-- --- Stand-in game API ----------------------------------------------------------
local frames, printed, said, sent = {}, {}, {}, {}
local function NewFrame(kind, name, _, template)
    local f = { kind = kind, name = name, template = template, scripts = {}, attributes = {}, events = {}, shown = false }
    setmetatable(f, { __index = function(_, key) if type(key) == "string" and key:match("^%u") then return function() return nil end end end })
    function f:SetScript(k, fn) self.scripts[k] = fn end
    function f:GetScript(k) return self.scripts[k] end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:SetAttribute(k, v) self.attributes[k] = v end
    function f:GetAttribute(k) return self.attributes[k] end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:SetShown(v) self.shown = v and true or false end
    function f:IsShown() return self.shown end
    function f:SetText(t) self.text = t end
    function f:GetText() return self.text end
    function f:SetChecked(v) self.checked = v end
    function f:GetChecked() return self.checked end
    function f:CreateFontString() return NewFrame("FontString") end
    function f:CreateTexture() return NewFrame("Texture") end
    frames[#frames + 1] = f
    if name then _G[name] = f end
    return f
end
CreateFrame = NewFrame
SlashCmdList = {}
UIParent = NewFrame("Frame", "UIParent")
GameTooltip = NewFrame("GameTooltip", "GameTooltip")
UISpecialFrames = {}
RAID_CLASS_COLORS = {}
print = function(text) printed[#printed + 1] = tostring(text) end
function SendChatMessage(text, channel) said[#said + 1] = channel .. ": " .. text end
local function Printed(fragment)
    for _, line in ipairs(printed) do if line:find(fragment, 1, true) then return true end end
    return false
end

local inCombat, raid, now = false, false, 1000
local units = {
    player = { name = "Ashes", class = "WARLOCK", level = 60, role = "DAMAGER", group = 1 },
    party1 = { name = "Brimstone", class = "WARLOCK", level = 60, role = "DAMAGER", group = 1 },
    party2 = { name = "Tanky", class = "WARRIOR", level = 60, role = "TANK", group = 2 },
    party3 = { name = "Lowbie", class = "MAGE", level = 15, role = "DAMAGER", group = 2 },
    party4 = { name = "Frosty", class = "MAGE", level = 60, role = "DAMAGER", group = 2 },
}
local order = { "player", "party1", "party2", "party3", "party4" }
local byName = {}
for unit, u in pairs(units) do byName[u.name] = unit end
local function U(unit)
    local i = type(unit) == "string" and unit:match("^raid(%d)$")
    if i then return units[order[tonumber(i)]] end
    return units[unit] or units[byName[unit] or ""]
end
function UnitExists(u) return U(u) ~= nil end
function UnitIsPlayer(u) return U(u) ~= nil end
function UnitCanAssist(_, u) return U(u) ~= nil end
function UnitClass(u) return U(u).class, U(u).class end
function UnitName(u) return U(u) and U(u).name end
function UnitLevel(u) return U(u).level end
function UnitIsUnit(a, b) return U(a) == U(b) end
function UnitIsConnected() return true end
function UnitIsDeadOrGhost() return false end
function UnitInRange() return true, true end
function UnitGroupRolesAssigned(u) return U(u).role end
function GetPartyAssignment() return false end
function Ambiguate(name) return (name:gsub("%-.*$", "")) end
function IsInRaid() return raid end
function GetNumSubgroupMembers() return 4 end
function GetNumGroupMembers() return 5 end
function GetRaidRosterInfo(i) return nil, nil, units[order[i]].group end
function InCombatLockdown() return inCombat end
function GetTime() return now end
time = function() return 1700000000 end
function GetBuildInfo() return "1.60.1", "71139", "Nov 2026", 16001 end
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end, NewTicker = function() end }
local function Flush() for _ = 1, 3 do local t = timers; timers = {}; for _, fn in ipairs(t) do fn() end end end
C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end,
               SendAddonMessage = function(prefix, msg, channel) sent[#sent + 1] = { prefix = prefix, msg = msg, channel = channel } end }

local data = {}; data.Module = function() return data end
assert(loadfile(root .. "Modules/Warlock/Data/Buffs.lua"))(folder, data)
local names, known = {}, {}
local NAMES = { breath = "Unending Breath", invisibility = "Detect Invisibility", fel = "Fel Armor", demon = "Demon Armor", skin = "Demon Skin" }
for _, b in ipairs(data.BUFFS) do for _, r in ipairs(b.single) do names[r[1]] = NAMES[b.key]; known[r[1]] = true end end
for _, a in ipairs(data.ARMORS) do for _, r in ipairs(a.ranks) do names[r[1]] = NAMES[a.key]; known[r[1]] = true end end
C_Spell = { GetSpellName = function(id) return names[id] end, GetSpellTexture = function(id) return "tex" .. tostring(id) end }
C_SpellBook = { IsSpellKnown = function(id) return known[id] == true end }
local auras = {} -- [unit] = { { name, expires } }
C_UnitAuras = { GetAuraDataByIndex = function(u, i)
    local list = auras[u] or auras[order[tonumber((u or ""):match("^raid(%d)$") or 0)] or ""]
    local a = list and list[i]
    return a and { name = a[1], expirationTime = a[2], sourceUnit = "raid9" } or nil
end }
local macros, onCursor = {}, nil
function GetMacroIndexByName(name) for i, m in ipairs(macros) do if m.name == name then return i end end return 0 end
function CreateMacro(name, icon, body) macros[#macros + 1] = { name = name, icon = icon, body = body }; return #macros end
function EditMacro(i, name, icon, body) macros[i] = { name = name, icon = icon, body = body } end
function PickupMacro(i) onCursor = i end

-- --- Load the files in .toc order -----------------------------------------------
local ns = {}
local toc = assert(io.open(root .. folder .. ".toc", "r")):read("*a")
for line in toc:gmatch("[^\r\n]+") do
    if not line:match("^##") and line:match("%.lua$") then
        assert(loadfile(root .. line:gsub("\\", "/")))(folder, ns)
    end
end
ns = (ns.Hub and ns.Hub.Space('warlock')) or ns
local core
for _, f in ipairs(frames) do if f.events.CHAT_MSG_ADDON then core = f end end
local function Fire(event, ...) core.scripts.OnEvent(core, event, ...) end
Fire("ADDON_LOADED", folder)
OK(type(NullgatesWarlockArmorsDB) == "table" and NullgatesWarlockArmorsDB.buffs.breath == true and NullgatesWarlockArmorsDB.buffs.invisibility == true
    and NullgatesWarlockArmorsDB.armor == "auto", "saved data gets its defaults (both buffs on, the best armor)")
OK(SLASH_NULLGATESWARLOCKARMORS1 == "/narmor", "/narmor")
OK(_G["BINDING_NAME_CLICK NullgatesWarlockArmorsArmor:LeftButton"] ~= nil, "the armor key binding has a name")
Fire("PLAYER_LOGIN")
Flush()
OK(sent[1] and sent[1].prefix == "NGArmor" and sent[1].msg == "H;k=breath,invisibility;e=breath,invisibility", "a hello goes out to the party")

local function Rows()
    local out = {}
    for _, row in ipairs(ns.Buttons.slots) do
        if row.target then out[#out + 1] = row.target.label .. "=" .. tostring(row.attributes.spell) end
    end
    return table.concat(out, " ")
end

-- --- Alone: both buffs, the most urgent first ------------------------------------------------------
Fire("GROUP_ROSTER_UPDATE")
Flush()
OK(Rows() == "Ashes=5697 Brimstone=5697 Frosty=5697 Lowbie=5697 Tanky=5697", "everyone missing everything: Unending Breath first")
for _, unit in ipairs(order) do auras[unit] = { { "Unending Breath", now + 540 } } end
Fire("UNIT_AURA", "party2")
Flush()
OK(Rows() == "Ashes=11743 Brimstone=11743 Frosty=11743 Lowbie=5697 Tanky=11743",
    "with Breath up, Detect Invisibility next; the level 15 mage can't take it, so their Breath stays the row")

-- --- The other warlock says hello: one buff each ----------------------------------------------------
Fire("CHAT_MSG_ADDON", "NGArmor", "H;k=breath,invisibility;e=breath,invisibility", "PARTY", "Brimstone-Realm")
Flush()
OK(Rows() == "Ashes=5697 Brimstone=5697 Frosty=5697 Lowbie=5697 Tanky=5697", "we keep Unending Breath; Brimstone takes Detect Invisibility")

-- --- The armor ---------------------------------------------------------------------------------------
local armor = NullgatesWarlockArmorsArmor
OK(armor.attributes.spell == 403619 and armor.shown, "no armor on: the button shows Fel Armor, the best one known")
NullgatesWarlockArmorsDB.armor = "demon"
Fire("UNIT_AURA", "player")
Flush()
OK(armor.attributes.spell == 11735, "picking Demon Armor in the settings: its highest rank")
auras.player = { { "Unending Breath", now + 540 }, { "Demon Armor", now + 1700 } }
Fire("UNIT_AURA", "player")
Flush()
OK(not armor.shown, "armor on with plenty of time: the button hides")

-- --- Top Up and combat ----------------------------------------------------------------------------------
local top = NullgatesWarlockArmorsTopUp
OK(top.target == nil, "every Breath has 9 minutes: Top Up has nothing to do")
auras.party4 = { { "Unending Breath", now + 100 } }
Fire("UNIT_AURA", "party4")
Flush()
OK(top.target and top.target.label == "Frosty" and top.attributes.unit == "party4", "Top Up: the mage with under 2 minutes left")
inCombat = true
auras.party4 = {}
Fire("UNIT_AURA", "party4")
Flush()
OK(ns.Buttons.slots[1].stale == true, "in combat the rows can't change and are marked")
inCombat = false
Fire("PLAYER_REGEN_ENABLED")
Flush()
OK(ns.Buttons.slots[1].stale == false, "and catch up when combat ends")

-- --- The smart macro ---------------------------------------------------------------------------------------
SlashCmdList.NULLGATESWARLOCKARMORS("macro")
OK(macros[1] and macros[1].name == "NGArmor" and onCursor == 1, "/narmor macro makes the macro and puts it on the cursor")
OK(macros[1].body:find("[@party4] Unending Breath", 1, true) ~= nil, "no target: it tops up the mage whose Breath ran out")
units.target = { name = "Stranger", class = "MAGE", level = 60 }
Fire("PLAYER_TARGET_CHANGED")
Flush()
OK(macros[1].body:find("[@target,help,nodead] Unending Breath", 1, true) ~= nil, "a stranger: the buff they're missing that we know")
auras.player = { { "Unending Breath", now + 540 } } -- armor gone
Fire("UNIT_AURA", "player")
Flush()
OK(macros[1].body:find("[@target,help,nodead] Unending Breath; [@player] Demon Armor", 1, true) ~= nil,
    "armor gone: the friendly target first, then your armor")
units.target = nil
Fire("PLAYER_TARGET_CHANGED")
Flush()
OK(macros[1].body:find("/cast [@player] Demon Armor", 1, true) ~= nil and not macros[1].body:find("[@party4]", 1, true),
    "no target: your armor comes before the group's Top Up")
auras.player = { { "Unending Breath", now + 540 }, { "Demon Armor", now + 1700 } }
Fire("UNIT_AURA", "player")
Flush()
OK(macros[1].body:find("[@party4] Unending Breath", 1, true) ~= nil, "armor back on: Top Up again")

-- --- A raid: rows by group ---------------------------------------------------------------------------------
raid = true
auras = {}
Fire("GROUP_ROSTER_UPDATE")
Flush()
OK(Rows() == "G1=5697 G2=11743", "a raid: our Breath for group 1 and Detect Invisibility for group 2")
local g2 = ns.Buttons.slots[2].target
OK(g2 and g2.member ~= "Lowbie" and #g2.units == 1, "cast on one member who can take it (not the level 15 mage)")
raid = false
Fire("GROUP_ROSTER_UPDATE")
Flush()

-- --- Plan window, announce, settings and /narmor check -----------------------------------------------------
SlashCmdList.NULLGATESWARLOCKARMORS("")
OK(NullgatesWarlockArmorsPlan and NullgatesWarlockArmorsPlan.shown, "/narmor opens the plan window")
SlashCmdList.NULLGATESWARLOCKARMORS("announce")
OK(said[1] == "PARTY: Ashes: Party Breath" and said[2] == "PARTY: Brimstone: Party Invisibility", "announce posts each warlock's share")
SlashCmdList.NULLGATESWARLOCKARMORS("config")
OK(NullgatesWarlockArmorsOptions and NullgatesWarlockArmorsOptions.shown, "/narmor config opens the settings")
SlashCmdList.NULLGATESWARLOCKARMORS("check")
do
    local w = NullgateReportWindow
    OK(w and w.shown and w.url == "https://nullgatestudios.com/report?addon=warlock-armors", "check opens the shared report window with this addon's link")
end
local text = table.concat(NullgatesWarlockArmorsDB.check or {}, "\n")
OK(text:find("armor setting demon, keeping up demon", 1, true) ~= nil, "check reports the armor")
Fire("PLAYER_LOGOUT")
OK(type(NullgatesWarlockArmorsDB.savedAt) == "number", "logout records when the settings were saved (for Nullgate's Buffs)")

io.write(string.format("smoke: %d checks, %d failure(s)\n", checks, failures))
if failures > 0 then os.exit(1) end
