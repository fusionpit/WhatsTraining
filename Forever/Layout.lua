local _, wt = ...

wt.Forever = {}
local Forever = wt.Forever

local ROW_HEIGHT = 28
local COLS, CELL, GROUP_HEADER, GROUP_GAP = 3, 44, 42, 8

-- per-character collapse state (WT_Collapsed). keys: category key, "pet/<family>", "<key>/<level>",
-- "zone/<zoneId>" (weapon trainer cities)
local function collapseKey(section, level)
    local key = section.key or (section.family and "pet/" .. section.family)
        or (section.zoneId and "zone/" .. section.zoneId)
    if not key then return end
    return level and key .. "/" .. level or key
end

local function isCollapsed(section, level)
    -- a search shows everything
    if wt.filter ~= "" or not WT_Collapsed then return false end
    local key = collapseKey(section, level)
    return key ~= nil and WT_Collapsed[key] == true
end

local function toggleCollapsed(section, level)
    local key = collapseKey(section, level)
    if not key then return end
    WT_Collapsed = WT_Collapsed or {}
    WT_Collapsed[key] = not WT_Collapsed[key] or nil
end

-- hides the rows of collapsed sections and counts them on a copy of the header.
-- trainer headers (npc) sit inside a weapon section, so they fold with it
local function collapseLedger(data)
    local out, header = {}, nil
    for _, item in ipairs(data) do
        if item.isHeader and not item.npc then
            header = isCollapsed(item) and setmetatable({collapsed = true, hiddenCount = 0}, {__index = item})
            tinsert(out, header or item)
        elseif header then
            header.hiddenCount = header.hiddenCount + 1
        else
            tinsert(out, item)
        end
    end
    return out
end

local function buildGroups(data)
    local groups, group, category = {}, nil, nil
    for _, spell in ipairs(data) do
        if spell.isHeader then
            category, group = spell, nil
        else
            local level = (category.key == wt.NEXTLEVEL_KEY or category.key == wt.NOTLEVEL_KEY) and spell.level or nil
            if not group or group.level ~= level then
                group = {category = category, level = level, spells = {}, cost = 0}
                tinsert(groups, group)
            end
            tinsert(group.spells, spell)
            group.cost = group.cost + spell.cost
        end
    end
    -- collapsed groups keep their count but no cells
    for _, g in ipairs(groups) do
        g.total = #g.spells
        if isCollapsed(g.category, g.level) then
            g.collapsed, g.spells = true, {}
        end
    end
    return groups
end

local function wholeBlocks(groups)
    local blocks = {}
    for i, group in ipairs(groups) do blocks[i] = {group = group, first = 1, last = #group.spells} end
    return blocks
end

local function ledgerSpan(item, first, rowHeight)
    if not item.isHeader then return 0, rowHeight or ROW_HEIGHT end
    return first and 0 or 8, ROW_HEIGHT + 4
end

-- split the class spell display into halves of `pageHeight` px, two halves per page
local function paginateLedger(data, pageHeight)
    local counts, category = {}, nil
    for _, s in ipairs(data) do
        if s.isHeader then category, counts[s] = s, 0 else counts[category] = counts[category] + 1 end
    end
    local function header(cat, suffix)
        local name = cat.name or cat.formattedName
        return setmetatable({category = cat, label = suffix and name .. " • " .. suffix or name}, {__index = cat})
    end
    local halves, half, y = {}, {}, 0
    for _, s in ipairs(data) do
        local gap, height = ledgerSpan(s, #half == 0)
        -- a header needs room for itself and one row
        local needed = s.isHeader and height + ROW_HEIGHT or height
        if #half > 0 and y + gap + needed > pageHeight then
            tinsert(halves, half)
            half, y, gap = {}, 0, 0
            if not s.isHeader then
                local continued = header(category, wt.L.CONTINUED)
                tinsert(half, continued)
                y = select(2, ledgerSpan(continued, true))
            end
        end
        if s.isHeader then category = s end
        tinsert(half, s.isHeader and header(s, counts[s] > 0 and counts[s] or s.hiddenCount) or s)
        y = y + gap + height
    end
    tinsert(halves, half)
    return halves
end

-- level halves are block lists for renderLevels. a group that does not fit moves whole to the
-- next half unless that would leave more than MAX_WASTE of this half empty. then it splits.
local MAX_WASTE = 0.4
local function paginateLevels(groups, height, columns)
    columns = columns or COLS
    local halves, half, y = {}, {}, 0
    local maxRows = math.floor((height - GROUP_HEADER) / CELL)
    for _, group in ipairs(groups) do
        local first, total = 1, #group.spells
        if total == 0 then
            -- collapsed: header only
            if #half > 0 and y + GROUP_HEADER > height then
                tinsert(halves, half)
                half, y = {}, 0
            end
            tinsert(half, {group = group, first = 1, last = 0})
            y = y + GROUP_HEADER + GROUP_GAP
        end
        while first <= total do
            local rowsLeft = math.floor((height - y - GROUP_HEADER) / CELL)
            local rowsNeeded = math.ceil((total - first + 1) / columns)
            if #half > 0 and rowsNeeded > rowsLeft and (rowsLeft < 1
                or (rowsNeeded <= maxRows and (height - y) / height <= MAX_WASTE)) then
                tinsert(halves, half)
                half, y, rowsLeft = {}, 0, maxRows
            end
            local rows = math.max(1, math.min(rowsNeeded, rowsLeft))
            local last = math.min(total, first + rows * columns - 1)
            tinsert(half, {group = group, first = first, last = last})
            y = y + GROUP_HEADER + rows * CELL + GROUP_GAP
            first = last + 1
        end
    end
    tinsert(halves, half)
    return halves
end

local function endsSplit(blocks)
    local block = blocks[#blocks]
    return block ~= nil and block.last ~= nil and block.last < #block.group.spells
end

Forever.ROW_HEIGHT = ROW_HEIGHT
Forever.COLS, Forever.CELL, Forever.GROUP_HEADER, Forever.GROUP_GAP = COLS, CELL, GROUP_HEADER, GROUP_GAP
Forever.collapseKey = collapseKey
Forever.isCollapsed = isCollapsed
Forever.toggleCollapsed = toggleCollapsed
Forever.collapseLedger = collapseLedger
Forever.buildGroups = buildGroups
Forever.wholeBlocks = wholeBlocks
Forever.ledgerSpan = ledgerSpan
Forever.paginateLedger = paginateLedger
Forever.paginateLevels = paginateLevels
Forever.endsSplit = endsSplit
