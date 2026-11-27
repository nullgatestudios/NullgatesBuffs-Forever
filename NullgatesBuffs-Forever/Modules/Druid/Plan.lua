-- Copied from NullgatesDruidWild-Forever (Plan.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Druid Wild: turns the group into the engine's inputs and the engine's plan into your rows.
-- In a party you get one row per member (the most urgent of your buffs for them); in a raid one row per
-- group, cast as Gift of the Wild when everyone in the group can take it and you have the reagent, else
-- as a single buff on whoever in the group needs it most. Thorns only goes on tanks (and melee, when
-- switched on).
local _, ns = ...; if ns.Module then ns = ns.Module("druid"); if not ns then return end end

local Plan = {}
ns.Plan = Plan

Plan.ARMOR_REFRESH = 60 -- your armor is renewed when it has less than this left

local function Count(item)
    local count = (C_Item and C_Item.GetItemCount) or GetItemCount
    return count and (count(item) or 0) or 0
end
Plan.Count = Count

-- The group-version rank you can cast for a group whose lowest level is `level`, or nil (none known,
-- the group is too low, or no reagent).
local function GroupRank(key, level)
    local b = ns.Engine.Buff(key)
    local rank = b and ns.Engine.Rank(b.greater, level, ns.Group.IsKnown)
    if rank and Count(rank[4]) > 0 then return rank end
end

local MELEE = { WARRIOR = true, ROGUE = true, PALADIN = true }

-- Whether Thorns is for this member: tanks (group role or Main Tank), and melee classes when switched on.
function Plan.ThornsFor(member)
    if member.role == "TANK" or member.mainTank == true then return true end
    return ns.db.thornsMelee == true and MELEE[member.class] == true
end

-- The keys that apply to a member (Thorns only for tanks and, optionally, melee).
local function KeysFor(keys, member)
    local out = {}
    for _, key in ipairs(keys) do
        if key ~= "thorns" or Plan.ThornsFor(member) then out[#out + 1] = key end
    end
    return out
end

local function SlotOf(member, raid)
    return raid and ("G" .. member.group) or "party"
end

-- The armor data you keep up: the one picked in the settings, or the best you know (best first).
function Plan.Armor()
    local pick = ns.db.armor
    for _, a in ipairs(ns.ARMORS) do
        if (pick == "auto" or pick == a.key) and ns.Engine.Rank(a.ranks, 99, ns.Group.IsKnown) then return a end
    end
    if pick ~= "auto" then -- the picked armor isn't known (yet): fall back to the best one
        for _, a in ipairs(ns.ARMORS) do
            if ns.Engine.Rank(a.ranks, 99, ns.Group.IsKnown) then return a end
        end
    end
end

-- { mode, plan, casters, slots, targets, armor }
--   slots: { id, members } in order (the party, or each raid group)
--   targets: your rows { label, class, key, units = { unit }, level, remaining, greater, slot, member }
function Plan.Build()
    local now = GetTime()
    local members = ns.Group.Members()
    ns.Group.Prune(members)
    local raid = IsInRaid()
    local casters = ns.Group.Casters(members)
    local slots, byId, order = {}, {}, {}
    for _, m in ipairs(members) do
        m.left = ns.Group.BuffsOn(m.unit, now)
        local id = SlotOf(m, raid)
        if not byId[id] then
            byId[id] = { id = id, members = {} }
            slots[#slots + 1] = byId[id]
            order[#order + 1] = id
        end
        table.insert(byId[id].members, m)
    end
    local plan = ns.Engine.Assign(casters, order)
    local mine = plan[ns.Group.Me()] or {}
    local targets = {}
    for _, slot in ipairs(slots) do
        local keys = mine[slot.id]
        if keys and raid then
            local lowest, groupLeft, units = nil, {}, {}
            for _, m in ipairs(slot.members) do
                if type(m.level) == "number" and m.level > 0 and (not lowest or m.level < lowest) then lowest = m.level end
                if m.reachable then units[#units + 1] = m.unit end
                for _, key in ipairs(keys) do
                    local l = m.left[key] or 0
                    if groupLeft[key] == nil or l < groupLeft[key] then groupLeft[key] = l end
                end
            end
            local groupKeys, singleKeys = {}, {}
            for _, key in ipairs(keys) do
                if GroupRank(key, lowest or 1) and ns.Engine.CanReceive(key, lowest, true) then
                    groupKeys[#groupKeys + 1] = key
                else
                    singleKeys[#singleKeys + 1] = key
                end
            end
            local key, left = ns.Engine.MostUrgent(groupKeys, groupLeft, lowest, true)
            local target = key and { label = slot.id, key = key, units = units, level = lowest or 1, remaining = left,
                                     greater = true, slot = slot.id }
            for _, m in ipairs(slot.members) do
                local k, l = ns.Engine.MostUrgent(KeysFor(singleKeys, m), m.left, m.level)
                if k and (not target or l < target.remaining) then
                    target = { label = slot.id, class = m.class, key = k, units = m.reachable and { m.unit } or {},
                               level = m.level or 1, remaining = l, slot = slot.id, member = m.name }
                end
            end
            if target then targets[#targets + 1] = target end
        elseif keys then
            for _, m in ipairs(slot.members) do
                local key, left = ns.Engine.MostUrgent(KeysFor(keys, m), m.left, m.level)
                if key then
                    targets[#targets + 1] = { label = m.name, class = m.class, key = key, units = m.reachable and { m.unit } or {},
                                              level = m.level or 1, remaining = left, slot = slot.id, member = m.name }
                end
            end
        end
    end
    local armor
    local a = Plan.Armor()
    if a then
        armor = { label = ns.Group.Me(), key = "armor", armor = a.key, units = { "player" }, level = 99,
                  remaining = ns.Group.BuffsOn("player", now).armor or 0 }
    end
    return { mode = raid and "raid" or "party", plan = plan, casters = casters, slots = slots, targets = targets, armor = armor }
end

-- The spell to cast for a target, and how long it lasts: the highest rank the target can receive.
function Plan.Spell(target)
    if not target then return nil end
    local ranks
    if target.key == "armor" then
        for _, a in ipairs(ns.ARMORS) do if a.key == target.armor then ranks = a.ranks end end
    else
        local b = ns.Engine.Buff(target.key)
        ranks = b and (target.greater and b.greater or b.single)
    end
    local rank = ns.Engine.Rank(ranks, target.level or 1, ns.Group.IsKnown)
    if rank then return rank[1], rank[3] end
end

-- The target to top up next: missing first, then the least time left under the top-up limit.
function Plan.TopUp(targets, limit)
    local best
    for _, t in ipairs(targets) do
        if #t.units > 0 and t.remaining < limit and (not best or t.remaining < best.remaining) then best = t end
    end
    return best
end

-- Gift of the Wild's reagent (for the best rank you know) and how many you carry (for the warning), or nil when you don't know it.
function Plan.Reagent()
    for _, b in ipairs(ns.BUFFS) do
        local rank = ns.Engine.Rank(b.greater, 99, ns.Group.IsKnown)
        if rank then return rank[4], Count(rank[4]) end
    end
end
