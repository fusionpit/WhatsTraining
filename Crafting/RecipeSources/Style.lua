local _, wt = ...

wt.RecipeSources = {
    Style = {
        colors = {
            heading = {0.5, 0.84, 0.94},
            name = {1, 0.82, 0},
            text = {0.93, 0.91, 0.85},
            muted = {0.72, 0.70, 0.67},
            rule = {0.66, 0.62, 0.5, 0.65},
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

-- tints a named UIPanelDialogTemplate frame; the opaque fill keeps world text from showing through
function wt.RecipeSources.Style.SkinDialog(frame)
    local colors, prefix = wt.RecipeSources.Style.colors, frame:GetName()
    for _, part in ipairs({"TopLeft", "TopRight", "Top", "BottomLeft", "BottomRight", "Bottom", "Left", "Right"}) do
        _G[prefix .. part]:SetVertexColor(unpack(colors.border))
    end
    _G[prefix .. "DialogBG"]:SetColorTexture(unpack(colors.fill))
    _G[prefix .. "TitleBG"]:SetVertexColor(unpack(colors.titleTint))
end
