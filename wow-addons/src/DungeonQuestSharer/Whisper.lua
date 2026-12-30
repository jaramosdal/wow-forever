local _, NS = ...

local Whisper = {}
NS.Whisper = Whisper

Whisper.COOLDOWN_SECONDS = 10
Whisper.lastSent = {} -- [fullName .. ":" .. questID] = timestamp

function Whisper:FormatMessage(quest)
    local questName = (quest and (quest.englishTitle or quest.title)) or "Unknown Quest"
    local template = NS.Core:GetWhisperTemplate()
    local ok, formatted = pcall(string.format, template, questName)
    if ok and formatted then
        return formatted
    end
    return string.format(NS.L.WHISPER_TEMPLATE_EN, questName)
end

function Whisper:GetCooldownRemaining(fullName, questID)
    local key = tostring(fullName) .. ":" .. tostring(questID)
    local last = self.lastSent[key]
    if not last then
        return 0
    end
    local elapsed = NS.Compat.GetTime() - last
    local remaining = self.COOLDOWN_SECONDS - elapsed
    if remaining > 0 then
        return remaining
    end
    return 0
end

function Whisper:RequestQuest(quest, holder)
    if not quest or not holder or not holder.fullName then
        return false, "invalid"
    end

    local displayName = holder.displayName or NS.Compat.GetDisplayName(holder.fullName)
    local message = self:FormatMessage(quest)

    -- En modo simulación (/dqs test), nunca se envía un susurro real
    if NS.state.testMode then
        NS:Print(string.format(NS.L.MSG_WHISPER_PREVIEW, displayName, message))
        return true, "preview"
    end

    if not NS.Compat.IsInDungeonParty() then
        NS:Print(NS.L.MSG_NOT_IN_GROUP)
        return false, "not_in_group"
    end

    if not NS.state.partyMembers[holder.fullName] then
        NS:Print(string.format(NS.L.MSG_PLAYER_LEFT, displayName))
        NS.Core:RefreshUI()
        return false, "player_left"
    end

    local remaining = self:GetCooldownRemaining(holder.fullName, quest.questID)
    if remaining > 0 then
        NS:Print(string.format(NS.L.MSG_WHISPER_COOLDOWN, math.ceil(remaining), displayName))
        return false, "cooldown"
    end

    local key = tostring(holder.fullName) .. ":" .. tostring(quest.questID)
    self.lastSent[key] = NS.Compat.GetTime()

    -- Se ejecuta directamente en el callback del clic (evento de hardware válido)
    NS.Compat.SendChat(message, "WHISPER", nil, holder.fullName)
    NS:Print(string.format(NS.L.MSG_WHISPER_SENT, displayName, quest.title or ""))
    return true, "sent"
end
