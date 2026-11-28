-- Copied from NullgatesHunterAspects-Forever (Plan.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Hunter Aspects: turns your group into the engine's inputs and the engine's plan into your rows. Trueshot Aura and Aspect of the Wild reach
-- your whole party (only your own group in a raid), so the plan is per group: the hunters in your group
-- share them between them (the engine, with your group as its only slot), and each of yours is one row with
-- the least time left on anyone in your group who's in range, cast on yourself.
-- Plus your aspect: the one picked in the settings, or the best you know, whenever none is on.
local _, ns = ...; if ns.Module then ns = ns.Module("hunter"); if not ns then return end end

local Plan = {}
ns.Plan = Plan

Plan.ARMOR_REFRESH = 60 -- your aspect is renewed when it has less than this left

-- The aspect you keep up: the one picked in the settings, or the best you know (best first).
function Plan.Armor()
    local pick = ns.db.armor
    for _, a in ipairs(ns.ARMORS) do
        if (pick == "auto" or pick == a.key) and ns.Engine.Rank(a.ranks, 99, ns.Group.IsKnown) then return a end
    end
    if pick ~= "auto" then -- the picked one isn't known (yet): fall back to the best one
        for _, a in ipairs(ns.ARMORS) do
            if ns.Engine.Rank(a.ranks, 99, ns.Group.IsKnown) then return a end
        end
    end
end

-- { mode, plan, casters, slots, targets, armor }
--   slots: your group only { id, members }
--   targets: your rows { label, key, units = { "player" }, level, remaining, slot }
function Plan.Build()
    local now = GetTime()
    local members = ns.Group.Members()
    ns.Group.Prune(members)
    local raid = IsInRaid()
    local me = ns.Group.Me()
    local myGroup = 1
    for _, m in ipairs(members) do if m.name == me then myGroup = m.group end end
    local slotId = raid and ("G" .. myGroup) or "party"
    local group, inGroup = {}, {}
    for _, m in ipairs(members) do
        if not raid or m.group == myGroup then
            m.left = ns.Group.BuffsOn(m.unit, now)
            group[#group + 1] = m
            inGroup[m.name] = true
        end
    end
    local casters = {}
    for _, p in ipairs(ns.Group.Casters(members)) do
        if inGroup[p.name] then casters[#casters + 1] = p end
    end
    local plan = ns.Engine.Assign(casters, { slotId })
    local keys = plan[me] and plan[me][slotId] or {}
    local targets = {}
    for _, key in ipairs(keys) do
        local b = ns.Engine.Buff(key)
        local lowest
        for _, m in ipairs(group) do
            if m.reachable then
                local l = m.left[key] or 0
                if not lowest or l < lowest then lowest = l end
            end
        end
        targets[#targets + 1] = { label = (b and ns.Group.SpellName(b.single[1][1])) or key, key = key, units = { "player" },
                                  level = 99, remaining = lowest or 0, slot = slotId }
    end
    local armor
    local a = Plan.Armor()
    if a then
        armor = { label = me, key = "armor", armor = a.key, units = { "player" }, level = 99,
                  remaining = ns.Group.BuffsOn("player", now).armor or 0 }
    end
    return { mode = raid and "raid" or "party", plan = plan, casters = casters, slots = { { id = slotId, members = group } },
             targets = targets, armor = armor }
end

-- The spell to cast for a target, and how long it lasts: your highest rank.
function Plan.Spell(target)
    if not target then return nil end
    local ranks
    if target.key == "armor" then
        for _, a in ipairs(ns.ARMORS) do if a.key == target.armor then ranks = a.ranks end end
    else
        local b = ns.Engine.Buff(target.key)
        ranks = b and b.single
    end
    local rank = ns.Engine.Rank(ranks, target.level or 99, ns.Group.IsKnown)
    if rank then return rank[1], rank[3] end
end

-- The row to top up next: missing first, then the least time left under the top-up limit.
function Plan.TopUp(targets, limit)
    local best
    for _, t in ipairs(targets) do
        if t.remaining < limit and (not best or t.remaining < best.remaining) then best = t end
    end
    return best
end
