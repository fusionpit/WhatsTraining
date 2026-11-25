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

-- the player's faction while a model is built; a nil side is open to both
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

-- a quest's alternatives the player can take; nil when it had some and none are open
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

local function sourceRow(source, sourcePlaces, mapped)
    local places, children, zone = {}, {}, nil
    for _, place in ipairs(sourcePlaces) do
        local points = place.points or {}
        local text = areaName(place.area) or mapName(place.map)
        zone = zone or text
        if #points == 2 then
            text = join(" ", text, string.format(L.RECIPE_SOURCE_POSITION, points[1], points[2]))
        elseif #points > 2 then
            local positions = {}
            for i = 1, #points - 1, 2 do
                positions[#positions + 1] = {kind = "position", color = "muted",
                    text = string.format(L.RECIPE_SOURCE_POSITION, points[i], points[i + 1])}
            end
            children[#children + 1] = {kind = "line", color = "muted", collapsed = true, children = positions,
                text = detailJoin(text, string.format(L.RECIPE_SOURCE_RECORDED_POSITIONS, #positions))}
        end
        if text then places[#places + 1] = text end
    end
    local node = entry(source.name or string.format(L.RECIPE_SOURCE_UNNAMED, source.id),
        detailJoin(table.concat(places, ", ")), "name", children)
    node.source, node.place, node.zone = source, mapped, zone
    return node
end

-- appends a source's rows: one row, or one per place when two or more places are mapped
local function addSource(nodes, index)
    local source = RS.data.sources[index]
    local places, mapped = source.places or {}, {}
    for _, place in ipairs(places) do mapped[#mapped + 1] = place.map and place or nil end
    if #mapped < 2 then
        nodes[#nodes + 1] = sourceRow(source, places, mapped[1])
        return
    end
    for _, place in ipairs(places) do nodes[#nodes + 1] = sourceRow(source, {place}, place.map and place) end
end

-- strcmputf8i is the client's UTF-8, case-insensitive compare, so localized zone names sort right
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

local function sourceNodes(indexes)
    local nodes = {}
    for _, index in ipairs(indexes) do addSource(nodes, index) end
    table.sort(nodes, sourceLess)
    return nodes
end

local function drops(facts)
    local nodes = {}
    for _, drop in ipairs(facts) do
        local label = L[drop.category == "drop" and "DROP" or "RECIPE_SOURCE_DROP_" .. drop.category:upper()] or drop.category
        if drop.proposed then label = string.format(L.RECIPE_SOURCE_DROP_PROPOSED, label) end
        local area = areaName(drop.area)
        local instance = drop.instance and GetRealZoneText(drop.instance)
        if instance == area then instance = nil end
        local levels = drop.levels and string.format(L.RECIPE_SOURCE_CREATURE_LEVELS, drop.levels[1], drop.levels[2])
        nodes[#nodes + 1] = entry(label, detailJoin(levels, area, instance), "text", sourceNodes(drop.sources or {}))
    end
    return nodes
end

-- a quest row lists only who or what starts it; several starters read as alternatives
local function roles(alternative)
    local nodes = {}
    for i, index in ipairs(oursAll(alternative.starts)) do
        if i > 1 then nodes[#nodes + 1] = {kind = "line", text = L.RECIPE_SOURCE_QUEST_OR, color = "muted"} end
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

local function quests(facts)
    local nodes = {}
    for _, quest in ipairs(facts) do
        local alternatives, node = questAlternatives(quest), nil
        if not alternatives then -- the other faction's quest
        elseif #alternatives > 1 then
            local children = {}
            for i, alternative in ipairs(alternatives) do
                local child = entry(where(alternative) or string.format(L.RECIPE_SOURCE_QUEST_ALTERNATIVE, i),
                    levelText(alternative.level), "text", roles(alternative))
                child.collapsed = i > 1
                children[i] = child
            end
            node = entry(quest.name or L.QUEST, levelText(quest.level), "name", children)
        else
            local alternative = alternatives[1] or {}
            node = entry(quest.name or L.QUEST,
                detailJoin(levelText(quest.level or alternative.level), where(alternative)), "name", roles(alternative))
        end
        nodes[#nodes + 1] = node
    end
    return nodes
end

-- vendors and trainers of the other faction are dropped; drop creatures stay, enemies can be killed
local function ourSources(indexes) return sourceNodes(oursAll(indexes)) end

local function other(facts)
    local nodes = {}
    for _, tag in ipairs(facts) do nodes[#nodes + 1] = entry(L[tag:upper()] or tag, nil, "name") end
    return nodes
end

local builders = {drops = drops, vendors = ourSources, trainers = ourSources, quests = quests, other = other}
local factKeys = {drop = "drops", vendor = "vendors", trainer = "trainers", quest = "quests",
    crafted = "other", world_object = "other", discovery = "other"}
local order = {"drops", "vendors", "trainers", "quests", "other"}
local questsFirst = {"quests", "drops", "vendors", "trainers", "other"}

function Model.Build(row)
    faction = UnitFactionGroup("player")
    local facts = RS.data.recipes[row.recipe.spell] or {}
    local listed = {}
    for _, source in ipairs(row.sources or {}) do
        if factKeys[source] then listed[factKeys[source]] = true end
    end
    local alternatives = false
    for _, quest in ipairs(facts.quests or {}) do
        if #(questAlternatives(quest) or {}) > 1 then alternatives = true end
    end
    local nodes, longest, questsShown = {}, 0, false
    for _, key in ipairs(alternatives and questsFirst or order) do
        local children
        if list(facts[key]) then
            children = list(builders[key](facts[key])) -- nil when every fact belongs to the other faction
        elseif listed[key] then
            children = {{kind = "line", text = L.RECIPE_SOURCE_DETAILS_UNKNOWN, color = "muted"}}
        end
        if children then
            nodes[#nodes + 1] = {kind = "section", text = L["RECIPE_SOURCE_SECTION_" .. key:upper()], color = "heading",
                children = children, collapsed = alternatives and key == "trainers"}
            longest = math.max(longest, #children)
            questsShown = questsShown or key == "quests"
        end
    end
    local wide = #nodes > 1 or questsShown or longest > 6
    local model = {width = alternatives and 560 or wide and 410 or 345, nodes = nodes}
    -- a lone section names the popup instead of heading its only list
    if #nodes == 1 then model.title, model.nodes = nodes[1].text, nodes[1].children end
    if #nodes == 0 then -- every fact belonged to the other faction, or there were none
        nodes[1] = {kind = "line", color = "muted", text = row.otherFactionSource
            and string.format(L.OBTAINED_FROM, L[row.otherFactionSource]) or L.RECIPE_SOURCE_DETAILS_UNKNOWN}
    end
    return model
end
