local addonName, wt = ...
local RS = wt.RecipeSources
local colors, fonts = RS.Style.colors, RS.Style.fonts
local classic = RS.Style.classic
local sectionTemplate = wt.SetCategoryHeader and "ProfessionsRecipeListCategoryTemplate"
    or "WhatsTrainingRecipeSourceSectionTemplate"

local WIDTH, HEADER, FOOTER, INDENT = 410, 94, 48, 12
local heights = {section = 28, entry = 40, line = 22}
local frame, pad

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
    local footer = pad and pad.active and INDENT or FOOTER
    frame:SetHeight(math.min(HEADER + visibleHeight() + footer, math.min(700, UIParent:GetHeight() - 140)))
end

local function canToggle(data)
    return data.children ~= nil and data.collapsed ~= nil
end

local function setToggle(row, node)
    if node:GetData().kind == "section" and wt.SetCategoryHeader then
        row:UpdateCollapsedState(node:IsCollapsed())
        return
    end
    local expandable = canToggle(node:GetData())
    row.toggle:SetShown(expandable)
    if expandable then
        row.toggle:SetTexture(node:IsCollapsed() and "Interface\\Buttons\\UI-PlusButton-Up"
            or "Interface\\Buttons\\UI-MinusButton-Up")
    end
end

local function onClick(row)
    local node = row:GetElementData()
    if not canToggle(node:GetData()) then return end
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
    if isPin then
        RS.Style.SetPinTexture(icon)
        icon:SetSize(20, 20)
        icon:SetPoint("TOPLEFT", 7, -6)
    else
        icon:SetAtlas("common-search-magnifyingglass")
        icon:SetSize(15, 15)
        icon:SetPoint("TOPLEFT", 9.5, -8.5)
    end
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
        end, frame.menuInput)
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
    -- separate source groups while keeping each group's details together
    local parent = node:GetParent()
    local parentData = parent:GetData() -- nil at the root, where a lone section's sources sit
    row.separator:SetShown((not parentData or parentData.kind == "section") and node ~= parent:GetNodes()[1])
    setToggle(row, node)
    return data
end

local function oneLine(row, node)
    prepare(row, node, fonts.text)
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
    line = oneLine,
}

local function cogMenu(_, menu)
    menu:CreateTitle(wt.L.RECIPE_SOURCE_PIN_SIZE)
    RS.Pins.GenerateSizeMenu(menu)
    menu:CreateDivider()
    menu:CreateTitle(wt.L.RECIPE_SOURCE_MINIMAP_PIN_SIZE)
    RS.Pins.GenerateMinimapSizeMenu(menu)
end

local function create()
    frame = wt.CreatePanelDialog("WhatsTrainingRecipeSources")
    frame:SetSize(WIDTH, 400)
    -- save the position before MapPane shifts the popup
    wt.MakeMovable(frame, WT_Crafting and WT_Crafting.recipeSourcePopup, function(point)
        WT_Crafting = WT_Crafting or {}
        WT_Crafting.recipeSourcePopup = point
    end, 30)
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
    frame.cog = cog
    cog:SetupMenu(cogMenu)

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
        if not (row and row.recipe) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(row.recipe.spell)
        GameTooltip:Show()
    end)
    local function endRecipeHover(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    recipeHover:SetScript("OnLeave", endRecipeHover)
    recipeHover:SetScript("OnHide", endRecipeHover)
    recipeHover:SetMouseClickEnabled(false)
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
    frame.close = close
    RS.Pins.Subscribe(refreshAll)
    if wt.isForever() then
        EventRegistry:RegisterCallback("ProfessionsFrame.Hide", frame.Hide, frame)
    elseif EventRegistry then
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

-- controller: the popup owns gamepad input while shown
local PAN_SPEED, PAN_DEADZONE = 300, 0.3

function RS.ControllerActive() return frame ~= nil and frame:IsShown() and pad ~= nil and pad.active end
-- hiding the popup also hides its map
function RS.Hide() if frame then frame:Hide() end end

local function updateLegend()
    local data = pad.node and pad.node:GetData() or {}
    local prompts, place = pad.prompts, data.place ~= nil
    local pinned = place and RS.Pins.Find(frame.current.recipe.spell, data.place)
    prompts.toggle:SetShown(canToggle(data))
    prompts.pin:SetShown(place)
    prompts.pin:SetPromptText(pinned and wt.L.RECIPE_SOURCE_UNPIN or wt.L.RECIPE_SOURCE_PIN)
    prompts.map:SetShown(place)
    prompts.map:SetPromptText(place and mapShown(data) and wt.L.RECIPE_SOURCE_HIDE_MAP or wt.L.RECIPE_SOURCE_SHOW_MAP)
    prompts.waypoint:SetShown(waypointMarks(data) ~= nil)
    pad.legend:InitializePrompts()
    pad.footer:SetSize(pad.legend:GetWidth(), pad.legend:GetHeight())
    -- the map preview has its own bar for its own controls
    local map = RS.MapPane.Frame()
    pad.mapFooter:SetShown(map ~= nil)
    if map then
        pad.mapFooter:ClearAllPoints()
        pad.mapFooter:SetPoint("TOP", map, "BOTTOM", 0, -8)
    end
end

local function selectNode(node)
    if pad.row then pad.row:UnlockHighlight() end
    pad.node, pad.row = node, nil
    pad.pointer:Hide()
    if node then
        frame.scroll:ScrollToElementData(node, ScrollBoxConstants.AlignNearest, 0, ScrollBoxConstants.NoScrollInterpolation)
        pad.row = frame.scroll:FindFrame(node)
        if pad.row then
            pad.row:LockHighlight()
            pad.pointer:ClearAllPoints()
            pad.pointer:SetPoint("CENTER", pad.row, "LEFT", -4, 0)
            pad.pointer:Show()
        end
    end
    updateLegend()
end

local function move(step)
    local size = frame.scroll:GetDataProviderSize()
    if size == 0 then return selectNode(nil) end
    local index = pad.node and frame.scroll:FindElementDataIndex(pad.node) or 0
    local node = frame.scroll:FindElementData(math.max(1, math.min(size, index + step)))
    -- the preview belongs to the row it was opened from
    if node ~= pad.node and RS.MapPane.Shown() then
        RS.MapPane.Hide()
        refreshAll()
    end
    selectNode(node)
end

local function menuOpen()
    local menu = pad.menu and wt.Forever.contextMenu()
    return menu and menu:IsShown() and menu
end

local function handleButton(button)
    local menu = menuOpen()
    if menu then menu:HandleButton(button); return end
    local data, row = pad.node and pad.node:GetData(), pad.row
    if button == "PAD2" then frame:Hide(); return
    elseif button == "PADDUP" then move(-1)
    elseif button == "PADDDOWN" then move(1)
    elseif button == "PADLTRIGGER" then RS.MapPane.Zoom(-1)
    elseif button == "PADRTRIGGER" then RS.MapPane.Zoom(1)
    elseif button == "PADFORWARD" then
        pad.menu = true
        wt.Forever.openContextMenu(frame.cog, cogMenu, frame.menuInput)
    elseif not (data and row) then return
    elseif button == "PAD1" and canToggle(data) then onClick(row)
    elseif button == "PAD3" and data.place then RS.Pins.Toggle(frame.current.recipe.spell, data.source, data.place)
    elseif button == "PAD4" and data.place then toggleMap(data)
    elseif button == "PADBACK" and waypointMarks(data) then
        pad.menu = true
        setWaypoint(data, row.pinButton)
    else return end
    -- actions can rebuild rows and change prompts
    if frame:IsShown() then selectNode(pad.node) end
end

local function createController()
    pad = {panX = 0, panY = 0}
    pad.menuInput = {forwardedInput = true, onHide = function() pad.menu = false end}
    local receiver = CreateFrame("Frame", nil, frame)
    pad.input = wt.Forever.createGamepadInput(receiver, move)
    receiver:SetScript("OnGamePadButtonDown", function(_, button) handleButton(button); return false end)
    receiver:SetScript("OnGamePadStick", function(_, stick, x, y)
        if stick == "Camera" or stick == "Right" then
            pad.panX, pad.panY = x, y
        elseif stick == "Movement" or stick == "Left" then
            pad.input:Scroll(x, y, menuOpen())
        end
        return false
    end)
    receiver:SetScript("OnUpdate", function(_, elapsed)
        if not pad.active then return end
        if not menuOpen() then pad.input:Repeat(elapsed) end
        if math.abs(pad.panX) >= PAN_DEADZONE or math.abs(pad.panY) >= PAN_DEADZONE then
            RS.MapPane.Pan(pad.panX * PAN_SPEED * elapsed, -pad.panY * PAN_SPEED * elapsed)
        end
        -- scrolling recycles rows
        if pad.node and frame.scroll:FindFrame(pad.node) ~= pad.row then selectNode(pad.node) end
    end)
    receiver:SetScript("OnHide", function()
        if pad.row then pad.row:UnlockHighlight() end
        pad.node, pad.row, pad.panX, pad.panY = nil, nil, 0, 0
        pad.input:StopRepeat()
        local menu = menuOpen()
        if menu then menu:Hide() end
        pad.input:SetCapture(false)
    end)

    pad.pointer = CreateFrame("Frame", nil, frame, "SmartNavigationPointerTemplate")
    pad.pointer.IntroAnim:Stop()
    -- the template's arrow sits at HIGH strata, below the popup
    pad.pointer.Icon:SetFrameStrata("TOOLTIP")
    pad.pointer.Icon.Cursor:SetSize(18, 30)
    pad.pointer.Icon.Cursor:ClearAllPoints()
    pad.pointer.Icon.Cursor:SetPoint("RIGHT", pad.pointer.Icon, "CENTER")
    pad.pointer:Hide()
    pad.settingsIcon = CreateFrame("Frame", nil, frame, "InputIconTextureFrameTemplate")
    pad.settingsIcon:SetSize(22, 22)
    pad.settingsIcon:SetInputKey(GAMEPAD_MENU_RIGHT)
    pad.settingsIcon:EnableMouse(false)
    pad.settingsIcon:SetPoint("RIGHT", frame.cog, "LEFT", -4, 0)
    pad.footer = CreateFrame("Frame", nil, frame)
    pad.footer:SetPoint("TOP", frame, "BOTTOM", 0, -8)
    pad.glow = RS.Style.FocusGlow(frame, "popup")
    pad.mapFooter = CreateFrame("Frame", nil, frame)
    local mapLegend = wt.Forever.createInputLegend(pad.mapFooter, {
        {"StandardTwoIcon", {GAMEPAD_TRIGGER_LEFT, GAMEPAD_TRIGGER_RIGHT}, FRAME_ACTION_ZOOM},
        {"StandardOneIcon", {GAMEPAD_STICK_RIGHT}, FRAME_ACTION_PAN},
    })
    pad.mapFooter:SetSize(mapLegend:GetWidth(), mapLegend:GetHeight())
    pad.mapFooter:Hide()
    pad.legend = wt.Forever.createInputLegend(pad.footer, {})
    local function prompt(keys, text)
        local result = pad.legend:GetOrCreatePromptFrameUsingTemplateAndInputs(
            #keys > 1 and "StandardTwoIcon" or "StandardOneIcon", keys, GAMEPAD_PROMPT_DIVIDER_SLASH)
        result:SetPromptText(text)
        result:EnablePrompt()
        return result
    end
    pad.prompts = {
        toggle = prompt({GAMEPAD_FACE_BOTTOM}, PROMPT_TOGGLE_CATEGORY),
        pin = prompt({GAMEPAD_FACE_LEFT}, wt.L.RECIPE_SOURCE_PIN),
        map = prompt({GAMEPAD_FACE_TOP}, wt.L.RECIPE_SOURCE_SHOW_MAP),
        waypoint = prompt({GAMEPAD_MENU_LEFT}, wt.L.WAYPOINT_SET),
        close = prompt({GAMEPAD_FACE_RIGHT}, FRAME_ACTION_CLOSE),
    }
    RS.Pins.Subscribe(function() if RS.ControllerActive() then updateLegend() end end)
end

local function startController()
    if not pad then createController() end
    pad.active = true
    frame.menuInput = pad.menuInput
    frame.close:Hide()
    pad.footer:Show(); pad.settingsIcon:Show(); pad.glow:Show()
    frame.scroll:SetPoint("BOTTOMRIGHT", -30, INDENT)
    resize()
    frame.recipeName:SetPoint("RIGHT", pad.settingsIcon, "LEFT", -4, 0)
    pad.pointer:SetFrameLevel(frame:GetFrameLevel() + 50)
    pad.pointer.Icon:SetFrameLevel(frame:GetFrameLevel() + 60)
    pad.input:SetCapture(true)
    local first
    for _, node in frame.scroll:EnumerateDataProvider() do
        first = first or node
        if node:GetData().place then first = node; break end
    end
    selectNode(first)
end

local function stopController()
    if not pad then return end
    pad.active = false
    frame.menuInput = nil
    frame.close:Show()
    pad.footer:Hide(); pad.mapFooter:Hide(); pad.settingsIcon:Hide(); pad.pointer:Hide(); pad.glow:Hide()
    frame.scroll:SetPoint("BOTTOMRIGHT", -30, FOOTER)
    resize()
    frame.recipeName:SetPoint("RIGHT", frame.cog, "LEFT", -4, 0)
    pad.input:SetCapture(false)
end

function RS.Show(row)
    local loaded, reason = RS.Load()
    if not loaded then
        print(string.format(wt.L.RECIPE_SOURCE_LOAD_FAILED, reason and _G["ADDON_" .. reason] or reason or UNKNOWN))
        return
    end
    if not frame then
        if wt.SetCategoryHeader then
            local addon = "Blizzard_ProfessionsTemplates"
            loaded, reason = C_AddOns.LoadAddOn(addon)
            if not loaded then
                local detail = reason and _G["ADDON_" .. reason] or reason or UNKNOWN
                print("[" .. addonName .. "] " .. string.format(ADDON_LOAD_FAILED, addon, detail))
                return
            end
        end
        create()
    end
    RS.MapPane.Hide()
    local model = RS.Model.Build(row)
    frame.current = row
    frame.Title:SetText(model.title or wt.L.SOURCES)
    frame.icon:SetTexture(row.icon)
    frame.recipeName:SetText(row.name)
    frame.profession:SetText(row.requiredSkill
        and string.format(wt.L.SECTION_COUNT, row.profession, string.format(wt.L.SKILL, row.requiredSkill))
        or row.profession)
    local provider = CreateTreeDataProvider()
    insert(provider, model.nodes, 0)
    frame.provider = provider
    frame.scroll:SetDataProvider(provider)
    local gamepad = wt.isGamepadUIEnabled()
    -- controller views sit at TOOLTIP strata
    local overlay = gamepad or wt.ControllerFrame and wt.ControllerFrame:IsShown()
    frame:SetFrameStrata(overlay and "TOOLTIP" or "DIALOG")
    if overlay then frame:SetFrameLevel(wt.FrameLevel.SOURCES) end
    frame:Show()
    if not overlay then frame:Raise() end
    resize()
    if gamepad then startController() else stopController() end
    return frame
end
