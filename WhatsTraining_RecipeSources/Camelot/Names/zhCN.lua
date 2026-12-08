if GetLocale() ~= "zhCN" then return end
local names = WhatsTraining_RecipeSourcesNames
for key, name in pairs({[7800]="机械师瑟玛普拉格",[11097]="德拉克·石手"}) do names.npc[key] = name end
for key, name in pairs({[2203]="荒芜之地的试剂 II",[7651]="魔化瑟银板甲：第三卷",[7657]="君王板甲头盔",[7658]="君王板甲护腿"}) do names.quest[key] = name end
