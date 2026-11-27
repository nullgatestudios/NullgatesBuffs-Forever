-- Copied from NullgatesFortitude-Forever (Plan.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Fortitude: turns the group into the engine's inputs and the engine's plan into your rows.
-- In a party you get one row per member (the most urgent of your buffs for them); in a raid one row per
-- group, cast as the Prayer version when every member of the group can receive it and you have the
-- candle, else as a single buff on whoever in the group needs it most.
local _, ns = ...; if ns.Module then ns = ns.Module("priest"); if not ns then return end end

local Plan = {}
ns.Plan = Plan

Plan.INNER_FIRE_REFRESH = 60 -- Inner Fire is renewed when it has less than this left

local function Count(item)
    local count = (C_Item and C_Item.GetItemCount) or GetItemCount
    return count and (count(item) or 0) or 0
end
Plan.Count = Count

-- The Prayer rank you can cast for a group whose lowest level is `level`, or nil (none known, the
-- group is too low, or no candle).
local function PrayerRank(key, level)
    local b = ns.Engine.Buff(key)
    local rank = b and ns.Engine.Rank(b.greater, level, ns.Group.IsKnown)
    if rank and Count(rank[4]) > 0 then return rank end
end

local function SlotOf(member, raid)
    return raid and ("G" .. member.group) or "party"
end

-- { mode, plan, priests, slots, targets, fearWard, innerFire }
--   slots: { id, members } in order (the party, or each raid group)
--   targets: your rows { label, class, key, units = { unit }, level, remaining, greater, slot }
function Plan.Build()
    local now = GetTime()
    local members = ns.Group.Members()
    ns.Group.Prune(members)
    local raid = IsInRaid()
    local priests = ns.Group.Priests(members)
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
    local plan = ns.Engine.Assign(priests, order)
    local mine = plan[ns.Group.Me()] or {}
    local targets = {}
    for _, slot in ipairs(slots) do
        local keys = mine[slot.id]
        if keys then
            if raid then
                local lowest, groupLeft, units = nil, {}, {}
                for _, m in ipairs(slot.members) do
                    if type(m.level) == "number" and m.level > 0 and (not lowest or m.level < lowest) then lowest = m.level end
                    if m.reachable then units[#units + 1] = m.unit end
                    for _, key in ipairs(keys) do
                        local l = m.left[key] or 0
                        if groupLeft[key] == nil or l < groupLeft[key] then groupLeft[key] = l end
                    end
                end
                -- Prayer keys first: the most urgent key any Prayer can cover.
                local prayerKeys, singleKeys = {}, {}
                for _, key in ipairs(keys) do
                    if PrayerRank(key, lowest or 1) and ns.Engine.CanReceive(key, lowest, true) then
                        prayerKeys[#prayerKeys + 1] = key
                    else
                        singleKeys[#singleKeys + 1] = key
                    end
                end
                local key, left = ns.Engine.MostUrgent(prayerKeys, groupLeft, lowest, true)
                local target = key and { label = slot.id, key = key, units = units, level = lowest or 1, remaining = left,
                                         greater = true, slot = slot.id }
                -- Single buffs for the rest: the member who needs one most.
                for _, m in ipairs(slot.members) do
                    local k, l = ns.Engine.MostUrgent(singleKeys, m.left, m.level)
                    if k and (not target or l < target.remaining) then
                        target = { label = slot.id, class = m.class, key = k, units = m.reachable and { m.unit } or {},
                                   level = m.level or 1, remaining = l, slot = slot.id, member = m.name }
                    end
                end
                if target then targets[#targets + 1] = target end
            else
                for _, m in ipairs(slot.members) do
                    local key, left = ns.Engine.MostUrgent(keys, m.left, m.level)
                    if key then
                        targets[#targets + 1] = { label = m.name, class = m.class, key = key, units = m.reachable and { m.unit } or {},
                                                  level = m.level or 1, remaining = left, slot = slot.id, member = m.name }
                    end
                end
            end
        end
    end
    local fearWard, innerFire
    local fw = ns.FEAR_WARD and ns.FEAR_WARD[1]
    if ns.db.fearWard and fw and ns.Group.IsKnown(fw[1]) then
        local tank = ns.Group.Tank(members)
        if tank then
            fearWard = { label = tank.name, class = tank.class, key = "fearWard", units = tank.reachable and { tank.unit } or {},
                         level = tank.level or 1, remaining = (tank.left and tank.left.fearWard) or 0 }
        end
    end
    local ifRank = ns.Engine.Rank(ns.INNER_FIRE, 99, ns.Group.IsKnown)
    if ns.db.innerFire and ifRank then
        local left = ns.Group.BuffsOn("player", now).innerFire or 0
        innerFire = { label = ns.Group.Me(), key = "innerFire", units = { "player" }, level = 99, remaining = left }
    end
    return { mode = raid and "raid" or "party", plan = plan, priests = priests, slots = slots, targets = targets,
             fearWard = fearWard, innerFire = innerFire }
end

-- The spell to cast for a target, and how long it lasts: the highest rank the target can receive.
function Plan.Spell(target)
    if not target then return nil end
    local ranks
    if target.key == "fearWard" then ranks = ns.FEAR_WARD
    elseif target.key == "innerFire" then ranks = ns.INNER_FIRE
    else
        local b = ns.Engine.Buff(target.key)
        ranks = b and (target.greater and b.greater or b.single)
    end
    local rank = ns.Engine.Rank(ranks, target.level or 1, ns.Group.IsKnown)
    if rank then return rank[1], rank[3] end
end

-- The target to top up next: Fear Ward on the tank when it's missing, then your buffs: missing first,
-- then the least time left under the top-up limit.
function Plan.TopUp(targets, limit, fearWard)
    if fearWard and #fearWard.units > 0 and fearWard.remaining <= 0 then return fearWard end
    local best
    for _, t in ipairs(targets) do
        if #t.units > 0 and t.remaining < limit and (not best or t.remaining < best.remaining) then best = t end
    end
    return best
end

-- The candle the Prayer versions need, and how many you carry (for the warning).
function Plan.Candles()
    local total, item = 0, nil
    for _, b in ipairs(ns.BUFFS) do
        for _, r in ipairs(b.greater) do
            if ns.Group.IsKnown(r[1]) and r[4] ~= item then item = r[4] end
        end
    end
    if item then total = Count(item) end
    return item, total
end
