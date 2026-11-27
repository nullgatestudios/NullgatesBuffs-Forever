-- Copied from NullgatesPoisons-Forever (Items.lua) by tools/sync_modules.py. Edit it there, not here.
-- Nullgate's Poisons: item names.
local _, ns = ...; if ns.Module then ns = ns.Module("rogue"); if not ns then return end end

local Items = {}
ns.Items = Items

function Items.Name(itemID)
    local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    return info and (info(itemID)) or nil
end
