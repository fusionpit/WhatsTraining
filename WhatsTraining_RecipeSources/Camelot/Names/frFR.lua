if GetLocale() ~= "frFR" then return end
local names = WhatsTraining_RecipeSourcesNames
for key, name in pairs({[7025]="Soldat rochenoire",[7027]="Pourfendeur rochenoire",[7029]="Maître de guerre rochenoire",[11026]="Fée Dérailleur"}) do names.npc[key] = name end
for key, name in pairs({[179501]="Réserve de Knot Thimblejack"}) do names.object[key] = name end
for key, name in pairs({[22]="La tourte au foie de Broche-tripes",[1487]="L'éradication des Déviants"}) do names.quest[key] = name end
