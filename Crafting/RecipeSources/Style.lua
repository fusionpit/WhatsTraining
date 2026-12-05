local _, wt = ...
local classic = wt.isEra() or wt.isTBC()

wt.RecipeSources = {
    Style = {
        classic = classic,
        colors = {
            heading = {0.5, 0.84, 0.94},
            name = {1, 0.82, 0},
            text = {0.93, 0.91, 0.85},
            muted = {0.72, 0.70, 0.67},
            sectionBand = {0.14, 0.14, 0.14, 1},
            rule = classic and {0.62, 0.62, 0.62, 0.65} or {0.66, 0.62, 0.5, 0.65},
            fill = {0.04, 0.035, 0.03, 1},
            border = {1, 0.82, 0.52},
            titleTint = {0.8, 0.62, 0.4},
            pinPalette = {
                {0.12, 0.88, 1}, {0.83, 0.45, 1}, {1, 0.65, 0.18},
                {0.54, 0.95, 0.32}, {1, 0.43, 0.53}, {0.47, 0.65, 1},
            },
        },
        fonts = {title = "GameFontNormal", text = "GameFontHighlightSmall", small = "GameFontNormalSmall"},
    },
}

local Style = wt.RecipeSources.Style

local backdrop = {
    bgFile = classic and [[Interface\DialogFrame\UI-DialogBox-Background]] or [[Interface\Buttons\WHITE8X8]],
    edgeFile = classic and [[Interface\DialogFrame\UI-DialogBox-Border]] or [[Interface\Tooltips\UI-Tooltip-Border]],
    edgeSize = 16, insets = {left = 4, right = 4, top = 4, bottom = 4},
    tile = classic, tileSize = 32,
}

function Style.ApplyPanelBackdrop(frame)
    frame:SetBackdrop(backdrop)
    if not classic then
        frame:SetBackdropColor(unpack(Style.colors.fill))
        frame:SetBackdropBorderColor(unpack(Style.colors.border))
    end
end

local glowEdges = {
    popup = {left = 6, top = 6, right = 9, bottom = 4},
    map = {left = 12, top = 8, right = 10, bottom = 8},
    pins = {left = 12, top = 8, right = 10, bottom = 8},
}

-- the glow atlas's built-in slice margins (top 115 + bottom 179) exceed its 265px height, so on short
-- frames the client squeezes its corners and the line drifts outward; drawing the eight pieces
-- ourselves keeps them fixed. CORNER covers the corner art (it ends within 53x46px)
local GLOW_ATLAS, CORNER = "gamepad-uiframemetal-focus", 64
-- column and row of the atlas (1 and 3 are corners, 2 the stretched middle), then two anchors
local GLOW_PIECES = {
    {1, 1, {"TOPLEFT", 0, 0}, {"BOTTOMRIGHT", "TOPLEFT", 1, -1}},
    {2, 1, {"TOPLEFT", 1, 0}, {"BOTTOMRIGHT", "TOPRIGHT", -1, -1}},
    {3, 1, {"TOPRIGHT", 0, 0}, {"BOTTOMLEFT", "TOPRIGHT", -1, -1}},
    {1, 2, {"TOPLEFT", 0, -1}, {"BOTTOMRIGHT", "BOTTOMLEFT", 1, 1}},
    {3, 2, {"TOPRIGHT", 0, -1}, {"BOTTOMLEFT", "BOTTOMRIGHT", -1, 1}},
    {1, 3, {"BOTTOMLEFT", 0, 0}, {"TOPRIGHT", "BOTTOMLEFT", 1, 1}},
    {2, 3, {"BOTTOMLEFT", 1, 0}, {"TOPRIGHT", "BOTTOMRIGHT", -1, 1}},
    {3, 3, {"BOTTOMRIGHT", 0, 0}, {"TOPLEFT", "BOTTOMRIGHT", -1, 1}},
}

-- the native gamepad focus glow, as FrameGlowTemplate draws it for metal frames at texture scale 0.5
-- kind ("popup", "map" or "pins") picks the edge offsets
function Style.FocusGlow(target, kind)
    local glow = CreateFrame("Frame", nil, target)
    local edges = glowEdges[kind]
    glow:SetPoint("TOPLEFT", -edges.left, edges.top)
    glow:SetPoint("BOTTOMRIGHT", edges.right, -edges.bottom)
    -- native frames put FrameGlow at level 505, above their own borders
    glow:SetFrameLevel(math.max(505, target:GetFrameLevel() + 100))
    glow.pieces = {}
    local info = C_Texture.GetAtlasInfo(GLOW_ATLAS)
    local du = (info.rightTexCoord - info.leftTexCoord) * CORNER / info.width
    local dv = (info.bottomTexCoord - info.topTexCoord) * CORNER / info.height
    local u = {info.leftTexCoord, info.leftTexCoord + du, info.rightTexCoord - du, info.rightTexCoord}
    local v = {info.topTexCoord, info.topTexCoord + dv, info.bottomTexCoord - dv, info.bottomTexCoord}
    -- native draws the atlas at scale 0.5, so a corner is CORNER / 2 units
    local size = CORNER / 2
    for _, spec in ipairs(GLOW_PIECES) do
        local column, row, first, second = spec[1], spec[2], spec[3], spec[4]
        local piece = glow:CreateTexture(nil, "BACKGROUND")
        piece:SetTexture(info.file)
        piece:SetTexCoord(u[column], u[column + 1], v[row], v[row + 1])
        -- native blending reads faint over our lighter borders
        piece:SetBlendMode("ADD")
        piece:SetPoint(first[1], glow, first[1], first[2] * size, first[3] * size)
        piece:SetPoint(second[1], glow, second[2], second[3] * size, second[4] * size)
        glow.pieces[#glow.pieces + 1] = piece
    end
    glow:SetScript("OnShow", function(self)
        local color = ({{1, 0.9, 0.4}, {0, 0, 0}, {0.3, 0.5, 1}})[tonumber(C_CVar.GetCVar("GamepadFocusStateColor"))]
        for _, piece in ipairs(self.pieces) do
            if color then piece:SetVertexColor(color[1], color[2], color[3]) end
        end
        self:SetAlpha(tonumber(C_CVar.GetCVar("GamepadFocusStateOpacity")) or 1)
    end)
    glow:Hide()
    return glow
end

function Style.Rule(parent, layer)
    if wt.PixelLine then return wt.PixelLine(parent, layer) end
    local line = parent:CreateTexture(nil, layer)
    line:SetHeight(1)
    return line
end

function Style.SetPinTexture(icon)
    if classic then
        icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
    else
        icon:SetAtlas("Waypoint-MapPin-Untracked")
    end
end

-- use an opaque fill so world text doesn't show through
function Style.SkinDialog(frame)
    if classic then return end
    local colors, prefix = Style.colors, frame:GetName()
    for _, part in ipairs({"TopLeft", "TopRight", "Top", "BottomLeft", "BottomRight", "Bottom", "Left", "Right"}) do
        _G[prefix .. part]:SetVertexColor(unpack(colors.border))
    end
    _G[prefix .. "DialogBG"]:SetColorTexture(unpack(colors.fill))
    _G[prefix .. "TitleBG"]:SetVertexColor(unpack(colors.titleTint))
end
