local _, wt = ...
local RS = wt.RecipeSources
local Spawns = {}
RS.Spawns = Spawns

-- nil = not checked yet, false = unusable, else the QuestieDB Npc table
local npcDB

local function db()
    if npcDB == nil then
        local lib = LibQuestieDB
        local ok, accepted = pcall(function() return lib.RequireContract(1) end)
        local npc = ok and accepted == true and lib.Npc
        npcDB = npc and type(npc.spawns) == "function" and npc or false
    end
    return npcDB
end

local function validSpawn(point)
    if type(point) ~= "table" then return false end
    local x, y = point[1], point[2]
    return type(x) == "number" and x >= 0 and x <= 100 and type(y) == "number" and y >= 0 and y <= 100
end

local function creature(source, place)
    return source.kind == "npc" and source.id and place.area and db()
end

-- returns {dots = {x1, y1, ...}} from QuestieDB, else the place's generated pins and cells
function Spawns.Marks(source, place)
    local npc = creature(source, place)
    if npc then
        local ok, byArea = pcall(npc.spawns, source.id)
        local points = ok and type(byArea) == "table" and byArea[place.area]
        if type(points) == "table" then
            local dots, seen = {}, {}
            for _, point in ipairs(points) do
                if validSpawn(point) then
                    local key = point[1] .. "," .. point[2]
                    if not seen[key] then
                        seen[key] = true
                        dots[#dots + 1] = point[1]
                        dots[#dots + 1] = point[2]
                    end
                end
            end
            if #dots > 0 then return {dots = dots} end
        end
    end
    return {pins = place.pins, cells = place.cells}
end

function Spawns.Details(source)
    local npc = source.kind == "npc" and source.id and db()
    if not npc then return nil end
    local ok, fields = pcall(npc.GetAll, source.id, {"minLevel", "maxLevel", "rank", "spawns"})
    if not ok or type(fields) ~= "table" then return nil end
    local areas = {}
    for area, points in pairs(type(fields[4]) == "table" and fields[4] or {}) do
        local count = 0
        for _, point in ipairs(type(points) == "table" and points or {}) do
            if validSpawn(point) then count = count + 1 end
        end
        if count > 0 then areas[#areas + 1] = {area = area, count = count} end
    end
    table.sort(areas, function(a, b)
        if a.count == b.count then return a.area < b.area end
        return a.count > b.count
    end)
    local more = math.max(0, #areas - 3)
    for i = #areas, 4, -1 do areas[i] = nil end
    local low, high = tonumber(fields[1]), tonumber(fields[2])
    return {minLevel = low and low > 0 and low or nil, maxLevel = high and high > 0 and high or nil,
        rank = tonumber(fields[3]), areas = areas, moreAreas = more}
end
