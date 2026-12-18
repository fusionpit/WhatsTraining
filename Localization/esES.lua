local _, wt = ...

if wt.locale ~= "esES" then return end

local isTBC = wt.isTBC()

for key, value in pairs({
    RECIPE_SOURCE_CTRL_CLICK_REMOVE = "<Control+clic para quitar marca>",
    Alliance = "Alianza",
    Horde = "Horda",
    WEAPON_SKILLS_HEADER = isTBC and "Armas disponibles" or "Habilidad con las armas",
    MERCHANTS_FAVOR = "Favor de mercader",
    Journeyman = "Oficial",
    Expert = "Experto",
    Artisan = "Artesano",
    FACTION_59 = "Hermandad del torio",
    FACTION_92 = "Centauro del clan Gelkis",
    FACTION_93 = "Centauro del clan Magram",
    FACTION_270 = "Tribu Zandalar",
    FACTION_529 = "Alba Argenta",
    FACTION_576 = "Bastión de los Fauces de Madera",
    FACTION_609 = "Círculo Cenarion",
    FACTION_749 = "Señores del Agua de Hydraxis",
    FACTION_910 = "Linaje de Nozdormu",
    FACTION_932 = "Los Aldor",
    FACTION_933 = "El Consorcio",
    FACTION_934 = "Los Arúspices",
    FACTION_935 = "Los Sha'tar",
    FACTION_941 = "Los Mag'har",
    FACTION_942 = "Expedición Cenarion",
    FACTION_946 = "Bastión del Honor",
    FACTION_947 = "Thrallmar",
    FACTION_967 = "El Ojo Violeta",
    FACTION_970 = "Esporaggar",
    FACTION_978 = "Kurenai",
    FACTION_989 = "Vigilantes del Tiempo",
    FACTION_990 = "La Escama de las Arenas",
    FACTION_1011 = "Bajo Arrabal",
    FACTION_1012 = "Juramorte Lengua de ceniza",
    FACTION_1077 = "Ofensiva Sol Devastado",
    FACTION_2586 = "Autoridad Comercial de Azeroth",
    FACTION_2587 = "Suministros y Logística de Durotar",
    FACTION_2740 = "Kirin Tor",
    FACTION_2747 = "Madriguera Pielcorteza",
    FACTION_2758 = "Druidas Garranoche",
    FACTION_2765 = "Guardianes de Hyjal",
    FACTION_2787 = "Anillo de la Tierra",
}) do
    wt.L[key] = value
end
