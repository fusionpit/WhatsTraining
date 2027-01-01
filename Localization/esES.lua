local _, wt = ...

if wt.locale ~= "esES" then return end

for key, value in pairs({
    RECIPE_SOURCE_CTRL_CLICK_REMOVE = "<Control+clic para quitar marca>",
}) do
    wt.L[key] = value
end
