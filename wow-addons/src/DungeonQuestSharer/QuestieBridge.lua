local _, NS = ...

local QuestieBridge = {}
NS.QuestieBridge = QuestieBridge

QuestieBridge.POLL_INTERVAL = 2.5
QuestieBridge.ticker = nil

local cachedModules = nil

local function SafeImportQuestieModules()
    if cachedModules ~= nil then
        return cachedModules or nil
    end

    if not QuestieLoader or type(QuestieLoader.ImportModule) ~= "function" then
        cachedModules = false
        return nil
    end

    local okComms, comms = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieComms")
    local okDB, db = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieDB")
    local okZone, zoneDB = pcall(QuestieLoader.ImportModule, QuestieLoader, "ZoneDB")

    if not okComms or type(comms) ~= "table" then
        cachedModules = false
        return nil
    end

    cachedModules = {
        QuestieComms = comms,
        QuestieDB = okDB and db or nil,
        ZoneDB = okZone and zoneDB or nil,
    }
    return cachedModules
end

function QuestieBridge:IsAvailable()
    return SafeImportQuestieModules() ~= nil
end

local function IsQuestEligibleForLocalPlayer(questData)
    if type(questData) ~= "table" then
        return true
    end

    -- Comprobar nivel mínimo si está disponible
    if questData.requiredLevel and questData.requiredLevel > 0 and UnitLevel then
        local playerLevel = UnitLevel("player") or 0
        if playerLevel > 0 and playerLevel < questData.requiredLevel then
            return false
        end
    end

    -- Comprobar prerequisitos completados si QuestieDB expone preQuestSingle
    if type(questData.preQuestSingle) == "table" and #questData.preQuestSingle > 0 then
        local anyCompleted = false
        for _, preID in ipairs(questData.preQuestSingle) do
            if NS.Compat.IsQuestCompleted(preID) then
                anyCompleted = true
                break
            end
        end
        if not anyCompleted then
            return false
        end
    end

    -- Comprobar prerequisitos en grupo (preQuestGroup: todos deben estar completados)
    if type(questData.preQuestGroup) == "table" and #questData.preQuestGroup > 0 then
        for _, preID in ipairs(questData.preQuestGroup) do
            if not NS.Compat.IsQuestCompleted(preID) then
                return false
            end
        end
    end

    return true
end

local function ResolveQuestFromQuestie(questID, modules)
    local questData = nil
    if modules.QuestieDB and type(modules.QuestieDB.GetQuest) == "function" then
        local ok, data = pcall(modules.QuestieDB.GetQuest, questID)
        if ok and type(data) == "table" then
            questData = data
        end
    end

    local isDungeon = NS.Compat.IsDungeonQuestTag(questID)
    local zoneOrSort = questData and questData.zoneOrSort or nil
    local dungeonName = nil

    if zoneOrSort and modules.ZoneDB and type(modules.ZoneDB.IsDungeonZone) == "function" then
        local okIsDungeon, res = pcall(modules.ZoneDB.IsDungeonZone, modules.ZoneDB, zoneOrSort)
        if okIsDungeon and res then
            isDungeon = true
        end
    end

    if zoneOrSort and NS.Dungeons:IsKnownDungeonAreaID(zoneOrSort) then
        isDungeon = true
    end

    if not isDungeon then
        return nil
    end

    if not IsQuestEligibleForLocalPlayer(questData) then
        return nil
    end

    -- Resolver nombre de la mazmorra
    if zoneOrSort and modules.ZoneDB and type(modules.ZoneDB.GetLocalizedZoneName) == "function" then
        local okName, zName = pcall(modules.ZoneDB.GetLocalizedZoneName, modules.ZoneDB, zoneOrSort)
        if okName and zName and zName ~= "" then
            dungeonName = zName
        end
    end
    if not dungeonName then
        dungeonName = NS.Dungeons:ResolveDungeonName(zoneOrSort, nil)
    end

    local localizedTitle = NS.Compat.GetQuestTitle(questID)
    local questieTitle = questData and questData.name or nil
    local displayTitle = localizedTitle or questieTitle or ("Quest #" .. tostring(questID))

    return {
        questID = questID,
        title = displayTitle,
        englishTitle = questieTitle or displayTitle,
        dungeon = dungeonName,
        pushable = true,
    }
end

function QuestieBridge:ScanParty()
    if NS.state.testMode or not NS.Compat.IsInDungeonParty() then
        return false
    end

    local modules = SafeImportQuestieModules()
    if not modules then
        return false
    end

    local remoteLogs = modules.QuestieComms and modules.QuestieComms.remoteQuestLogs
    if type(remoteLogs) ~= "table" then
        return false
    end

    local changed = false
    local foundByMember = {}

    -- Recorrer remoteQuestLogs[questID][playerName] de forma defensiva
    for questID, playersMap in pairs(remoteLogs) do
        if type(questID) == "number" and type(playersMap) == "table" then
            for remoteName in pairs(playersMap) do
                local normalized = NS.Compat.NormalizePlayerName(remoteName)
                if normalized and NS.state.partyMembers[normalized] and not NS.state.addonData[normalized] then
                    if not foundByMember[normalized] then
                        foundByMember[normalized] = {}
                    end
                    local resolved = ResolveQuestFromQuestie(questID, modules)
                    if resolved then
                        foundByMember[normalized][questID] = resolved
                    end
                end
            end
        end
    end

    for fullName in pairs(NS.state.partyMembers) do
        if not NS.state.addonData[fullName] and foundByMember[fullName] then
            local prev = NS.state.questieData[fullName]
            local newQuests = foundByMember[fullName]
            local prevSig = prev and NS.Core:BuildQuestsSignature(prev.quests) or ""
            local newSig = NS.Core:BuildQuestsSignature(newQuests)
            if not prev or prevSig ~= newSig then
                NS.state.questieData[fullName] = {
                    synced = true,
                    quests = newQuests,
                }
                changed = true
            end
        end
    end

    if changed then
        NS.Core:RefreshUI()
    end
    return changed
end

function QuestieBridge:HasMembersWithoutAddonSync()
    for fullName in pairs(NS.state.partyMembers) do
        if not NS.state.addonData[fullName] then
            return true
        end
    end
    return false
end

function QuestieBridge:EnsurePolling()
    if not self:IsAvailable() then
        self:StopPolling()
        return
    end
    if not NS.state.inParty or not self:HasMembersWithoutAddonSync() then
        self:StopPolling()
        return
    end
    if self.ticker then
        return
    end

    self.ticker = NS.Compat.NewTicker(self.POLL_INTERVAL, function()
        if not NS.state.inParty or NS.state.testMode or not QuestieBridge:HasMembersWithoutAddonSync() then
            QuestieBridge:StopPolling()
            return
        end
        QuestieBridge:ScanParty()
    end)
end

function QuestieBridge:StopPolling()
    if self.ticker and self.ticker.Cancel then
        self.ticker:Cancel()
    end
    self.ticker = nil
end
