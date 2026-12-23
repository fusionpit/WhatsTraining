local _, wt = ...

if wt.locale ~= "ptBR" then return end

for key, value in pairs({
    RECIPE_SOURCE_CTRL_CLICK_REMOVE = "<Ctrl+clique para remover o marcador>",
}) do
    wt.L[key] = value
end
