-- Copied from NullgatesMageIntellect-Forever (PlanWindow.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Mage Intellect: the plan window. Mages running the addon are rows, the party or each raid
-- group is a column; each cell lists the buffs that mage keeps up there.
local _, ns = ...; if ns.Module then ns = ns.Module("mage"); if not ns then return end end

local L = ns.L
local PlanWindow = {}
ns.PlanWindow = PlanWindow

local CELL_W, ROW_H, NAME_W, TOP = 84, 20, 96, 52
local frame
local cells, rowLabels, colLabels = {}, {}, {}

local SHORT
function PlanWindow.Short(key)
    SHORT = SHORT or { intellect = L["Intellect"], amplify = L["Amplify"], dampen = L["Dampen"] }
    return key and SHORT[key] or ""
end

local function Keys(keys)
    local out = {}
    for _, key in ipairs(keys or {}) do out[#out + 1] = PlanWindow.Short(key) end
    return table.concat(out, "/")
end
PlanWindow.Keys = Keys

local function ColumnName(slot)
    if slot.id == "party" then return L["Party"] end
    return string.format(L["Group %s"], slot.id:sub(2))
end
PlanWindow.ColumnName = ColumnName

local function Build()
    frame = CreateFrame("Frame", "NullgatesMageIntellectPlan", UIParent, "BasicFrameTemplateWithInset")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetPoint("CENTER")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if type(frame.SetTitle) == "function" then frame:SetTitle(L["Buff plan"])
    elseif type(frame.TitleText) == "table" then frame.TitleText:SetText(L["Buff plan"]) end
    if UISpecialFrames then table.insert(UISpecialFrames, "NullgatesMageIntellectPlan") end
    local announce = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    announce:SetSize(90, 20)
    announce:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -8, 6)
    announce:SetText(L["Announce"])
    announce:SetScript("OnClick", function() ns.Announce() end)
    frame.empty = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.empty:SetPoint("TOP", frame, "TOP", 0, -TOP)
end

local function Label(list, i, template)
    local l = list[i]
    if not l then
        l = frame:CreateFontString(nil, "ARTWORK", template)
        list[i] = l
    end
    return l
end

local function Cell(r, c)
    cells[r] = cells[r] or {}
    local cell = cells[r][c]
    if not cell then
        cell = CreateFrame("Frame", nil, frame)
        cell:SetSize(CELL_W - 2, ROW_H - 2)
        cell.bg = cell:CreateTexture(nil, "BACKGROUND")
        cell.bg:SetAllPoints(cell)
        cell.text = cell:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        cell.text:SetAllPoints(cell)
        cells[r][c] = cell
    end
    return cell
end

function PlanWindow.Draw()
    if not (frame and frame:IsShown()) then return end
    local state = ns.Buttons.State() or ns.Plan.Build()
    local casters = {}
    for _, p in ipairs(state.casters) do casters[#casters + 1] = p.name end
    table.sort(casters)
    for c, slot in ipairs(state.slots) do
        local l = Label(colLabels, c, "GameFontNormalSmall")
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", frame, "TOPLEFT", 12 + NAME_W + (c - 1) * CELL_W, -30)
        l:SetWidth(CELL_W - 2)
        l:SetText(ColumnName(slot))
        l:Show()
    end
    for c = #state.slots + 1, #colLabels do colLabels[c]:Hide() end
    for r, name in ipairs(casters) do
        local l = Label(rowLabels, r, "GameFontHighlightSmall")
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -TOP - (r - 1) * ROW_H - 3)
        l:SetText(name)
        l:Show()
        for c, slot in ipairs(state.slots) do
            local cell = Cell(r, c)
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", frame, "TOPLEFT", 12 + NAME_W + (c - 1) * CELL_W, -TOP - (r - 1) * ROW_H)
            cell.text:SetText(Keys(state.plan[name] and state.plan[name][slot.id]))
            cell.bg:SetColorTexture(name == ns.Group.Me() and 0.15 or 0.08, 0.12, 0.18, 0.9)
            cell:Show()
        end
        for c = #state.slots + 1, #(cells[r] or {}) do cells[r][c]:Hide() end
    end
    for r = #casters + 1, #rowLabels do
        rowLabels[r]:Hide()
        for _, cell in ipairs(cells[r] or {}) do cell:Hide() end
    end
    frame.empty:SetText(#casters == 0 and L["No mages running the addon in your group."] or "")
    frame:SetSize(math.max(300, 24 + NAME_W + #state.slots * CELL_W), TOP + math.max(1, #casters) * ROW_H + 40)
end

function PlanWindow.Toggle()
    if not frame then Build() end
    if frame:IsShown() then frame:Hide() else frame:Show(); PlanWindow.Draw() end
end

function PlanWindow.Show()
    if not frame then Build() end
    frame:Show()
    PlanWindow.Draw()
end
