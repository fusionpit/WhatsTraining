if GetLocale() ~= "zhTW" then return end
local names = WhatsTraining_RecipeSourcesNames
for key, name in pairs({[1215]="鍊金師瑪洛瑞",[4900]="鍊金師納瑞特",[5594]="鍊金師匹斯特蘇格",[7800]="機電師瑟瑪普拉格"}) do names.npc[key] = name end
for key, name in pairs({[180503]="滿佈沙塵的烹飪書"}) do names.object[key] = name end
for key, name in pairs({[2773]="秘銀小子",[2850]="蠻皮頭盔",[2857]="蠻皮頭盔",[3402]="地下交易",[7653]="君王鎧甲腰帶",[7654]="君王鎧甲長靴",[7657]="君王鎧甲頭盔",[7658]="君王鎧甲護腿",[7659]="君王鎧甲護肩"}) do names.quest[key] = name end
