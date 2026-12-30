local _, NS = ...

local Dungeons = {}
NS.Dungeons = Dungeons

-- Catálogo de mazmorras clásicas (19) + mazmorras exclusivas de WoW: Forever (9).
-- Permite reconocer cabeceras de mazmorra y mapear AreaTable/QuestSort IDs cuando
-- la misión llega desde Questie u otra fuente sin etiqueta explícita.
Dungeons.LIST = {
    -- Clásicas (19)
    { key = "ragefire_chasm", en = "Ragefire Chasm", es = "Sima Ígnea", areaID = 2437 },
    { key = "the_deadmines", en = "The Deadmines", es = "Las Minas de la Muerte", areaID = 1581, aliases = { "Deadmines" } },
    { key = "wailing_caverns", en = "Wailing Caverns", es = "Cuevas de los Lamentos", areaID = 718 },
    { key = "shadowfang_keep", en = "Shadowfang Keep", es = "Castillo de Colmillo Oscuro", areaID = 209 },
    { key = "blackfathom_deeps", en = "Blackfathom Deeps", es = "Cavernas de Brazanegra", areaID = 719 },
    { key = "the_stockade", en = "The Stockade", es = "Las Mazmorras", areaID = 717, aliases = { "Stormwind Stockade", "Stockade" } },
    { key = "gnomeregan", en = "Gnomeregan", es = "Gnomeregan", areaID = 721 },
    { key = "razorfen_kraul", en = "Razorfen Kraul", es = "Horado Rajacieno", areaID = 491 },
    { key = "scarlet_monastery", en = "Scarlet Monastery", es = "Monasterio Escarlata", areaID = 796 },
    { key = "razorfen_downs", en = "Razorfen Downs", es = "Zahúrda Rajacieno", areaID = 722 },
    { key = "uldaman", en = "Uldaman", es = "Uldaman", areaID = 1337 },
    { key = "zulfarrak", en = "Zul'Farrak", es = "Zul'Farrak", areaID = 1176 },
    { key = "maraudon", en = "Maraudon", es = "Maraudon", areaID = 2100 },
    { key = "sunken_temple", en = "The Temple of Atal'Hakkar", es = "El Templo de Atal'Hakkar", areaID = 1477, aliases = { "Sunken Temple", "Temple of Atal'Hakkar", "Templo Sumergido" } },
    { key = "blackrock_depths", en = "Blackrock Depths", es = "Profundidades de Roca Negra", areaID = 1584 },
    { key = "blackrock_spire", en = "Blackrock Spire", es = "Cumbre de Roca Negra", areaID = 1583, aliases = { "Lower Blackrock Spire", "Upper Blackrock Spire" } },
    { key = "dire_maul", en = "Dire Maul", es = "La Masacre", areaID = 2557 },
    { key = "stratholme", en = "Stratholme", es = "Stratholme", areaID = 2017 },
    { key = "scholomance", en = "Scholomance", es = "Scholomance", areaID = 2057 },

    -- Exclusivas de World of Warcraft: Forever (9)
    { key = "hall_of_thanes", en = "Hall of Thanes", es = "Salón de los Señores" },
    { key = "ruins_of_lordaeron", en = "Ruins of Lordaeron", es = "Ruinas de Lordaeron" },
    { key = "excavation_site", en = "Excavation Site", es = "Sitio de Excavación", aliases = { "Excavation Site: Wetlands" } },
    { key = "city_of_dalaran", en = "City of Dalaran", es = "Ciudad de Dalaran" },
    { key = "the_drowned_city", en = "The Drowned City", es = "La Ciudad Sumergida", aliases = { "Drowned City" } },
    { key = "kroldok_stronghold", en = "Krol'dok Stronghold", es = "Fortaleza de Krol'dok" },
    { key = "alcaz_prison", en = "Alcaz Prison", es = "Prisión de Alcaz" },
    { key = "blackmaw_hold", en = "Blackmaw Hold", es = "Bastión Fauceoscura" },
    { key = "shapers_terrace", en = "Shaper's Terrace", es = "Bancal del Creador" },
}

-- Índices rápidos construidos al cargar el addon
Dungeons.BY_AREA_ID = {}
Dungeons.BY_LOWER_NAME = {}

local function RegisterName(name, entry)
    if name and name ~= "" then
        Dungeons.BY_LOWER_NAME[name:lower()] = entry
    end
end

function Dungeons:Init()
    for _, entry in ipairs(self.LIST) do
        RegisterName(entry.en, entry)
        RegisterName(entry.es, entry)
        if entry.aliases then
            for _, alias in ipairs(entry.aliases) do
                RegisterName(alias, entry)
            end
        end
        if entry.areaID then
            self.BY_AREA_ID[entry.areaID] = entry
            if C_Map and C_Map.GetAreaInfo then
                local ok, localized = pcall(C_Map.GetAreaInfo, entry.areaID)
                if ok and localized and localized ~= "" then
                    entry.localized = localized
                    RegisterName(localized, entry)
                end
            end
        end
    end
end

function Dungeons:IsKnownDungeonName(name)
    if not name or name == "" then
        return false
    end
    return self.BY_LOWER_NAME[name:lower()] ~= nil
end

function Dungeons:IsKnownDungeonAreaID(areaID)
    if not areaID then
        return false
    end
    return self.BY_AREA_ID[areaID] ~= nil
end

function Dungeons:GetDisplayNameByAreaID(areaID)
    local entry = areaID and self.BY_AREA_ID[areaID]
    if entry then
        return entry.localized or entry.en
    end
    if areaID and areaID > 0 and C_Map and C_Map.GetAreaInfo then
        local ok, localized = pcall(C_Map.GetAreaInfo, areaID)
        if ok and localized and localized ~= "" then
            return localized
        end
    end
    return nil
end

function Dungeons:ResolveDungeonName(areaID, fallbackHeader)
    local byArea = self:GetDisplayNameByAreaID(areaID)
    if byArea then
        return byArea
    end
    if fallbackHeader and fallbackHeader ~= "" then
        local entry = self.BY_LOWER_NAME[fallbackHeader:lower()]
        if entry then
            return entry.localized or fallbackHeader
        end
        return fallbackHeader
    end
    return NS.L.UNKNOWN_DUNGEON
end

Dungeons:Init()
