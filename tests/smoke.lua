-- Nullgate's Buffs: the hub. Loads the whole addon with stand-in game API in three situations:
--   a class without a module (nothing of the paladin module runs),
--   a paladin with Nullgate's Blessings loaded (Blessings runs; the settings are shared, newest copy wins),
--   a paladin without Blessings (the module runs inside Buffs).
-- The module itself is tested by tests/modules/paladin_smoke.lua (Blessings' own smoke test).
-- Run from the repository root:  lua tests/smoke.lua

local source = debug.getinfo(1, "S").source or ""
local script = source:match("^@(.*)$") or "tests/smoke.lua"
local scriptDir = script:match("^(.*)[/\\][^/\\]*$") or "."
local repo = scriptDir:match("^(.*)[/\\][^/\\]*$") or "."
local folder = "NullgatesBuffs-Forever"
local root = repo .. "/" .. folder .. "/"

local checks, failures = 0, 0
local function OK(cond, name)
    checks = checks + 1
    if not cond then failures = failures + 1; io.write("FAIL " .. name .. "\n") end
end

local frames, printed
local function NewFrame(kind, name)
    local f = { kind = kind, name = name, scripts = {}, events = {}, shown = false }
    setmetatable(f, { __index = function(_, key) if type(key) == "string" and key:match("^%u") then return function() return nil end end end })
    function f:SetScript(k, fn) self.scripts[k] = fn end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:IsShown() return self.shown end
    function f:SetText(t) self.text = t end
    function f:GetText() return self.text end
    function f:CreateFontString() return NewFrame("FontString") end
    function f:CreateTexture() return NewFrame("Texture") end
    frames[#frames + 1] = f
    if name then _G[name] = f end
    return f
end

-- Loads the addon fresh. class: the player's class; loaded: [addon] = true for class addons already loaded.
local function Login(class, loaded, saved)
    frames, printed = {}, {}
    SlashCmdList, SLASH_NULLGATESBUFFS1, SLASH_NULLGATESBLESSINGS1, SLASH_NULLGATESFORTITUDE1, SLASH_NULLGATESWARLOCKARMORS1 = {}, nil, nil, nil, nil
    SLASH_NULLGATESMAGEINTELLECT1, SLASH_NULLGATESDRUIDWILD1, SLASH_NULLGATESTOTEMS1, SLASH_NULLGATESPOISONS1 = nil, nil, nil, nil
    SLASH_NULLGATESWARRIORSHOUTS1, SLASH_NULLGATESHUNTERASPECTS1 = nil, nil
    NullgatesBuffsDB, NullgatesBlessingsDB, NullgatesFortitudeDB, NullgatesWarlockArmorsDB = nil, nil, nil, nil
    CreateFrame = NewFrame
    UIParent = NewFrame("Frame", "UIParent")
    print = function(text) printed[#printed + 1] = tostring(text) end
    UnitClass = function() return class, class end
    GetLocale = function() return "enUS" end
    GetBuildInfo = function() return "1.60.1", "71091", "Nov 2026", 16001 end
    C_AddOns = { IsAddOnLoaded = function(name) return loaded[name] == true end }
    time = function() return 5000 end
    -- A loaded class addon has already set its saved variable.
    if loaded["NullgatesBlessings-Forever"] then NullgatesBlessingsDB = saved.blessings end
    local ns = {}
    local toc = assert(io.open(root .. folder .. ".toc", "r")):read("*a")
    for line in toc:gmatch("[^\r\n]+") do
        if not line:match("^#") and line:match("%.lua$") then
            assert(loadfile(root .. line:gsub("\\", "/")))(folder, ns)
        end
    end
    -- The game now loads Buffs' saved copies, then fires ADDON_LOADED.
    NullgatesBuffsDB = saved.buffs
    if saved.buffsBlessings ~= nil then NullgatesBlessingsDB = saved.buffsBlessings end
    for _, f in ipairs(frames) do
        if f.events.ADDON_LOADED and f.scripts.OnEvent then f.scripts.OnEvent(f, "ADDON_LOADED", folder) end
    end
    return ns
end

-- --- A class without a module ------------------------------------------------------------
local ns = Login("MONK", {}, {})
OK(ns.Hub.state.paladin == "other", "a class without a module: the paladin module doesn't run")
OK(ns.Hub.Space("paladin") == nil and SLASH_NULLGATESBLESSINGS1 == nil, "none of its files ran (no /nbless)")
OK(SLASH_NULLGATESBUFFS1 == "/nbuffs", "the hub's /nbuffs is there")
SlashCmdList.NULLGATESBUFFS("")
OK(printed[#printed]:find("no module", 1, true) ~= nil, "/nbuffs says the class has no module yet")

-- --- A paladin with Nullgate's Blessings loaded ----------------------------------------------
local blessings = { locked = true, savedAt = 100, lean = { "kings" } }
local buffsCopy = { locked = false, savedAt = 200, lean = { "wisdom" }, onlyInBuffs = true }
ns = Login("PALADIN", { ["NullgatesBlessings-Forever"] = true }, { blessings = blessings, buffsBlessings = buffsCopy })
OK(ns.Hub.state.paladin == "standalone" and SLASH_NULLGATESBLESSINGS1 == nil, "Blessings loaded: the module stays off")
OK(NullgatesBlessingsDB == blessings, "both addons now use Blessings' own table")
OK(blessings.locked == false and blessings.lean[1] == "wisdom" and blessings.onlyInBuffs == true,
    "Buffs' copy was saved later, so its settings were copied into it")
OK(ns.Hub.source.paladin == "buffs", "the check can tell whose copy was kept")
SlashCmdList.NULLGATESBUFFS("")
OK(printed[#printed]:find("Nullgate's Blessings is installed and running", 1, true) ~= nil, "/nbuffs says Blessings handles it")

blessings = { locked = true, savedAt = 300 }
ns = Login("PALADIN", { ["NullgatesBlessings-Forever"] = true }, { blessings = blessings, buffsBlessings = { locked = false, savedAt = 200 } })
OK(NullgatesBlessingsDB == blessings and blessings.locked == true and ns.Hub.source.paladin == "standalone",
    "Blessings' copy was saved later: it stays as it is")
blessings = { locked = true }
ns = Login("PALADIN", { ["NullgatesBlessings-Forever"] = true }, { blessings = blessings })
OK(NullgatesBlessingsDB == blessings and blessings.locked == true, "Buffs had no copy yet: Blessings' settings are used")

-- --- A paladin without Blessings: the module runs inside Buffs -----------------------------------
ns = Login("PALADIN", {}, { buffsBlessings = { locked = true, savedAt = 50 } })
OK(ns.Hub.state.paladin == "active" and ns.Hub.Space("paladin") ~= nil, "no Blessings: the module runs")
OK(ns.Hub.Space("paladin").Engine ~= nil and SLASH_NULLGATESBLESSINGS1 == "/nbless", "with Blessings' engine and its /nbless command")
OK(NullgatesBlessingsDB and NullgatesBlessingsDB.locked == true, "and the settings Buffs saved for it")
SlashCmdList.NULLGATESBUFFS("")
OK(printed[#printed]:find("running inside Nullgate's Buffs", 1, true) ~= nil, "/nbuffs says the module runs here")

-- --- Key bindings: Buffs' own names for the same buttons (no clash with Blessings' Bindings.xml) ----
local bindings = assert(io.open(root .. "Bindings.xml", "r")):read("*a")
OK(not bindings:find(":LeftButton", 1, true) and bindings:find('name="CLICK NullgatesBlessingsTopUp:MiddleButton" header="NULLGATESBUFFS"', 1, true),
    "Buffs declares its own binding names, not Blessings' (the game warns about bindings loaded twice)")
_G["BINDING_NAME_CLICK NullgatesBlessingsTopUp:LeftButton"] = "Top Up your blessings"
for _, f in ipairs(frames) do
    if f.events.PLAYER_LOGOUT and f.scripts.OnEvent and not f.events.CHAT_MSG_ADDON then f.scripts.OnEvent(f, "ADDON_LOADED", folder) end
end
OK(_G["BINDING_NAME_CLICK NullgatesBlessingsTopUp:MiddleButton"] == "Top Up your blessings" and BINDING_HEADER_NULLGATESBUFFS == "Nullgate's Buffs",
    "they show Blessings' binding names under a Nullgate's Buffs heading")

-- --- A priest: the priest module runs, the paladin one doesn't ------------------------------------
ns = Login("PRIEST", {}, {})
OK(ns.Hub.state.priest == "active" and ns.Hub.state.paladin == "other", "a priest: the Fortitude module runs, Blessings doesn't")
OK(ns.Hub.Space("priest").Engine ~= nil and SLASH_NULLGATESFORTITUDE1 == "/nfort" and SLASH_NULLGATESBLESSINGS1 == nil,
    "with Fortitude's engine and its /nfort command, and no /nbless")
ns = Login("PRIEST", { ["NullgatesFortitude-Forever"] = true }, {})
OK(ns.Hub.state.priest == "standalone" and SLASH_NULLGATESFORTITUDE1 == nil, "Fortitude loaded on its own: the module stays off")
ns = Login("WARLOCK", {}, {})
OK(ns.Hub.state.warlock == "active" and ns.Hub.Space("warlock").Engine ~= nil and SLASH_NULLGATESWARLOCKARMORS1 == "/narmor",
    "a warlock: the Armors module runs with its /narmor command")
ns = Login("MAGE", {}, {})
OK(ns.Hub.state.mage == "active" and ns.Hub.Space("mage").Engine ~= nil and SLASH_NULLGATESMAGEINTELLECT1 == "/nmage",
    "a mage: the Mage Intellect module runs with its /nmage command")
ns = Login("DRUID", {}, {})
OK(ns.Hub.state.druid == "active" and ns.Hub.Space("druid").Engine ~= nil and SLASH_NULLGATESDRUIDWILD1 == "/ndruid",
    "a druid: the Druid Wild module runs with its /ndruid command")
ns = Login("SHAMAN", {}, {})
OK(ns.Hub.state.shaman == "active" and SLASH_NULLGATESTOTEMS1 ~= nil, "a shaman: the Totems module runs with its command")
ns = Login("ROGUE", { ["NullgatesPoisons-Forever"] = true }, {})
OK(ns.Hub.state.rogue == "standalone" and SLASH_NULLGATESPOISONS1 == nil, "a rogue with Poisons loaded: the module stays off")
ns = Login("WARRIOR", {}, {})
OK(ns.Hub.state.warrior == "active" and SLASH_NULLGATESWARRIORSHOUTS1 == "/nshout", "a warrior: the Warrior Shouts module runs with its /nshout command")
ns = Login("HUNTER", {}, {})
OK(ns.Hub.state.hunter == "active" and SLASH_NULLGATESHUNTERASPECTS1 == "/naspect", "a hunter: the Hunter Aspects module runs with its /naspect command")
ns = Login("PALADIN", {}, { buffsBlessings = { locked = true, savedAt = 50 } })

-- --- /nbuffs check and logout -------------------------------------------------------------
SlashCmdList.NULLGATESBUFFS("check")
local w = NullgateReportWindow
OK(w and w.shown and w.url == "https://nullgatestudios.com/report?addon=buffs", "check opens the shared report window with the buffs link")
local text = table.concat(NullgatesBuffsDB.check or {}, "\n")
OK(text:find("module paladin (from NullgatesBlessings-Forever ", 1, true) ~= nil and text:find("): active", 1, true) ~= nil,
    "the report names each module, its class addon version and whether it runs")
for _, f in ipairs(frames) do
    if f.events.PLAYER_LOGOUT and f.scripts.OnEvent then f.scripts.OnEvent(f, "PLAYER_LOGOUT") end
end
OK(NullgatesBuffsDB.savedAt == 5000 and NullgatesBlessingsDB.savedAt == 5000, "logout records when the settings were saved")

io.write(string.format("smoke: %d checks, %d failure(s)\n", checks, failures))
if failures > 0 then os.exit(1) end
