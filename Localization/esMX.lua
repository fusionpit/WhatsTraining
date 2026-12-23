local _, wt = ...

if wt.locale ~= "esMX" then return end

for key, value in pairs({
    RECIPE_SOURCE_CTRL_CLICK_REMOVE = "<Ctrl+clic para retirar el marcador>",
}) do
    wt.L[key] = value
end
