-- Copied from NullgatesFortitude-Forever (tests/smoke.lua) by tools/sync_modules.py: the same test, run against the
-- module inside Nullgate's Buffs. Edit it there, not here.
-- Nullgate's Fortitude: smoke test of the whole addon with stand-in game API.
-- Logs in as a Holy priest in a party with a Discipline priest (who runs the addon too), a warrior tank
-- and two mages (one level 15), receives the other priest's hello, and checks the bar follows the shared
-- plan; then buffs from others, Fear Ward, Inner Fire, the smart macro, a raid (Prayer versions and
-- candles), settings and /nfort check.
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
    player = { name = "Holyman", class = "PRIEST", level = 60, role = "HEALER", group = 1 },
    party1 = { name = "Discy", class = "PRIEST", level = 60, role = "HEALER", group = 1 },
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
assert(loadfile(root .. "Modules/Priest/Data/Buffs.lua"))(folder, data)
local names, known = {}, {}
local NAMES = { fortitude = { "Power Word: Fortitude", "Prayer of Fortitude" }, spirit = { "Divine Spirit", "Prayer of Spirit" },
                shadow = { "Shadow Protection", "Prayer of Shadow Protection" } }
for _, b in ipairs(data.BUFFS) do
    for _, r in ipairs(b.single) do names[r[1]] = NAMES[b.key][1]; known[r[1]] = true end
    for _, r in ipairs(b.greater) do names[r[1]] = NAMES[b.key][2]; known[r[1]] = true end
end
for _, r in ipairs(data.FEAR_WARD) do names[r[1]] = "Fear Ward"; known[r[1]] = true end
for _, r in ipairs(data.INNER_FIRE) do names[r[1]] = "Inner Fire"; known[r[1]] = true end
C_Spell = { GetSpellName = function(id) return names[id] end, GetSpellTexture = function(id) return "tex" .. tostring(id) end }
C_SpellBook = { IsSpellKnown = function(id) return known[id] == true end }
local candles = 20
C_Item = { GetItemCount = function(id) return (id == 17029 or id == 17028) and candles or 0 end }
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
ns = (ns.Hub and ns.Hub.Space('priest')) or ns
local core
for _, f in ipairs(frames) do if f.events.CHAT_MSG_ADDON then core = f end end
local function Fire(event, ...) core.scripts.OnEvent(core, event, ...) end
Fire("ADDON_LOADED", folder)
OK(type(NullgatesFortitudeDB) == "table" and NullgatesFortitudeDB.buffs.fortitude == true and NullgatesFortitudeDB.buffs.shadow == false,
    "saved data gets its defaults (Shadow Protection off)")
OK(SLASH_NULLGATESFORTITUDE1 == "/nfort", "/nfort")
OK(_G["BINDING_NAME_CLICK NullgatesFortitudeTopUp:LeftButton"] ~= nil, "the Top Up key binding has a name")
Fire("PLAYER_LOGIN")
Flush()
OK(sent[1] and sent[1].prefix == "NGFort" and sent[1].channel == "PARTY" and sent[1].msg == "H;k=fortitude,shadow,spirit;e=fortitude,spirit",
    "a hello with what you know and switched on goes out to the party")
local bar = NullgatesFortitudeBar
OK(bar ~= nil, "the bar exists")

local function Rows()
    local out = {}
    for _, row in ipairs(ns.Buttons.slots) do
        if row.target then out[#out + 1] = row.target.label .. "=" .. tostring(row.attributes.spell) end
    end
    return table.concat(out, " ")
end

-- --- Alone (as far as the addon knows): everything you know and switched on -------------------------
Fire("GROUP_ROSTER_UPDATE")
Flush()
OK(Rows() == "Discy=10938 Frosty=10938 Holyman=10938 Lowbie=1245 Tanky=10938",
    "each member gets Fortitude at the rank they can take (rank 3 for the level 15 mage)")

-- --- The Discipline priest says hello: the work is shared -----------------------------------------------
Fire("CHAT_MSG_ADDON", "NGFort", "H;k=fortitude,shadow;e=fortitude,shadow", "PARTY", "Discy-Realm")
Flush()
OK(sent[#sent].msg:find("^H;"), "we answer the newcomer with our own hello")
OK(Rows() == "Discy=27841 Frosty=27841 Holyman=27841 Tanky=27841",
    "Discy (first by name) takes Fortitude; we keep Divine Spirit, and the level 15 mage is left out (too low for it)")

-- --- Buffs from others and Top Up -----------------------------------------------------------------------
auras.party2 = { { "Divine Spirit", now + 1800 } }
auras.party4 = { { "Divine Spirit", now + 120 } }
auras.party1 = { { "Divine Spirit", now + 3000 } }
auras.player = { { "Divine Spirit", now + 3000 }, { "Inner Fire", now + 500 } }
Fire("UNIT_AURA", "party2")
Flush()
local top = NullgatesFortitudeTopUp
OK(top.target and top.target.label == "Frosty" and top.attributes.unit == "party4", "Top Up: the mage with 2 minutes left")
auras.party4 = { { "Divine Spirit", now + 3000 } }
Fire("UNIT_AURA", "party4")
Flush()
OK(top.target == nil, "everyone has more than 10 minutes: Top Up has nothing to do")

-- --- Fear Ward and Inner Fire ------------------------------------------------------------------------------
NullgatesFortitudeDB.fearWard = true
Fire("UNIT_AURA", "player")
Flush()
local fw = NullgatesFortitudeFearWard
OK(fw.target and fw.target.label == "Tanky" and fw.attributes.spell == 6346 and fw.attributes.unit == "party2", "Fear Ward on the tank")
OK(top.target and top.target.key == "fearWard", "a missing Fear Ward comes first in Top Up")
local inner = NullgatesFortitudeInnerFire
OK(inner.attributes.spell == 10952 and not inner.shown, "Inner Fire with 8 minutes left: the button stays hidden")
auras.player = { { "Divine Spirit", now + 3000 } }
Fire("UNIT_AURA", "player")
Flush()
OK(inner.shown and inner.attributes.unit == "player", "Inner Fire gone: its button shows")

-- --- Combat: changes wait ---------------------------------------------------------------------------------
inCombat = true
auras.party2 = {}
Fire("UNIT_AURA", "party2")
Flush()
OK(ns.Buttons.slots[1].stale == true, "in combat the rows can't change and are marked")
inCombat = false
Fire("PLAYER_REGEN_ENABLED")
Flush()
OK(ns.Buttons.slots[1].stale == false, "and catch up when combat ends")

-- --- The smart macro ---------------------------------------------------------------------------------------
SlashCmdList.NULLGATESFORTITUDE("macro")
OK(macros[1] and macros[1].name == "NGFort" and onCursor == 1, "/nfort macro makes the macro and puts it on the cursor")
OK(macros[1].body:find("[@party2] Fear Ward", 1, true) ~= nil, "no target: it tops up the tank, whose Fear Ward is missing")
units.target = units.party3
Fire("PLAYER_TARGET_CHANGED")
Flush()
OK(not macros[1].body:find("[@target", 1, true), "targeting the level 15 mage: our share (Spirit) can't reach them, so no target clause")
units.target = { name = "Stranger", class = "MAGE", level = 60 }
Fire("PLAYER_TARGET_CHANGED")
Flush()
OK(macros[1].body:find("[@target,help,nodead] Power Word: Fortitude", 1, true) ~= nil, "a stranger: the buff they're missing that we know")
units.target = nil

-- --- A raid: Prayer versions by group -------------------------------------------------------------------------
raid = true
auras = {}
Fire("GROUP_ROSTER_UPDATE")
Flush()
OK(Rows() == "G1=27681 G2=10938",
    "group 1 gets Prayer of Spirit; group 2 (with the level 15 mage) can't take a Prayer, so single Fortitude")
local g1 = ns.Buttons.slots[1].target
OK(g1.greater == true and #g1.units == 2, "the Prayer row can be cast on anyone in the group")
units.party3.level = 60
Fire("UNIT_LEVEL", "party3")
Flush()
OK(Rows() == "G1=27681 G2=21564", "once everyone in group 2 can take it: Prayer of Fortitude")
candles = 0
Fire("BAG_UPDATE_DELAYED")
Flush()
OK(Rows() == "G1=27841 G2=10938", "no candles: single buffs instead")
OK(Printed("Low on candles"), "and a low-candle warning")
candles = 20
raid = false
Fire("GROUP_ROSTER_UPDATE")
Flush()

-- --- Plan window, announce, settings and /nfort check -----------------------------------------------------------
SlashCmdList.NULLGATESFORTITUDE("")
OK(NullgatesFortitudePlan and NullgatesFortitudePlan.shown, "/nfort opens the plan window")
SlashCmdList.NULLGATESFORTITUDE("announce")
OK(said[1] == "PARTY: Discy: Party Fort/Shadow" and said[2] == "PARTY: Holyman: Party Spirit", "announce posts each priest's share")
SlashCmdList.NULLGATESFORTITUDE("config")
OK(NullgatesFortitudeOptions and NullgatesFortitudeOptions.shown, "/nfort config opens the settings")
SlashCmdList.NULLGATESFORTITUDE("check")
do
    local w = NullgateReportWindow
    OK(w and w.shown and w.url == "https://nullgatestudios.com/report?addon=fortitude", "check opens the shared report window with this addon's link")
    OK(w and w.text and w.text:find("Addon: fortitude\nNullgate's Fortitude - Forever ", 1, true) == 1, "the report starts with the addon's slug and name")
end
local text = table.concat(NullgatesFortitudeDB.check or {}, "\n")
OK(text:find("fortitude: best single 10938, best Prayer 21564", 1, true) ~= nil, "check reports the ranks you know")
Fire("PLAYER_LOGOUT")
OK(type(NullgatesFortitudeDB.savedAt) == "number", "logout records when the settings were saved (for Nullgate's Buffs)")

io.write(string.format("smoke: %d checks, %d failure(s)\n", checks, failures))
if failures > 0 then os.exit(1) end
