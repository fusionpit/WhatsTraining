if GetLocale() ~= "deDE" then return end
local names = WhatsTraining_RecipeSourcesNames
for key, name in pairs({[6229]="Meuteverprügler 9-60",[7437]="Kobaltblaue Magiewirkerin",[9024]="Pyromant Weisenkorn"}) do names.npc[key] = name end
for key, name in pairs({[179501]="Knot Thimblejacks Behälter"}) do names.object[key] = name end
