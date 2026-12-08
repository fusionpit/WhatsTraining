local _, wt = ...
local RS = wt.RecipeSources
local MapPane = {}
RS.MapPane = MapPane

local MIN_WIDTH, MAX_WIDTH, GAP, MAX_ART_HEIGHT, MARK_SIZE = 242, 460, 8, 280, 30
-- every two zoom steps double the scale
local MAX_ZOOM_STEP = 4
-- leave room for the tooltip border and title
local INSET, TOP, BOTTOM = 8, 32, 8

local pane, shown

local function getArt(map)
    if not C_Map.GetMapArtLayers or not C_Map.GetMapArtLayerTextures then return end
    local layer = (C_Map.GetMapArtLayers(map) or {})[1]
    if not layer or layer.layerWidth <= 0 or layer.layerHeight <= 0
        or layer.tileWidth <= 0 or layer.tileHeight <= 0 then return end
    local columns = math.ceil(layer.layerWidth / layer.tileWidth)
    local rows = math.ceil(layer.layerHeight / layer.tileHeight)
    local textures = C_Map.GetMapArtLayerTextures(map, 1)
    if not textures then return end
    for index = 1, columns * rows do
        if not textures[index] or textures[index] == 0 then return end
    end
    return layer, textures, columns
end

local function paddedSize(size, tileSize)
    if size == tileSize then return tileSize end
    local padded = 16
    while padded < size do padded = padded * 2 end
    return padded
end

-- crop in layer pixels before scaling the tile
local function tile(pool, index, sublevel, scale, fileID, x, y, fw, fh, left, top, right, bottom)
    local texture = pool[index] or pane.content:CreateTexture(nil, "BACKGROUND")
    pool[index] = texture
    texture:SetDrawLayer("BACKGROUND", sublevel)
    texture:ClearAllPoints()
    texture:SetPoint("TOPLEFT", pane.content, "TOPLEFT", left * scale, -top * scale)
    texture:SetSize((right - left) * scale, (bottom - top) * scale)
    texture:SetTexture(fileID, nil, nil, "TRILINEAR")
    texture:SetTexCoord((left - x) / fw, (right - x) / fw, (top - y) / fh, (bottom - y) / fh)
    texture:Show()
end

local function drawArt(map, layer, textures, columns, scale)
    local used = 0
    for index, fileID in ipairs(textures) do
        local x = ((index - 1) % columns) * layer.tileWidth
        local y = math.floor((index - 1) / columns) * layer.tileHeight
        local right = math.min(layer.layerWidth, x + layer.tileWidth)
        local bottom = math.min(layer.layerHeight, y + layer.tileHeight)
        if right > x and bottom > y then
            used = used + 1
            tile(pane.tiles, used, 0, scale, fileID, x, y, layer.tileWidth, layer.tileHeight, x, y, right, bottom)
        end
    end
    for i = used + 1, #pane.tiles do pane.tiles[i]:Hide() end

    used = 0
    local tw, th = layer.tileWidth, layer.tileHeight
    local explored = C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures
        and C_MapExplorationInfo.GetExploredMapTextures(map)
    for _, overlay in ipairs(explored or {}) do
        if not overlay.isShownByMouseOver then
            local cols = math.ceil(overlay.textureWidth / tw)
            for index = 1, cols * math.ceil(overlay.textureHeight / th) do
                local tileX, tileY = ((index - 1) % cols) * tw, math.floor((index - 1) / cols) * th
                local x, y = overlay.offsetX + tileX, overlay.offsetY + tileY
                local w = math.min(tw, overlay.textureWidth - tileX)
                local h = math.min(th, overlay.textureHeight - tileY)
                local left, right = math.max(0, x), math.min(layer.layerWidth, x + w)
                local top, bottom = math.max(0, y), math.min(layer.layerHeight, y + h)
                local fileID = overlay.fileDataIDs[index]
                if fileID and fileID ~= 0 and right > left and bottom > top then
                    used = used + 1
                    tile(pane.explored, used, overlay.isDrawOnTopLayer and 2 or 1, scale, fileID, x, y,
                        paddedSize(w, tw), paddedSize(h, th), left, top, right, bottom)
                end
            end
        end
    end
    for i = used + 1, #pane.explored do pane.explored[i]:Hide() end
end

local function pan()
    local view, content = pane.view, pane.content
    view.panX = math.max(0, math.min(view:GetWidth() * (view.zoom - 1), view.panX))
    view.panY = math.max(0, math.min(view:GetHeight() * (view.zoom - 1), view.panY))
    content:ClearAllPoints()
    content:SetPoint("TOPLEFT", view, "TOPLEFT", -view.panX / view.zoom, view.panY / view.zoom)
end

local function applyView()
    local view = pane.view
    local w, h = view:GetWidth(), view:GetHeight()
    pane.content:SetScale(view.zoom)
    view.zoomIn:SetEnabled(view.step < MAX_ZOOM_STEP)
    view.zoomOut:SetEnabled(view.step > 0)
    pan()
    pane.hover = RS.Marks.Draw(pane.marks, view.marks, w, h, MARK_SIZE * RS.Pins.Scale() / view.zoom)
end

local function zoomAt(view, delta, x, y)
    local step = math.max(0, math.min(MAX_ZOOM_STEP, view.step + delta))
    if step == view.step then return end
    local zoom = 2 ^ (step / 2)
    local ratio = zoom / view.zoom
    view.step, view.zoom = step, zoom
    view.panX, view.panY = (view.panX + x) * ratio - x, (view.panY + y) * ratio - y
    applyView()
end

local function zoomButton(view, delta)
    local button = CreateFrame("Button", nil, view)
    button:SetFrameLevel(pane.marks:GetFrameLevel() + 1)
    if RS.Style.classic then
        local file = "Interface\\Minimap\\UI-Minimap-Zoom" .. (delta > 0 and "In" or "Out") .. "Button-"
        button:SetSize(24, 24)
        button:SetNormalTexture(file .. "Up")
        button:SetPushedTexture(file .. "Down")
        button:SetDisabledTexture(file .. "Disabled")
        button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    else
        local atlas = "ui-hud-minimap-zoom-" .. (delta > 0 and "in" or "out")
        button:SetSize(17, delta > 0 and 17 or 9)
        button:SetNormalAtlas(atlas)
        button:SetPushedAtlas(atlas .. "-down")
        button:SetHighlightAtlas(atlas .. "-mouseover")
        button:SetDisabledAtlas(atlas)
        button:GetDisabledTexture():SetDesaturated(true)
    end
    button:SetScript("OnClick", function() zoomAt(view, delta, view:GetWidth() / 2, view:GetHeight() / 2) end)
    button:Hide()
    return button
end

local function create()
    local colors = RS.Style.colors
    pane = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    pane.tiles, pane.explored, pane.hover = {}, {}, {}
    RS.Style.ApplyPanelBackdrop(pane)
    pane.Title = pane:CreateFontString(nil, "OVERLAY")
    pane.Title:SetFontObject(RS.Style.fonts.title)
    pane.Title:SetPoint("TOPLEFT", INSET, -INSET)
    pane.Title:SetPoint("TOPRIGHT", -INSET, -INSET)
    pane.Title:SetHeight(16)
    local rule = RS.Style.Rule(pane, "ARTWORK")
    rule:SetPoint("TOPLEFT", INSET, -TOP + 4)
    rule:SetPoint("TOPRIGHT", -INSET, -TOP + 4)
    rule:SetColorTexture(unpack(colors.rule))

    local view = CreateFrame("Frame", nil, pane)
    view:SetPoint("TOPLEFT", INSET, -TOP)
    view:SetClipsChildren(true)
    view:EnableMouse(true)
    view:EnableMouseWheel(true)
    view.step, view.zoom, view.panX, view.panY = 0, 1, 0, 0
    pane.view = view
    pane.content = CreateFrame("Frame", nil, view)
    pane.marks = CreateFrame("Frame", nil, pane.content)
    pane.marks:SetAllPoints()
    pane.marks:SetFrameLevel(pane.content:GetFrameLevel() + 1)
    view.zoomIn = zoomButton(view, 1)
    view.zoomOut = zoomButton(view, -1)
    view.zoomOut:SetPoint("BOTTOMRIGHT", -8, 8)
    view.zoomIn:SetPoint("BOTTOM", view.zoomOut, "TOP", 0, 5)
    pane.message = pane:CreateFontString(nil, "OVERLAY")
    pane.message:SetFontObject(RS.Style.fonts.small)
    pane.message:SetPoint("TOPLEFT", INSET, -TOP)
    pane.message:SetPoint("TOPRIGHT", -INSET, -TOP)
    pane.message:SetText(wt.L.RECIPE_SOURCE_MAP_UNAVAILABLE)

    view:SetScript("OnMouseWheel", function(_, delta)
        zoomAt(view, delta, RS.Marks.CursorIn(view))
    end)
    view:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" and view.zoom > 1 then
            local x, y = RS.Marks.CursorIn(view)
            view.drag = {x, y, view.panX, view.panY}
        end
    end)
    view:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" then view.drag = nil end
    end)
    view:SetScript("OnUpdate", function()
        if view.drag then
            local x, y = RS.Marks.CursorIn(view)
            view.panX, view.panY = view.drag[3] + view.drag[1] - x, view.drag[4] + view.drag[2] - y
            pan()
        end
        local overMap = view:IsMouseOver()
        view.zoomIn:SetShown(overMap)
        view.zoomOut:SetShown(overMap)
        local hovering = shown and overMap and not view.zoomIn:IsMouseOver() and not view.zoomOut:IsMouseOver()
            and RS.Marks.Hovered(pane.hover)
        if hovering and not GameTooltip:IsOwned(view) then
            RS.Marks.Tooltip(view, shown.source, shown.recipeName)
        elseif not hovering and GameTooltip:IsOwned(view) then
            GameTooltip:Hide()
        end
    end)
end

-- shift the popup when neither side has room for the map
local function anchor(popup)
    local function spaces()
        local left, right = popup:GetLeft() or 0, popup:GetRight() or 0
        return UIParent:GetWidth() - right - GAP, left - GAP
    end
    local rightSpace, leftSpace = spaces()
    local space = math.max(rightSpace, leftSpace)
    if space < MIN_WIDTH then
        -- assumes popup and UIParent share a scale
        local shift = (MIN_WIDTH - space) * (rightSpace >= leftSpace and -1 or 1)
        local left, top = popup:GetLeft(), popup:GetTop()
        popup:ClearAllPoints()
        popup:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left + shift, top)
        rightSpace, leftSpace = spaces()
        space = math.max(rightSpace, leftSpace)
    end
    pane:ClearAllPoints()
    if rightSpace >= leftSpace then
        pane:SetPoint("TOPLEFT", popup, "TOPRIGHT", GAP, 0)
    else
        pane:SetPoint("TOPRIGHT", popup, "TOPLEFT", -GAP, 0)
    end
    return math.min(MAX_WIDTH, space)
end

function MapPane.Reposition()
    if shown and pane:IsShown() and anchor(shown.popup) ~= pane.width then
        MapPane.Show(shown.popup, shown.source, shown.place, shown.recipeName)
    end
end

function MapPane.Show(popup, source, place, recipeName)
    if not (place and place.map) then return MapPane.Hide() end
    if not pane then create() end
    if not popup.rsMapPaneHooked then
        popup.rsMapPaneHooked = true
        popup:HookScript("OnHide", function() if shown and shown.popup == popup then MapPane.Hide() end end)
        popup:HookScript("OnDragStop", MapPane.Reposition)
    end
    local changed = not shown or shown.source ~= source or shown.place ~= place
    shown = {popup = popup, source = source, place = place, recipeName = recipeName}
    pane:SetParent(popup)
    pane:SetFrameStrata(popup:GetFrameStrata())
    local active = RS.ControllerActive and RS.ControllerActive() or false
    if active and not pane.glow then pane.glow = RS.Style.FocusGlow(pane, "map") end
    if pane.glow then pane.glow:SetShown(active) end
    pane:Show()
    pane.width = anchor(popup)

    local info = C_Map.GetMapInfo(place.map)
    pane.Title:SetText(info and info.name or tostring(place.map))

    local view, width = pane.view, pane.width
    local layer, textures, columns = getArt(place.map)
    pane.message:SetShown(not layer)
    view:SetShown(layer ~= nil)
    if not layer then
        pane:SetSize(width, TOP + BOTTOM + pane.message:GetStringHeight())
        return
    end
    local scale = math.min((width - INSET * 2) / layer.layerWidth, MAX_ART_HEIGHT / layer.layerHeight)
    local w, h = layer.layerWidth * scale, layer.layerHeight * scale
    view:SetSize(w, h)
    pane.content:SetSize(w, h)
    pane:SetSize(w + INSET * 2, TOP + h + BOTTOM) -- height-capped art is narrower than the space
    if changed then view.step, view.zoom, view.panX, view.panY = 0, 1, 0, 0 end
    drawArt(place.map, layer, textures, columns, scale)
    view.marks = RS.Spawns.Marks(source, place)
    applyView()
end

function MapPane.Hide()
    shown = nil
    if pane then
        pane:Hide()
        if GameTooltip:IsOwned(pane.view) then GameTooltip:Hide() end
    end
end

-- controller zoom and pan, centered on the view
function MapPane.Zoom(delta)
    local view = shown and pane.view
    if view and view:IsShown() then zoomAt(view, delta, view:GetWidth() / 2, view:GetHeight() / 2) end
end

function MapPane.Pan(dx, dy)
    local view = shown and pane.view
    if not (view and view:IsShown()) then return end
    view.panX, view.panY = view.panX + dx, view.panY + dy
    pan()
end

function MapPane.Frame() return shown and pane end

function MapPane.Shown()
    if shown then return shown.source, shown.place end
end

RS.Pins.Subscribe(function() if shown and pane.view:IsShown() then applyView() end end)
