local _, wt = ...
local RS = wt.RecipeSources

local viewport, button, window, loader
local rows = {}
local INSET, CHROME, ROW_HEIGHT, WIDTH, MAX_ROWS = 8, 34, 34, 270, 5
local dragX, dragY, dragged, moving, reopen

local settings = RS.Pins.Settings

local function createButton(parent, label, width, onClick)
    local control = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    control:SetSize(width, 22)
    control:SetText(label)
    control:SetScript("OnClick", onClick)
    return control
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
    positionButton(saved.buttonX and width * saved.buttonX or math.max(0, width - 46), height * (saved.buttonY or 0))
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
        y = (button:GetTop() - button:GetHeight()) * scale - 4 - UIParent:GetTop()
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

local function createRow(index)
    local fonts = RS.Style.fonts
    local row = CreateFrame("Frame", nil, window.content)
    row:SetPoint("TOPLEFT", 0, -ROW_HEIGHT * (index - 1))
    row:SetPoint("TOPRIGHT", 0, -ROW_HEIGHT * (index - 1))
    row:SetHeight(ROW_HEIGHT)
    row.swatch = row:CreateTexture(nil, "ARTWORK")
    row.swatch:SetSize(11, 11)
    row.swatch:SetPoint("LEFT", 2, 0)
    local unpin = createButton(row, wt.L.RECIPE_SOURCE_UNPIN, 56, function()
        local pin = row.pin
        RS.Pins.Toggle(pin.spell, pin.source, pin.place)
    end)
    unpin:SetPoint("RIGHT", -2, 0)
    row.source = row:CreateFontString(nil, "OVERLAY", fonts.small)
    row.source:SetPoint("TOPLEFT", 20, -3)
    row.source:SetPoint("TOPRIGHT", -62, -3)
    row.recipe = row:CreateFontString(nil, "OVERLAY", fonts.text)
    row.recipe:SetPoint("TOPLEFT", row.source, "BOTTOMLEFT", 0, -2)
    row.recipe:SetPoint("TOPRIGHT", row.source, "BOTTOMRIGHT", 0, -2)
    for _, label in ipairs({row.source, row.recipe}) do
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        label:SetMaxLines(1)
    end
    row:EnableMouse(true)
    row:SetScript("OnEnter", function()
        if row.source:IsTruncated() or row.recipe:IsTruncated() then
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
            GameTooltip:SetText(row.source:GetText())
            local text = RS.Style.colors.text
            GameTooltip:AddLine(row.recipe:GetText(), text[1], text[2], text[3])
            GameTooltip:Show()
        end
    end)
    local function hideTooltip()
        if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
    end
    row:SetScript("OnLeave", hideTooltip)
    row:SetScript("OnHide", hideTooltip)
    rows[index] = row
    return row
end

local function refreshWindow(pins)
    window.empty:SetShown(#pins == 0)
    for index, pin in ipairs(pins) do
        local row = rows[index] or createRow(index)
        row.pin = pin
        row.swatch:SetColorTexture(pin.color[1], pin.color[2], pin.color[3])
        row.source:SetText(pin.source.name or wt.L.RECIPE_SOURCE_UNKNOWN)
        row.recipe:SetText(RS.Pins.Label(pin))
        row:Show()
    end
    for index = #pins + 1, #rows do
        rows[index].pin = nil
        rows[index]:Hide()
    end
    local listHeight = math.min(math.max(#pins, 1), MAX_ROWS) * ROW_HEIGHT
    window:SetSize(WIDTH, CHROME + listHeight)
    window.content:SetSize(WIDTH - 38, math.max(1, #pins * ROW_HEIGHT))
    window.scroll:UpdateScrollChildRect()
    window.scroll:SetVerticalScroll(math.min(window.scroll:GetVerticalScroll(),
        math.max(0, #pins * ROW_HEIGHT - listHeight)))
end

local function refresh()
    if not button then return end
    local pins = RS.Pins.All()
    button:SetText(string.format(wt.L.RECIPE_SOURCE_PINS_BUTTON, #pins))
    restoreButton()
    refreshWindow(pins)
end

local function create()
    local colors, fonts = RS.Style.colors, RS.Style.fonts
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
    window:SetBackdrop({
        bgFile = [[Interface\Buttons\WHITE8X8]], edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]], edgeSize = 12,
        insets = {left = 2, right = 2, top = 2, bottom = 2},
    })
    window:SetBackdropColor(unpack(colors.fill))
    window:SetBackdropBorderColor(unpack(colors.titleTint))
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

    local scroll = CreateFrame("ScrollFrame", "WhatsTrainingRecipeSourcePinScroll", window,
        "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -30)
    scroll:SetPoint("BOTTOMRIGHT", -30, 4)
    scroll.scrollBarHideable = true
    window.scroll = scroll
    window.content = CreateFrame("Frame", nil, scroll)
    window.content:SetSize(1, 1)
    scroll:SetScrollChild(window.content)
    window.empty = window:CreateFontString(nil, "OVERLAY", fonts.text)
    window.empty:SetPoint("TOPLEFT", scroll, "TOPLEFT", 2, -8)
    window.empty:SetText(wt.L.RECIPE_SOURCE_PINS_EMPTY)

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
    if button or InCombatLockdown() or not WorldMapFrame or not WorldMapFrame.ScrollContainer then return end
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
