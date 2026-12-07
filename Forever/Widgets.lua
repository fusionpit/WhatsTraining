local _, wt = ...
local Forever = wt.Forever
local ROW_HEIGHT, COLS, CELL, GROUP_HEADER = Forever.ROW_HEIGHT, Forever.COLS, Forever.CELL, Forever.GROUP_HEADER

local WEAPON_HEADING_HEIGHT = 24
local TRAINER_ROW_HEIGHT = 20
local SKILL_HEIGHT = 42
local CONTENT_RISE = 16
local HEADER_CAP_FRACTION = 8 / 1024

local tooltip = CreateFrame("GameTooltip", "WhatsTrainingForeverTooltip", UIParent, "GameTooltipTemplate")
tooltip:HookScript("OnHide", wt.HideRankComparison)
Forever.tooltip = tooltip

local function label(parent, text, font, x, y)
    local value = parent:CreateFontString(nil, "OVERLAY", font)
    value:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    value:SetTextColor(unpack(wt.Theme.body))
    value:SetJustifyH("LEFT")
    value:SetText(text)
    return value
end

local TOGGLE_INSET, TOGGLE_WIDTH, TOGGLE_GAP = 4, 17, 1
local PLUS_SIZE = 16
Forever.COLLAPSE_LABEL_INSET = TOGGLE_INSET + TOGGLE_WIDTH + TOGGLE_GAP

function Forever.setCollapseIcon(frame, anchor, text, collapsed)
    if not frame.toggle then
        frame.toggle = frame:CreateTexture(nil, "OVERLAY")
    end
    frame.toggle:SetAtlas(collapsed and "ui-hud-minimap-zoom-in" or "ui-hud-minimap-zoom-out")
    frame.toggle:SetSize(collapsed and PLUS_SIZE or TOGGLE_WIDTH, collapsed and PLUS_SIZE or 9)
    frame.toggle:SetDesaturated(true)
    frame.toggle:SetVertexColor(text:GetTextColor())
    frame.toggle:ClearAllPoints()
    local centerX, centerY = TOGGLE_INSET + TOGGLE_WIDTH / 2, -1
    if anchor == text then centerX, centerY = centerX - Forever.COLLAPSE_LABEL_INSET, 0 end
    frame.toggle:SetPoint("CENTER", anchor, "LEFT", centerX, centerY)
    frame.toggle:Show()
end

local function hideTooltip(self)
    if tooltip:IsOwned(self) then
        tooltip:Hide()
    end
end

local function showTooltip(self)
    local row = self.spell
    if not row then return end
    if row.isHeader and not row.npc and not (row.cost and row.cost > 0) then return end
    tooltip:SetOwner(self, "ANCHOR_RIGHT")
    wt.SetTooltip(tooltip, row, wt.Theme)
end

local function categoryScripts(header)
    header:EnableMouse(true)
    header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    header:SetScript("OnEnter", showTooltip)
    header:SetScript("OnLeave", hideTooltip)
    header:SetScript("OnHide", hideTooltip)
    header:SetScript("OnClick", function(self, button)
        -- left click folds the section, except in search results, which show everything
        if button == "LeftButton" and self.collapsible and wt.filter == "" then
            PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
            Forever.toggleCollapsed(self.collapseSection, self.collapseLevel)
            wt.RefreshUI()
            return
        end
        wt.RowClick(self, self.spell, button)
    end)
end

local function createRow(page, parent)
    parent = parent or page.content
    local rankX, levelX = page.rankX, page.levelX
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(parent:GetWidth(), ROW_HEIGHT)
    row:EnableMouse(true)
    row.band = row:CreateTexture(nil, "BACKGROUND")
    row.band:SetAllPoints()
    row.band:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal-Desaturated")
    row.heading = label(row, "", "SystemFont_Med3", 8, -5)
    row.heading:ClearAllPoints()
    row.heading:SetPoint("TOPLEFT", row, "TOPLEFT", 8, 0)
    row.heading:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -8, 0)
    row.heading:SetJustifyV("MIDDLE")
    row.heading:SetShadowColor(unpack(wt.Theme.shadow))
    row.heading:SetShadowOffset(1, -1)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("TOPLEFT", 8, -2)
    row.icon:SetSize(24, 24)
    row.iconBorder = row:CreateTexture(nil, "OVERLAY")
    row.iconBorder:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    row.iconBorder:SetPoint("CENTER", row.icon, "CENTER")
    row.iconBorder:SetSize(40, 40)
    row.badge = row:CreateTexture(nil, "OVERLAY", nil, 1)
    row.badge:SetAtlas("SmallQuestBang")
    row.badge:Hide()
    row.name = label(row, "", "SystemFont_Med3", 38, -5)
    row.name:SetWidth(rankX - 46)
    row.name:SetWordWrap(false)
    row.rank = label(row, "", "SystemFont_Med3", rankX, -5)
    row.rank:SetWidth(levelX - rankX - 8)
    row.rank:SetWordWrap(false)
    row.level = label(row, "", "SystemFont_Med3", levelX, -5)
    row.level:SetWidth(parent:GetWidth() - levelX - 8)
    row.level:SetWordWrap(false)
    function row:Resize()
        self:SetWidth(parent:GetWidth())
        self.name:SetWidth(page.rankX - 46)
        self.rank:SetPoint("TOPLEFT", self, "TOPLEFT", page.rankX, -5)
        self.rank:SetWidth(page.levelX - page.rankX - 8)
        self.level:SetPoint("TOPLEFT", self, "TOPLEFT", page.levelX, -5)
        self.level:SetWidth(parent:GetWidth() - page.levelX - 8)
    end
    row.separator = CreateFrame("Frame", nil, row)
    row.separator:SetPoint("BOTTOMLEFT", 38, 0)
    row.separator:SetPoint("BOTTOMRIGHT", -8, 0)
    row.separator:SetHeight(2)

    local clear = CreateColor(unpack(wt.Theme.clear))
    local ink = CreateColor(unpack(wt.Theme.separator))
    for i = 1, 2 do
        local half = row.separator:CreateTexture(nil, "BACKGROUND")
        half:SetPoint("BOTTOMLEFT", 0, i - 1)
        half:SetPoint("BOTTOMRIGHT", 0, i - 1)
        half:SetHeight(1)
        half:SetColorTexture(unpack(wt.Theme.white))
        half:SetGradient("VERTICAL", i == 1 and clear or ink, i == 1 and ink or clear)
        half:SetSnapToPixelGrid(false)
        half:SetTexelSnappingBias(0)
    end
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(unpack(wt.Theme.highlight))
    row:SetHighlightTexture(highlight)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnEnter", showTooltip)
    row:SetScript("OnLeave", hideTooltip)
    row:SetScript("OnHide", hideTooltip)
    row:SetScript("OnClick", function(self, button)
        local target = self
        local plainLeft = button == "LeftButton" and not IsShiftKeyDown()
        if self.weaponRow and not (plainLeft and wt.canSetWaypoint(self.spell)) then
            target = self.weaponRow
        end
        wt.RowClick(target, target.spell, button)
    end)
    return row
end

-- Pages draw with fixed-shape frames, one pool per kind, so a refresh only fills them in.
local function framePool(page, create)
    local pool, used = {}, 0
    function pool:Acquire()
        used = used + 1
        local frame = self[used] or create()
        self[used] = frame
        if frame.Resize then frame:Resize() end
        frame:Show()
        return frame
    end
    function pool:ReleaseAll()
        for _, frame in ipairs(self) do
            frame.spell = nil
            frame:Hide()
        end
        used = 0
    end
    tinsert(page.pools, pool)
    return pool
end

local function roundHeaderBand(heading, inset, height)
    local capWidth = (heading:GetWidth() - inset) * HEADER_CAP_FRACTION
    heading.band:ClearAllPoints()
    heading.band:SetPoint("TOPLEFT", heading, "TOPLEFT", inset + capWidth, 0)
    heading.band:SetPoint("TOPRIGHT")
    heading.band:SetHeight(height)
    heading.band:SetTexCoord(HEADER_CAP_FRACTION, 1, 0, 1)
    heading.bandCap = heading:CreateTexture(nil, "BACKGROUND")
    heading.bandCap:SetPoint("TOPLEFT", inset, 0)
    heading.bandCap:SetSize(capWidth, height)
    heading.bandCap:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal-Desaturated")
    heading.bandCap:SetTexCoord(0, HEADER_CAP_FRACTION, 0, 1)
    local mask = heading:CreateMaskTexture()
    mask:SetAllPoints(heading.bandCap)
    mask:SetTexture("Interface\\AddOns\\WhatsTraining\\Forever\\header-mask", "CLAMPTOBLACKADDITIVE",
        "CLAMPTOBLACKADDITIVE")
    heading.bandCap:AddMaskTexture(mask)
    local resizeRow = heading.Resize
    function heading:Resize()
        resizeRow(self)
        local width = (self:GetWidth() - inset) * HEADER_CAP_FRACTION
        self.band:SetPoint("TOPLEFT", self, "TOPLEFT", inset + width, 0)
        self.bandCap:SetWidth(width)
    end
end

local function createHeading(page)
    local heading = createRow(page)
    roundHeaderBand(heading, 0, ROW_HEIGHT)
    for _, region in ipairs({heading.icon, heading.iconBorder, heading.name, heading.rank, heading.level,
        heading.separator}) do region:Hide() end
    heading:GetHighlightTexture():SetAlpha(0)
    categoryScripts(heading)
    return heading
end

local function createSpellRow(page)
    local row = createRow(page)
    row.band:Hide()
    row.heading:Hide()
    row.badge:SetSize(20, 20)
    row.badge:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 9, -4)
    return row
end

local function createListRow(page)
    local row = createSpellRow(page)
    row.rank:Hide()
    row:SetHeight(32)
    row.icon:SetPoint("TOPLEFT", 8, -4)
    row.name:SetPoint("TOPLEFT", 38, -8)
    row.name:SetWidth(page.cityX - 46)
    row.cityIcons = {}
    local resizeRow = row.Resize
    function row:Resize()
        resizeRow(self)
        self.name:SetWidth(page.cityX - 46)
    end
    return row
end

local function createTrainer(page, underSkill)
    local row = createRow(page)
    for _, region in ipairs({row.band, row.icon, row.iconBorder, row.name, row.rank, row.level,
        row.separator}) do region:Hide() end
    row:SetHeight(TRAINER_ROW_HEIGHT)
    row.heading:SetTextColor(unpack(wt.Theme.body))
    row.heading:SetShadowOffset(0, 0)
    if underSkill then
        -- leave the skill's icon column to the skill
        row:SetHitRectInsets(52, 0, 0, 0)
        local highlight = row:GetHighlightTexture()
        highlight:ClearAllPoints()
        highlight:SetPoint("TOPLEFT", row, "TOPLEFT", 52, 0)
        highlight:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
        row.heading:SetPoint("TOPLEFT", 68, 0)
    end
    return row
end

local function createTile(page)
    local tile = createRow(page)
    tile.largeCursor = true
    for _, region in ipairs({tile.band, tile.heading, tile.level, tile.separator}) do region:Hide() end
    local width = (page.content:GetWidth() - 24) / 2
    tile:SetSize(width, SKILL_HEIGHT)
    tile.icon:SetPoint("TOPLEFT", 8, -3)
    tile.icon:SetSize(32, 32)
    tile.iconBorder:SetSize(52, 52)
    tile.name:SetPoint("TOPLEFT", 48, -3)
    tile.name:SetWidth(width - 56)
    tile.rank:SetPoint("TOPLEFT", 48, -21)
    tile.rank:SetWidth(width - 56)
    function tile:Resize()
        local width = (page.content:GetWidth() - 24) / 2
        self:SetWidth(width)
        self.name:SetWidth(width - 56)
        self.rank:SetWidth(width - 56)
    end
    return tile
end

local function createBlock(page)
    local block = createRow(page)
    block.largeCursor = true
    block.navigationHeight = WEAPON_HEADING_HEIGHT
    local width = page.content:GetWidth()
    block.heading:Hide()
    block.level:Hide()
    block.icon:SetPoint("TOPLEFT", 8, 0)
    block.icon:SetSize(40, 40)
    block.iconBorder:SetSize(64, 64)
    block.name:SetPoint("TOPLEFT", 56, -5)
    block.name:SetWidth(width - 200)
    block.name:SetTextColor(unpack(wt.Theme.strong))
    block.rank:ClearAllPoints()
    block.rank:SetPoint("TOPRIGHT", -8, -5)
    block.rank:SetWidth(128)
    block.rank:SetJustifyH("RIGHT")
    block.separator:Hide()
    function block:Resize()
        self:SetWidth(page.content:GetWidth())
        self.name:SetWidth(self:GetWidth() - 200)
    end
    roundHeaderBand(block, 52, WEAPON_HEADING_HEIGHT)
    local color, clear = wt.Theme.block, wt.Theme.clear
    local capColor = CreateColor(color[1], color[2], color[3], color[4] + (clear[4] - color[4]) * HEADER_CAP_FRACTION)
    block.bandCap:SetGradient("HORIZONTAL", CreateColor(unpack(color)), capColor)
    block.band:SetGradient("HORIZONTAL", capColor, CreateColor(unpack(clear)))
    return block
end

local function createGroupHeader(parent)
    local header = CreateFrame("Button", nil, parent)
    header:SetHeight(GROUP_HEADER)
    header.rule = header:CreateTexture(nil, "BACKGROUND")
    header.rule:SetColorTexture(unpack(wt.Theme.rule))
    header.rule:SetPoint("TOPLEFT", 8, 0)
    header.rule:SetPoint("TOPRIGHT", -8, 0)
    header.rule:SetHeight(1)
    header.title = label(header, "", "SystemFont_Large", 8, -12)
    header.count = label(header, "", "SystemFont_Med3", 0, 0)
    header.count:ClearAllPoints()
    header.count:SetPoint("BOTTOMLEFT", header.title, "BOTTOMRIGHT", 0, 0)
    categoryScripts(header)
    return header
end

local function createCell(page)
    local cell = createRow(page, page.levels)
    cell.largeCursor = true
    for _, region in ipairs({cell.band, cell.heading, cell.level, cell.separator}) do region:Hide() end
    local width = (page.levels:GetWidth() - 32) / (page.numColumns or COLS)
    cell:SetSize(width - 4, CELL - 4)
    cell.icon:ClearAllPoints()
    cell.icon:SetPoint("TOPLEFT", 4, -2)
    cell.icon:SetSize(36, 36)
    local mask = cell:CreateMaskTexture()
    mask:SetAtlas("spellbook-item-spellicon-mask", false)
    mask:SetAllPoints(cell.icon)
    cell.icon:AddMaskTexture(mask)
    cell.iconBorder:SetSize(58, 58)
    cell.badge:SetSize(28, 28)
    cell.badge:SetPoint("BOTTOMRIGHT", cell.icon, "BOTTOMRIGHT", 11, -6)
    cell.name:ClearAllPoints()
    cell.name:SetPoint("TOPLEFT", 48, -3)
    cell.name:SetWidth(width - 56)
    cell.rank:ClearAllPoints()
    cell.rank:SetPoint("TOPLEFT", 48, -21)
    cell.rank:SetWidth(width - 56)
    cell.rank:SetFontObject("SystemFont_Med1")
    function cell:Resize()
        local width = (page.levels:GetWidth() - 32) / (page.numColumns or COLS)
        self:SetWidth(width - 4)
        self.name:SetWidth(width - 56)
        self.rank:SetWidth(width - 56)
    end
    return cell
end

local function createCityIcon(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(24, 24)
    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(unpack(wt.Theme.cityBacking))
    frame.icon = frame:CreateTexture(nil, "ARTWORK")
    frame.icon:SetAllPoints()
    frame.border = frame:CreateTexture(nil, "OVERLAY")
    frame.border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    frame.border:SetPoint("CENTER")
    frame.border:SetSize(40, 40)
    frame:SetScript("OnEnter", function(self)
        tooltip:SetOwner(self, "ANCHOR_RIGHT")
        tooltip:SetText(self.city.name)
        if self.spell then
            for _, trainer in ipairs(wt.WeaponSkills[self.spell.id].trainers[wt.playerFaction]) do
                if trainer.zone == self.city.id then
                    tooltip:AddLine(string.format("%s (%.1f, %.1f)", trainer.name, trainer.x, trainer.y),
                        unpack(wt.Theme.tooltipText))
                end
            end
        end
        tooltip:Show()
    end)
    frame:SetScript("OnLeave", hideTooltip)
    frame:SetScript("OnHide", hideTooltip)
    return frame
end

local function setCityIcon(frame, city, spell, available)
    hideTooltip(frame)
    frame.city, frame.spell = city, spell
    frame.icon:SetTexture(city.icon)
    frame.icon:SetShown(available)
    frame.border:SetAlpha(available and 1 or 0.2)
    frame:EnableMouse(available)
    frame:Show()
end

-- headerX: where the native spell view starts on this page
local function createPage(page, headerX)
    local header = CreateFrame("Frame", nil, page, "SpellBookHeaderTemplate")
    header:SetWidth(680)
    header:ClearAllPoints()
    header:SetPoint("TOPLEFT", page, "TOPLEFT", headerX, -5)
    page.header = header
    page.title = header.Text
    page.title:SetText(wt.L.TITLE)
    page.titleBackplate = header.Backplate
    if wt.Theme.headerText then
        header.Text:SetTextColor(unpack(wt.Theme.headerText))
        header.Backplate:SetAlpha(0)
        header.Border:SetDesaturated(true)
        header.Border:SetBlendMode("ADD")
    end

    local rankX = page:GetWidth() - (wt.isGamepadUIEnabled() and 217 or 199)
    local levelX = page:GetWidth() - 120
    page.rankX, page.levelX = rankX, levelX
    local footer = label(page, wt.L.LEDGER_HINT, "GameFontNormal", 0, 0)
    page.footer = footer
    footer:ClearAllPoints()
    footer:SetPoint("LEFT", page, "BOTTOMLEFT", 8, 15 + CONTENT_RISE)
    footer:SetWidth(page:GetWidth() - 28)
    page.continues = label(page, "", "GameFontNormalSmall", 0, 0)
    page.continues:ClearAllPoints()
    page.continues:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -24, 30 + CONTENT_RISE)
    page.continues:SetJustifyH("RIGHT")

    local scroll = CreateFrame("ScrollFrame", "$parentScrollFrame", page, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -84 + CONTENT_RISE)
    scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -20, 30 + CONTENT_RISE)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetWidth(page:GetWidth() - 20)
    scroll:SetScrollChild(content)
    page.scrollFrame, page.content = scroll, content
    page.empty = label(page, "", "SystemFont_Med3", 0, 0)
    page.empty:ClearAllPoints()
    page.empty:SetPoint("TOPLEFT", scroll, "TOPLEFT", 8, -8)
    page.cityX = math.floor(content:GetWidth() * 0.56)
    page.cityLegend = CreateFrame("Frame", nil, content)
    page.cityLegend:SetSize(content:GetWidth() - 16, 24)
    page.cityLegend.entries = {}
    page.levels = CreateFrame("Frame", nil, content)
    page.levels:SetPoint("TOPLEFT")
    page.levels:SetWidth(content:GetWidth())

    page.pools = {}
    page.headings = framePool(page, function() return createHeading(page) end)
    page.rows = framePool(page, function() return createSpellRow(page) end)
    page.listRows = framePool(page, function() return createListRow(page) end)
    page.cityTrainers = framePool(page, function() return createTrainer(page) end)
    page.skillTrainers = framePool(page, function() return createTrainer(page, true) end)
    page.tiles = framePool(page, function() return createTile(page) end)
    page.blocks = framePool(page, function() return createBlock(page) end)
    page.cells = framePool(page, function() return createCell(page) end)
    page.groupHeaders = framePool(page, function() return createGroupHeader(page.levels) end)
end

local function resizePage(page, viewWidth, columns)
    page:SetWidth(viewWidth + 16)
    page.numColumns = columns
    page.header:SetWidth(viewWidth)
    page.rankX = page:GetWidth() - (wt.isGamepadUIEnabled() and 217 or 199)
    page.levelX = page:GetWidth() - 120
    page.footer:SetWidth(page:GetWidth() - 28)
    page.content:SetWidth(page:GetWidth() - 20)
    page.levels:SetWidth(page.content:GetWidth())
    page.cityX = math.min(math.floor(page.content:GetWidth() * 0.56),
        page.levelX - #(wt.weaponSkeleton or {}) * 34 - 8)
    page.cityLegend:SetWidth(page.content:GetWidth() - 16)
end

Forever.WEAPON_HEADING_HEIGHT = WEAPON_HEADING_HEIGHT
Forever.TRAINER_ROW_HEIGHT = TRAINER_ROW_HEIGHT
Forever.SKILL_HEIGHT = SKILL_HEIGHT
Forever.CONTENT_RISE = CONTENT_RISE
Forever.label = label
Forever.hideTooltip = hideTooltip
Forever.createCityIcon = createCityIcon
Forever.setCityIcon = setCityIcon
Forever.createPage = createPage
Forever.resizePage = resizePage
