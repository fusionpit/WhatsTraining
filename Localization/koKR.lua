local _, wt = ...

if wt.locale ~= "koKR" then return end

for key, value in pairs({
    RECIPE_SOURCE_CTRL_CLICK_REMOVE = "<핀을 제거하려면 CTRL 클릭>",
    AVAILABLE_HEADER = "지금 사용 가능",
    MISSINGREQS_HEADER = "사용 가능하지만 누락된 요구 사항",
    NEXTLEVEL_HEADER = "곧 사용 가능",
    NOTLEVEL_HEADER = "아직 사용 불가",
    MISSINGTALENT_HEADER = "필수 특성 누락",
    IGNORED_HEADER = "무시됨",
    KNOWN_HEADER = "이미 배움",
    PET_HEADER = "소환수 능력",
    COST_FORMAT = "비용: %s",
    TOTALCOST_FORMAT = "총 비용: %s",
    TOTALSAVINGS_FORMAT = "총 절감: %s",
    LEVEL_FORMAT = "레벨 %s",
    TAB_TEXT = "무엇을 훈련할 수 있나요?",
}) do
    wt.L[key] = value
end
