local _, wt = ...
local RS = wt.RecipeSources

local ADDON = "WhatsTraining_RecipeSources"

local failed

-- RS.omitted lists the recipes the data addon has nothing for
function RS.CanShow(spell)
    if spell == nil or RS.omitted[spell] or failed then return false end
    return RS.data ~= nil or (C_AddOns.IsAddOnLoadable(ADDON, UnitGUID("player"), true))
end

-- returns whether the data is available, and the client's reason token when it is not
function RS.Load()
    if RS.data then return true end
    local _, reason = C_AddOns.LoadAddOn(ADDON)
    RS.data = WhatsTraining_RecipeSourcesData
    failed = RS.data == nil
    return not failed, reason
end
