local _, wt = ...
local RS = wt.RecipeSources
local Pins = {}
RS.Pins = Pins

local pins, subscribers = {}, {}

local function color(slot)
    local fixed = RS.Style.colors.pinPalette
    if slot <= #fixed then return fixed[slot] end
    local hue = (slot * 0.61803398875) % 1
    local function channel(offset)
        return 0.3 + 0.7 * math.min(1, math.max(0, math.abs((hue * 6 + offset) % 6 - 3) - 1))
    end
    return {channel(0), channel(4), channel(2)}
end

-- the saved pins table, created on first use; also holds the pins window's position
function Pins.Settings()
    WT_Crafting = WT_Crafting or {}
    WT_Crafting.recipeSourcePins = WT_Crafting.recipeSourcePins or {}
    return WT_Crafting.recipeSourcePins
end
local settings = Pins.Settings

local function add(spell, source, place, slot)
    local pin = {spell = spell, source = source, place = place, slot = slot, color = color(slot)}
    pins[#pins + 1] = pin
    return pin
end

local function changed()
    local saved = {}
    for i, pin in ipairs(pins) do
        saved[i] = {spell = pin.spell, kind = pin.source.kind, id = pin.source.id,
            map = pin.place.map, area = pin.place.area, slot = pin.slot}
    end
    settings().sources = saved
    for _, callback in ipairs(subscribers) do callback() end
end

-- the live array, callers must not modify it
function Pins.All()
    return pins
end

function Pins.Find(spell, place)
    for i, pin in ipairs(pins) do
        if pin.spell == spell and pin.place == place then return pin, i end
    end
end

-- returns the new pin, or nil when it was removed or the place has no map
function Pins.Toggle(spell, source, place)
    local existing, index = Pins.Find(spell, place)
    if existing then
        table.remove(pins, index)
        changed()
        return nil
    end
    if not place.map then return nil end
    local used, slot = {}, 1
    for _, pin in ipairs(pins) do used[pin.slot] = true end
    while used[slot] do slot = slot + 1 end
    local pin = add(spell, source, place, slot)
    changed()
    return pin
end

local bySpell
-- looked up when drawn, never saved, so it follows the client's spell cache and language
function Pins.Label(pin)
    if not bySpell then
        bySpell = {}
        for _, recipes in pairs(wt.Recipes) do
            for _, recipe in ipairs(recipes) do bySpell[recipe.spell] = recipe end
        end
    end
    return (wt.RecipeName(bySpell[pin.spell] or {spell = pin.spell}))
end

function Pins.Subscribe(callback)
    subscribers[#subscribers + 1] = callback
end

-- key is the saved size: "scale" for the world map and the popup's map, "minimapScale" for the minimap
local function scale(key)
    local saved = WT_Crafting and WT_Crafting.recipeSourcePins
    return saved and saved[key] or 1
end

local function sizeMenu(menu, key)
    local function set(value)
        settings()[key] = value
        for _, callback in ipairs(subscribers) do callback() end
    end
    for _, value in ipairs({0.5, 0.75, 1, 1.25, 1.5, 2}) do
        menu:CreateRadio(value * 100 .. "%", function(v) return scale(key) == v end, set, value)
    end
end

function Pins.Scale() return scale("scale") end
function Pins.MinimapScale() return scale("minimapScale") end
function Pins.GenerateSizeMenu(menu) sizeMenu(menu, "scale") end
function Pins.GenerateMinimapSizeMenu(menu) sizeMenu(menu, "minimapScale") end

-- only the sources the saved recipe's own facts reference, as the popup offers them
local function recipeSources(recipe)
    local lists = {recipe.vendors or {}, recipe.trainers or {}}
    for _, drop in ipairs(recipe.drops or {}) do lists[#lists + 1] = drop.sources or {} end
    for _, quest in ipairs(recipe.quests or {}) do
        for _, alt in ipairs(quest.alternatives or {}) do
            lists[#lists + 1] = alt.starts or {}
            lists[#lists + 1] = alt.startItems or {}
        end
    end
    return lists
end

local function resolve(ref)
    local recipe = type(ref) == "table" and RS.data.recipes[ref.spell]
    if not recipe or ref.kind == nil or ref.id == nil or type(ref.slot) ~= "number" or ref.slot < 1 then return end
    for _, list in ipairs(recipeSources(recipe)) do
        for _, index in ipairs(list) do
            local source = RS.data.sources[index]
            if source and source.kind == ref.kind and source.id == ref.id then
                for _, place in ipairs(source.places or {}) do
                    if place.map and place.map == ref.map and place.area == ref.area then return source, place end
                end
            end
        end
    end
end

EventUtil.RegisterOnceFrameEventAndCallback("PLAYER_LOGIN", function()
    local saved = WT_Crafting and WT_Crafting.recipeSourcePins
    if not saved or type(saved.sources) ~= "table" or #saved.sources == 0 or not RS.Load() then return end
    local taken = {}
    for _, ref in ipairs(saved.sources) do
        local source, place = resolve(ref)
        if source and not taken[ref.slot] and not Pins.Find(ref.spell, place) then
            taken[ref.slot] = true
            add(ref.spell, source, place, ref.slot)
        end
    end
    changed()
end)
