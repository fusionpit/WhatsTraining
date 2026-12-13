local _, wt = ...
local Forever = wt.Forever
local label, createPage = Forever.label, Forever.createPage
local views, updatePage, endsSplit = Forever.views, Forever.updatePage, Forever.endsSplit
local createCategoryBanner, updateBanner = Forever.createCategoryBanner, Forever.updateBanner

local skin = {
    tab = "spellbook-Tab-Frame-C60",
    tabActive = "spellbook-Tab-Frame-Glow-C60",
    tabGlow = "spellbook-Tab-Frame-glow-gradient-C60",
    pageLeft = "spellbook-Page-Left-C60",
    pageRight = "spellbook-Page-Right-C60",
}
local HEADER_HEIGHT = 60
local HANGING_TAB_RISE = 4
-- fallback until the native spellbook has loaded; each page adds 16px around its view.
local PAGE_WIDTH, PAGE_TOP, PAGE_BOTTOM = 696, -90, 15
local PAGE_LEFT, PAGE_RIGHT = 65, 45

local book, root, launcher, attic, content, returnTab, previewTab, active, shownTab, queued
local covers = {}

local function sizePages(nativeBook)
    local paged = nativeBook.PagedSpellsFrame
    local view = paged and paged.ViewFrames and paged.ViewFrames[1]
    if not view or view:GetWidth() <= 0 then return false end
    local mainFrame = wt.MainFrame
    local width, columns = view:GetWidth(), paged.columnsPerRow or Forever.COLS
    if wt.isGamepadUIEnabled() then
        -- Controller windows leave extra space around the native spell grid.
        local pages = nativeBook.isMinimized and 1 or 2
        width = nativeBook:GetWidth() / pages - PAGE_LEFT - PAGE_RIGHT - 16
    end
    -- account for floating point stuff or we get constant redraws
    if math.abs(mainFrame:GetWidth() - (width + 16)) < 0.01 and mainFrame.numColumns == columns then return false end
    for _, page in ipairs({mainFrame, mainFrame.weaponPage}) do
        Forever.resizePage(page, width, columns)
    end
    return true
end

local function placeToolbar(nativeBook)
    local mainFrame = wt.MainFrame
    mainFrame.displayDropdown:ClearAllPoints()
    mainFrame.displayDropdown:SetAllPoints(nativeBook.SettingsDropdown)
    mainFrame.searchBox:ClearAllPoints()
    mainFrame.searchBox:SetAllPoints(nativeBook.SearchBox)
end

local function makeTab(name, parent)
    local button = CreateFrame("Button", name, parent)
    button:SetSize(44, 32)
    -- shrink the icon to mimic the native mask
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(34, 33)
    button.icon:SetPoint("BOTTOM", -1, 0)
    button.icon:SetTexture(wt.SpellbookIcon.texture())
    wt.SpellbookIcon.onChanged(function(icon)
        if button ~= returnTab then button.icon:SetTexture(icon) end
    end)
    local function frameArt(atlas, y)
        local texture = button:CreateTexture(nil, "ARTWORK", nil, 1)
        texture:SetAtlas(atlas, true)
        texture:SetPoint("BOTTOM", 0, y)
        return texture
    end
    button.normal = frameArt(skin.tab, 1)
    button.active = frameArt(skin.tabActive, 1)
    button.glow = frameArt(skin.tabGlow, 0)
    return button
end

local function selectTab(button, selected)
    button.normal:SetShown(not selected)
    button.active:SetShown(selected)
    button.glow:SetShown(selected)
end

local function invertTab(button, inverted)
    if button.inverted == inverted then return end
    button.inverted = inverted
    local scale = inverted and 0.8 or 1
    button:SetSize(44 * scale, 32 * scale)
    local edge = inverted and "TOP" or "BOTTOM"
    button.icon:SetSize(34 * scale, 33 * scale)
    button.icon:ClearAllPoints()
    button.icon:SetPoint(edge, -scale, 0)
    for _, art in ipairs({{button.normal, skin.tab, 1}, {button.active, skin.tabActive, 1},
        {button.glow, skin.tabGlow, 0}}) do
        local texture, atlas, offset = unpack(art)
        texture:SetAtlas(atlas, true, nil, true)
        local width, height = texture:GetSize()
        texture:SetSize(width * scale, height * scale)
        if inverted then AnchorUtil.SetMirroredTexCoordAlongVerticalAxis(texture, texture:GetTexCoord()) end
        texture:ClearAllPoints()
        texture:SetPoint(edge, 0, (inverted and -offset or offset) * scale)
    end
end

local function hasSection(half, key)
    if not half then return false end
    for _, item in ipairs(half) do
        local group = item.group
        if (group and Forever.collapseKey(group.category, group.level) == key)
            or (item.isHeader and Forever.collapseKey(item) == key) then return true end
    end
    return false
end

local jumping -- a fold's page jump renders once, in the outer refresh
local function refresh(mainFrame, foldKey)
    updateBanner(mainFrame)
    local expanded, weaponPage = mainFrame.expanded, mainFrame.weaponPage
    local dual = expanded and not mainFrame.sideBySide
    mainFrame.title:SetText(expanded and wt.L.LEDGER_CLASS_SPELLS or wt.L.TITLE)
    weaponPage.title:SetText(dual and wt.L.LEDGER_MORE_SPELLS or wt.L.WEAPON_SKILLS_HEADER)
    mainFrame.titleBackplate:SetWidth(math.min(mainFrame.header:GetWidth() + 85,
        math.max(416, mainFrame.title:GetStringWidth() * 2.5)))
    weaponPage.titleBackplate:SetWidth(math.min(weaponPage.header:GetWidth() + 85,
        math.max(416, weaponPage.title:GetStringWidth() * 2.5)))
    weaponPage:SetShown(expanded)
    weaponPage.footer:SetShown(not dual)
    mainFrame.pagingControls:SetShown(dual)
    mainFrame.continues:SetShown(false)
    weaponPage.continues:SetShown(false)
    local spells, weapons = views[WT_SpellDisplay], views[WT_WeaponGrouping]
    local leftView = not expanded and wt.showingWeaponSkills and weapons or spells
    mainFrame.total:GetParent():SetShown(leftView == spells)
    local rows, base = wt.availablePriceRows()
    local price = wt.priceIn(wt.priceKey(rows), rows, base)
    mainFrame.total:SetText(string.format(wt.L.LEDGER_AVAILABLE_TOTAL, C_CurrencyInfo.GetCoinTextureString(price)))
    if not dual then
        updatePage(mainFrame, leftView, leftView.Items())
        if expanded then updatePage(weaponPage, weapons, weapons.Items()) end
        return
    end
    local halves = spells.Paginate(mainFrame:GetHeight() + spells.top - (spells.reserve or 0)
        - (wt.ControllerFrame and 45 or 30), mainFrame.numColumns)
    local controls = mainFrame.pagingControls
    local twoPages = WT_ScrollTwoPages ~= false
    controls:SetMaxPages(twoPages and math.ceil(#halves / 2) or math.max(1, #halves - 1))
    local page = controls:GetCurrentPage()
    local offset = twoPages and page * 2 - 1 or page
    -- A folded continuation can move back to the page where its section starts.
    if type(foldKey) == "string" and not hasSection(halves[offset], foldKey)
        and not hasSection(halves[offset + 1], foldKey) then
        for index, half in ipairs(halves) do
            if hasSection(half, foldKey) then
                jumping = true
                controls:SetCurrentPage(twoPages and math.ceil(index / 2) or index)
                jumping = false
                page = controls:GetCurrentPage()
                offset = twoPages and page * 2 - 1 or page
                break
            end
        end
    end
    local left, right = halves[offset] or {}, halves[offset + 1] or {}
    updatePage(mainFrame, spells, left, true)
    updatePage(weaponPage, spells, right, true)
    weaponPage.empty:Hide()
    mainFrame.continues:SetShown(endsSplit(left))
    weaponPage.continues:SetShown(endsSplit(right))
end

local function wheel(_, delta)
    local mainFrame = wt.MainFrame
    if mainFrame.expanded and not mainFrame.sideBySide then
        local controls = mainFrame.pagingControls
        if WT_ScrollTwoPages ~= false then return controls:OnMouseWheel(delta) end
        if controls:SetCurrentPage(controls:GetCurrentPage() + (delta > 0 and -1 or 1)) then
            PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
        end
        return
    end
    local x = GetCursorPosition() / root:GetEffectiveScale()
    local page = mainFrame.expanded and x > root:GetCenter() and mainFrame.weaponPage or mainFrame
    local scroll = page.scrollFrame
    local handler = scroll:GetScript("OnMouseWheel")
    if handler then handler(scroll, delta) end
end

--  mouse-eating rect
local function cover()
    local frame = CreateFrame("Frame", nil, root)
    frame:SetFrameLevel(root:GetFrameLevel())
    frame:SetClipsChildren(true)
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", wheel)
    frame.backing = frame:CreateTexture(nil, "BACKGROUND")
    frame.backing:SetAllPoints()
    frame.art = CreateFrame("Frame", nil, frame)
    frame.art:SetAllPoints(frame)
    frame.art:SetClipsChildren(true)
    frame.art:SetFrameLevel(frame:GetFrameLevel() + 1)
    local function page(atlas, from, to)
        local texture = frame.art:CreateTexture(nil, "BACKGROUND")
        texture:SetAtlas(atlas)
        texture:SetPoint("TOPLEFT", root, from)
        texture:SetPoint("BOTTOMRIGHT", root, to)
        return texture
    end
    frame.whole = page(skin.pageRight, "TOPLEFT", "BOTTOMRIGHT")
    frame.left = page(skin.pageLeft, "TOPLEFT", "BOTTOM")
    frame.right = page(skin.pageRight, "TOP", "BOTTOMRIGHT")
    covers[#covers + 1] = frame
    return frame
end

function wt.ApplyTheme()
    wt.Theme = wt.ResolveTheme()
    for _, frame in ipairs(covers) do
        wt.PaintBackground(frame, PlayerSpellsFrame)
    end
end

local function sync()
    local tabs = book.CategoryTabSystem
    local gamepad = wt.isGamepadUIEnabled()
    if gamepad or tabs.selectedTabID ~= shownTab or book.SearchBox:HasFocus()
        or book.SearchPreviewContainer:IsShown() then
        active = false
    end
    if gamepad or not book:IsVisible() then
        root:Hide()
        launcher:Hide()
        return
    end

    local scale = book:GetEffectiveScale() / PlayerSpellsFrame:GetEffectiveScale()
    local strata, level = PlayerSpellsFrame:GetFrameStrata(), PlayerSpellsFrame.NineSlice:GetFrameLevel() - 10
    for _, frame in ipairs({root, launcher}) do
        frame:SetScale(scale)
        frame:SetFrameStrata(strata)
        frame:SetFrameLevel(level)
    end
    launcher:SetFrameLevel(level + 5)
    returnTab:SetFrameLevel(level + 5)
    local mainFrame = wt.MainFrame
    mainFrame:SetFrameLevel(level + 2)

    -- the launcher needs 8 + 44px before the native search box
    local searchLeft, tabsRight = book.SearchBox:GetLeft(), tabs:GetRight()
    local bookmark = searchLeft and tabsRight and searchLeft - tabsRight < 52 or false
    if launcher.bookmark ~= bookmark then
        launcher.bookmark = bookmark
        launcher:ClearAllPoints()
        if bookmark then
            launcher:SetPoint("TOPLEFT", tabs, "BOTTOMRIGHT", 8, HANGING_TAB_RISE)
        else
            launcher:SetPoint("LEFT", tabs, "RIGHT", 8, 0)
        end
        invertTab(launcher, bookmark)
        attic:SetPoint("LEFT", bookmark and tabs or launcher, "RIGHT")
    end

    selectTab(launcher, active)
    launcher:Show()
    if not active then return root:Hide() end

    local expanded = not book.isMinimized
    local resized = sizePages(book)
    local relayout = mainFrame.expanded ~= expanded or resized
    if relayout then
        if expanded then mainFrame.sideBySide = wt.showingWeaponSkills or WT_SideBySide end
        mainFrame.expanded = expanded
        mainFrame.scrollFrame:SetVerticalScroll(0)
        mainFrame.weaponPage.scrollFrame:SetVerticalScroll(0)
    end
    local opening = not root:IsShown() or not mainFrame:IsShown()

    wt.ApplyTheme()
    for _, frame in ipairs(covers) do
        frame.whole:SetShown(book.isMinimized)
        frame.left:SetShown(not book.isMinimized)
        frame.right:SetShown(not book.isMinimized)
    end
    -- pool rebuilds can replace the selected button
    local native = tabs.selectedTabID and tabs:GetTabButton(tabs.selectedTabID)
    returnTab:SetShown(native ~= nil)
    if native then
        returnTab:ClearAllPoints()
        returnTab:SetPoint("CENTER", native)
        returnTab.icon:SetTexture(native.Icon:GetTexture())
    end
    mainFrame:Show()
    root:Show()
    if not root:IsShown() then return end -- SpellbookOverlayShown callback closed it
    placeToolbar(book)
    if relayout or opening then wt.RefreshUI() end
end

-- defer to make UpdateSize order not matter
local function deferredSync()
    queued = false
    sync()
end

local function request()
    if queued then return end
    queued = true
    RunNextFrame(deferredSync)
end

local function createLedger(mainFrame)
    createPage(mainFrame, 20)
    mainFrame.total = label(mainFrame, "", "SystemFont_Med3", 0, 0)
    local totalHover = CreateFrame("Button", nil, mainFrame)
    local highlight = totalHover:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(wt.Theme.highlight[1], wt.Theme.highlight[2], wt.Theme.highlight[3], 0.25)
    totalHover:SetHighlightTexture(highlight, "BLEND")
    mainFrame.total:SetParent(totalHover)
    totalHover:SetAllPoints(mainFrame.total)
    totalHover:SetHitRectInsets(0, -12, 0, 0)
    totalHover:EnableMouse(true)
    local function showBreakdown()
        local spells, header = wt.availableSpells()
        if not header then return end
        local tooltip = wt.PrepareTooltip(totalHover)
        wt.addPricingBlock(tooltip, header, spells)
        tooltip:Show()
    end
    totalHover:SetScript("OnEnter", showBreakdown)
    totalHover:SetScript("OnLeave", wt.HideTooltip)
    totalHover:SetScript("OnHide", wt.HideTooltip)
    totalHover:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then Forever.openContextMenu(totalHover, wt.priceMenuGenerator) end
    end)
    local arrow = Forever.createDropdown(totalHover)
    mainFrame.priceDropdown = arrow
    arrow:SetSize(16, 16)
    arrow:SetNormalTexture("Interface\\Buttons\\Arrow-Down-Up")
    arrow:SetPushedTexture("Interface\\Buttons\\Arrow-Down-Down")
    arrow:SetHighlightTexture("Interface\\Buttons\\Arrow-Down-Up", "ADD")
    for _, texture in ipairs({arrow:GetNormalTexture(), arrow:GetPushedTexture(), arrow:GetHighlightTexture()}) do
        texture:ClearAllPoints()
        texture:SetAllPoints(arrow)
    end
    arrow:GetHighlightTexture():SetAlpha(0.4)
    -- the 16px glyph occupies its top half
    arrow:SetPoint("TOPRIGHT", mainFrame.header.Border, "TOPRIGHT", 0, 15)
    mainFrame.total:ClearAllPoints()
    mainFrame.total:SetPoint("RIGHT", arrow, "LEFT", -2, 4)
    arrow:SetupMenu(wt.priceMenuGenerator)
    arrow:HookScript("OnEnter", showBreakdown)
    arrow:HookScript("OnLeave", function() wt.HideTooltip(totalHover) end)
    totalHover:RegisterEvent("UPDATE_FACTION")
    totalHover:RegisterEvent("PLAYER_PVP_RANK_CHANGED")
    totalHover:SetScript("OnEvent", wt.RefreshUI)
    mainFrame.Refresh = refresh

    local weaponPage = CreateFrame("Frame", "$parentWeaponPage", mainFrame)
    mainFrame.weaponPage = weaponPage
    weaponPage:SetPoint("TOPRIGHT", root, "TOPRIGHT", -PAGE_RIGHT, PAGE_TOP)
    weaponPage:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -PAGE_RIGHT, PAGE_BOTTOM)
    weaponPage:SetWidth(PAGE_WIDTH)
    createPage(weaponPage, 11)
    weaponPage.footer:SetWidth(weaponPage:GetWidth() - 28)
    weaponPage:Hide()
    mainFrame.continues:SetText(wt.L.CONTINUES_RIGHT)
    weaponPage.continues:SetText(wt.L.CONTINUES_NEXT)
    mainFrame.sideBySide = WT_SideBySide

    local controls = CreateFrame("Frame", nil, weaponPage, "PagingControlsHorizontalTemplate")
    mainFrame.pagingControls = controls
    controls:ClearAllPoints()
    controls:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -75, 40)
    controls.PageText:SetFontObject("SystemFont_Med3")
    controls.PageText:SetTextColor(unpack(wt.Theme.body))
    controls.spacing = 8
    weaponPage.continues:ClearAllPoints()
    weaponPage.continues:SetPoint("RIGHT", controls, "LEFT", -12, 0)
    controls.prevPageSound, controls.nextPageSound = SOUNDKIT.IG_ABILITY_PAGE_TURN, SOUNDKIT.IG_ABILITY_PAGE_TURN
    function controls:GetPageDelta() return WT_ScrollTwoPages ~= false and 1 or 2 end
    function weaponPage:OnPageChanged() if not jumping then mainFrame:Refresh() end end

    local function selectView(weapons)
        if mainFrame.expanded then
            if mainFrame.sideBySide ~= weapons then
                mainFrame.sideBySide = weapons
                mainFrame:Refresh()
            end
        elseif wt.showingWeaponSkills ~= weapons then
            mainFrame.scrollFrame:SetVerticalScroll(0)
            wt:ToggleWeaponSkills()
        end
    end
    mainFrame.categoryBanner = createCategoryBanner(mainFrame, selectView)

    local dropdown = Forever.createDropdown(mainFrame)
    mainFrame.displayDropdown = dropdown
    dropdown:ClearAllPoints()
    dropdown:SetPoint("TOPRIGHT", root, "TOPRIGHT", -30, -27)
    local function isStyle(style) return WT_SpellDisplay == style end
    local function isGrouping(mode) return WT_WeaponGrouping == mode end
    local function showsKnown() return WT_ShowKnownWeaponSkills end
    local function hidesWeaponSwitcher() return WT_HideWeaponSkillSwitcher end
    local function toggleWeaponSwitcher()
        wt.SetHideWeaponSkillSwitcher(not WT_HideWeaponSkillSwitcher)
    end
    local function toggleKnown()
        wt.SetShowKnownWeaponSkills(not WT_ShowKnownWeaponSkills)
    end
    local function isSideBySide() return WT_SideBySide end
    local function toggleSideBySide()
        wt.SetSideBySide(not WT_SideBySide)
    end
    local function scrollsTwoPages() return WT_ScrollTwoPages ~= false end
    local function toggleScrollTwoPages()
        wt.SetScrollTwoPages(not scrollsTwoPages())
    end
    local function isProvider(id)
        local active = wt.activeWaypointProvider()
        return active ~= nil and active.id == id
    end
    local function generateSettings(_, rootDescription)
        rootDescription:CreateTitle(wt.L.LEDGER_OPT_CLASS_HEADER)
        rootDescription:CreateRadio(wt.L.DISPLAY_LEVELS, isStyle, wt.SetSpellDisplay, "levels")
        rootDescription:CreateRadio(wt.L.GROUP_LIST, isStyle, wt.SetSpellDisplay, "ledger")
        rootDescription:CreateCheckbox(wt.L.SHOW_KNOWN_ABILITIES, wt.ShowKnownAbilities, function()
            wt.SetShowKnownAbilities(not wt.ShowKnownAbilities())
        end)
        rootDescription:CreateDivider()
        rootDescription:CreateTitle(wt.L.GROUPING_OPTIONS_TITLE)
        rootDescription:CreateRadio(wt.L.GROUP_BY_ZONE, isGrouping, wt.SetWeaponGrouping, "zone")
        rootDescription:CreateRadio(wt.L.GROUP_BY_WEAPON_SKILL, isGrouping, wt.SetWeaponGrouping, "weaponskill")
        rootDescription:CreateRadio(wt.L.GROUP_LIST, isGrouping, wt.SetWeaponGrouping, "list")
        rootDescription:CreateCheckbox(wt.L.LEDGER_SHOW_KNOWN, showsKnown, toggleKnown)
        rootDescription:CreateCheckbox(wt.L.HIDE_WEAPON_SKILL_SWITCHER, hidesWeaponSwitcher, toggleWeaponSwitcher)
        rootDescription:CreateDivider()
        rootDescription:CreateTitle(wt.L.EXPANDED_SPELLBOOK_SETTINGS_HEADER)
        rootDescription:CreateCheckbox(wt.L.LEDGER_SIDE_BY_SIDE, isSideBySide, toggleSideBySide)
        rootDescription:CreateCheckbox(wt.L.SCROLL_TWO_PAGES, scrollsTwoPages, toggleScrollTwoPages)
        local providers = wt.waypointProviders()
        if #providers > 1 then
            rootDescription:CreateDivider()
            rootDescription:CreateTitle(wt.L.WAYPOINT_PROVIDER_TITLE)
            for _, provider in ipairs(providers) do
                rootDescription:CreateRadio(provider.name, isProvider, wt.setWaypointProvider, provider.id)
            end
        end
        rootDescription:CreateDivider()
        rootDescription:CreateTitle(wt.L.ADDON_ICON_TITLE)
        rootDescription:CreateIconRow(wt.SpellbookIcon)
    end
    mainFrame.generateSettings = generateSettings
    dropdown:SetupMenu(generateSettings)

    local search = CreateFrame("EditBox", "$parentSearchBox", mainFrame, "SearchBoxTemplate")
    mainFrame.searchBox = search
    search:SetSize(300, 30)
    search:SetPoint("RIGHT", dropdown, "LEFT", -5, 4)
    search:SetText(wt.filter)
    search:HookScript("OnHide", function(self) self:ClearFocus() end)
    search:HookScript("OnTextChanged", function(self)
        local filter = strlower(self:GetText())
        mainFrame.scrollFrame:SetVerticalScroll(0)
        weaponPage.scrollFrame:SetVerticalScroll(0)
        controls:SetCurrentPage(1)
        if filter == wt.filter then return end
        wt.filter = filter
        wt:ApplyFilter()
    end)
end

local function watchOverlay()
    root:HookScript("OnShow", wt.onSpellbookOverlayShown)
    root:HookScript("OnHide", wt.onSpellbookOverlayHidden)
end

local function attachForeverSpellBook()
    if wt.isGamepadUIEnabled() then return end
    EventUtil.ContinueOnAddOnLoaded("Blizzard_PlayerSpells", function()
        if wt.isGamepadUIEnabled() then return end
        book = PlayerSpellsFrame.SpellBookFrame
        root:SetParent(PlayerSpellsFrame)
        launcher:SetParent(PlayerSpellsFrame)
        root:SetAllPoints(book)
        wt.ApplyTheme()
        createLedger(wt.MainFrame)
        watchOverlay()
        -- use events: hooksecurefunc misbehaves with taintLog enabled
        for _, event in ipairs({"SpellBookFrame.Show", "SpellBookFrame.Hide", "SpellBookFrame.DisplayedSpellsChanged"}) do
            EventRegistry:RegisterCallback("PlayerSpellsFrame." .. event, request, root)
        end
        EventRegistry:RegisterCallback("SpellSearchBox.FocusedGained", request, root)
        EventRegistry:RegisterCallback("SpellSearchPreview.FocusedGained", request, root)
        book:HookScript("OnSizeChanged", request)
        -- minimize hides and re-shows the panel synchronously
        book:HookScript("OnShow", function()
            sync()
            request()
        end)
        book:HookScript("OnHide", sync)
        launcher:RegisterEvent("UI_SCALE_CHANGED")
        launcher:RegisterEvent("DISPLAY_SIZE_CHANGED")
        launcher:SetScript("OnEvent", request)
    end)
end

local borderPieces = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner",
    "TopEdge", "BottomEdge", "LeftEdge", "RightEdge" }

local function copyControllerBorder(left, bottom)
    local border = PlayerSpellsFrame.NineSlice
    if not border then return end
    for _, frame in ipairs(covers) do
        if not frame.trim then
            frame.trim = CreateFrame("Frame", nil, frame)
            frame.trim:SetAllPoints(frame)
            frame.trim:SetFrameLevel(frame.art:GetFrameLevel())
            frame.trim.pieces = {}
            for _, name in ipairs(borderPieces) do
                frame.trim.pieces[name] = frame.trim:CreateTexture(nil, "OVERLAY")
            end
        end
        -- Border padding must not shrink opaque masks
        for _, name in ipairs(borderPieces) do
            local native, texture = border[name], frame.trim.pieces[name]
            local x, y, width, height
            if native and native:IsShown() then x, y, width, height = native:GetRect() end
            texture:SetShown(x ~= nil and y ~= nil and width ~= nil and height ~= nil)
            if x and y and width and height then
                wt.CopyHeaderTexture(texture, native)
                texture:ClearAllPoints()
                texture:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", x - left, y - bottom)
                texture:SetSize(width, height)
            end
        end
    end
end

local function controllerTabPosition(nativeBook)
    local tabs = nativeBook.CategoryTabSystem
    local right = tabs and tabs:GetRight()
    local _, y
    if tabs then _, y = tabs:GetCenter() end
    if not right or not y then return end
    local hint = nativeBook.NextCategoryIcon
    local hintRight = hint and hint:IsShown() and hint:GetRight()
    if hintRight then right = math.max(right, hintRight) end
    local searchLeft = nativeBook.SearchBox:GetLeft()
    -- Hang below the toolbar when there is no room beside the search box
    local inverted = searchLeft and right + 52 > searchLeft - 38 or false
    if inverted then y = tabs:GetBottom() + HANGING_TAB_RISE end
    return right + 8, y, inverted
end

local function updateControllerPreview(nativeBook, canEnter)
    if root:IsShown() or not nativeBook then return previewTab:Hide() end
    local x, y, inverted = controllerTabPosition(nativeBook)
    if not x or not y then return previewTab:Hide() end
    previewTab:SetScale(nativeBook:GetEffectiveScale() / UIParent:GetEffectiveScale())
    previewTab:ClearAllPoints()
    previewTab:SetPoint(inverted and "TOPLEFT" or "LEFT", UIParent, "BOTTOMLEFT", x, y)
    invertTab(previewTab, inverted)
    previewTab.rbIcon:SetShown(canEnter == true)
    previewTab:Show()
end

local function placeControllerBook(nativeBook)
    local left, bottom = nativeBook:GetLeft(), nativeBook:GetBottom()
    local width, height = nativeBook:GetWidth(), nativeBook:GetHeight()
    if not left or not bottom or width <= 360 or height <= 140 then return false end
    local launcherX, launcherY, inverted = controllerTabPosition(nativeBook)
    if not launcherX or not launcherY then return false end
    root:ClearAllPoints()
    root:SetScale(nativeBook:GetEffectiveScale() / UIParent:GetEffectiveScale())
    root:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
    root:SetSize(width, height)
    local tabs = nativeBook.CategoryTabSystem
    local nativeTab = tabs and tabs.selectedTabID and tabs:GetTabButton(tabs.selectedTabID)
    local tabX, tabY
    if nativeTab then tabX, tabY = nativeTab:GetCenter() end
    returnTab:ClearAllPoints()
    if tabX and tabY then
        returnTab:SetPoint("CENTER", root, "BOTTOMLEFT", tabX - left, tabY - bottom)
        returnTab.icon:SetTexture(nativeTab.Icon:GetTexture())
    else
        returnTab:SetPoint("TOPLEFT", root, "TOPLEFT", 70, -26)
        returnTab.icon:SetTexture(wt.SpellbookIcon.texture())
    end
    launcher:ClearAllPoints()
    launcher:SetPoint(inverted and "TOPLEFT" or "LEFT", root, "BOTTOMLEFT", launcherX - left, launcherY - bottom)
    invertTab(launcher, inverted)
    local hint, rbIcon = nativeBook.NextCategoryIcon, root.controllerRBIcon
    local hintX, hintY, hintWidth, hintHeight
    if hint and hint:IsShown() then hintX, hintY, hintWidth, hintHeight = hint:GetRect() end
    rbIcon:SetShown(hintX ~= nil and hintY ~= nil and hintWidth ~= nil and hintHeight ~= nil)
    if hintX and hintY and hintWidth and hintHeight then
        rbIcon:ClearAllPoints()
        rbIcon:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", hintX - left, hintY - bottom)
        rbIcon:SetSize(hintWidth, hintHeight)
    end
    attic:SetPoint("LEFT", root, "BOTTOMLEFT", tabs:GetRight() - left + 3, 0)
    local title = PlayerSpellsFrame.TitleContainer
    local titleBottom = title and title:GetBottom()
    local top = titleBottom and math.min(-8, titleBottom - bottom - height - 1) or -8
    attic:SetPoint("TOP", root, "TOP", 0, top)
    local mainFrame = wt.MainFrame
    placeToolbar(nativeBook)
    local expanded = not nativeBook.isMinimized
    local resized = sizePages(nativeBook)
    local relayout = mainFrame.expanded ~= expanded or mainFrame.controllerHeight ~= height or resized
    if mainFrame.expanded ~= expanded then mainFrame.sideBySide = wt.showingWeaponSkills or WT_SideBySide end
    mainFrame.expanded, mainFrame.controllerHeight = expanded, height
    for _, frame in ipairs(covers) do
        frame.whole:SetShown(not expanded)
        frame.left:SetShown(expanded)
        frame.right:SetShown(expanded)
    end
    copyControllerBorder(left, bottom)
    if relayout and root:IsShown() then mainFrame:Refresh() end
    return true
end

function wt.CreateFrame()
    if wt.MainFrame then return end
    local controller = wt.isGamepadUIEnabled()
    root = CreateFrame("Frame", "WhatsTrainingOverlay", UIParent)
    root:Hide()
    content = cover()
    content:SetPoint("TOPLEFT", root, "TOPLEFT", 0, -HEADER_HEIGHT)
    content:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT")

    launcher = makeTab("WhatsTrainingLauncher", UIParent)
    launcher:Hide()
    launcher:SetScript("OnClick", function()
        active = not active
        if active then
            shownTab = book.CategoryTabSystem.selectedTabID
            PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN)
        end
        sync()
    end)
    launcher:SetScript("OnEnter", function(self)
        local tooltip = wt.PrepareTooltip(self)
        tooltip:SetText(wt.L.TAB_TEXT)
        tooltip:Show()
    end)
    launcher:SetScript("OnLeave", wt.HideTooltip)
    launcher:SetScript("OnHide", wt.HideTooltip)

    -- cover the toolbar, having sync set the left edge
    attic = cover()
    attic:SetPoint("TOP", root, "TOP")
    attic:SetPoint("BOTTOM", content, "TOP")
    attic:SetPoint("RIGHT", root, "RIGHT")

    -- cover the native selected tab's glow
    returnTab = makeTab(nil, root)
    root.returnTab = returnTab
    selectTab(returnTab, false)
    cover():SetAllPoints(returnTab)
    function wt.isSpellbookOverlayShown()
        return root:IsVisible()
    end
    function wt.closeSpellbookOverlay()
        if controller then
            root:Hide()
        elseif active then
            active = false
            sync()
        end
    end
    returnTab:SetScript("OnClick", wt.closeSpellbookOverlay)

    local mainFrame = CreateFrame("Frame", "WhatsTrainingFrame", root)
    wt.MainFrame = mainFrame
    mainFrame:Hide()
    mainFrame:SetPoint("TOPLEFT", root, "TOPLEFT", PAGE_LEFT, PAGE_TOP)
    mainFrame:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", PAGE_LEFT, PAGE_BOTTOM)
    mainFrame:SetWidth(PAGE_WIDTH)
    root:SetScript("OnSizeChanged", wt.ApplyTheme)

    if controller then
        wt.ApplyTheme()
        root:SetFrameStrata("TOOLTIP")
        root:SetFrameLevel(wt.FrameLevel.OVERLAY)
        mainFrame:SetFrameLevel(root:GetFrameLevel() + 2)
        EventUtil.ContinueOnAddOnLoaded("Blizzard_PlayerSpells", function()
            createLedger(mainFrame)
            local tabLevel = root:GetFrameLevel() + 5
            launcher:SetParent(root)
            launcher:SetFrameLevel(tabLevel)
            selectTab(launcher, true)
            launcher:Show()
            returnTab:SetFrameLevel(tabLevel)
            launcher:SetScript("OnClick", wt.closeSpellbookOverlay)
            local rbIcon = CreateFrame("Frame", nil, root, "InputIconTextureFrameTemplate")
            root.controllerRBIcon = rbIcon
            rbIcon.useDropShadow = true
            rbIcon:SetInputKey(GAMEPAD_SHOULDER_RIGHT)
            rbIcon:SetPressable()
            rbIcon:EnableMouse(false)
            rbIcon:SetFrameLevel(tabLevel)
            previewTab = makeTab("WhatsTrainingControllerPreview", UIParent)
            root.previewTab = previewTab
            previewTab:Hide()
            previewTab:EnableMouse(true)
            previewTab:SetFrameStrata("HIGH")
            previewTab:SetFrameLevel(tabLevel)
            selectTab(previewTab, false)
            local cornerRB = CreateFrame("Frame", nil, previewTab, "InputIconTextureFrameTemplate")
            previewTab.rbIcon = cornerRB
            cornerRB.useDropShadow = true
            cornerRB:SetInputKey(GAMEPAD_SHOULDER_RIGHT)
            cornerRB:SetPressable()
            cornerRB:SetSize(22, 22)
            cornerRB:SetPoint("TOPRIGHT", previewTab.icon, "TOPRIGHT", 7, 7)
            cornerRB:EnableMouse(false)
            cornerRB:Hide()
            mainFrame:Show()
            wt.EnableControllerBook(root, mainFrame, placeControllerBook, updateControllerPreview)
            watchOverlay()
        end)
    else
        attachForeverSpellBook()
    end
end
