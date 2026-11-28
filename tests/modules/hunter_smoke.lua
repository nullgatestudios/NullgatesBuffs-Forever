-- Copied from NullgatesHunterAspects-Forever (tests/smoke.lua) by tools/sync_modules.py: the same test, run against the
-- module inside Nullgate's Buffs. Edit it there, not here.
-- Nullgate's Hunter Aspects: smoke test of the whole addon with stand-in game API.
-- Logs in as a hunter in a party with another hunter (who runs the addon too), a priest, a rogue and a
-- mage; checks Trueshot Aura follows the shared plan, the aspect button (best known, or the one picked),
-- the smart macro, settings and /naspect check.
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
    player = { name = "Hawkeye", class = "HUNTER", level = 60, role = "DAMAGER", group = 1 },
    party1 = { name = "Arrow", class = "HUNTER", level = 60, role = "DAMAGER", group = 1 },
    party2 = { name = "Healz", class = "PRIEST", level = 60, role = "HEALER", group = 1 },
    party3 = { name = "Shiv", class = "ROGUE", level = 60, role = "DAMAGER", group = 1 },
    party4 = { name = "Frosty", class = "MAGE", level = 60, role = "DAMAGER", group = 1 },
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
assert(loadfile(root .. "Modules/Hunter/Data/Buffs.lua"))(folder, data)
local names, known = {}, {}
local NAMES = { trueshot = "Trueshot Aura", hawk = "Aspect of the Hawk", monkey = "Aspect of the Monkey", cheetah = "Aspect of the Cheetah",
                pack = "Aspect of the Pack", wild = "Aspect of the Wild", beast = "Aspect of the Beast", viper = "Aspect of the Viper" }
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
ns = (ns.Hub and ns.Hub.Space('hunter')) or ns
local core
for _, f in ipairs(frames) do if f.events.CHAT_MSG_ADDON then core = f end end
local function Fire(event, ...) core.scripts.OnEvent(core, event, ...) end
Fire("ADDON_LOADED", folder)
OK(type(NullgatesHunterAspectsDB) == "table" and NullgatesHunterAspectsDB.buffs.trueshot == true and NullgatesHunterAspectsDB.armor == "auto",
    "saved data gets its defaults (Trueshot Aura on, the best aspect)")
OK(SLASH_NULLGATESHUNTERASPECTS1 == "/naspect", "/naspect")
OK(_G["BINDING_NAME_CLICK NullgatesHunterAspectsArmor:LeftButton"] == "Put on your aspect", "the aspect key binding has a name")
Fire("PLAYER_LOGIN")
Flush()
OK(sent[1] and sent[1].prefix == "NGAspect" and sent[1].msg == "H;k=trueshot;e=trueshot", "a hello goes out to the party")

local function Rows()
    local out = {}
    for _, row in ipairs(ns.Buttons.slots) do
        if row.target then out[#out + 1] = row.target.label .. "=" .. tostring(row.attributes.spell) end
    end
    return table.concat(out, " ")
end

Fire("GROUP_ROSTER_UPDATE")
Flush()
OK(Rows() == "Trueshot Aura=20906", "alone: Trueshot Aura at your highest rank")

-- --- The aspect ---------------------------------------------------------------------------------------
local aspect = NullgatesHunterAspectsArmor
OK(aspect.attributes.spell == 25296 and aspect.shown, "no aspect on: the button shows Aspect of the Hawk, the best one known")
NullgatesHunterAspectsDB.armor = "viper"
Fire("UNIT_AURA", "player")
Flush()
OK(aspect.attributes.spell == 415423, "picking Aspect of the Viper (new in Forever) in the settings")
SlashCmdList.NULLGATESHUNTERASPECTS("macro")
OK(macros[1] and macros[1].name == "NGAspect" and macros[1].body:find("/cast [@player] Aspect of the Viper", 1, true) ~= nil,
    "/naspect macro: with no aspect on, it puts on your aspect")
auras.player = { { "Aspect of the Viper", 0 } } -- an aspect has no end time
Fire("UNIT_AURA", "player")
Flush()
OK(not aspect.shown, "aspect on: the button hides")
OK(macros[1].body:find("/cast [@player] Trueshot Aura", 1, true) ~= nil, "then the macro keeps up Trueshot Aura")

-- --- The other hunter says hello: Trueshot Aura goes to one of us -------------------------------------
Fire("CHAT_MSG_ADDON", "NGAspect", "H;k=trueshot;e=trueshot", "PARTY", "Arrow-Realm")
Flush()
OK(Rows() == "", "Arrow (first by name) keeps up Trueshot Aura for the group; we don't")

-- --- Plan window, announce, settings and /naspect check -----------------------------------------------------
SlashCmdList.NULLGATESHUNTERASPECTS("")
OK(NullgatesHunterAspectsPlan and NullgatesHunterAspectsPlan.shown, "/naspect opens the plan window")
SlashCmdList.NULLGATESHUNTERASPECTS("announce")
OK(said[1] == "PARTY: Arrow: Party Trueshot", "announce posts each hunter's share")
SlashCmdList.NULLGATESHUNTERASPECTS("config")
OK(NullgatesHunterAspectsOptions and NullgatesHunterAspectsOptions.shown, "/naspect config opens the settings")
SlashCmdList.NULLGATESHUNTERASPECTS("check")
do
    local w = NullgateReportWindow
    OK(w and w.shown and w.url == "https://nullgatestudios.com/report?addon=hunter-aspects", "check opens the shared report window with this addon's link")
end
Fire("PLAYER_LOGOUT")
OK(type(NullgatesHunterAspectsDB.savedAt) == "number", "logout records when the settings were saved (for Nullgate's Buffs)")

io.write(string.format("smoke: %d checks, %d failure(s)\n", checks, failures))
if failures > 0 then os.exit(1) end
