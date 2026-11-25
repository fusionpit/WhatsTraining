local _, wt = ...
local RS = wt.RecipeSources

local HBD = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
if not HBD then return end

local ICON_SIZE = 30 -- the waypoint pin template size
local owner, icons, used, pending = {}, {}, 0, false
local tiles, last, hover = {}, {}, {dirty = true}
local events = CreateFrame("Frame")
-- HBD-Pins used WorldMapFrame when it loaded, so the map exists by now
local provider = CreateFromMixins(MapCanvasDataProviderMixin)
local monitor = CreateFrame("Frame", nil, WorldMapFrame)

local function showTooltip(icon) RS.Marks.Tooltip(icon, icon.pin.source, RS.Pins.Label(icon.pin)) end
local function hideTooltip(icon) if GameTooltip:IsOwned(icon) then GameTooltip:Hide() end end

local function placeIcons()
    if InCombatLockdown() then
        -- HBD adds and releases icons by reparenting them: hide now, apply after combat
        for i = 1, used do icons[i]:SetAlpha(0) end
        pending = true
        return
    end
    pending = false
    HBD:RemoveAllWorldMapIcons(owner)
    local n = 0
    local size = ICON_SIZE * RS.Pins.Scale()
    for _, pin in ipairs(RS.Pins.All()) do
        local marks = RS.Spawns.Marks(pin.source, pin.place)
        for kind, list in pairs({pins = marks.pins or {}, dots = marks.dots or {}}) do
            for i = 1, #list - 1, 2 do
                local icon = RS.Marks.AcquireIcon(icons, n + 1, size, false, kind == "dots", pin.color)
                icon:SetAlpha(1)
                icon.pin = pin
                icon:SetScript("OnEnter", showTooltip)
                icon:SetScript("OnLeave", hideTooltip)
                local ok, added = pcall(HBD.AddWorldMapIconMap, HBD, owner, icon, pin.place.map,
                    list[i] / 100, list[i + 1] / 100, nil, "PIN_FRAME_LEVEL_WAYPOINT_LOCATION")
                if ok and added then n = n + 1 else icon:Hide() end
            end
        end
    end
    for i = n + 1, #icons do icons[i]:Hide() end
    used = n
end

-- enteringCombat: PLAYER_REGEN_DISABLED fires before InCombatLockdown() turns true
local function drawTiles(enteringCombat)
    local world = WorldMapFrame
    local canvas = world:GetCanvas()
    local width, height = canvas:GetSize()
    local state = {
        hidden = enteringCombat or InCombatLockdown(),
        map = world:GetMapID(), art = world.mapArtID, width = width, height = height,
    }
    local changed = last.dirty
    for key, value in pairs(state) do changed = changed or last[key] ~= value end
    -- one map change reaches the provider as a size change and then a refresh
    if not changed then return end
    last = state
    hover.dirty = true
    local level = world:GetPinFrameLevelsManager():GetValidFrameLevel("PIN_FRAME_LEVEL_MAP_HIGHLIGHT")
    local pins = RS.Pins.All()
    -- tiles stays dense
    local n = 0
    for _, pin in ipairs(pins) do
        local cells = RS.Spawns.Marks(pin.source, pin.place).cells
        if cells and #cells > 0 and not state.hidden and pin.place.map == state.map
            and (state.art or 0) ~= 0 and width > 0 and height > 0 then
            n = n + 1
            local tile = tiles[n]
            if not tile then
                tile = CreateFrame("Frame", nil, canvas)
                tile:SetAllPoints(canvas)
                tile:EnableMouse(false)
                tiles[n] = tile
            end
            tile:SetFrameLevel(level)
            -- a reused tile's open tooltip describes its previous pin
            if tile.pin ~= pin then hideTooltip(tile) end
            tile.pin = pin
            tile.hover = RS.Marks.Draw(tile, {cells = cells}, width, height, ICON_SIZE, pin.color)
            tile:Show()
        end
    end
    for i = n + 1, #tiles do
        hideTooltip(tiles[i])
        tiles[i]:Hide()
    end
    -- hover is only polled while there is a tile to hover
    monitor:SetShown(n > 0)
end

-- the tiles take no mouse input, so hover is checked against the canvas focus
local function updateHover()
    local x, y = GetCursorPosition()
    local focused = WorldMapFrame:IsCanvasMouseFocus()
    if not hover.dirty and x == hover.x and y == hover.y and focused == hover.focused then return end
    hover.dirty, hover.x, hover.y, hover.focused = false, x, y, focused
    for i = #tiles, 1, -1 do
        local tile = tiles[i]
        local hovering = focused and tile:IsShown() and RS.Marks.Hovered(tile.hover)
        if hovering then
            if not GameTooltip:IsOwned(tile) then RS.Marks.Tooltip(tile, tile.pin.source, RS.Pins.Label(tile.pin)) end
            focused = false
        else
            hideTooltip(tile)
        end
    end
end

local elapsed = 0
monitor:Hide()
monitor:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed >= 0.1 then
        elapsed = 0
        updateHover()
    end
end)

-- the map calls RefreshAllData on map or art change and on show
function provider:RefreshAllData() drawTiles() end
function provider:OnCanvasSizeChanged() drawTiles() end
-- zoom and pan move the tiles under a still cursor
function provider:OnCanvasScaleChanged() hover.dirty = true end
function provider:OnCanvasPanChanged() hover.dirty = true end
function provider:OnHide()
    for _, tile in ipairs(tiles) do hideTooltip(tile) end
    hover.dirty = true
end
WorldMapFrame:AddDataProvider(provider)

local function refresh()
    placeIcons()
    last.dirty = true
    drawTiles()
end

events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" and pending then placeIcons() end
    -- a closed map redraws on show (RefreshAllData), which still sees the combat change
    if WorldMapFrame:IsShown() then drawTiles(event == "PLAYER_REGEN_DISABLED") end
end)
RS.Pins.Subscribe(refresh)
