if GetLocale() ~= "esES" then return end
local names = WhatsTraining_RecipeSourcesNames
for key, name in pairs({[2242]="Espía de la Hermandad",[2246]="Asesino de la Hermandad",[3603]="Cyndra Suavesusurro",[4368]="Mirmidón Strashaz",[5938]="Uthan Aguaserena",[6229]="Golpeamasa 9-60",[9450]="Coadjutor Escarlata"}) do names.npc[key] = name end
for key, name in pairs({[180503]="Sandy Recetario"}) do names.object[key] = name end
for key, name in pairs({[555]="Sopa de tortuga reconfortante",[2478]="Misión: posible, pero no probable",[7321]="Sopa de tortuga reconfortante",[8586]="Pinchos quimerok potentes de Dirge"}) do names.quest[key] = name end
