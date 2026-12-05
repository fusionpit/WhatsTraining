local _, wt = ...
local RS = wt.RecipeSources
local Marks = {}
RS.Marks = Marks

local COLUMNS, CELL_WIDTH, CELL_HEIGHT = 20, 0.05, 0.075
local FILL_ALPHA, OUTLINE_ALPHA = 0.2, 0.9

local function rgb(color) return color[1], color[2], color[3] end

local function paint(texture, color, alpha, isPin)
    local r, g, b = rgb(color)
    if isPin then
        RS.Style.SetPinTexture(texture)
        texture:SetDesaturated(true)
        texture:SetVertexColor(r, g, b, 1)
    else
        texture:SetColorTexture(r, g, b, alpha or color[4] or 1)
        texture:SetDesaturated(false)
        texture:SetVertexColor(1, 1, 1, 1)
    end
end

local function rect(parent, index, sublevel, x, y, w, h, color, alpha, isPin)
    local pool = parent.rsMarkTextures
    local texture = pool[index]
    if not texture then
        texture = parent:CreateTexture(nil, "OVERLAY")
        pool[index] = texture
    end
    texture:SetDrawLayer("OVERLAY", sublevel)
    texture:ClearAllPoints()
    texture:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    texture:SetSize(math.max(w, 0.01), math.max(h, 0.01))
    paint(texture, color, alpha, isPin)
    texture:Show()
    return texture
end

-- clip the bottom row to the map before finding its center
function Marks.CellCenter(cell)
    local top = math.floor(cell / COLUMNS) * CELL_HEIGHT
    return (cell % COLUMNS + 0.5) * CELL_WIDTH, (top + math.min(1, top + CELL_HEIGHT)) / 2
end

function Marks.WaypointDestinations(marks)
    local destinations = {}
    local points = marks.dots or marks.pins or {}
    for i = 1, #points - 1, 2 do
        destinations[#destinations + 1] = {x = points[i] / 100, y = points[i + 1] / 100}
    end
    local areaWaypoints = marks.areaWaypoints or {}
    for i = 1, #areaWaypoints - 1, 2 do
        destinations[#destinations + 1] = {x = areaWaypoints[i], y = areaWaypoints[i + 1], searchArea = true}
    end
    return destinations
end

-- cursor coordinates from the frame's top left
function Marks.CursorIn(frame)
    local x, y = GetCursorPosition()
    local scale = frame:GetEffectiveScale()
    return x / scale - frame:GetLeft(), frame:GetTop() - y / scale
end

-- x, y: a screen point (the map's controller cursor) instead of the mouse
-- returns the hovered texture
function Marks.Hovered(textures, x, y)
    for _, texture in ipairs(textures) do
        if texture:IsShown() then
            if not x then
                if texture:IsMouseOver() then return texture end
            else
                local left, bottom, width, height = texture:GetRect()
                local scale = texture:GetEffectiveScale()
                local px, py = x / scale, y / scale
                if left and px >= left and px <= left + width and py >= bottom and py <= bottom + height then
                    return texture
                end
            end
        end
    end
    return nil
end

-- returns the hoverable textures
function Marks.Draw(parent, marks, width, height, size, color)
    parent.rsMarkTextures = parent.rsMarkTextures or {}
    color = color or RS.Style.colors.pinPalette[1]
    local used, hover = 0, {}
    local function bar(x, y, w, h, sublevel, alpha)
        used = used + 1
        return rect(parent, used, sublevel, x, y, w, h, color, alpha)
    end
    -- fill each run once and outline only exposed edges
    local marked, last = {}, -1
    for _, cell in ipairs(marks.cells or {}) do marked[cell], last = true, math.max(last, cell) end
    local cw, line = CELL_WIDTH * width, math.max(1, width / 800)
    for row = 0, math.floor(last / COLUMNS) do
        local top = row * CELL_HEIGHT
        local y, h = top * height, (math.min(1, top + CELL_HEIGHT) - top) * height
        local first
        for col = 0, COLUMNS do
            local cell = row * COLUMNS + col
            if col < COLUMNS and marked[cell] then
                first = first or col
                local x, right, bottom = col * cw, col * cw + cw - line, y + h - line
                local hasLeft, hasRight = col > 0 and marked[cell - 1], col < COLUMNS - 1 and marked[cell + 1]
                local hasUp, hasDown = marked[cell - COLUMNS], marked[cell + COLUMNS]
                if not hasLeft then bar(x, y, line, h, 2, OUTLINE_ALPHA) end
                if not hasRight then bar(right, y, line, h, 2, OUTLINE_ALPHA) end
                if not hasUp then bar(x, y, cw, line, 2, OUTLINE_ALPHA) end
                if not hasDown then bar(x, bottom, cw, line, 2, OUTLINE_ALPHA) end
                -- join the inner edges at missing diagonals
                local function corner(side, vertical, diagonal, cx, cy)
                    if side and vertical and not marked[diagonal] then bar(cx, cy, line, line, 2, OUTLINE_ALPHA) end
                end
                corner(hasLeft, hasUp, cell - COLUMNS - 1, x, y)
                corner(hasRight, hasUp, cell - COLUMNS + 1, right, y)
                corner(hasLeft, hasDown, cell + COLUMNS - 1, x, bottom)
                corner(hasRight, hasDown, cell + COLUMNS + 1, right, bottom)
            elseif first then
                hover[#hover + 1] = bar(first * cw, y, (col - first) * cw, h, 1, FILL_ALPHA)
                first = nil
            end
        end
    end
    local function points(list, s)
        for i = 1, #list - 1, 2 do
            local x, y = list[i] / 100 * width, list[i + 1] / 100 * height
            used = used + 1
            hover[#hover + 1] = rect(parent, used, 3, x - s / 2, y - s / 2, s, s, color, nil, true)
        end
    end
    points(marks.pins or {}, size)
    points(marks.dots or {}, size / 2)
    local pool = parent.rsMarkTextures
    for i = used + 1, #pool do pool[i]:Hide() end
    return hover
end

function Marks.AcquireIcon(pool, index, size, isSearchArea, isDot, color)
    local icon = pool[index]
    if not icon then
        icon = CreateFrame("Frame")
        icon.edge = icon:CreateTexture(nil, "ARTWORK", nil, 1)
        icon.edge:SetAllPoints()
        icon.fill = icon:CreateTexture(nil, "ARTWORK", nil, 2)
        icon.fill:SetPoint("TOPLEFT", 1, -1)
        icon.fill:SetPoint("BOTTOMRIGHT", -1, 1)
        -- motion only, so clicks reach the map
        if icon.SetMouseClickEnabled then
            icon:SetMouseMotionEnabled(true)
            icon:SetMouseClickEnabled(false)
        end
        pool[index] = icon
    end
    color = color or RS.Style.colors.pinPalette[1]
    if isDot then size = size / 2 end
    icon:SetSize(size, size)
    paint(icon.edge, color, OUTLINE_ALPHA, not isSearchArea)
    paint(icon.fill, color, FILL_ALPHA)
    icon.fill:SetShown(isSearchArea)
    icon:Show()
    return icon
end

local RANKS = {"RECIPE_SOURCE_RANK_ELITE", "RECIPE_SOURCE_RANK_RARE_ELITE", "RECIPE_SOURCE_RANK_WORLD_BOSS",
    "RECIPE_SOURCE_RANK_RARE"}
local last

-- anchor: a region to show beside instead of the mouse cursor
function Marks.Tooltip(owner, source, recipeName, hint, anchor)
    local L, colors = wt.L, RS.Style.colors
    last = {owner, source, recipeName, hint, anchor}
    if anchor then
        GameTooltip:SetOwner(owner, "ANCHOR_NONE")
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint("BOTTOMLEFT", anchor, "TOPRIGHT", 4, 4)
    else
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR_LEFT")
    end
    GameTooltip:SetText(source.name or L.RECIPE_SOURCE_UNKNOWN)
    GameTooltip:AddLine(string.format(L.RECIPE_SOURCE_MARK_RECIPE, recipeName or ""), rgb(colors.text))
    local details = RS.Spawns.Details(source)
    if details and IsShiftKeyDown() then
        local low, high = details.minLevel, details.maxLevel
        local level = low and (high and high > low and string.format(L.RECIPE_SOURCE_LEVEL_RANGE, low, high)
            or string.format(L.LEVEL_FORMAT, low))
        local rank = RANKS[details.rank or 0] and L[RANKS[details.rank]]
        if level or rank then
            GameTooltip:AddLine(level and rank and (level .. L.RECIPE_SOURCE_DETAIL_SEPARATOR .. rank) or level or rank,
                rgb(colors.text))
        end
        for _, entry in ipairs(details.areas) do
            local name = C_Map.GetAreaInfo(entry.area) or string.format(L.RECIPE_SOURCE_AREA, entry.area)
            GameTooltip:AddLine(string.format(L.RECIPE_SOURCE_AREA_COUNT, name, entry.count), rgb(colors.text))
        end
        if details.moreAreas > 0 then
            GameTooltip:AddLine(string.format(L.RECIPE_SOURCE_MORE_AREAS, details.moreAreas), rgb(colors.muted))
        end
    elseif details then
        GameTooltip:AddLine(L.RECIPE_SOURCE_HOLD_SHIFT, rgb(colors.muted))
    end
    if hint then GameTooltip:AddLine(hint, 0, 1, 0) end
    GameTooltip:Show()
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("MODIFIER_STATE_CHANGED")
watcher:SetScript("OnEvent", function()
    if last and GameTooltip:IsOwned(last[1]) then Marks.Tooltip(unpack(last, 1, 5)) end
end)
