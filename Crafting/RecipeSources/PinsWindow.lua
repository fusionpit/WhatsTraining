local _, wt = ...
local RS = wt.RecipeSources

local viewport, button, window, loader
local INSET, CHROME, ROW_HEIGHT, WIDTH, MAX_ROWS = 8, 34, 48, 270, 5
local ROW_EDGE, SWATCH_SIZE, COLUMN_GAP, LINE_GAP = 2, 11, 6, 2
local dragX, dragY, dragged, moving, reopen

local settings = RS.Pins.Settings

local function createButton(parent, label, width, onClick)
    local control = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    control:SetSize(width, 22)
    control:SetText(label)
    control:SetScript("OnClick", onClick)
    return control
end

local function zoneName(place)
    local name = place.area and C_Map.GetAreaInfo(place.area)
    if name and name ~= "" then return name end
    local info = C_Map.GetMapInfo(place.map)
    return info and info.name ~= "" and info.name or nil
end

local function buttonRange()
    return math.max(0, viewport:GetWidth() - button:GetWidth() - INSET * 2),
        math.max(0, viewport:GetHeight() - button:GetHeight() - INSET * 2)
end

local function positionButton(x, y)
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", viewport, "TOPLEFT", INSET + x, -INSET - y)
end

local function restoreButton()
    local width, height = buttonRange()
    local saved = settings()
    -- default to the lower right to leave room for other addons' map buttons
    positionButton(width * (saved.buttonX or 1), height * (saved.buttonY or 1))
end

local function dragButton()
    local x, y = RS.Marks.CursorIn(viewport)
    local width, height = buttonRange()
    x = math.max(0, math.min(width, x - dragX))
    y = math.max(0, math.min(height, y - dragY))
    positionButton(x, y)
    local saved = settings()
    if width > 0 then saved.buttonX = x / width end
    if height > 0 then saved.buttonY = y / height end
end

local function positionWindow()
    local saved = settings()
    local x, y = saved.windowLeft, saved.windowTop
    if not x or not y then
        local scale = viewport:GetEffectiveScale() / UIParent:GetEffectiveScale()
        x = button:GetLeft() * scale - UIParent:GetLeft()
        if (saved.buttonY or 1) > 0.5 then -- open above a button in the lower half
            y = button:GetTop() * scale + 4 + window:GetHeight() - UIParent:GetTop()
        else
            y = button:GetBottom() * scale - 4 - UIParent:GetTop()
        end
    end
    window:ClearAllPoints()
    window:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y)
end

local function stopWindow()
    if not moving then return end
    moving = false
    window:StopMovingOrSizing()
    local x, y = window:GetLeft(), window:GetTop()
    if x and y then
        local saved = settings()
        saved.windowLeft, saved.windowTop = x - UIParent:GetLeft(), y - UIParent:GetTop()
    end
end

local function buildRow(row)
    local fonts = RS.Style.fonts
    row.swatch = row:CreateTexture(nil, "ARTWORK")
    row.swatch:SetSize(SWATCH_SIZE, SWATCH_SIZE)
    row.swatch:SetPoint("LEFT", ROW_EDGE, 0)
    local unpin = createButton(row, wt.L.RECIPE_SOURCE_UNPIN, 56, function()
        local pin = row.pin
        RS.Pins.Toggle(pin.spell, pin.source, pin.place)
    end)
    unpin:SetPoint("RIGHT", -ROW_EDGE, 0)
    row.zone = row:CreateFontString(nil, "OVERLAY", fonts.small)
    row.zone:SetPoint("LEFT", row.swatch, "RIGHT", COLUMN_GAP, 0)
    row.zone:SetPoint("RIGHT", unpin, "LEFT", -COLUMN_GAP, 0)
    local muted = RS.Style.colors.muted
    row.zone:SetTextColor(muted[1], muted[2], muted[3])
    row.source = row:CreateFontString(nil, "OVERLAY", fonts.small)
    row.source:SetPoint("BOTTOMLEFT", row.zone, "TOPLEFT", 0, LINE_GAP)
    row.source:SetPoint("BOTTOMRIGHT", row.zone, "TOPRIGHT", 0, LINE_GAP)
    row.recipe = row:CreateFontString(nil, "OVERLAY", fonts.text)
    row.recipe:SetPoint("TOPLEFT", row.zone, "BOTTOMLEFT", 0, -LINE_GAP)
    row.recipe:SetPoint("TOPRIGHT", row.zone, "BOTTOMRIGHT", 0, -LINE_GAP)
    for _, label in ipairs({row.source, row.zone, row.recipe}) do
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        label:SetMaxLines(1)
    end
    row:EnableMouse(true)
    row:SetScript("OnEnter", function()
        if row.source:IsTruncated() or row.zone:IsTruncated() or row.recipe:IsTruncated() then
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
            GameTooltip:SetText(row.source:GetText())
            local muted, text = RS.Style.colors.muted, RS.Style.colors.text
            local zone = row.zone:GetText()
            if zone and zone ~= "" then GameTooltip:AddLine(zone, muted[1], muted[2], muted[3]) end
            GameTooltip:AddLine(row.recipe:GetText(), text[1], text[2], text[3])
            GameTooltip:Show()
        end
    end)
    local function hideTooltip()
        if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
    end
    row:SetScript("OnLeave", hideTooltip)
    row:SetScript("OnHide", hideTooltip)
end

local function initRow(row, pin)
    if not row.swatch then buildRow(row) end
    row.pin = pin
    row.swatch:SetColorTexture(pin.color[1], pin.color[2], pin.color[3])
    row.source:SetText(pin.source.name or wt.L.RECIPE_SOURCE_UNKNOWN)
    row.zone:SetText(zoneName(pin.place) or "")
    row.recipe:SetText(RS.Pins.Label(pin))
end

local function refreshWindow(pins)
    window:SetSize(WIDTH, CHROME + math.min(#pins, MAX_ROWS) * ROW_HEIGHT)
    window.scroll:SetDataProvider(CreateDataProvider(pins), ScrollBoxConstants.RetainScrollPosition)
end

local function refresh()
    if not button then return end
    local pins = RS.Pins.Enabled() and RS.Pins.All() or {}
    button:SetShown(#pins > 0)
    if #pins == 0 then
        window:Hide()
        reopen = false
        return
    end
    button:SetText(string.format(wt.L.RECIPE_SOURCE_PINS_BUTTON, #pins))
    restoreButton()
    refreshWindow(pins)
end

local function create()
    local fonts = RS.Style.fonts
    viewport = WorldMapFrame.ScrollContainer
    button = createButton(viewport, "", 82, function()
        if dragged then return end
        if window:IsShown() then
            window:Hide()
        else
            refresh()
            positionWindow()
            window:Show()
        end
    end)
    button:SetFrameStrata("FULLSCREEN_DIALOG")
    button:RegisterForDrag("LeftButton")
    button:HookScript("OnMouseDown", function() dragged = false end)
    button:SetScript("OnDragStart", function()
        dragged = true
        local x, y = RS.Marks.CursorIn(viewport)
        dragX = x - (button:GetLeft() - viewport:GetLeft() - INSET)
        dragY = y - (viewport:GetTop() - button:GetTop() - INSET)
        button:SetScript("OnUpdate", dragButton)
    end)
    button:SetScript("OnDragStop", function()
        dragButton()
        button:SetScript("OnUpdate", nil)
    end)
    button:SetScript("OnHide", function() button:SetScript("OnUpdate", nil) end)

    window = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    window:SetFrameStrata("FULLSCREEN_DIALOG")
    window:SetFrameLevel(button:GetFrameLevel() + 1)
    RS.Style.ApplyPanelBackdrop(window)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:SetScript("OnHide", stopWindow)
    window:Hide()

    local header = CreateFrame("Frame", nil, window)
    header:SetPoint("TOPLEFT", 8, -3)
    header:SetPoint("TOPRIGHT", -31, -3)
    header:SetHeight(25)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function()
        moving = true
        window:StartMoving()
    end)
    header:SetScript("OnDragStop", stopWindow)
    local title = header:CreateFontString(nil, "OVERLAY", fonts.title)
    title:SetPoint("LEFT", 2, 0)
    title:SetText(wt.L.RECIPE_SOURCE_PINS_TITLE)
    local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)

    local scroll = CreateFrame("Frame", nil, window, "WowScrollBoxList")
    scroll:SetPoint("TOPLEFT", 8, -30)
    scroll:SetPoint("BOTTOMRIGHT", -30, 4)
    window.scroll = scroll
    local scrollbar = CreateFrame("EventFrame", nil, window, "MinimalScrollBar")
    scrollbar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 6, 0)
    scrollbar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 6, 0)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(ROW_HEIGHT)
    view:SetElementInitializer("Frame", initRow)
    ScrollUtil.InitScrollBoxListWithScrollBar(scroll, scrollbar, view)
    ScrollUtil.AddManagedScrollBarVisibilityBehavior(scroll, scrollbar)

    viewport:HookScript("OnSizeChanged", restoreButton)
    WorldMapFrame:HookScript("OnShow", function()
        refresh()
        if reopen then window:Show() end
        reopen = false
    end)
    WorldMapFrame:HookScript("OnHide", function()
        reopen = window:IsShown()
        window:Hide()
    end)
    refresh()
end

local function tryCreate()
    if button or not RS.Pins.Enabled() or InCombatLockdown() or not WorldMapFrame or not WorldMapFrame.ScrollContainer then return end
    loader:UnregisterAllEvents()
    create()
end

loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_REGEN_ENABLED")
loader:SetScript("OnEvent", tryCreate)
RS.Pins.Subscribe(function()
    tryCreate()
    refresh()
end)
