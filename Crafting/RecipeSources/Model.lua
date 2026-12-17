local _, wt = ...
local RS = wt.RecipeSources
local L = wt.L

local Model = {}
RS.Model = Model

local function join(separator, ...)
    local parts = {}
    for i = 1, select("#", ...) do
        local value = select(i, ...)
        if value and value ~= "" then parts[#parts + 1] = value end
    end
    return #parts > 0 and table.concat(parts, separator) or nil
end

local function detailJoin(...) return join(L.RECIPE_SOURCE_DETAIL_SEPARATOR, ...) end

local function areaName(area)
    local name = area and C_Map.GetAreaInfo(area)
    return name and name ~= "" and name or nil
end

local function mapName(map)
    local info = map and C_Map.GetMapInfo(map)
    return info and info.name ~= "" and info.name or nil
end

local function list(values) return values and #values > 0 and values or nil end

local faction

local function ours(side) return side == nil or side == faction end

local function oursAll(indexes)
    local kept = {}
    for _, index in ipairs(indexes or {}) do
        if ours(RS.data.sources[index].side) then kept[#kept + 1] = index end
    end
    return kept
end

local function oursAny(sides)
    if not sides or #sides == 0 then return true end
    for _, side in ipairs(sides) do if ours(side) then return true end end
end

-- nil means every listed alternative belongs to the other faction
local function questAlternatives(quest)
    local kept = {}
    for _, alternative in ipairs(quest.alternatives or {}) do
        if oursAny(alternative.sides) then kept[#kept + 1] = alternative end
    end
    if #kept > 0 or not list(quest.alternatives) then return kept end
end

local function entry(text, detail, color, children)
    return {kind = detail and "entry" or "line", text = text, detail = detail, color = color, children = list(children)}
end

local function itemName(id)
    local name = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)
    return name or RS.data.itemNames and RS.data.itemNames[id]
end

local function teachingItem(id)
    return string.format(L.RECIPE_SOURCE_TEACHING_ITEM, itemName(id))
end

local function spellName(id)
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
    return info and info.name or L.RECIPE_SOURCE_UNKNOWN_SPELL
end

local function questName(id)
    local name = id and C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
    if name and name ~= "" then return name end
    return (RS.questNames and RS.questNames[id]) or (RS.prerequisiteNames and RS.prerequisiteNames[id])
end

local function questCompleted(id)
    local check = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted
    return check and check(id)
end

-- The list needs only unmet conditions. The popup also explains routes the player has unlocked.
function RS.QuestRequirement(id, missingOnly)
    local rule = RS.questRequirements and RS.questRequirements[id]
    if not rule then return end
    if missingOnly and (questCompleted(id) or (C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id))) then
        return
    end
    local lines = {}
    for _, required in ipairs(rule.all or {}) do
        if not missingOnly or not questCompleted(required) then
            lines[#lines + 1] = string.format(L.RECIPE_SOURCE_REQUIRED_QUEST, questName(required))
        end
    end
    local any = rule.any
    local discovery = Enum and Enum.SeasonID and Enum.SeasonID.SeasonOfDiscovery
    if rule.sodAny and discovery and C_Seasons and C_Seasons.GetActiveSeason() == discovery then any = rule.sodAny end
    if any then
        local names, seen, met = {}, {}, false
        for _, required in ipairs(any) do
            if missingOnly and questCompleted(required) then
                met = true
                break
            end
            local name = questName(required)
            if not seen[name] then
                names[#names + 1] = name
                seen[name] = true
            end
        end
        if not met then
            lines[#lines + 1] = string.format(L.RECIPE_SOURCE_REQUIRED_QUEST, table.concat(names, L.REPUTATION_OR))
        end
    end
    local spec = rule.spec
    if spec and (not missingOnly or not C_SpellBook.IsSpellKnown(spec, Enum.SpellBookSpellBank.Player)) then
        lines[#lines + 1] = string.format(L.REQUIRES_REPUTATION, spellName(spec))
        return lines, spec
    end
    if #lines > 0 then return lines end
end

local function skillText(rank, row, skillLine)
    if not rank then return end
    -- some Engineering items teach recipes for other professions
    local profession = skillLine == 202 and spellName(4036) or row.profession
    return string.format(L.RECIPE_SOURCE_REQUIRED_SKILL, profession, rank)
end

local function reputationText(id, standing)
    if not id then return end
    local info = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(id)
    local name = info and info.name or GetFactionInfoByID and GetFactionInfoByID(id)
    local label = standing and _G["FACTION_STANDING_LABEL" .. standing]
    if not name then return L.RECIPE_SOURCE_REPUTATION end
    return string.format(L.REQUIRES_REPUTATION, label and string.format(L.REPUTATION_STANDING, name, label) or name)
end

local function costText(copper, label)
    if not copper or not C_CurrencyInfo or not C_CurrencyInfo.GetCoinTextureString then return end
    return string.format(label, C_CurrencyInfo.GetCoinTextureString(copper))
end

local function details(...)
    local children = {}
    for i = 1, select("#", ...) do
        local text = select(i, ...)
        if text then children[#children + 1] = entry(text, nil, "muted") end
    end
    return children
end

local function appendDetails(node, children)
    if #children == 0 then return end
    node.children = node.children or {}
    for _, child in ipairs(children) do node.children[#node.children + 1] = child end
    node.collapsed = true
end

local function sourceRow(source, sourcePlaces, mapped, hiddenLocations)
    local places, zone = {}, nil
    for _, place in ipairs(sourcePlaces) do
        local text = areaName(place.area) or mapName(place.map)
        zone = zone or text
        if hiddenLocations and hiddenLocations[text] then text = nil end
        if text then places[#places + 1] = text end
    end
    local node = entry(source.name, detailJoin(table.concat(places, ", ")), "name")
    node.source, node.place, node.zone = source, mapped, zone
    return node
end

-- split the source into separate rows when multiple places have maps
local function addSource(nodes, index, hiddenLocations)
    local source = RS.data.sources[index]
    local places, mapped = source.places or {}, {}
    for _, place in ipairs(places) do mapped[#mapped + 1] = place.map and place or nil end
    if #mapped < 2 then
        nodes[#nodes + 1] = sourceRow(source, places, mapped[1], hiddenLocations)
        return
    end
    for _, place in ipairs(places) do
        nodes[#nodes + 1] = sourceRow(source, {place}, place.map and place, hiddenLocations)
    end
end

-- compare localized zone names case-insensitively
local function textLess(a, b)
    if a == b then return nil end
    if a == nil or b == nil then return b == nil end -- unknown last
    local order = strcmputf8i(a, b)
    if order ~= 0 then return order < 0 end
end

local function sourceLess(a, b)
    local less = textLess(a.zone, b.zone)
    if less == nil then less = textLess(a.text, b.text) end
    if less == nil then return a.source.id < b.source.id end
    return less
end

local function addTooltipLines(lines, nodes)
    for _, node in ipairs(nodes or {}) do
        lines[#lines + 1] = detailJoin(node.text, node.detail)
        addTooltipLines(lines, node.children)
    end
end

local function sourceNodes(indexes, offerDetails, hiddenLocations)
    local nodes = {}
    for _, index in ipairs(indexes) do
        local start = #nodes + 1
        addSource(nodes, index, hiddenLocations)
        if offerDetails then
            for i = start, #nodes do
                local node, lines = nodes[i], {}
                addTooltipLines(lines, offerDetails[index])
                node.tooltip = list(lines)
            end
        end
    end
    table.sort(nodes, sourceLess)
    return nodes
end

local function fishing(facts)
    local places, seen = {}, {}
    for _, drop in ipairs(facts) do
        local name = areaName(drop.area)
        if name and not seen[name] then
            places[#places + 1] = entry(name, nil, "name")
            seen[name] = true
        end
    end
    table.sort(places, function(a, b) return textLess(a.text, b.text) end)
    if #places == 0 then return details(L.RECIPE_SOURCE_DETAILS_UNKNOWN) end
    return {entry(L.RECIPE_SOURCE_DROP_FISHING, nil, "text", places)}
end

local function drops(facts)
    local nodes = {}
    for _, drop in ipairs(facts) do
        local category = drop.category
        if wt.isForever() and category == "specific" and drop.instance and not drop.method then
            category = "dungeon"
        end
        local method = drop.method and L["RECIPE_SOURCE_DROP_" .. drop.method:upper()]
        local label = method
            or L[category == "drop" and "DROP" or "RECIPE_SOURCE_DROP_" .. category:upper()] or category
        local area = areaName(drop.area)
        local instance = drop.instance and GetRealZoneText and GetRealZoneText(drop.instance)
        if instance == area then instance = nil end
        local levels = category == "world" and drop.levels
            and string.format(L.RECIPE_SOURCE_CREATURE_LEVELS, drop.levels[1], drop.levels[2])
        local summary = detailJoin(levels, area, instance)
        local inDungeon = category == "dungeon" or (category == "boss" and drop.instance ~= nil)
        local hiddenLocations = inDungeon and {[area or ""] = true, [instance or ""] = true}
        local sources = sourceNodes(drop.sources or {}, nil, hiddenLocations)
        if category == "specific" and not method and #sources > 0 then
            for _, node in ipairs(sources) do nodes[#nodes + 1] = node end
        else
            nodes[#nodes + 1] = entry(label, summary, "text", sources)
        end
    end
    return nodes
end

-- show only quest starters as acquisition routes
local function roles(alternative)
    local nodes = {}
    for i, index in ipairs(oursAll(alternative.starts)) do
        if i > 1 then nodes[#nodes + 1] = {kind = "line", text = strtrim(L.OR), color = "muted"} end
        addSource(nodes, index)
    end
    for _, index in ipairs(oursAll(alternative.startItems)) do addSource(nodes, index) end
    return nodes
end

local function where(alternative)
    local areas = {}
    for _, area in ipairs(alternative.areas or {}) do areas[#areas + 1] = areaName(area) end
    return join(", ", unpack(areas))
end

local function levelText(level) return level and string.format(L.REQUIRES_LEVEL, level) end

local function questRoles(alternative)
    local children = roles(alternative)
    for _, text in ipairs(RS.QuestRequirement(alternative.id) or {}) do
        children[#children + 1] = entry(text, nil, "muted")
    end
    if alternative.item then
        children[#children + 1] = entry(teachingItem(alternative.item), nil, "muted")
    end
    return children
end

local function quests(facts)
    local nodes = {}
    for _, quest in ipairs(facts) do
        local alternatives, node = questAlternatives(quest), nil
        if not alternatives then -- the other faction's quest
        elseif #alternatives > 1 then
            local children = {}
            for i, alternative in ipairs(alternatives) do
                local child = entry(where(alternative) or string.format(L.RECIPE_SOURCE_QUEST_ALTERNATIVE, i),
                    levelText(alternative.level), "text", questRoles(alternative))
                child.collapsed = i > 1
                children[i] = child
            end
            node = entry(questName(alternatives[1].id) or quest.name or L.QUEST, levelText(quest.level), "name", children)
        else
            local alternative = alternatives[1] or {}
            node = entry(questName(alternative.id) or quest.name or L.QUEST,
                levelText(quest.level or alternative.level) or where(alternative), "name", questRoles(alternative))
        end
        if node then
            node.collapsed = false
            nodes[#nodes + 1] = node
        end
    end
    return nodes
end

local function requiredQuest(id)
    return id and string.format(L.RECIPE_SOURCE_REQUIRED_QUEST, questName(id) or L.RECIPE_SOURCE_UNKNOWN_QUEST)
end

local function vendors(indexes, facts, row)
    local offers = {}
    for _, offer in ipairs(facts.vendorOffers or {}) do
        local children = details(reputationText(offer.reputation, offer.standing), requiredQuest(offer.requiredQuest),
            skillText(offer.skill, row))
        local offerNode = entry(offer.item and teachingItem(offer.item) or L.VENDOR,
            detailJoin(costText(offer.price, L.BASE_COST_FORMAT),
                offer.stock and offer.stock > 0 and string.format(L.RECIPE_SOURCE_LIMITED_STOCK, offer.stock)),
            "text", children)
        local source = offer.source
        offers[source] = offers[source] or {}
        offers[source][#offers[source] + 1] = offerNode
    end
    return sourceNodes(oursAll(indexes), offers)
end

local function trainers(indexes, facts, row)
    local offers = {}
    for _, offer in ipairs(facts.trainerOffers or {}) do
        local children = details(skillText(offer.skill, row), levelText(offer.level),
            costText(offer.cost, L.BASE_COST_FORMAT), reputationText(offer.reputation, offer.standing),
            requiredQuest(offer.requiredQuest))
        for _, spell in ipairs(offer.prerequisites or {}) do
            children[#children + 1] = entry(string.format(L.REQUIRES_REPUTATION, spellName(spell)), nil, "muted")
        end
        local mechanism = offer.mechanism and L["RECIPE_SOURCE_TRAINER_" .. offer.mechanism:upper()]
        local offerNode = entry(mechanism or L.TRAINER, nil, "text", children)
        for _, source in ipairs(offer.sources) do
            offers[source] = offers[source] or {}
            offers[source][#offers[source] + 1] = offerNode
        end
    end
    for source, list in pairs(offers) do
        if #list == 1 and list[1].text == L.TRAINER then offers[source] = list[1].children end
    end
    return sourceNodes(oursAll(indexes), offers)
end

local function other(tags, facts, row)
    local nodes = {}
    local acquisition = facts.acquisition or {}
    for _, tag in ipairs(tags) do
        local raw, children, desc = acquisition[tag], nil, nil
        if raw and tag == "crafted" then
            local name = raw.item and itemName(raw.item)
            local spell = raw.craftSpell and spellName(raw.craftSpell)
            desc = name and string.format(L.RECIPE_SOURCE_CRAFT_ITEM, name)
                or spell and string.format(L.RECIPE_SOURCE_CRAFT_SPELL, spell)
            children = details(skillText(raw.skill, row, raw.skillLine), raw.specializationSpell
                and string.format(L.REQUIRES_REPUTATION, spellName(raw.specializationSpell)),
                name and spell and spell ~= name and spell ~= L.RECIPE_SOURCE_UNKNOWN_SPELL
                and string.format(L.RECIPE_SOURCE_CRAFT_SPELL, spell))
        elseif raw and tag == "discovery" then
            desc = raw.requiredSpell and string.format(L.RECIPE_SOURCE_DISCOVER_SPELL, spellName(raw.requiredSpell))
                or string.format(L.RECIPE_SOURCE_DISCOVER_SKILL, row.profession)
        elseif raw and tag == "world_object" then
            children = {}
            for _, object in ipairs(raw) do
                local start = #children + 1
                addSource(children, object.source)
                local instance = object.instance and GetRealZoneText and GetRealZoneText(object.instance)
                for i = start, #children do
                    local node = children[i]
                    if instance and instance ~= node.zone then
                        node.detail = detailJoin(node.detail, instance)
                        if node.detail then node.kind = "entry" end
                    end
                    appendDetails(node, details(skillText(object.skill, row), object.requiredItem
                        and string.format(L.RECIPE_SOURCE_REQUIRED_ITEM, object.requiredItemCount or 1,
                            itemName(object.requiredItem))))
                end
            end
        end
        nodes[#nodes + 1] = entry(L[tag:upper()] or tag, desc, "name", children)
    end
    return nodes
end

local builders = {drops = drops, fishing = fishing, vendors = vendors, trainers = trainers, quests = quests, other = other}
local sectionTitles = {
    drops = L.RECIPE_SOURCE_SECTION_DROPS,
    fishing = L.RECIPE_SOURCE_FISHING,
    pickpocket = L.RECIPE_SOURCE_PICKPOCKET,
    container = L.RECIPE_SOURCE_CONTAINER,
    world_object = L.WORLD_OBJECT,
    vendors = L.RECIPE_SOURCE_SECTION_VENDORS,
    trainers = TUTORIAL_TITLE14,
    quests = QUESTS_LABEL,
    other = L.RECIPE_SOURCE_SECTION_OTHER,
}
local factKeys = {drop = "drops", vendor = "vendors", trainer = "trainers", quest = "quests",
    fishing = "fishing", pickpocket = "pickpocket", container = "container", world_object = "world_object",
    crafted = "other", discovery = "other"}
local dropSections = {fishing = "fishing", pickpocket = "pickpocket", container = "container", object = "world_object"}
local order = {"drops", "fishing", "pickpocket", "container", "world_object", "vendors", "trainers", "quests", "other"}
local questsFirst = {"quests", "drops", "fishing", "pickpocket", "container", "world_object", "vendors", "trainers", "other"}

function Model.Build(row)
    faction = UnitFactionGroup("player")
    local facts = RS.data.recipes[row.recipe.spell] or {}
    local listed = {}
    for _, source in ipairs(row.sources or {}) do
        local key = factKeys[source]
        if key then listed[key] = true end
    end
    local sections = {drops = {}, fishing = {}, pickpocket = {}, container = {}, world_object = {}, other = {}}
    local worldObject
    for _, drop in ipairs(facts.drops or {}) do
        local content = sections[dropSections[drop.method or drop.category] or "drops"]
        content[#content + 1] = drop
    end
    for _, tag in ipairs(facts.other or {}) do
        if tag == "world_object" then
            worldObject = true
        else
            sections.other[#sections.other + 1] = tag
        end
    end
    local alternatives = false
    for _, quest in ipairs(facts.quests or {}) do
        if #(questAlternatives(quest) or {}) > 1 then alternatives = true end
    end
    local nodes = {}
    for _, key in ipairs(alternatives and questsFirst or order) do
        local values = sections[key] or facts[key]
        local children
        if key == "world_object" and worldObject then
            children = drops(values)
            for _, node in ipairs(other({"world_object"}, facts, row)) do children[#children + 1] = node end
        elseif list(values) then
            children = list((builders[key] or drops)(values, facts, row)) -- nil when every fact belongs to the other faction
        elseif listed[key] then
            children = {{kind = "line", text = L.RECIPE_SOURCE_DETAILS_UNKNOWN, color = "muted"}}
        end
        if children then
            nodes[#nodes + 1] = {kind = "section", text = sectionTitles[key],
                children = children, collapsed = alternatives and key == "trainers"}
        end
    end
    local model = {nodes = nodes}
    if #nodes == 1 then model.title, model.nodes = nodes[1].text, nodes[1].children end
    if #nodes == 0 then -- every fact belonged to the other faction, or there were none
        nodes[1] = {kind = "line", color = "muted", text = row.otherFactionSource
            and string.format(L.OBTAINED_FROM, L[row.otherFactionSource]) or L.RECIPE_SOURCE_DETAILS_UNKNOWN}
    end
    return model
end
