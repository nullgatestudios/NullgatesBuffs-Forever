-- Copied from NullgatesWarlockArmors-Forever (Plan.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Warlock Armors: turns the group into the engine's inputs and the engine's plan into your rows. In
-- a party you get one row per member (the most urgent of your buffs for them); in a raid one row per
-- group, cast on whoever in it needs a buff most (warlock buffs have no group versions). Plus your armor.
local _, ns = ...; if ns.Module then ns = ns.Module("warlock"); if not ns then return end end

local Plan = {}
ns.Plan = Plan

Plan.ARMOR_REFRESH = 60 -- your armor is renewed when it has less than this left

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
--   targets: your rows { label, class, key, units = { unit }, level, remaining, slot, member }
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
        if keys then
            local best
            for _, m in ipairs(slot.members) do
                local key, left = ns.Engine.MostUrgent(keys, m.left, m.level)
                if key then
                    local t = { label = raid and slot.id or m.name, class = m.class, key = key, units = m.reachable and { m.unit } or {},
                                level = m.level or 1, remaining = left, slot = slot.id, member = m.name }
                    if raid then
                        if not best or left < best.remaining then best = t end
                    else
                        targets[#targets + 1] = t
                    end
                end
            end
            if best then targets[#targets + 1] = best end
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
        ranks = b and b.single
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
