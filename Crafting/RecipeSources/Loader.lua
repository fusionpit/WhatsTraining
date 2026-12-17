local _, wt = ...
local RS = wt.RecipeSources

local ADDON = "WhatsTraining_RecipeSources"
local sourceBits = {drop = 1, vendor = 2, trainer = 4, quest = 8, crafted = 16, world_object = 32, discovery = 64,
    fishing = 128, pickpocket = 256, container = 512}

local failed

-- RS.partial holds source bits for recipes with incomplete data
function RS.HasSource(spell, source)
    local bits = RS.partial and RS.partial[spell]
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
    local names = WhatsTraining_RecipeSourcesNames
    if RS.data and names then
        RS.questNames = names.quest
        for _, source in ipairs(RS.data.sources) do
            local localized = names[source.kind]
            source.name = localized and localized[source.id] or source.name
        end
    end
    return not failed, reason
end
