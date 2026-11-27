-- Copied from NullgatesDruidWild-Forever (Macro.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Druid Wild: the smart macro. One character macro ("NGDruid") that casts the right buff on
-- your friendly target, or tops up whoever in your plan needs it next when you have no friendly target.
-- The game doesn't let secure code see who your target is in combat, so the macro is rewritten out of
-- combat whenever your target, their buffs or the plan change; in combat it keeps what it had.
local _, ns = ...; if ns.Module then ns = ns.Module("druid"); if not ns then return end end

local L = ns.L
local Macro = {}
ns.Macro = Macro

Macro.NAME = "NGDruid"
local ICON = "INV_Misc_QuestionMark" -- with #showtooltip the macro shows the buff's own icon

local K = NullgateBuffKit
Macro.CastName = K.CastName

-- The buff to cast on a unit, at the highest rank they can receive: your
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
    -- Thorns only for tanks (and melee, when switched on).
    local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit)
    local member = { role = not ns.Group.IsSecret(role) and role or "NONE", class = select(2, UnitClass(unit)),
                     mainTank = GetPartyAssignment and GetPartyAssignment("MAINTANK", unit) or false }
    local usable = {}
    for _, k in ipairs(keys) do
        if k ~= "thorns" or ns.Plan.ThornsFor(member) then usable[#usable + 1] = k end
    end
    local key = ns.Engine.MostUrgent(usable, ns.Group.BuffsOn(unit, GetTime()), level)
    if key then return ns.Plan.Spell({ key = key, level = level }) end
end

-- The macro text for the current target and plan: your friendly target's buff first, then your armor
-- when it's missing or running out, then the group's Top Up.
function Macro.Body(state)
    local lines = { "#showtooltip" }
    local clauses = {}
    local forTarget = Macro.CastName(Macro.SpellFor("target", state))
    if forTarget then clauses[#clauses + 1] = "[@target,help,nodead] " .. forTarget end
    local armor = state and state.armor
    local armorName = armor and Macro.CastName(ns.Plan.Spell(armor))
    if armorName and armor.remaining < ns.Plan.ARMOR_REFRESH then
        clauses[#clauses + 1] = "[@player] " .. armorName
    else
        local next = state and ns.Plan.TopUp(state.targets, (ns.db.topUpMinutes or 10) * 60)
        local topUp = next and next.units[1] and Macro.CastName(ns.Plan.Spell(next))
        if topUp then clauses[#clauses + 1] = "[@" .. next.units[1] .. "] " .. topUp end
    end
    if #clauses == 0 then
        -- Nothing to cast: keep the button showing your armor (or your first known buff).
        local fallback = armorName
        for _, b in ipairs(ns.BUFFS) do
            local rank = not fallback and ns.Engine.Rank(b.single, 99, ns.Group.IsKnown)
            if rank then fallback = Macro.CastName(rank[1]) end
        end
        if fallback then clauses[1] = (armorName and "[@player] " or "[@target,help,nodead][@player] ") .. fallback end
    end
    if #clauses > 0 then lines[2] = "/cast " .. table.concat(clauses, "; ") end
    return table.concat(lines, "\n")
end

local smart -- made on first use, once the language is known
local function Smart()
    smart = smart or K.NewMacro({ name = Macro.NAME, icon = ICON, body = function() return Macro.Body(ns.Buttons.State()) end,
        run = ns.WhenSafe, print = ns.Print, texts = { combat = L["You can't make macros during combat."],
        full = L["Your character macros are full. Delete one and try again."],
        done = L["The smart buff macro is on your cursor: put it on an action bar."] } })
    return smart
end

-- Rewrites the macro if it exists and its text changed (out of combat only).
function Macro.Update() Smart().Update() end

-- /ndruid macro and the settings button: makes the macro if needed and puts it on your cursor.
function Macro.Make() Smart().Make() end
