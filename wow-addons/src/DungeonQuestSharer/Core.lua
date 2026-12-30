local addonName, NS = ...

local Core = {}
NS.Core = Core

NS.state = {
    inParty = false,
    syncing = false,
    partyMembers = {},   -- [fullName] = { unit = "party1", fullName = "Name-Realm", displayName = "Name" }
    addonData = {},      -- [fullName] = { synced = true, quests = { [questID] = { questID, title, englishTitle, dungeon } } }
    questieData = {},    -- [fullName] = { synced = true, quests = { [questID] = { questID, title, englishTitle, dungeon } } }
    lastLocalSignature = "",
    testMode = false,
    testStep = 0,
}

local DEFAULT_DB = {
    whisperTemplate = nil, -- nil usa NS.L.WHISPER_TEMPLATE_EN
    framePoint = nil,      -- { point, relativePoint, x, y }
}

function NS:Print(msg)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(NS.L.ADDON_PREFIX_CHAT .. tostring(msg))
    elseif print then
        print(NS.L.ADDON_PREFIX_CHAT .. tostring(msg))
    end
end

function Core:InitDB()
    if type(DungeonQuestSharerDB) ~= "table" then
        DungeonQuestSharerDB = {}
    end
    for k, v in pairs(DEFAULT_DB) do
        if DungeonQuestSharerDB[k] == nil then
            DungeonQuestSharerDB[k] = v
        end
    end
    NS.db = DungeonQuestSharerDB
end

function Core:GetWhisperTemplate()
    if NS.db and type(NS.db.whisperTemplate) == "string" and NS.db.whisperTemplate ~= "" then
        return NS.db.whisperTemplate
    end
    return NS.L.WHISPER_TEMPLATE_EN
end

-- Escanea el registro de misiones del jugador local y devuelve únicamente las misiones
-- de mazmorra que el cliente marca como compartibles (C_QuestLog.IsPushableQuest).
function Core:ScanLocalShareableDungeonQuests()
    local results = {}
    if not C_QuestLog or not C_QuestLog.GetNumQuestLogEntries or not C_QuestLog.GetInfo then
        return results
    end

    local currentHeader = nil
    local numEntries = C_QuestLog.GetNumQuestLogEntries() or 0

    for i = 1, numEntries do
        local info = C_QuestLog.GetInfo(i)
        if info then
            if info.isHeader then
                currentHeader = info.title
            elseif info.questID and info.questID > 0 and not info.isHidden then
                local isDungeon = NS.Compat.IsDungeonQuestTag(info.questID)
                    or (currentHeader and NS.Dungeons:IsKnownDungeonName(currentHeader))

                if isDungeon and NS.Compat.IsPushableQuest(info.questID) then
                    local dungeonName = NS.Dungeons:ResolveDungeonName(nil, currentHeader)
                    local title = info.title or NS.Compat.GetQuestTitle(info.questID) or ("Quest #" .. tostring(info.questID))
                    results[info.questID] = {
                        questID = info.questID,
                        title = title,
                        dungeon = dungeonName,
                        pushable = true,
                    }
                end
            end
        end
    end

    return results
end

function Core:BuildQuestsSignature(questsMap)
    local ids = {}
    for questID in pairs(questsMap) do
        ids[#ids + 1] = questID
    end
    table.sort(ids)
    local parts = {}
    for _, questID in ipairs(ids) do
        local q = questsMap[questID]
        parts[#parts + 1] = tostring(questID) .. ":" .. tostring(q.dungeon or "") .. ":" .. tostring(q.title or "")
    end
    return table.concat(parts, "|")
end

-- Lógica pura y determinista para calcular los grupos de mazmorra y misiones compartibles.
-- Desacoplada de las APIs de WoW para permitir pruebas unitarias automatizadas.
function Core:ComputeGroupedQuests(partyMembers, addonData, questieData, isLocalOnQuestFn, isLocalCompletedFn)
    local questsByID = {}
    local syncedCount = 0
    local unsyncedCount = 0
    local totalMembers = 0

    isLocalOnQuestFn = isLocalOnQuestFn or NS.Compat.IsOnQuest
    isLocalCompletedFn = isLocalCompletedFn or NS.Compat.IsQuestCompleted

    for fullName, member in pairs(partyMembers or {}) do
        totalMembers = totalMembers + 1
        local source = nil
        local record = addonData and addonData[fullName]
        if record and record.synced then
            source = "addon"
            syncedCount = syncedCount + 1
        else
            record = questieData and questieData[fullName]
            if record and record.synced then
                source = "questie"
                syncedCount = syncedCount + 1
            else
                unsyncedCount = unsyncedCount + 1
            end
        end

        if record and record.quests then
            for questID, qData in pairs(record.quests) do
                local numericID = tonumber(questID) or questID
                local skip = isLocalOnQuestFn(numericID) or isLocalCompletedFn(numericID)
                if not skip then
                    local entry = questsByID[numericID]
                    if not entry then
                        entry = {
                            questID = numericID,
                            title = qData.title or ("Quest #" .. tostring(numericID)),
                            englishTitle = qData.englishTitle,
                            dungeonName = qData.dungeon or NS.L.UNKNOWN_DUNGEON,
                            holdersMap = {},
                            holders = {},
                        }
                        questsByID[numericID] = entry
                    else
                        -- Priorizar datos de Capa A (addon) para nombre de mazmorra y título
                        if source == "addon" then
                            if qData.dungeon and qData.dungeon ~= "" then
                                entry.dungeonName = qData.dungeon
                            end
                            if qData.title and qData.title ~= "" then
                                entry.title = qData.title
                            end
                        end
                        if not entry.englishTitle and qData.englishTitle then
                            entry.englishTitle = qData.englishTitle
                        end
                    end

                    if not entry.holdersMap[fullName] then
                        local holder = {
                            fullName = fullName,
                            displayName = member.displayName or NS.Compat.GetDisplayName(fullName),
                            source = source,
                        }
                        entry.holdersMap[fullName] = holder
                        entry.holders[#entry.holders + 1] = holder
                    end
                end
            end
        end
    end

    -- Agrupar por mazmorra
    local dungeonsMap = {}
    local dungeonList = {}

    for _, quest in pairs(questsByID) do
        table.sort(quest.holders, function(a, b)
            return a.displayName:lower() < b.displayName:lower()
        end)
        quest.holdersMap = nil

        local dName = quest.dungeonName or NS.L.UNKNOWN_DUNGEON
        local group = dungeonsMap[dName]
        if not group then
            group = {
                dungeonName = dName,
                quests = {},
            }
            dungeonsMap[dName] = group
            dungeonList[#dungeonList + 1] = group
        end
        group.quests[#group.quests + 1] = quest
    end

    table.sort(dungeonList, function(a, b)
        return a.dungeonName:lower() < b.dungeonName:lower()
    end)

    for _, group in ipairs(dungeonList) do
        table.sort(group.quests, function(a, b)
            if a.title:lower() == b.title:lower() then
                return tostring(a.questID) < tostring(b.questID)
            end
            return a.title:lower() < b.title:lower()
        end)
    end

    return dungeonList, {
        totalMembers = totalMembers,
        syncedCount = syncedCount,
        unsyncedCount = unsyncedCount,
    }
end

function Core:GetCurrentGroupedQuests()
    return self:ComputeGroupedQuests(
        NS.state.partyMembers,
        NS.state.addonData,
        NS.state.questieData,
        NS.state.testMode and function() return false end or NS.Compat.IsOnQuest,
        NS.state.testMode and function() return false end or NS.Compat.IsQuestCompleted
    )
end

function Core:RefreshUI()
    if NS.MainFrame and NS.MainFrame.Refresh then
        NS.MainFrame:Refresh()
    end
end

function Core:ClearPartyState()
    NS.state.inParty = false
    NS.state.syncing = false
    NS.state.partyMembers = {}
    NS.state.addonData = {}
    NS.state.questieData = {}
    NS.state.lastLocalSignature = ""
    if NS.Comms and NS.Comms.ClearReassembly then
        NS.Comms:ClearReassembly()
    end
    if NS.QuestieBridge and NS.QuestieBridge.StopPolling then
        NS.QuestieBridge:StopPolling()
    end
end

function Core:UpdatePartyRoster(showWindowIfNewGroup)
    if NS.state.testMode then
        return
    end

    if not NS.Compat.IsInDungeonParty() then
        local wasInParty = NS.state.inParty
        self:ClearPartyState()
        if wasInParty and NS.MainFrame and NS.MainFrame.Hide then
            NS.MainFrame:Hide()
        else
            self:RefreshUI()
        end
        return
    end

    local wasInParty = NS.state.inParty
    NS.state.inParty = true

    local previousMembers = NS.state.partyMembers
    local currentMembers = {}
    local newMemberDetected = false
    local memberRemoved = false

    local numSubgroup = (GetNumSubgroupMembers and GetNumSubgroupMembers()) or 0
    local hasUnknownUnit = false
    for i = 1, numSubgroup do
        local unit = "party" .. i
        local fullName = NS.Compat.GetUnitFullNameNormalized(unit)
        if fullName then
            currentMembers[fullName] = {
                unit = unit,
                fullName = fullName,
                displayName = NS.Compat.GetDisplayName(fullName),
            }
            if not previousMembers[fullName] then
                newMemberDetected = true
            end
        elseif UnitExists and UnitExists(unit) then
            hasUnknownUnit = true
        end
    end

    if hasUnknownUnit then
        NS.Compat.After(0.5, function()
            if NS.state.inParty and not NS.state.testMode then
                Core:UpdatePartyRoster(false)
            end
        end)
    end

    -- Purgar inmediatamente los datos de jugadores que salieron del grupo
    for oldFullName in pairs(previousMembers) do
        if not currentMembers[oldFullName] then
            memberRemoved = true
            NS.state.addonData[oldFullName] = nil
            NS.state.questieData[oldFullName] = nil
            if NS.Comms and NS.Comms.ClearSender then
                NS.Comms:ClearSender(oldFullName)
            end
        end
    end

    NS.state.partyMembers = currentMembers

    if showWindowIfNewGroup or (not wasInParty) then
        NS.state.syncing = true
        if NS.MainFrame and NS.MainFrame.Show then
            NS.MainFrame:Show()
        end
        NS.Compat.After(1.8, function()
            if NS.state.syncing then
                NS.state.syncing = false
                Core:RefreshUI()
            end
        end)
    end

    if newMemberDetected or not wasInParty then
        if NS.Comms and NS.Comms.RequestGroupSync then
            NS.Comms:RequestGroupSync(true)
        end
        if NS.QuestieBridge and NS.QuestieBridge.ScanParty then
            NS.QuestieBridge:ScanParty()
            NS.QuestieBridge:EnsurePolling()
        end
    elseif memberRemoved then
        if NS.QuestieBridge and NS.QuestieBridge.EnsurePolling then
            NS.QuestieBridge:EnsurePolling()
        end
    end

    self:RefreshUI()
end

function Core:OnLocalQuestLogChanged()
    if NS.state.testMode then
        return
    end
    if not NS.state.inParty then
        return
    end

    -- Refrescar inmediatamente la UI local por si aceptamos o completamos una misión
    self:RefreshUI()

    -- Re-emitir al grupo solo si cambiaron nuestras misiones compartibles de mazmorra
    local localQuests = self:ScanLocalShareableDungeonQuests()
    local signature = self:BuildQuestsSignature(localQuests)
    if signature ~= NS.state.lastLocalSignature then
        NS.state.lastLocalSignature = signature
        if NS.Comms and NS.Comms.ScheduleBroadcastLocalQuests then
            NS.Comms:ScheduleBroadcastLocalQuests()
        end
    end
end

function Core:ForceRefresh()
    if NS.state.testMode then
        self:RefreshUI()
        return
    end
    if not NS.Compat.IsInDungeonParty() then
        NS:Print(NS.L.MSG_NOT_IN_GROUP)
        self:RefreshUI()
        return
    end

    NS:Print(NS.L.MSG_REFRESHED)
    NS.state.syncing = true
    self:RefreshUI()

    if NS.Comms and NS.Comms.RequestGroupSync then
        NS.Comms:RequestGroupSync(true)
    end
    if NS.QuestieBridge and NS.QuestieBridge.ScanParty then
        NS.QuestieBridge:ScanParty()
    end

    NS.Compat.After(1.5, function()
        NS.state.syncing = false
        Core:RefreshUI()
    end)
end

-- ============================================================================
-- Modo de simulación (/dqs test) para verificar todo el flujo en solitario
-- ============================================================================
Core.TEST_STEPS_TOTAL = 5

function Core:StopTestMode()
    if not NS.state.testMode then
        return
    end
    NS.state.testMode = false
    NS.state.testStep = 0
    self:ClearPartyState()
    if NS.Compat.IsInDungeonParty() then
        self:UpdatePartyRoster(false)
    elseif NS.MainFrame and NS.MainFrame.Hide then
        NS.MainFrame:Hide()
    end
    NS:Print("Modo simulación desactivado.")
end

function Core:AdvanceTestMode()
    NS.state.testMode = true
    NS.state.testStep = (NS.state.testStep % self.TEST_STEPS_TOTAL) + 1
    NS.state.inParty = true
    NS.state.syncing = false

    local step = NS.state.testStep
    if step == 1 then
        -- Paso 1: 3 en grupo (tú + 2 compañeros), nadie tiene misiones compartibles
        NS.state.partyMembers = {
            ["Jugador1-Forever"] = { unit = "party1", fullName = "Jugador1-Forever", displayName = "Jugador1" },
            ["Jugador2-Forever"] = { unit = "party2", fullName = "Jugador2-Forever", displayName = "Jugador2" },
        }
        NS.state.addonData = {
            ["Jugador1-Forever"] = { synced = true, quests = {} },
            ["Jugador2-Forever"] = { synced = true, quests = {} },
        }
        NS.state.questieData = {}
        NS:Print("Simulación paso 1/5: Grupo de 3 jugadores sin misiones compartibles.")
    elseif step == 2 then
        -- Paso 2: Entra Jugador4 con 2 misiones de mazmorras distintas
        NS.state.partyMembers["Jugador4-Forever"] = { unit = "party3", fullName = "Jugador4-Forever", displayName = "Jugador4" }
        NS.state.addonData["Jugador4-Forever"] = {
            synced = true,
            quests = {
                [166] = { questID = 166, title = "The Defias Brotherhood", englishTitle = "The Defias Brotherhood", dungeon = "The Deadmines" },
                [9001] = { questID = 9001, title = "Echoes of the Thanes", englishTitle = "Echoes of the Thanes", dungeon = "Hall of Thanes" },
            },
        }
        NS:Print("Simulación paso 2/5: Se une Jugador4 con misiones en The Deadmines y Hall of Thanes.")
    elseif step == 3 then
        -- Paso 3: Jugador1 también tiene "The Defias Brotherhood" (clic derecho muestra 2 jugadores)
        NS.state.addonData["Jugador1-Forever"] = {
            synced = true,
            quests = {
                [166] = { questID = 166, title = "The Defias Brotherhood", englishTitle = "The Defias Brotherhood", dungeon = "The Deadmines" },
                [214] = { questID = 214, title = "Red Silk Bandanas", englishTitle = "Red Silk Bandanas", dungeon = "The Deadmines" },
            },
        }
        NS:Print("Simulación paso 3/5: Jugador1 y Jugador4 comparten 'The Defias Brotherhood'. Haz clic derecho sobre ella.")
    elseif step == 4 then
        -- Paso 4: Jugador4 abandona el grupo
        NS.state.partyMembers["Jugador4-Forever"] = nil
        NS.state.addonData["Jugador4-Forever"] = nil
        NS:Print("Simulación paso 4/5: Jugador4 abandona el grupo; desaparece Hall of Thanes y queda solo Jugador1.")
    elseif step == 5 then
        -- Paso 5: Jugador1 ya no tiene misiones -> vuelve automáticamente al estado vacío
        NS.state.addonData["Jugador1-Forever"] = { synced = true, quests = {} }
        NS:Print("Simulación paso 5/5: Nadie tiene misiones -> vuelve al estado vacío.")
    end

    if NS.MainFrame and NS.MainFrame.Show then
        NS.MainFrame:Show()
    end
    self:RefreshUI()
end

-- ============================================================================
-- Registro de eventos en WoW (solo si CreateFrame existe; permite tests fuera de WoW)
-- ============================================================================
if CreateFrame then
    local eventFrame = CreateFrame("Frame")
    NS.eventFrame = eventFrame

    eventFrame:RegisterEvent("ADDON_LOADED")
    eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    eventFrame:RegisterEvent("GROUP_JOINED")
    eventFrame:RegisterEvent("GROUP_LEFT")
    eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
    eventFrame:RegisterEvent("QUEST_LOG_UPDATE")
    eventFrame:RegisterEvent("QUEST_ACCEPTED")
    eventFrame:RegisterEvent("QUEST_REMOVED")
    eventFrame:RegisterEvent("QUEST_TURNED_IN")
    eventFrame:RegisterEvent("CHAT_MSG_ADDON")

    eventFrame:SetScript("OnEvent", function(_, event, ...)
        if event == "ADDON_LOADED" then
            local loadedName = ...
            if loadedName == addonName then
                Core:InitDB()
                if NS.Comms and NS.Comms.Init then
                    NS.Comms:Init()
                end
                if NS.MainFrame and NS.MainFrame.Init then
                    NS.MainFrame:Init()
                end
            end
        elseif event == "PLAYER_ENTERING_WORLD" then
            if NS.Compat.IsInDungeonParty() then
                Core:UpdatePartyRoster(false)
            end
        elseif event == "GROUP_JOINED" then
            Core:UpdatePartyRoster(true)
        elseif event == "GROUP_LEFT" then
            Core:UpdatePartyRoster(false)
        elseif event == "GROUP_ROSTER_UPDATE" then
            Core:UpdatePartyRoster(false)
        elseif event == "QUEST_LOG_UPDATE" or event == "QUEST_ACCEPTED" or event == "QUEST_REMOVED" or event == "QUEST_TURNED_IN" then
            Core:OnLocalQuestLogChanged()
        elseif event == "CHAT_MSG_ADDON" then
            if NS.Comms and NS.Comms.OnAddonMessage then
                NS.Comms:OnAddonMessage(...)
            end
        end
    end)
end
