-- Copied from NullgatesFortitude-Forever (Macro.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Fortitude: the smart macro. One character macro ("NGFort") that casts the right buff on
-- your friendly target, or tops up whoever in your plan needs it next when you have no friendly target.
-- The game doesn't let secure code see who your target is in combat, so the macro is rewritten out of
-- combat whenever your target, their buffs or the plan change; in combat it keeps what it had.
local _, ns = ...; ns = ns.Module("priest"); if not ns then return end

local L = ns.L
local Macro = {}
ns.Macro = Macro

Macro.NAME = "NGFort"
local ICON = "INV_Misc_QuestionMark" -- with #showtooltip the macro shows the buff's own icon
local lastBody

-- "Power Word: Fortitude(Rank 6)" for /cast, or just the name when the client has no rank text.
function Macro.CastName(spellID)
    local name = spellID and ns.Group.SpellName(spellID)
    if not name then return nil end
    local sub = C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(spellID)
        or (GetSpellSubtext and GetSpellSubtext(spellID))
    if type(sub) == "string" and sub ~= "" and not ns.Group.IsSecret(sub) then return name .. "(" .. sub .. ")" end
    return name
end

-- The buff to cast on a unit (always the single version, at the highest rank they can receive): your
-- share of the plan for them when they're in your group, else the buff you know and have switched on
-- that they're missing most.
function Macro.SpellFor(unit, state)
    if not (UnitExists(unit) and UnitIsPlayer(unit) and UnitCanAssist("player", unit)) then return nil end
    local name, level = UnitName(unit), UnitLevel(unit) or 1
    if ns.Group.IsSecret(name) then return nil end
    local keys
    for _, slot in ipairs(state and state.slots or {}) do
        for _, m in ipairs(slot.members) do
            if m.name == name then
                local mine = state.plan[ns.Group.Me()]
                keys = mine and mine[slot.id] or {}
            end
        end
    end
    if not keys then
        keys = {}
        local info = ns.Group.MyInfo()
        for _, key in ipairs(ns.Engine.KEYS) do
            if info.known[key] and info.enabled[key] then keys[#keys + 1] = key end
        end
    end
    local key = ns.Engine.MostUrgent(keys, ns.Group.BuffsOn(unit, GetTime()), level)
    if key then return ns.Plan.Spell({ key = key, level = level }) end
end

-- The macro text for the current target and plan.
function Macro.Body(state)
    local lines = { "#showtooltip" }
    local clauses = {}
    local forTarget = Macro.CastName(Macro.SpellFor("target", state))
    if forTarget then clauses[#clauses + 1] = "[@target,help,nodead] " .. forTarget end
    local next = state and ns.Plan.TopUp(state.targets, (ns.db.topUpMinutes or 10) * 60, state.fearWard)
    local topUp = next and next.units[1] and Macro.CastName(ns.Plan.Spell(next))
    if topUp then clauses[#clauses + 1] = "[@" .. next.units[1] .. "] " .. topUp end
    if #clauses == 0 then
        -- Nothing to cast: keep the button showing Fortitude (or your first known buff).
        local fallback
        for _, b in ipairs(ns.BUFFS) do
            local rank = not fallback and ns.Engine.Rank(b.single, 99, ns.Group.IsKnown)
            if rank then fallback = Macro.CastName(rank[1]) end
        end
        if fallback then clauses[1] = "[@target,help,nodead][@player] " .. fallback end
    end
    if #clauses > 0 then lines[2] = "/cast " .. table.concat(clauses, "; ") end
    return table.concat(lines, "\n")
end

local function Index()
    local index = GetMacroIndexByName and GetMacroIndexByName(Macro.NAME)
    return (index and index > 0) and index or nil
end

-- Rewrites the macro if it exists and its text changed (out of combat only).
function Macro.Update()
    if not Index() then return end
    ns.WhenSafe("macro", function()
        local index = Index()
        if not index then return end
        local body = Macro.Body(ns.Buttons.State())
        if body ~= lastBody then
            EditMacro(index, Macro.NAME, ICON, body)
            lastBody = body
        end
    end)
end

-- /nfort macro and the settings button: makes the macro if needed and puts it on your cursor.
function Macro.Make()
    if InCombatLockdown() then
        ns.Print(L["You can't make macros during combat."])
        return
    end
    local index = Index()
    if not index then
        local ok, made = pcall(CreateMacro, Macro.NAME, ICON, Macro.Body(ns.Buttons.State()), true)
        if not ok or not made or made == 0 then
            ns.Print(L["Your character macros are full. Delete one and try again."])
            return
        end
        index = made
    end
    lastBody = nil
    Macro.Update()
    if PickupMacro then PickupMacro(index) end
    ns.Print(L["The smart buff macro is on your cursor: put it on an action bar."])
end
