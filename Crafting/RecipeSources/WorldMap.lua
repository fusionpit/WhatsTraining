local _, wt = ...
local RS = wt.RecipeSources

local HBD = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
if not HBD or not WorldMapFrame then return end

local ICON_SIZE = 30 -- the waypoint pin template size
local owner, icons, used, pending = {}, {}, 0, false
local tiles, tileCount, last, hover = {}, 0, {}, {dirty = true}
local events = CreateFrame("Frame")
-- HBD-Pins already touched WorldMapFrame during load
local provider = CreateFromMixins(MapCanvasDataProviderMixin)
local monitor = CreateFrame("Frame", nil, WorldMapFrame)
local function updateMonitor() monitor:SetShown(tileCount > 0 or used > 0) end
local pinLevel = (wt.isEra() or wt.isTBC()) and "PIN_FRAME_LEVEL_AREA_POI"
    or "PIN_FRAME_LEVEL_WAYPOINT_LOCATION"

local function canRemovePin() return not InCombatLockdown() and RS.Pins.Enabled() end

local function showTooltip(icon)
    local hint = wt.L.RECIPE_SOURCE_CTRL_CLICK_REMOVE
    RS.Marks.Tooltip(icon, icon.pin.source, RS.Pins.Label(icon.pin), canRemovePin() and hint)
end
local function hideTooltip(icon) if GameTooltip:IsOwned(icon) then GameTooltip:Hide() end end

local function updateClicks(enteringCombat)
    local capture = not enteringCombat and canRemovePin() and IsControlKeyDown() or false
    for i = 1, used do
        local icon = icons[i]
        icon:SetMouseClickEnabled(capture)
        if enteringCombat then hideTooltip(icon) end
    end
end

local function onMouseUp(icon, button, upInside)
    if button ~= "LeftButton" or not upInside or not icon:IsMouseClickEnabled()
        or not canRemovePin() or not IsControlKeyDown() then return end
    local pin = icon.pin
    if RS.Pins.Find(pin.spell, pin.place) ~= pin then return end
    hideTooltip(icon)
    RS.Pins.Toggle(pin.spell, pin.source, pin.place)
end

local function placeIcons()
    if InCombatLockdown() then
        -- hide icons until HBD can reparent them after combat
        for i = 1, used do icons[i]:SetAlpha(0) end
        pending = true
        return
    end
    pending = false
    HBD:RemoveAllWorldMapIcons(owner)
    local n = 0
    local size = ICON_SIZE * RS.Pins.Scale()
    -- the map's controller cursor enters HBD pins, and closing the map then exits them in its own OnHide, 
    -- which taints the rest of it and blocks SmartNavigation. drawTiles marks them instead
    for _, pin in ipairs(RS.Pins.Enabled() and not wt.isGamepadUIEnabled() and RS.Pins.All() or {}) do
        local marks = RS.Spawns.Marks(pin.source, pin.place)
        for kind, list in pairs({pins = marks.pins or {}, dots = marks.dots or {}}) do
            for i = 1, #list - 1, 2 do
                local icon = RS.Marks.AcquireIcon(icons, n + 1, size, false, kind == "dots", pin.color)
                icon:SetAlpha(1)
                icon.pin = pin
                icon:SetScript("OnEnter", showTooltip)
                icon:SetScript("OnLeave", hideTooltip)
                icon:SetScript("OnHide", hideTooltip)
                icon:SetScript("OnMouseUp", onMouseUp)
                icon:SetPassThroughButtons("RightButton")
                local ok, added = pcall(HBD.AddWorldMapIconMap, HBD, owner, icon, pin.place.map,
                    list[i] / 100, list[i + 1] / 100, nil, pinLevel)
                if ok and added then n = n + 1 else icon:Hide() end
            end
        end
    end
    for i = n + 1, #icons do icons[i]:Hide() end
    used = n
    updateClicks()
    updateMonitor()
end

-- PLAYER_REGEN_DISABLED fires before InCombatLockdown() turns true
local function drawTiles(enteringCombat)
    local world = WorldMapFrame
    local canvas = world:GetCanvas()
    local width, height = canvas:GetSize()
    local state = {
        hidden = enteringCombat or InCombatLockdown() or not RS.Pins.Enabled(),
        map = world:GetMapID(), art = world.mapArtID, width = width, height = height,
        -- controller marks keep their screen size, so zooming redraws them
        gamepad = wt.isGamepadUIEnabled(),
    }
    state.scale = state.gamepad and world:GetCanvasScale() or 1
    local changed = last.dirty
    for key, value in pairs(state) do changed = changed or last[key] ~= value end
    -- one map change can trigger both size and refresh callbacks
    if not changed then return end
    last = state
    hover.dirty = true
    local level = world:GetPinFrameLevelsManager():GetValidFrameLevel("PIN_FRAME_LEVEL_MAP_HIGHLIGHT")
    local pins = RS.Pins.All()
    local n = 0
    for _, pin in ipairs(pins) do
        local marks = RS.Spawns.Marks(pin.source, pin.place)
        local drawn = state.gamepad and marks or {cells = marks.cells}
        if (#(drawn.cells or {}) > 0 or #(drawn.pins or {}) > 0 or #(drawn.dots or {}) > 0) and not state.hidden and pin.place.map == state.map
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
            -- a reused tile can still own the previous pin's tooltip
            if tile.pin ~= pin then hideTooltip(tile) end
            tile.pin = pin
            local size = ICON_SIZE * RS.Pins.Scale() / state.scale
            tile.hover = RS.Marks.Draw(tile, drawn, width, height, size, pin.color)
            tile:Show()
        end
    end
    for i = n + 1, #tiles do
        hideTooltip(tiles[i])
        tiles[i]:Hide()
    end
    tileCount = n
    updateMonitor()
end

-- the map's controller cursor, in screen pixels, while the canvas has controller focus read only
local function controllerCursor()
    local cursor = _G.SoftCursor
    if not (cursor and cursor:IsShown() and WorldMapFrame.IsCanvasGamepadFocus
        and WorldMapFrame:IsCanvasGamepadFocus()) then return end
    local x, y = cursor:GetCenter()
    if not x then return end
    local scale = cursor:GetEffectiveScale()
    return x * scale, y * scale
end

-- check canvas focus for hover while tiles ignore mouse input
local function updateHover()
    local padX, padY = controllerCursor()
    local x, y = padX, padY
    if not x then x, y = GetCursorPosition() end
    local focused = padX ~= nil or WorldMapFrame:IsCanvasMouseFocus()
    if not hover.dirty and x == hover.x and y == hover.y and focused == hover.focused then return end
    hover.dirty, hover.x, hover.y, hover.focused = false, x, y, focused
    for i = #tiles, 1, -1 do
        local tile = tiles[i]
        local hovering = focused and tile:IsShown() and RS.Marks.Hovered(tile.hover, padX, padY)
        if hovering then
            if not GameTooltip:IsOwned(tile) then
                -- the controller tooltip sits beside the hovered cell
                RS.Marks.Tooltip(tile, tile.pin.source, RS.Pins.Label(tile.pin), nil, padX and hovering)
            end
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

function provider:RefreshAllData() drawTiles() end
function provider:OnCanvasSizeChanged() drawTiles() end
-- zoom and pan move the tiles under a still cursor
function provider:OnCanvasScaleChanged()
    hover.dirty = true
    if last.gamepad then drawTiles() end
end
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
events:RegisterEvent("MODIFIER_STATE_CHANGED")
events:SetScript("OnEvent", function(_, event, key)
    if event == "MODIFIER_STATE_CHANGED" then
        if (key == "LCTRL" or key == "RCTRL") and not InCombatLockdown() then updateClicks() end
        return
    end
    local enteringCombat = event == "PLAYER_REGEN_DISABLED"
    if not enteringCombat and pending then placeIcons() else updateClicks(enteringCombat) end
    -- RefreshAllData redraws when the map opens again
    if WorldMapFrame:IsShown() then drawTiles(enteringCombat) end
end)
RS.Pins.Subscribe(refresh)
