local _, wt = ...
local ignoreStore = LibStub:GetLibrary("FusionIgnoreStore-1.0")

wt.SourceLinkColor = {0.44, 0.84, 1} -- chat spell-link blue

local professions = {
    129, -- First Aid
    186, -- Mining
    185, -- Cooking
    393, -- Skinning
    182, -- Herbalism
    164, -- Blacksmithing
    356, -- Fishing
    171, -- Alchemy
    165, -- Leatherworking
    197, -- Tailoring
    333, -- Enchanting
    202, -- Engineering
}
if wt.isTBC() then tinsert(professions, 755) end -- Jewelcrafting
wt.Professions = professions
local secondaryProfessions = {
    [129] = true, -- First Aid
    [185] = true, -- Cooking
    [356] = true, -- Fishing
}
local requested = {}
local sourceNames = {trainer = wt.L.TRAINER, vendor = wt.L.VENDOR, drop = wt.L.DROP, quest = wt.L.QUEST,
    fishing = wt.L.RECIPE_SOURCE_FISHING, pickpocket = wt.L.RECIPE_SOURCE_PICKPOCKET,
    container = wt.L.RECIPE_SOURCE_CONTAINER, crafted = wt.L.CRAFTED, world_object = wt.L.WORLD_OBJECT,
    discovery = wt.L.DISCOVERY}
wt.RecipeSourceNames = sourceNames
-- keep Ignored at 5 for saved expansion choices
local Category = {AVAILABLE = 1, MISSING = 2, SOON = 3, LATER = 4, IGNORED = 5, LOCKED = 6, UNAVAILABLE = 7}
wt.RecipeCategory = Category
wt.RecipeCategoryOrder = {Category.AVAILABLE, Category.MISSING, Category.SOON, Category.LATER, Category.LOCKED,
    Category.UNAVAILABLE, Category.IGNORED}
local categories = {
    [Category.AVAILABLE] = {label = wt.L.AVAILABLE_HEADER, text = {0.65, 0.9, 0.5}, band = {0.24, 0.48, 0.16},
        heading = {0.65, 1, 0.40}},
    [Category.MISSING] = {label = wt.L.MISSINGREQS_HEADER, text = {1, 0.82, 0}, band = {0.64, 0.30, 0.06},
        heading = {1, 0.82, 0.30}},
    [Category.SOON] = {label = wt.L.NEXTLEVEL_HEADER, text = {0.3, 0.8, 1}, band = {0.16, 0.36, 0.58},
        heading = {0.55, 0.84, 1}},
    [Category.LATER] = {label = wt.L.NOTLEVEL_HEADER, text = {1, 0.45, 0.4}, band = {0.60, 0.14, 0.08},
        heading = {1, 0.55, 0.45}},
    [Category.IGNORED] = {label = wt.L.IGNORED_HEADER, text = {0.5, 0.5, 0.5}, band = {0.40, 0.34, 0.24},
        heading = {0.85, 0.80, 0.65}},
    [Category.LOCKED] = {label = wt.L.LOCKED_HEADER, text = {0.78, 0.62, 1}, band = {0.36, 0.22, 0.58},
        heading = {0.82, 0.70, 1}},
    [Category.UNAVAILABLE] = {label = wt.L.UNAVAILABLE_HEADER, text = {0.66, 0.44, 0.44}, band = {0.30, 0.10, 0.10},
        heading = {0.80, 0.55, 0.55}},
}
wt.RecipeCategories = categories

-- fill in categories missing from older saves
function wt.RecipeExpansion(saved)
    saved = saved or {}
    for category = 1, #categories do saved[category] = saved[category] or {} end
    return saved
end

-- specializations in the same group normally exclude one another
local specGroups = {
    [9788] = "smith", [9787] = "smith", -- Armorsmith, Weaponsmith
    [17039] = "weapon", [17040] = "weapon", [17041] = "weapon", -- Master Swordsmith, Hammersmith, Axesmith
    [10656] = "leather", [10658] = "leather", [10660] = "leather", -- Dragonscale, Elemental, Tribal
    [20219] = "engineer", [20222] = "engineer", -- Gnomish, Goblin
    [26797] = "tailor", [26798] = "tailor", [26801] = "tailor", -- Spellfire, Mooncloth, Shadoweave
}
local specParents = {[17039] = 9787, [17040] = 9787, [17041] = 9787}
-- TBC trainers can unlearn the listed specializations (2.0.3 and 2.1.0)
-- engineering still needs a profession reset until 3.2.0
local switchableSpecs = wt.isTBC() and {smith = true, weapon = true, leather = true, tailor = true} or {}
-- Season of Discovery lets one character learn every blacksmithing and leatherworking specialization (1.15.4)
local seasonalSpecs = {smith = true, weapon = true, leather = true}

local function knows(spell)
    return C_SpellBook.IsSpellKnown(spell, Enum.SpellBookSpellBank.Player)
end

-- nil means no rival specialization blocks this recipe
local function specBlock(spec)
    local discovery = Enum.SeasonID and Enum.SeasonID.SeasonOfDiscovery
    local shared = discovery and C_Seasons and C_Seasons.GetActiveSeason() == discovery and seasonalSpecs or {}
    while spec and not knows(spec) do
        local group = specGroups[spec]
        if not shared[group] then
            for rival, rivalGroup in pairs(specGroups) do
                if rival ~= spec and rivalGroup == group and knows(rival) then
                    return switchableSpecs[group] and Category.LOCKED or Category.UNAVAILABLE
                end
            end
        end
        spec = specParents[spec]
    end
end

function wt.HasSelection(selection)
    for _, selected in pairs(selection) do
        if selected then return true end
    end
    return false
end

function wt.ProfessionLess(a, b)
    local aSecondary, bSecondary = secondaryProfessions[a.id], secondaryProfessions[b.id]
    if aSecondary ~= bSecondary then return not aSecondary end
    return a.profession < b.profession
end

local RecipeGroup = {}
RecipeGroup.__index = RecipeGroup

function wt.CreateRecipeGroup(category, row)
    local id = row.professionID
    local group = setmetatable({category = category, id = id, professionID = id, profession = row.profession,
        key = category .. ":" .. id, items = {}}, RecipeGroup)
    group:Reset()
    return group
end

function RecipeGroup:Reset()
    for i = #self.items, 1, -1 do self.items[i] = nil end
    self.recipeCount, self.rankCount, self.notice = 0, 0, nil
end

function RecipeGroup:Add(row)
    tinsert(self.items, row)
    if not row.recipe.rank then
        self.recipeCount = self.recipeCount + 1
        return
    end
    self.rankCount = self.rankCount + 1
    if self.rankCount == 1 and (self.category == Category.AVAILABLE or self.category == Category.SOON) then
        self.notice = string.format(self.category == Category.AVAILABLE and wt.L.RANK_AVAILABLE or wt.L.RANK_SOON,
            row.rankName and row.rankName ~= "" and row.rankName or wt.L.RANK_UP)
    end
end

function RecipeGroup:Labels()
    local count = self.recipeCount > 0
        and string.format(self.recipeCount == 1 and wt.L.RECIPE_COUNT or wt.L.RECIPES_COUNT, self.recipeCount) or ""
    local notice = self.notice or ""
    if self.category == Category.LATER and self.rankCount > 0 then
        notice = "|cffaaaaaa" .. string.format(self.rankCount == 1 and wt.L.RANK_COUNT or wt.L.RANKS_COUNT,
            self.rankCount) .. "|r"
    end
    return count, notice
end

function RecipeGroup:IsExpanded(view)
    if view.query ~= "" then return not view.searchCollapsed[self.key] end
    return view.expanded[self.category][self.id]
end

function RecipeGroup:SetExpanded(view, expanded)
    if view.query ~= "" then view.searchCollapsed[self.key] = not expanded
    else view.expanded[self.category][self.id] = expanded end
end

function wt.GetRecipeSources(recipe)
    local sources = wt.RecipeSources
    return sources and sources.sourceOverrides and sources.sourceOverrides[recipe.spell] or recipe.source or {}
end

-- query must already be lower case
function wt.RowMatches(row, query, selectedSources)
    if query ~= "" and not row.searchName:find(query, 1, true)
        and not row.searchProfession:find(query, 1, true) then return false end
    if not selectedSources then return true end
    for _, source in ipairs(row.sources) do
        if selectedSources[source] then return true end
    end
    return false
end

local function reputationRequirement(recipe)
    local rep = recipe.reputation
    if not rep and recipe.reputationUnknown then
        return string.format(wt.L.REPUTATION_UNVERIFIED, recipe.reputationUnknown), false
    end
    if not rep then return nil, true end
    local alternatives, met = {}, false
    for i = 1, #rep, 3 do
        local name, standing
        if wt.isForever() then
            local faction = C_Reputation.GetFactionDataByID(rep[i])
            if faction then name, standing = faction.name, faction.reaction end
        else
            name, _, standing = GetFactionInfoByID(rep[i])
        end
        met = met or (standing and standing >= rep[i + 1]) or false
        tinsert(alternatives, string.format(wt.L.REPUTATION_STANDING,
            name or rep[i + 2],
            _G["FACTION_STANDING_LABEL" .. rep[i + 1]]))
    end
    return string.format(wt.L.REQUIRES_REPUTATION, table.concat(alternatives, wt.L.REPUTATION_OR)), met
end

-- the optional category overrides skill availability
local function specRequirement(recipe)
    local spec = recipe.spec
    if not spec or knows(spec) then return nil, true end
    local info = C_Spell.GetSpellInfo(spec)
    if not info and requested[spec] == nil then
        requested[spec] = true
        C_Spell.RequestLoadSpellData(spec)
    end
    return string.format(wt.L.REQUIRES_REPUTATION, info and info.name or string.format(wt.L.SPELL, spec)),
        false, specBlock(spec)
end

local function categoryFor(recipe, required, skill, level, requirementsMet)
    if not required then return Category.MISSING end
    if required <= skill.rank then
        return (not requirementsMet or level and level > UnitLevel("player")
            or (recipe.rank and not level)) and Category.MISSING or Category.AVAILABLE
    end
    if required <= skill.rank + 10 and required <= skill.maxRank then return Category.SOON end
    return Category.LATER
end

local function routeFaction(recipe, source, fallback)
    local index = wt.RecipeSources and wt.RecipeSources.sourceSides
    local side = index and index[recipe.spell] and index[recipe.spell][source]
    if side then
        if side ~= "Both" then return side end
        return
    end
    local summary = recipe[source .. "Faction"]
    if summary then return summary end
    local locations = recipe[source .. "s"]
    if not locations or #locations == 0 then return fallback end
    local faction = locations[1].faction
    for _, location in ipairs(locations) do
        if location.faction ~= faction then return end
    end
    return faction
end

local function sourceFaction(recipe, sources)
    if wt.isForever() then return recipe.sourceFaction end
    local faction = recipe.side
    for _, source in ipairs(sources) do
        if source ~= "quest" and source ~= "vendor" then return end
        local side = routeFaction(recipe, source, recipe.side)
        if not side or (faction and faction ~= side) then return end
        faction = side
    end
    return faction
end

local sided = {quest = true, vendor = true, trainer = true}

-- keep the original sources when none are usable by this faction
local function usableSources(recipe, sources, playerFaction)
    if #sources < 2 then return sources end
    local usable = {}
    for _, source in ipairs(sources) do
        local side = sided[source] and routeFaction(recipe, source)
        if not side or side == playerFaction then tinsert(usable, source) end
    end
    return (#usable == #sources or #usable == 0) and sources or usable
end

local function questRequirement(recipe, sources, faction)
    if #sources ~= 1 or sources[1] ~= "quest" then return end
    local rs = wt.RecipeSources
    local routes = rs and rs.questRoutes and rs.questRoutes[recipe.spell]
    local unverified = rs and rs.omitted and rs.omitted[recipe.spell]
    if not routes and not unverified then return end
    if recipe.teach and C_Item.GetItemCount and C_Item.GetItemCount(recipe.teach, true) > 0 then return end
    if unverified then return wt.L.RECIPE_SOURCE_DETAILS_UNKNOWN end
    local alternatives, bestCategory = {}, nil
    for _, route in ipairs(routes) do
        if not route.side or route.side == faction then
            local lines, spec = rs.QuestRequirement(route.id, true)
            if not lines then return end -- one usable quest unlocks this recipe
            local category = (spec and specBlock(spec)) or Category.MISSING
            bestCategory = math.min(bestCategory or category, category)
            alternatives[#alternatives + 1] = table.concat(lines, "\n")
        end
    end
    if #alternatives > 0 then
        return table.concat(alternatives, wt.L.REPUTATION_OR), bestCategory ~= Category.MISSING and bestCategory or nil
    end
end

function wt.RecipeName(recipe)
    local info = C_Spell.GetSpellInfo(recipe.spell)
    if not info and requested[recipe.spell] == nil then
        requested[recipe.spell] = true
        C_Spell.RequestLoadSpellData(recipe.spell)
    end
    local name = info and info.name or string.format(wt.L.SPELL, recipe.spell)
    local rank = recipe.rank and C_Spell.GetSpellSubtext(recipe.spell)
    if recipe.rank and (not rank or rank == "") then rank = wt.L[recipe.rank] or recipe.rank end
    if rank and rank ~= "" then name = string.format(wt.L.NAME_WITH_RANK, name, rank) end
    return name, rank, info
end

local function rowFor(recipe, skill, id)
    local name, rank, info = wt.RecipeName(recipe)
    local playerFaction = UnitFactionGroup("player")
    local allSources, labels = wt.GetRecipeSources(recipe), {}
    local sources = usableSources(recipe, allSources, playerFaction)
    for _, source in ipairs(sources) do
        tinsert(labels, sourceNames[source] or source)
    end
    if #labels == 0 then return nil end
    local row = {
        recipe = recipe, name = name, profession = skill.name, professionID = id, rankName = rank,
        searchName = strlower(name), searchProfession = strlower(skill.name), sources = sources,
    }
    local faction = sourceFaction(recipe, allSources)
    row.otherFactionSource = faction ~= playerFaction and faction or nil

    local required = recipe.skill
    local level = recipe.level
    local repRequirement, reputationMet = reputationRequirement(recipe)
    local specText, specMet, specCategory = specRequirement(recipe)
    local questText, questCategory = questRequirement(recipe, sources, playerFaction)
    local category = specCategory or questCategory or categoryFor(recipe, required, skill, level,
        reputationMet and specMet and not questText)
    local skillLabel = string.format(wt.L.SKILL, required or wt.L.UNKNOWN_SKILL_VALUE)
    if required and required > skill.rank then
        local color = categories[category].text
        skillLabel = skillLabel .. string.format(" |cff%02x%02x%02x(+%d)|r",
            color[1] * 255, color[2] * 255, color[3] * 255, required - skill.rank)
    end
    row.baseCategory = category
    if ignoreStore:IsIgnored(recipe.spell) then category = Category.IGNORED end
    row.requiredSkill, row.skillLabel = required, skillLabel
    row.reputationRequirement, row.reputationMet = repRequirement, reputationMet
    row.specRequirement = specText
    row.questRequirement = questText
    row.icon = (recipe.creates and C_Item.GetItemIconByID(recipe.creates))
        or (info and info.iconID) or "Interface\\Icons\\INV_Misc_QuestionMark"
    row.source = table.concat(labels, wt.L.SOURCE_SEPARATOR)
    row.requirement = not required and wt.L.SKILL_REQUIREMENT_UNKNOWN
        or (level and level > UnitLevel("player") and string.format(wt.L.REQUIRES_LEVEL, level))
        or (recipe.rank and not level and wt.L.CHECK_TRAINER_REQUIREMENTS) or nil
    return row, category
end

local function rowLess(a, b)
    local ar, br = a.requiredSkill or math.huge, b.requiredSkill or math.huge
    if ar ~= br then return ar < br end
    if a.profession ~= b.profession then return a.profession < b.profession end
    if not a.recipe.rank ~= not b.recipe.rank then return not not a.recipe.rank end
    if a.name ~= b.name then return a.name < b.name end
    return a.recipe.spell < b.recipe.spell
end
wt.RecipeLess = rowLess

function wt.GetRecipeGroups()
    local groups = {}
    for category = 1, #categories do groups[category] = {} end
    local playerFaction = UnitFactionGroup("player")
    for _, id in ipairs(professions) do
        local skill = C_SkillInfo.GetSkillLineInfoByID(id)
        if skill then
            -- a higher rank-up removes the lower ones from the spellbook
            local knownRank = 0
            for _, recipe in ipairs(wt.Recipes[id]) do
                if recipe.rank and recipe.skill > knownRank
                    and C_SpellBook.IsSpellKnown(recipe.spell, Enum.SpellBookSpellBank.Player) then
                    knownRank = recipe.skill
                end
            end
            for _, recipe in ipairs(wt.Recipes[id]) do
                if (not recipe.faction or recipe.faction == playerFaction)
                    and not (recipe.rank and recipe.skill <= knownRank)
                    and not C_SpellBook.IsSpellKnown(recipe.spell, Enum.SpellBookSpellBank.Player) then
                    local row, category = rowFor(recipe, skill, id)
                    if row then tinsert(groups[category], row) end
                end
            end
        end
    end
    for _, rows in ipairs(groups) do table.sort(rows, rowLess) end
    return groups
end

function wt.RecipeSpellDataLoaded(spellID, success)
    -- keep the request entry so every recipe view can handle the event
    if requested[spellID] == nil then return false end
    requested[spellID] = false
    return success
end
