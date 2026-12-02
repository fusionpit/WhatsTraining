if GetLocale() ~= "esMX" then return end
local names = WhatsTraining_RecipeSourcesNames
for key, name in pairs({[4295]="Mirmidón Escarlata",[4368]="Mirmidón Strashaz",[8678]="Jubie Cacharretio",[9450]="Coadjutor Escarlata",[15471]="Teniente general Andorov",[15909]="Fariel Cantoestelar"}) do names.npc[key] = name end
