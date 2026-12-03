local _, wt = ...
local RS = wt.RecipeSources
local colors, fonts = RS.Style.colors, RS.Style.fonts
local classic = RS.Style.classic
local sectionTemplate = wt.SetCategoryHeader and "ProfessionsRecipeListCategoryTemplate"
    or "WhatsTrainingRecipeSourceSectionTemplate"

local WIDTH, HEADER, FOOTER, INDENT = 410, 94, 48, 12
local heights = {section = 28, entry = 40, line = 22, position = 18}
local frame

local function text(parent, font)
    local label = parent:CreateFontString(nil, "OVERLAY", font)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    return label
end

local function addHighlight(row)
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.1)
    row:SetHighlightTexture(highlight)
end

local function visibleHeight()
    local height = 0
    for _, node in frame.provider:Enumerate(nil, nil, true) do height = height + heights[node:GetData().kind] end
    return height
end

local function resize()
    frame:SetHeight(math.min(HEADER + visibleHeight() + FOOTER, math.min(700, UIParent:GetHeight() - 140)))
end

local function setToggle(row, node)
    if node:GetData().kind == "section" and wt.SetCategoryHeader then
        row:UpdateCollapsedState(node:IsCollapsed())
        return
    end
    local expandable = node:GetData().children ~= nil
    row.toggle:SetShown(expandable)
    if expandable then
        row.toggle:SetTexture(node:IsCollapsed() and "Interface\\Buttons\\UI-PlusButton-Up"
            or "Interface\\Buttons\\UI-MinusButton-Up")
    end
end

local function onClick(row)
    local node = row:GetElementData()
    if not node:GetData().children then return end
    node:SetCollapsed(not node:IsCollapsed())
    setToggle(row, node)
    resize()
end

local function mapShown(data)
    local source, place = RS.MapPane.Shown()
    return source == data.source and place == data.place
end

local function waypointMarks(data)
    local place = data and data.place
    if not (place and wt.canSetMapWaypoint(place.map)) then return end
    local marks = RS.Spawns.Marks(data.source, place)
    local points = marks.dots or marks.pins
    if (points and #points >= 2) or (marks.areaWaypoints and #marks.areaWaypoints >= 2) then return marks end
end

local function showButtonTooltip(button)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText(button.tooltip)
    local row = button:GetParent()
    if button == row.pinButton and waypointMarks(row.data) then
        GameTooltip:AddLine(wt.L.RECIPE_SOURCE_SHIFT_CLICK_WAYPOINT, 0, 1, 0)
    end
    GameTooltip:Show()
end

local function setButtonState(button, active, tooltip)
    button.Active:SetShown(active)
    button.tooltip = tooltip
    if GameTooltip:IsOwned(button) then showButtonTooltip(button) end
end

local function refresh(row)
    local data = row.data
    if not (data and data.place) then return end
    local shown = mapShown(data)
    setButtonState(row.mapButton, shown, shown and wt.L.RECIPE_SOURCE_HIDE_MAP or wt.L.RECIPE_SOURCE_SHOW_MAP)
    local pin = RS.Pins.Find(frame.current.recipe.spell, data.place)
    setButtonState(row.pinButton, pin ~= nil, pin and wt.L.RECIPE_SOURCE_UNPIN or wt.L.RECIPE_SOURCE_PIN)
    row.name:SetTextColor(unpack(pin and pin.color or colors[data.color or "text"]))
end

local function refreshAll() frame.scroll:ForEachFrame(refresh) end

local function texture(button, layer, sublevel, path, size, x, y, relativeTo)
    local result = button:CreateTexture(nil, layer, nil, sublevel)
    result:SetTexture(path)
    result:SetSize(size, size)
    result:SetPoint("TOPLEFT", relativeTo or button, "TOPLEFT", x, y)
    return result
end

-- use WorldMapTrackingPinButtonTemplate art without its waypoint handler
local function button(row, onButtonClick, isPin)
    local result = CreateFrame("Button", nil, row)
    result:SetSize(32, 32)
    result:SetScale(0.75)
    texture(result, "BACKGROUND", 0, "Interface\\Minimap\\UI-Minimap-Background", 25, 3, -4)
    local icon = result:CreateTexture(nil, "ARTWORK")
    if isPin then RS.Style.SetPinTexture(icon) else icon:SetAtlas("common-search-magnifyingglass") end
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 7, -6)
    local border = texture(result, "OVERLAY", 1, "Interface\\Minimap\\MiniMap-TrackingBorder", 54, 0, 0)
    if classic then
        result.Active = texture(result, "OVERLAY", 2, "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", 32, 0, 0)
    else
        result.Active = texture(result, "OVERLAY", 2, "Interface\\Minimap\\UI-Minimap-ZoomButton-Toggle", 37, -2, 1, border)
    end
    result.Active:SetBlendMode("ADD")
    result.Active:Hide()
    result:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    result:SetScript("OnClick", function(self) onButtonClick(row.data, self) end)
    result:SetScript("OnEnter", function(self)
        row:LockHighlight()
        showButtonTooltip(self)
    end)
    local function endHover(self)
        row:UnlockHighlight()
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    result:SetScript("OnLeave", endHover)
    result:SetScript("OnHide", endHover)
    return result
end

local function toggleMap(data)
    if mapShown(data) then
        RS.MapPane.Hide()
    else
        RS.MapPane.Show(frame, data.source, data.place, frame.current.name)
    end
    refreshAll()
end

local function addWaypointChoices(menu, destinations, send, first, last)
    local count = last - first + 1
    if count > 16 then
        -- keep large QuestieDB spawn lists short enough to fit
        local size = math.max(16, math.ceil(count / 16))
        for start = first, last, size do
            local finish = math.min(start + size - 1, last)
            local submenu = menu:CreateButton(string.format("%d–%d", start, finish))
            addWaypointChoices(submenu, destinations, send, start, finish)
        end
        return
    end
    for i = first, last do
        local destination = destinations[i]
        local label = string.format(wt.L.RECIPE_SOURCE_POSITION, destination.x * 100, destination.y * 100)
        if destination.searchArea then label = string.format(wt.L.RECIPE_SOURCE_WAYPOINT_AREA, label) end
        menu:CreateButton(label, send, destination)
    end
end

local function setWaypoint(data, button)
    local marks = waypointMarks(data)
    if not marks then return end
    local destinations = RS.Marks.WaypointDestinations(marks)
    local function send(destination)
        wt.setMapWaypoint(data.place.map, destination.x, destination.y, data.text)
    end
    if #destinations == 1 then
        send(destinations[1])
    else
        if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
        local openMenu = classic and MenuUtil.CreateContextMenu or wt.Forever.openContextMenu
        openMenu(button, function(_, menu)
            menu:CreateTitle(data.text)
            addWaypointChoices(menu, destinations, send, 1, #destinations)
        end)
    end
end

local function togglePin(data, button)
    if IsShiftKeyDown() then
        setWaypoint(data, button)
        return
    end
    RS.Pins.Toggle(frame.current.recipe.spell, data.source, data.place)
end

local function prepare(row, node, font)
    if not row.name then
        addHighlight(row)
        row.toggle = row:CreateTexture(nil, "ARTWORK")
        row.toggle:SetSize(14, 14)
        row.toggle:SetPoint("RIGHT", -4, 0)
        row.name, row.detail = text(row, font), text(row, fonts.text)
        row.separator = RS.Style.Rule(row, "ARTWORK")
        row.separator:SetColorTexture(unpack(colors.rule))
        row.separator:SetPoint("TOPLEFT", 4, 0)
        row.separator:SetPoint("TOPRIGHT", -4, 0)
        row:SetScript("OnClick", onClick)
        row.pinButton = button(row, togglePin, true)
        row.mapButton = button(row, toggleMap)
        row.pinButton:SetPoint("RIGHT", row.toggle, "LEFT", -4, 0)
        row.mapButton:SetPoint("RIGHT", row.pinButton, "LEFT", -2, 0)
    end
    local data = node:GetData()
    row.data = data
    row.pinButton:SetShown(data.place ~= nil)
    row.mapButton:SetShown(data.place ~= nil)
    row.edge = data.place and row.mapButton or row.toggle
    row.name:SetFontObject(font)
    row.name:SetText(data.text)
    row.name:SetTextColor(unpack(colors[data.color or "text"]))
    row.name:ClearAllPoints()
    row.detail:ClearAllPoints()
    row.detail:Hide()
    -- keep a source's zones and coordinates together
    local parent = node:GetParent()
    local parentData = parent:GetData() -- nil at the root, where a lone section's sources sit
    row.separator:SetShown((not parentData or parentData.kind == "section") and node ~= parent:GetNodes()[1])
    setToggle(row, node)
    return data
end

local function oneLine(row, node, font)
    prepare(row, node, font)
    row.name:SetPoint("LEFT", 4, 0)
    row.name:SetPoint("RIGHT", row.edge, "LEFT", -4, 0)
    refresh(row)
end

local function section(row, node)
    if wt.SetCategoryHeader then
        wt.SetCategoryHeader(row, node:GetData().text, node:IsCollapsed())
    else
        if not row.name then
            addHighlight(row)
            local band = row:CreateTexture(nil, "BACKGROUND")
            band:SetAllPoints()
            band:SetColorTexture(unpack(colors.sectionBand))
            row.toggle = row:CreateTexture(nil, "ARTWORK")
            row.toggle:SetSize(14, 14)
            row.toggle:SetPoint("RIGHT", -4, 0)
            row.name = text(row, fonts.title)
            row.name:SetPoint("LEFT", 6, 0)
            row.name:SetPoint("RIGHT", row.toggle, "LEFT", -4, 0)
            row.name:SetTextColor(unpack(colors.heading))
        end
        row.name:SetText(node:GetData().text)
        setToggle(row, node)
    end
    row:SetScript("OnClick", onClick)
end

local factories = {
    section = section,
    entry = function(row, node)
        local data = prepare(row, node, fonts.text)
        local halfGap = 2
        row.name:SetPoint("BOTTOMLEFT", row, "LEFT", 4, halfGap)
        row.name:SetPoint("BOTTOMRIGHT", row.edge, "LEFT", -4, halfGap)
        row.detail:SetPoint("TOPLEFT", row, "LEFT", 4, -halfGap)
        row.detail:SetPoint("TOPRIGHT", row.edge, "LEFT", -4, -halfGap)
        row.detail:SetText(data.detail)
        row.detail:SetTextColor(unpack(colors.text))
        row.detail:Show()
        refresh(row)
    end,
    line = function(row, node) oneLine(row, node, fonts.text) end,
    position = function(row, node) oneLine(row, node, fonts.small) end,
}

local function create()
    frame = wt.CreatePanelDialog("WhatsTrainingRecipeSources")
    frame:SetSize(WIDTH, 400)
    local saved = WT_Crafting and WT_Crafting.recipeSourcePopup
    if type(saved) == "table" and type(saved[1]) == "string" then
        frame:SetPoint(saved[1], UIParent, saved[2], tonumber(saved[3]) or 0, tonumber(saved[4]) or 0)
    else
        frame:SetPoint("CENTER", 0, 30)
    end
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    -- save the position before MapPane shifts the popup
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint()
        WT_Crafting = WT_Crafting or {}
        WT_Crafting.recipeSourcePopup = {point, relativePoint, x, y}
    end)
    RS.Style.SkinDialog(frame)
    tinsert(UISpecialFrames, frame:GetName())

    local cog
    if classic then
        local gear = "Interface\\WorldMap\\Gear_64Grey"
        cog = CreateFrame("DropdownButton", nil, frame)
        cog:SetSize(20, 20)
        cog:SetNormalTexture(gear)
        cog:SetHighlightTexture(gear, "ADD")
    else
        cog = CreateFrame("DropdownButton", nil, frame, "UIPanelIconDropdownButtonTemplate")
    end
    cog:SetPoint("TOP", _G[frame:GetName() .. "Close"], "BOTTOM", -6, -6)
    cog:SetupMenu(function(_, menu)
        menu:CreateTitle(wt.L.RECIPE_SOURCE_PIN_SIZE)
        RS.Pins.GenerateSizeMenu(menu)
        menu:CreateDivider()
        menu:CreateTitle(wt.L.RECIPE_SOURCE_MINIMAP_PIN_SIZE)
        RS.Pins.GenerateMinimapSizeMenu(menu)
    end)

    frame.icon = frame:CreateTexture(nil, "ARTWORK")
    frame.icon:SetSize(36, 36)
    frame.icon:SetPoint("TOPLEFT", 18, -36)
    frame.recipeName = text(frame, fonts.title)
    frame.recipeName:SetPoint("TOPLEFT", 66, -40)
    frame.recipeName:SetPoint("RIGHT", cog, "LEFT", -4, 0)
    frame.profession = text(frame, fonts.text)
    frame.profession:SetPoint("TOPLEFT", frame.recipeName, "BOTTOMLEFT", 0, -6)
    frame.profession:SetPoint("RIGHT", -16, 0)
    frame.profession:SetTextColor(unpack(colors.text))
    local scroll = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
    frame.scroll = scroll
    scroll:SetPoint("TOPLEFT", 16, -HEADER)
    scroll:SetPoint("BOTTOMRIGHT", -30, FOOTER)
    local scrollbar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
    scrollbar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 6, 0)
    scrollbar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 6, 0)
    local view = CreateScrollBoxListTreeListView(0, 0, 0, 0, 0, 0)
    view:SetElementIndentCalculator(function(node) return node:GetData().depth * INDENT end)
    view:SetElementExtentCalculator(function(_, node) return heights[node:GetData().kind] end)
    view:SetElementFactory(function(factory, node)
        local kind = node:GetData().kind
        factory(kind == "section" and sectionTemplate or "Button", factories[kind])
    end)
    ScrollUtil.InitScrollBoxListWithScrollBar(scroll, scrollbar, view)

    local close = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    close:SetSize(96, 22)
    close:SetText(CLOSE)
    close:SetPoint("BOTTOM", 0, 10)
    close:SetScript("OnClick", function() frame:Hide() end)
    RS.Pins.Subscribe(refreshAll)
    if not wt.isForever() and EventRegistry then
        EventRegistry:RegisterCallback("WhatsTraining.ProfessionsChanged", function()
            if not RS.Pins.Enabled() then frame:Hide() end
        end, frame)
    end
end

local function insert(parent, nodes, depth)
    for _, data in ipairs(nodes) do
        data.depth = depth
        local node = parent:Insert(data)
        if data.children then
            insert(node, data.children, depth + 1)
            if data.collapsed then node:SetCollapsed(true, false, true) end
        end
    end
end

function RS.Show(row)
    local loaded, reason = RS.Load()
    if not loaded then
        print(string.format(wt.L.RECIPE_SOURCE_LOAD_FAILED, reason and _G["ADDON_" .. reason] or reason or UNKNOWN))
        return
    end
    if not frame then create() end
    RS.MapPane.Hide()
    local model = RS.Model.Build(row)
    frame.current = row
    frame.Title:SetText(model.title or wt.L.RECIPE_SOURCES)
    frame.icon:SetTexture(row.icon)
    frame.recipeName:SetText(row.name)
    frame.profession:SetText(row.requiredSkill
        and string.format(wt.L.RECIPE_SOURCE_PROFESSION, row.profession, row.requiredSkill) or row.profession)
    local provider = CreateTreeDataProvider()
    insert(provider, model.nodes, 0)
    frame.provider = provider
    frame.scroll:SetDataProvider(provider)
    frame:SetFrameStrata(wt.ControllerFrame and wt.ControllerFrame:IsShown() and "TOOLTIP" or "DIALOG")
    frame:Show()
    frame:Raise()
    resize()
    return frame
end
