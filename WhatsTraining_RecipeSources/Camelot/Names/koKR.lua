if GetLocale() ~= "koKR" then return end
local names = WhatsTraining_RecipeSourcesNames
for key, name in pairs({[1051]="검은무쇠 드워프",[1052]="검은무쇠 투사",[1053]="검은무쇠 채굴꾼",[1054]="검은무쇠 폭파병",[5844]="검은무쇠 노예상인",[5846]="검은무쇠 감독관",[7800]="기계박사 텔마플러그",[8637]="검은무쇠 보초",[11487]="마법학자 칼렌드리스"}) do names.npc[key] = name end
for key, name in pairs({[769]="코도 가죽 가방",[862]="들쥐 스튜",[2752]="강철 어깨갑옷",[6622]="응급 치료"}) do names.quest[key] = name end
