-- Copied from NullgatesDruidWild-Forever (tests/smoke.lua) by tools/sync_modules.py: the same test, run against the
-- module inside Nullgate's Buffs. Edit it there, not here.
-- Nullgate's Druid Wild: smoke test of the whole addon with stand-in game API.
-- Logs in as a druid in a party with another druid (who runs the addon too), a warrior tank, a level 30
-- rogue and a priest; checks the bar follows the shared plan, Thorns only on the tank (and melee when
-- switched on), the smart macro, a raid (Gift of the Wild and its reagent), settings and /ndruid check.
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
    player = { name = "Bark", class = "DRUID", level = 60, role = "HEALER", group = 1 },
    party1 = { name = "Moon", class = "DRUID", level = 60, role = "DAMAGER", group = 1 },
    party2 = { name = "Tanky", class = "WARRIOR", level = 60, role = "TANK", group = 2 },
    party3 = { name = "Shiv", class = "ROGUE", level = 30, role = "DAMAGER", group = 2 },
    party4 = { name = "Healz", class = "PRIEST", level = 60, role = "HEALER", group = 2 },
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
assert(loadfile(root .. "Modules/Druid/Data/Buffs.lua"))(folder, data)
local names, known = {}, {}
local NAMES = { wild = { "Mark of the Wild", "Gift of the Wild" }, thorns = { "Thorns" } }
for _, b in ipairs(data.BUFFS) do
    for _, r in ipairs(b.single) do names[r[1]] = NAMES[b.key][1]; known[r[1]] = true end
    for _, r in ipairs(b.greater) do names[r[1]] = NAMES[b.key][2]; known[r[1]] = true end
end
local thornroot = 20
C_Item = { GetItemCount = function(id) return (id == 17026 or id == 17021) and thornroot or 0 end }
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
ns = (ns.Hub and ns.Hub.Space('druid')) or ns
local core
for _, f in ipairs(frames) do if f.events.CHAT_MSG_ADDON then core = f end end
local function Fire(event, ...) core.scripts.OnEvent(core, event, ...) end
Fire("ADDON_LOADED", folder)
OK(type(NullgatesDruidWildDB) == "table" and NullgatesDruidWildDB.buffs.wild == true and NullgatesDruidWildDB.buffs.thorns == true
    and NullgatesDruidWildDB.thornsMelee == false, "saved data gets its defaults (both buffs on, Thorns on tanks only)")
OK(SLASH_NULLGATESDRUIDWILD1 == "/ndruid", "/ndruid")
Fire("PLAYER_LOGIN")
Flush()
OK(sent[1] and sent[1].prefix == "NGDruid" and sent[1].msg == "H;k=thorns,wild;e=thorns,wild", "a hello goes out to the party")

local function Rows()
    local out = {}
    for _, row in ipairs(ns.Buttons.slots) do
        if row.target then out[#out + 1] = row.target.label .. "=" .. tostring(row.attributes.spell) end
    end
    return table.concat(out, " ")
end

Fire("GROUP_ROSTER_UPDATE")
Flush()
OK(Rows() == "Bark=9885 Healz=9885 Moon=9885 Shiv=8907 Tanky=9885", "everyone missing everything: Mark of the Wild at the rank they can take (rank 5 for a level 30)")
for _, unit in ipairs(order) do auras[unit] = { { "Mark of the Wild", now + 3300 } } end
Fire("UNIT_AURA", "party2")
Flush()
OK(Rows() == "Bark=9885 Healz=9885 Moon=9885 Shiv=8907 Tanky=9910", "with Mark of the Wild up, only the tank's row turns to Thorns")
NullgatesDruidWildDB.thornsMelee = true
Fire("UNIT_AURA", "party2")
Flush()
OK(Rows() == "Bark=9885 Healz=9885 Moon=9885 Shiv=8914 Tanky=9910", "Thorns on melee too: the rogue gets Thorns, at the rank a level 30 can take")
NullgatesDruidWildDB.thornsMelee = false
OK(not NullgatesDruidWildArmor.shown, "druids have no armor button")

-- --- The other druid says hello: one buff each ----------------------------------------------------
Fire("CHAT_MSG_ADDON", "NGDruid", "H;k=thorns,wild;e=thorns,wild", "PARTY", "Moon-Realm")
auras = {}
Fire("UNIT_AURA", "party2")
Flush()
OK(Rows() == "Bark=9885 Healz=9885 Moon=9885 Shiv=8907 Tanky=9885", "we keep Mark of the Wild; Moon takes Thorns")

-- --- The smart macro ---------------------------------------------------------------------------------------
SlashCmdList.NULLGATESDRUIDWILD("macro")
OK(macros[1] and macros[1].name == "NGDruid" and macros[1].body:find("Mark of the Wild", 1, true) ~= nil, "/ndruid macro makes the macro")
units.target = { name = "Stranger", class = "MAGE", level = 60, role = "DAMAGER" }
for _, unit in ipairs(order) do auras[unit] = { { "Mark of the Wild", now + 3300 } } end
auras.target = { { "Mark of the Wild", now + 3300 } }
Fire("PLAYER_TARGET_CHANGED")
Flush()
OK(not macros[1].body:find("[@target,help,nodead] Thorns", 1, true), "a mage stranger with Mark of the Wild: no Thorns for a non-tank")
units.target = { name = "Bigtank", class = "WARRIOR", level = 60, role = "TANK" }
Fire("PLAYER_TARGET_CHANGED")
Flush()
OK(macros[1].body:find("[@target,help,nodead] Thorns", 1, true) ~= nil, "a tank stranger with Mark of the Wild: Thorns")
units.target, auras.target = nil, nil

-- --- A raid: Gift of the Wild ---------------------------------------------------------------------------------
raid = true
auras = {}
Fire("GROUP_ROSTER_UPDATE")
Flush()
OK(Rows() == "G1=21850 G2=9910", "group 1: Gift of the Wild; group 2 (Moon's Wild): our Thorns on the tank")
thornroot = 0
Fire("BAG_UPDATE_DELAYED")
Flush()
OK(Rows() == "G1=9885 G2=9910", "no reagent: single Mark of the Wild instead")
OK(Printed("Low on Gift of the Wild reagents"), "and a low-reagent warning")
thornroot = 20
raid = false
Fire("GROUP_ROSTER_UPDATE")
Flush()

-- --- Plan window, announce, settings and /ndruid check -----------------------------------------------------
SlashCmdList.NULLGATESDRUIDWILD("")
OK(NullgatesDruidWildPlan and NullgatesDruidWildPlan.shown, "/ndruid opens the plan window")
SlashCmdList.NULLGATESDRUIDWILD("announce")
OK(said[1] == "PARTY: Bark: Party Wild" and said[2] == "PARTY: Moon: Party Thorns", "announce posts each druid's share")
SlashCmdList.NULLGATESDRUIDWILD("config")
OK(NullgatesDruidWildOptions and NullgatesDruidWildOptions.shown, "/ndruid config opens the settings")
SlashCmdList.NULLGATESDRUIDWILD("check")
do
    local w = NullgateReportWindow
    OK(w and w.shown and w.url == "https://nullgatestudios.com/report?addon=druid-wild", "check opens the shared report window with this addon's link")
end
Fire("PLAYER_LOGOUT")
OK(type(NullgatesDruidWildDB.savedAt) == "number", "logout records when the settings were saved (for Nullgate's Buffs)")

io.write(string.format("smoke: %d checks, %d failure(s)\n", checks, failures))
if failures > 0 then os.exit(1) end
