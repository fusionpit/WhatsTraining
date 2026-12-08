if GetLocale() ~= "ruRU" then return end
local names = WhatsTraining_RecipeSourcesNames
for key, name in pairs({[2399]="Дэрил Стак",[3530]="Портной из деревни Погребальных Костров",[5159]="Дэрил Рикнуссун"}) do names.npc[key] = name end
for key, name in pairs({[418]="Телсамарские кровяные колбаски",[1582]="Жилет Лунного сияния",[5307]="Порча",[8586]="Отбивные из химеры",[8882]="Пусковая установка для фейерверков"}) do names.quest[key] = name end
