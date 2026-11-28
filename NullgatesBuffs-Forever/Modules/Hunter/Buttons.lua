-- Copied from NullgatesHunterAspects-Forever (Buttons.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Hunter Aspects: your bar. Top Up (whoever's buff from your share is missing or lowest) and your armor
-- on top, then one secure row per target in your plan (each party member in a party, each group in a
-- raid) with the time left. Targets and spells can only change out of combat; the bar hides while every
-- buff is fresh.
local _, ns = ...; if ns.Module then ns = ns.Module("hunter"); if not ns then return end end

local L = ns.L
local K = NullgateBuffKit
local Buttons = {}
ns.Buttons = Buttons

local WIDTH, ROW, GAP, SLOTS = 180, 22, 3, 10
local ICON = "Interface\\Icons\\Ability_Hunter_AspectOfTheMonkey"
local bar, barObject
local slots, topUp, armor = {}, nil, nil
Buttons.slots = slots
local state -- the last plan
local Short = K.ShortTime

-- A party member's name, or "Group 3" in a raid.
function Buttons.Label(target)
    local group = target.label and target.label:match("^G(%d)$")
    if group then return string.format(L["Group %s"], group) end
    return target.label
end
local Label = Buttons.Label

local function ClassColor(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

local function ShowTooltip(button)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    local t = button.target
    if t then
        GameTooltip:AddLine((button == topUp and (L["Top Up"] .. ": ") or "") .. (ns.Group.SpellName(button.spell) or t.key), 1, 0.82, 0)
        GameTooltip:AddLine(string.format(L["For %s"], t.member and t.label ~= t.member and (Label(t) .. ", " .. t.member) or Label(t)), 1, 1, 1)
        if t.remaining <= 0 then
            GameTooltip:AddLine(L["Missing."], 1, 0.3, 0.3)
        elseif t.remaining ~= math.huge then
            GameTooltip:AddLine(string.format(L["%s left."], Short(t.remaining)), 0.8, 0.8, 0.8)
        end
        if #t.units == 0 then GameTooltip:AddLine(L["Out of range."], 1, 0.5, 0.3) end
    elseif button == topUp then
        GameTooltip:AddLine(L["Top Up"], 1, 0.82, 0)
        GameTooltip:AddLine(L["All your buffs have plenty of time left."], 0.4, 1, 0.4, true)
    end
    if button.stale then GameTooltip:AddLine(L["In combat: updates when combat ends."], 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
end

function Buttons.Create()
    if bar then return end
    barObject = K.NewBar({ name = "NullgatesHunterAspectsBar", db = ns.db, width = WIDTH, row = ROW, icon = ICON,
                           fill = { 0.3, 0.6, 0.25, 0.55 }, point = { 0, -320 }, tooltip = ShowTooltip })
    bar = barObject.frame
    topUp = barObject.NewRow("NullgatesHunterAspectsTopUp", true)
    armor = barObject.NewSquare("NullgatesHunterAspectsArmor")
    for i = 1, SLOTS do slots[i] = barObject.NewRow("NullgatesHunterAspectsSlot" .. i) end
    Buttons.topUp, Buttons.armor = topUp, armor
    Buttons.Update()
end

local function SetTarget(row, target, spell, duration)
    K.SetTarget(row, target, spell, duration, ICON)
end

local function ArmorLow()
    local t = state and state.armor
    return t ~= nil and t.remaining < ns.Plan.ARMOR_REFRESH
end

-- Whether any of your buffs is under the warning time, or your armor is running out.
local function Needed()
    if ArmorLow() then return true end
    local warn = (ns.db.warnMinutes or 3) * 60
    for _, t in ipairs(state and state.targets or {}) do
        if t.remaining < warn then return true end
    end
    return false
end

local function UpdateVisibility()
    ns.WhenSafe("visibility", function()
        local hasTargets = state and (#state.targets > 0 or state.armor ~= nil)
        local show = not ns.db.locked or (hasTargets and (not ns.db.hideWhenFresh or Needed()))
        bar:SetShown(show and true or false)
    end)
end

-- Rebuilds the plan and sets every row, out of combat.
function Buttons.Update()
    if not bar then return end
    state = ns.Plan.Build()
    local applied = ns.WhenSafe("buttons", function()
        for i, row in ipairs(slots) do
            local t = state.targets[i]
            local spell, duration
            if t then spell, duration = ns.Plan.Spell(t) end
            SetTarget(row, t, spell, duration)
            row.label:SetText(t and Label(t) or "")
            row.label:SetTextColor(ClassColor(t and t.class))
        end
        local next = ns.Plan.TopUp(state.targets, (ns.db.topUpMinutes or 5) * 60)
        SetTarget(topUp, next, next and ns.Plan.Spell(next))
        topUp.label:SetText(L["Top Up"])
        topUp.timer:SetText(next and Label(next) or "")
        SetTarget(armor, state.armor, state.armor and ns.Plan.Spell(state.armor))

        -- Layout: Top Up and the armor on the first line (the armor only while it's running out), then rows.
        local showTopUp, showArmor = ns.db.showTopUp, state.armor ~= nil and ArmorLow()
        local y = -GAP
        topUp:SetShown(showTopUp)
        armor:SetShown(showArmor)
        if showTopUp or showArmor then
            if showArmor then
                armor:ClearAllPoints()
                armor:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -GAP, y)
            end
            if showTopUp then
                topUp:ClearAllPoints()
                topUp:SetPoint("TOPLEFT", bar, "TOPLEFT", GAP, y)
                topUp:SetWidth(WIDTH - 2 * GAP - (showArmor and (ROW + GAP) or 0))
            end
            y = y - ROW - GAP
        end
        for _, row in ipairs(slots) do
            if row.target then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", bar, "TOPLEFT", GAP, y)
                row:Show()
                y = y - ROW - GAP
            else
                row:Hide()
            end
        end
        bar:SetSize(WIDTH, math.max(ROW + 2 * GAP, -y))
        bar:SetScale(ns.db.scale or 1)
        bar.background:SetShown(not ns.db.locked)
        for _, row in ipairs(slots) do row.stale = false end
        topUp.stale, armor.stale = false, false
    end)
    if not applied then
        for _, row in ipairs(slots) do row.stale = true end
        topUp.stale, armor.stale = true, true
    end
    Buttons.UpdateTimers()
end

-- Time left, the fill and the red tint (not protected), and hiding while everything is fresh.
function Buttons.UpdateTimers()
    if not bar or not state then return end
    local warn = (ns.db.warnMinutes or 3) * 60
    local fillWidth = WIDTH - 2 * GAP - ROW
    for _, row in ipairs(slots) do K.ShowTimer(row, warn, fillWidth, L["Missing."]) end
    topUp.glow:SetShown(topUp.target ~= nil and topUp.target.remaining < warn)
    armor:SetAlpha(ArmorLow() and 1 or 0.3) -- in combat the button can't hide; it fades once renewed
    UpdateVisibility()
end

function Buttons.State()
    return state
end

function Buttons.ResetPosition()
    if not bar then return end
    ns.db.point = nil
    ns.WhenSafe("position", barObject.Restore)
end
