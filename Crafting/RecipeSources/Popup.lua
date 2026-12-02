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

local function truncated(label) return label:IsShown() and label:IsTruncated() end

local function onEnter(row)
    local details = row.data and row.data.tooltip
    if not details and not truncated(row.name) and not truncated(row.detail) then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(row.name:GetText(), 1, 1, 1)
    if row.detail:IsShown() then GameTooltip:AddLine(row.detail:GetText(), 1, 1, 1) end
    for _, line in ipairs(details or {}) do GameTooltip:AddLine(line, 1, 1, 1, true) end
    GameTooltip:Show()
end

local function onLeave(row)
    if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
end

local function mapShown(data)
    local source, place = RS.MapPane.Shown()
    return source == data.source and place == data.place
end

local function showButtonTooltip(button)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText(button.tooltip)
    GameTooltip:Show()
end

local function setState(button, active, tooltip)
    button.Active:SetShown(active)
    button.tooltip = tooltip
    if GameTooltip:IsOwned(button) then showButtonTooltip(button) end
end

local function refresh(row)
    local data = row.data
    if not (data and data.place) then return end
    local shown = mapShown(data)
    setState(row.mapButton, shown, shown and wt.L.RECIPE_SOURCE_HIDE_MAP or wt.L.RECIPE_SOURCE_SHOW_MAP)
    local pin = RS.Pins.Find(frame.current.recipe.spell, data.place)
    setState(row.pinButton, pin ~= nil, pin and wt.L.RECIPE_SOURCE_UNPIN or wt.L.RECIPE_SOURCE_PIN)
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
    result:SetScript("OnClick", function() onButtonClick(row.data) end)
    result:SetScript("OnEnter", showButtonTooltip)
    result:SetScript("OnLeave", onLeave)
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

local function togglePin(data)
    RS.Pins.Toggle(frame.current.recipe.spell, data.source, data.place)
end

local function prepare(row, node, font)
    if not row.name then
        row.toggle = row:CreateTexture(nil, "ARTWORK")
        row.toggle:SetSize(14, 14)
        row.toggle:SetPoint("RIGHT", -4, 0)
        row.name, row.detail = text(row, font), text(row, fonts.text)
        row.separator = RS.Style.Rule(row, "ARTWORK")
        row.separator:SetColorTexture(unpack(colors.rule))
        row.separator:SetPoint("TOPLEFT", 4, 0)
        row.separator:SetPoint("TOPRIGHT", -4, 0)
        row:SetScript("OnClick", onClick)
        row:SetScript("OnEnter", onEnter)
        row:SetScript("OnLeave", onLeave)
        row:SetScript("OnHide", onLeave)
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
        row.name:SetPoint("TOPLEFT", 4, -5)
        row.name:SetPoint("RIGHT", row.edge, "LEFT", -4, 0)
        row.detail:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
        row.detail:SetPoint("RIGHT", row.edge, "LEFT", -4, 0)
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
    local recipeHover = CreateFrame("Frame", nil, frame)
    recipeHover:SetPoint("TOPLEFT", frame.icon)
    recipeHover:SetPoint("BOTTOMLEFT", frame.icon)
    recipeHover:SetPoint("RIGHT", frame.recipeName)
    recipeHover:SetScript("OnEnter", function(self)
        local row = frame.current
        if not row or not row.recipe then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(row.recipe.spell)
        GameTooltip:Show()
    end)
    recipeHover:SetScript("OnLeave", onLeave)
    recipeHover:SetScript("OnHide", onLeave)
    recipeHover:SetMouseClickEnabled(false) -- clicks fall through, so the popup still drags from here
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
    view:SetElementResetter(onLeave)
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
