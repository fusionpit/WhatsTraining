local _, wt = ...
local RS = wt.RecipeSources

local hbd = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
if not hbd then return end

local SIZE = 18
local owner, pointIcons, cellIcons = {}, {}, {}

local function readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function eligibleMap()
    if InCombatLockdown() or not Minimap:IsVisible() then return end
    local indoors, instance = IsIndoors(), IsInInstance()
    if not readable(indoors) or not readable(instance) or indoors or instance then return end
    local shape = GetMinimapShape and GetMinimapShape()
    if not readable(shape) or shape and shape ~= "ROUND" then return end
    local map = C_Map.GetBestMapForUnit("player")
    if not readable(map) or not map then return end
    local minimapMap = C_Minimap and C_Minimap.GetUiMapID and C_Minimap.GetUiMapID()
    if not readable(minimapMap) or minimapMap ~= nil and minimapMap ~= map then return end
    return map
end

local function onEnter(icon) RS.Marks.Tooltip(icon, icon.pin.source, RS.Pins.Label(icon.pin)) end
local function onLeave(icon) if GameTooltip:IsOwned(icon) then GameTooltip:Hide() end end

local function add(pool, count, isSearchArea, isDot, pin, map, x, y)
    -- search areas mark ground, not a spot, so only points take the pin size
    local size = isSearchArea and SIZE or SIZE * RS.Pins.MinimapScale()
    local icon = RS.Marks.AcquireIcon(pool, count, size, isSearchArea, isDot, pin.color)
    icon.pin = pin
    icon:SetScript("OnEnter", onEnter)
    icon:SetScript("OnLeave", onLeave)
    -- false when the map has no world coordinates; the pooled frame would linger at its old spot
    if hbd:AddMinimapIconMap(owner, icon, map, x, y, false, false) == false then icon:Hide() end
end

local function update(inCombat)
    hbd:RemoveAllMinimapIcons(owner)
    local points, cells = 0, 0
    local map = not inCombat and eligibleMap()
    if map then
        for _, pin in ipairs(RS.Pins.All()) do
            if pin.place.map == map then
                local marks = RS.Spawns.Marks(pin.source, pin.place) or {}
                local list = marks.dots or marks.pins or {}
                for i = 1, #list - 1, 2 do
                    points = points + 1
                    add(pointIcons, points, false, marks.dots ~= nil, pin, map, list[i] / 100, list[i + 1] / 100)
                end
                for _, c in ipairs(marks.cells or {}) do
                    cells = cells + 1
                    local x, y = RS.Marks.CellCenter(c)
                    add(cellIcons, cells, true, false, pin, map, x, y)
                end
            end
        end
    end
    for i = points + 1, #pointIcons do pointIcons[i]:Hide() end
    for i = cells + 1, #cellIcons do cellIcons[i]:Hide() end
end

local events = CreateFrame("Frame")
for _, event in ipairs({"ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED", "MINIMAP_UPDATE_ZOOM"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event) update(event == "PLAYER_REGEN_DISABLED") end)
RS.Pins.Subscribe(function() update() end)
-- events while the UI is hidden clear the icons
Minimap:HookScript("OnShow", function() update() end)
