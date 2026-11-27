-- Copied from NullgatesFortitude-Forever (Engine.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Fortitude: the assignment engine. Every priest running the addon calls Engine.Assign with
-- the same inputs and gets the same plan, so no negotiation is needed. Pure: no game calls.
--
-- The group is split into slots: the whole party, or each raid group. For every buff, the priests who
-- know it and have it switched on share the slots, rotated so that no priest gets every buff of every
-- slot: slot s of buff k goes to priest ((s - 1) + (k - 1)) mod n + 1, priests sorted by name.
local _, ns = ...; if ns.Module then ns = ns.Module("priest"); if not ns then return end end

local Engine = {}
ns.Engine = Engine

Engine.KEYS = { "fortitude", "spirit", "shadow" }

-- The data entry for a buff key.
function Engine.Buff(key)
    for _, b in ipairs(ns.BUFFS or {}) do if b.key == key then return b end end
end

-- The highest rank you know that a target of `level` can receive (up to 10 levels above theirs).
-- ranks: { { spell, level, duration, ... } }.
function Engine.Rank(ranks, level, isKnown)
    local best
    for _, rank in ipairs(ranks or {}) do
        if isKnown(rank[1]) and rank[2] <= level + 10 then best = rank end
    end
    return best
end

-- The lowest level a player can be to receive any rank of a buff (the Prayer ranks when greater):
-- a rank reaches targets up to 10 levels below the level it's learned at. nil = no limit.
function Engine.MinLevel(key, greater)
    local b = Engine.Buff(key)
    if not b then return nil end
    local lowest
    for _, rank in ipairs((greater and b.greater or b.single) or {}) do
        if not lowest or rank[2] < lowest then lowest = rank[2] end
    end
    return lowest and math.max(1, lowest - 10) or nil
end

-- Whether a player of `level` can receive the buff. An unknown level (nil, 0 or -1) is allowed.
function Engine.CanReceive(key, level, greater)
    local min = Engine.MinLevel(key, greater)
    return not (min and type(level) == "number" and level > 0 and level < min)
end

-- Who casts what. priests: { name, known = set, enabled = set } (any order); slots: list of slot ids
-- in order. Returns plan[priestName][slotId] = list of keys (in Engine.KEYS order).
function Engine.Assign(priests, slots)
    local sorted = {}
    for _, p in ipairs(priests) do sorted[#sorted + 1] = p end
    table.sort(sorted, function(a, b) return a.name < b.name end)
    local plan = {}
    for _, p in ipairs(sorted) do plan[p.name] = {} end
    for k, key in ipairs(Engine.KEYS) do
        local casters = {}
        for _, p in ipairs(sorted) do
            if p.known[key] and p.enabled[key] then casters[#casters + 1] = p end
        end
        if #casters > 0 then
            for s, slot in ipairs(slots) do
                local p = casters[((s - 1) + (k - 1)) % #casters + 1]
                plan[p.name][slot] = plan[p.name][slot] or {}
                table.insert(plan[p.name][slot], key)
            end
        end
    end
    return plan
end

-- The key with the least time left among `keys` that `level` can receive. left: [key] = seconds.
-- Returns key, seconds; nil when none applies.
function Engine.MostUrgent(keys, left, level, greater)
    local best, bestLeft
    for _, key in ipairs(keys or {}) do
        if Engine.CanReceive(key, level, greater) then
            local l = left[key] or 0
            if not best or l < bestLeft then best, bestLeft = key, l end
        end
    end
    return best, bestLeft
end

-- --- Sync messages ---------------------------------------------------------------------
-- Hello (each priest's own state): "H;k=fortitude,spirit;e=fortitude,shadow"
--   k buffs the priest knows, e buffs the priest has switched on.

local function SetToList(set)
    local list = {}
    for k in pairs(set or {}) do list[#list + 1] = k end
    table.sort(list)
    return list
end

local function ToSet(text)
    local set, valid = {}, {}
    for _, k in ipairs(Engine.KEYS) do valid[k] = true end
    for item in (text or ""):gmatch("[^,]+") do if valid[item] then set[item] = true end end
    return set
end

function Engine.EncodeHello(info)
    return "H;k=" .. table.concat(SetToList(info.known), ",") .. ";e=" .. table.concat(SetToList(info.enabled), ",")
end

-- Returns { known, enabled }, or nil for anything that isn't a hello message.
function Engine.DecodeHello(message)
    if type(message) ~= "string" or message:sub(1, 2) ~= "H;" then return nil end
    local fields = {}
    for key, value in message:sub(3):gmatch("(%w+)=([^;]*)") do fields[key] = value end
    return { known = ToSet(fields.k), enabled = ToSet(fields.e) }
end
