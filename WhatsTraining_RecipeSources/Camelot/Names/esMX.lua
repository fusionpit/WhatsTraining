if GetLocale() ~= "esMX" then return end
local names = WhatsTraining_RecipeSourcesNames
for key, name in pairs({[4368]="Mirmidón Strashaz",[9450]="Coadjutor Escarlata",[15471]="Teniente general Andorov"}) do names.npc[key] = name end
