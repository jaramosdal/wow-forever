local _, NS = ...

local Compat = {}
NS.Compat = Compat

function Compat.GetTime()
    if GetTime then
        return GetTime()
    end
    return os and os.time and os.time() or 0
end

function Compat.SendChat(message, chatType, language, target)
    if C_ChatInfo and C_ChatInfo.SendChatMessage then
        return C_ChatInfo.SendChatMessage(message, chatType, language, target)
    elseif SendChatMessage then
        return SendChatMessage(message, chatType, language, target)
    end
    return false
end

function Compat.RegisterAddonPrefix(prefix)
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        return C_ChatInfo.RegisterAddonMessagePrefix(prefix)
    elseif RegisterAddonMessagePrefix then
        return RegisterAddonMessagePrefix(prefix)
    end
    return false
end

function Compat.SendAddonMessage(prefix, message, channel, target)
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        return C_ChatInfo.SendAddonMessage(prefix, message, channel, target)
    elseif SendAddonMessage then
        return SendAddonMessage(prefix, message, channel, target)
    end
    return false
end

function Compat.IsInDungeonParty()
    if not IsInGroup then
        return false
    end
    if not IsInGroup() then
        return false
    end
    if IsInRaid and IsInRaid() then
        return false
    end
    return true
end

function Compat.GetLocalRealmNormalized()
    if GetNormalizedRealmName then
        local realm = GetNormalizedRealmName()
        if realm and realm ~= "" then
            return realm
        end
    end
    if GetRealmName then
        local realm = GetRealmName()
        if realm and realm ~= "" then
            return (realm:gsub("[%s%-]", ""))
        end
    end
    return ""
end

function Compat.NormalizePlayerName(name, realm)
    if not name or name == "" then
        return nil
    end

    local baseName, parsedRealm = name:match("^([^%-]+)%-(.+)$")
    if baseName then
        name = baseName
        realm = parsedRealm
    end

    if not realm or realm == "" then
        realm = Compat.GetLocalRealmNormalized()
    else
        realm = realm:gsub("[%s%-]", "")
    end

    if realm and realm ~= "" then
        return name .. "-" .. realm
    end
    return name
end

function Compat.GetDisplayName(fullName)
    if not fullName or fullName == "" then
        return ""
    end
    local name, realm = fullName:match("^([^%-]+)%-(.+)$")
    if not name then
        return fullName
    end
    local localRealm = Compat.GetLocalRealmNormalized()
    if localRealm ~= "" and realm:lower() == localRealm:lower() then
        return name
    end
    return fullName
end

function Compat.GetUnitFullNameNormalized(unit)
    if not UnitExists or not UnitExists(unit) then
        return nil
    end
    local name, realm
    if UnitFullName then
        name, realm = UnitFullName(unit)
    elseif UnitName then
        name, realm = UnitName(unit)
    end
    if not name or name == "" or name == "Unknown" or (UNKNOWNOBJECT and name == UNKNOWNOBJECT) then
        return nil
    end
    return Compat.NormalizePlayerName(name, realm)
end

function Compat.GetLocalPlayerFullName()
    return Compat.GetUnitFullNameNormalized("player")
end

function Compat.IsDungeonQuestTag(questID)
    if not questID or questID <= 0 then
        return false
    end
    if C_QuestLog and C_QuestLog.GetQuestTagInfo then
        local tagInfo = C_QuestLog.GetQuestTagInfo(questID)
        if tagInfo and tagInfo.tagID and Enum and Enum.QuestTag then
            if tagInfo.tagID == Enum.QuestTag.Dungeon or tagInfo.tagID == Enum.QuestTag.Heroic then
                return true
            end
        end
        if tagInfo and tagInfo.tagName then
            local lower = tagInfo.tagName:lower()
            if lower == "dungeon" or lower == "mazmorra" or lower == "heroic" or lower == "heroica" then
                return true
            end
        end
    end
    return false
end

function Compat.IsOnQuest(questID)
    if not questID or questID <= 0 then
        return false
    end
    if C_QuestLog and C_QuestLog.IsOnQuest then
        return C_QuestLog.IsOnQuest(questID) and true or false
    end
    return false
end

function Compat.IsQuestCompleted(questID)
    if not questID or questID <= 0 then
        return false
    end
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        return C_QuestLog.IsQuestFlaggedCompleted(questID) and true or false
    elseif IsQuestFlaggedCompleted then
        return IsQuestFlaggedCompleted(questID) and true or false
    end
    return false
end

function Compat.IsPushableQuest(questID)
    if not questID or questID <= 0 then
        return false
    end
    if C_QuestLog and C_QuestLog.IsPushableQuest then
        return C_QuestLog.IsPushableQuest(questID) and true or false
    end
    return false
end

function Compat.GetQuestTitle(questID)
    if not questID or questID <= 0 then
        return nil
    end
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local title = C_QuestLog.GetTitleForQuestID(questID)
        if title and title ~= "" then
            return title
        end
    end
    return nil
end

function Compat.After(delay, callback)
    if C_Timer and C_Timer.After then
        return C_Timer.After(delay, callback)
    end
    callback()
end

function Compat.NewTicker(interval, callback)
    if C_Timer and C_Timer.NewTicker then
        return C_Timer.NewTicker(interval, callback)
    end
    return nil
end
