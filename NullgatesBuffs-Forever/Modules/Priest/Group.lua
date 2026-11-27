-- Copied from NullgatesFortitude-Forever (Group.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Fortitude: the group, the priest buffs on each member, and the hidden addon messages
-- priests running the addon share (what they know and have switched on).
local _, ns = ...; if ns.Module then ns = ns.Module("priest"); if not ns then return end end

local Group = {}
ns.Group = Group

Group.PREFIX = "NGFort"
local peers = {} -- [name] = hello info from other priests running the addon
Group.peers = peers

local K = NullgateBuffKit
Group.SpellName, Group.IsKnown, Group.IsSecret, Group.BareName = K.SpellName, K.IsKnown, K.IsSecret, K.BareName
local IsSecret = K.IsSecret

function Group.Me()
    return UnitName("player")
end

-- --- Members -------------------------------------------------------------------------

Group.Members = function() return K.Members() end

-- The tank for Fear Ward: the group role or the raid's Main Tank, never you.
function Group.Tank(members)
    local me = Group.Me()
    for _, m in ipairs(members) do
        if m.name ~= me and (m.role == "TANK" or m.mainTank == true) then return m end
    end
end

-- --- Buffs on a unit ------------------------------------------------------------------------
local nameToKey
local function NameToKey()
    if not nameToKey then
        nameToKey = {}
        local function Add(ranks, key)
            local name = ranks and ranks[1] and Group.SpellName(ranks[1][1])
            if name then nameToKey[name] = key end
        end
        for _, b in ipairs(ns.BUFFS) do Add(b.single, b.key); Add(b.greater, b.key) end
        Add(ns.FEAR_WARD, "fearWard")
        Add(ns.INNER_FIRE, "innerFire")
    end
    return nameToKey
end

local ReadAura = K.ReadAura
Group.ReadAura = ReadAura

local lastRead = {} -- [unit] = { name, at, left }

-- Seconds left on each priest buff on a unit, from anyone: [key] = seconds (math.huge when it doesn't
-- run out); missing keys aren't there. While the game hides the unit's auras, the last full read is used.
function Group.BuffsOn(unit, now)
    local left, map = {}, NameToKey()
    for i = 1, 40 do
        local a = ReadAura(unit, i)
        if a == nil then break end
        if a == false then
            local last, name = lastRead[unit], UnitName(unit)
            local out = {}
            if last and not IsSecret(name) and last.name == name then
                for key, l in pairs(last.left) do
                    l = l - (now - last.at)
                    if l > 0 then out[key] = l end
                end
            end
            return out
        end
        local key = a.name and map[a.name]
        if key then
            local l = (a.expirationTime and a.expirationTime > 0) and (a.expirationTime - now) or math.huge
            if not left[key] or l > left[key] then left[key] = l end
        end
    end
    local name = UnitName(unit)
    lastRead[unit] = { name = not IsSecret(name) and name or nil, at = now, left = left }
    return left
end

-- --- Your own info and the priests --------------------------------------------------------

function Group.MyInfo()
    local known, enabled = {}, {}
    for _, b in ipairs(ns.BUFFS) do
        for _, r in ipairs(b.single) do if Group.IsKnown(r[1]) then known[b.key] = true end end
        if ns.db.buffs[b.key] then enabled[b.key] = true end
    end
    return { known = known, enabled = enabled }
end

-- The priests in the group running the addon (you included), for the engine.
function Group.Priests(members)
    local list, inGroup, me = {}, {}, Group.Me()
    for _, m in ipairs(members) do inGroup[m.name] = m.class end
    local _, myClass = UnitClass("player")
    if myClass == "PRIEST" then
        local info = Group.MyInfo()
        list[#list + 1] = { name = me, known = info.known, enabled = info.enabled }
    end
    for name, info in pairs(peers) do
        if inGroup[name] == "PRIEST" and name ~= me then
            list[#list + 1] = { name = name, known = info.known, enabled = info.enabled }
        end
    end
    return list
end

-- --- Messages ----------------------------------------------------------------------------

function Group.Send(message)
    K.Send(Group.PREFIX, message)
end

local helloQueued = false
function Group.Hello()
    if helloQueued then return end
    helloQueued = true
    C_Timer.After(2, function()
        helloQueued = false
        local _, class = UnitClass("player")
        if class == "PRIEST" then Group.Send(ns.Engine.EncodeHello(Group.MyInfo())) end
    end)
end

local BareName = K.BareName

-- Returns true when the message changed anything.
function Group.OnMessage(prefix, message, _, sender)
    if prefix ~= Group.PREFIX or not sender then return false end
    local name = BareName(sender)
    if name == Group.Me() then return false end
    local hello = ns.Engine.DecodeHello(message)
    if not hello then return false end
    local first = peers[name] == nil
    peers[name] = hello
    if first then Group.Hello() end -- answer a newcomer so they know about us
    return true
end

-- Forget priests who left the group.
function Group.Prune(members)
    local present = {}
    for _, m in ipairs(members) do present[m.name] = true end
    for name in pairs(peers) do if not present[name] then peers[name] = nil end end
end
