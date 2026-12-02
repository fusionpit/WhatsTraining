local _, wt = ...
local RS = wt.RecipeSources

local ADDON = "WhatsTraining_RecipeSources"
local sourceBits = {drop = 1, vendor = 2, trainer = 4, quest = 8, crafted = 16, world_object = 32, discovery = 64}

local failed

-- RS.partial holds source bits for recipes with incomplete data
function RS.HasSource(spell, source)
    local bits = RS.partial[spell]
    return not bits or bit.band(bits, sourceBits[source] or 0) ~= 0
end

-- callers pass catalog spells, so the index only lists omissions
function RS.CanShow(spell)
    if failed or not spell or RS.omitted[spell] then return false end
    return RS.data ~= nil or (C_AddOns.IsAddOnLoadable(ADDON, UnitGUID("player"), true))
end

function RS.Load()
    if RS.data then return true end
    local _, reason = C_AddOns.LoadAddOn(ADDON)
    RS.data = WhatsTraining_RecipeSourcesData
    failed = RS.data == nil
    return not failed, reason
end
