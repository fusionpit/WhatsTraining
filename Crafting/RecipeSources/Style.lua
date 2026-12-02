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
