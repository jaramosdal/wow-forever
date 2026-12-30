local _, NS = ...

local Comms = {}
NS.Comms = Comms

Comms.PREFIX = "DQS1"
Comms.MAX_PAYLOAD_BYTES = 210 -- Margen seguro bajo el límite de 255 bytes de WoW
Comms.BROADCAST_DEBOUNCE = 1.2
Comms.HELLO_COOLDOWN = 2.0

Comms.seq = 0
Comms.reassembly = {}       -- [senderFullName] = { seq = N, total = T, parts = { [i] = str } }
Comms.pendingBroadcast = false
Comms.lastHelloReply = 0

function Comms:Init()
    NS.Compat.RegisterAddonPrefix(self.PREFIX)
end

function Comms:ClearReassembly()
    self.reassembly = {}
end

function Comms:ClearSender(fullName)
    if fullName then
        self.reassembly[fullName] = nil
    end
end

function Comms.SanitizeField(text)
    if not text then
        return ""
    end
    local clean = tostring(text)
    clean = clean:gsub("[~;|%c]", " ")
    clean = clean:gsub("%s+", " ")
    clean = clean:match("^%s*(.-)%s*$") or ""
    return clean
end

-- Serializa un mapa { [questID] = { questID, dungeon, title } } en una lista de
-- mensajes listos para enviar por SendAddonMessage (con fragmentación automática).
function Comms:SerializeQuestsToMessages(questsMap, seqNumber)
    local ids = {}
    for questID in pairs(questsMap or {}) do
        ids[#ids + 1] = questID
    end
    table.sort(ids)

    if #ids == 0 then
        return { "E" }
    end

    local encodedEntries = {}
    for _, questID in ipairs(ids) do
        local q = questsMap[questID]
        local dungeon = self.SanitizeField(q.dungeon)
        local title = self.SanitizeField(q.title)
        local entry = tostring(questID) .. "~" .. dungeon .. "~" .. title

        -- Garantizar que ninguna entrada individual supera MAX_PAYLOAD_BYTES
        if #entry > self.MAX_PAYLOAD_BYTES then
            local prefixLen = #tostring(questID) + 2 + #dungeon
            local maxTitleLen = math.max(10, self.MAX_PAYLOAD_BYTES - prefixLen)
            title = title:sub(1, maxTitleLen)
            entry = tostring(questID) .. "~" .. dungeon .. "~" .. title
        end
        encodedEntries[#encodedEntries + 1] = entry
    end

    local chunks = {}
    local current = ""
    for _, entry in ipairs(encodedEntries) do
        if current == "" then
            current = entry
        elseif (#current + 1 + #entry) <= self.MAX_PAYLOAD_BYTES then
            current = current .. ";" .. entry
        else
            chunks[#chunks + 1] = current
            current = entry
        end
    end
    if current ~= "" then
        chunks[#chunks + 1] = current
    end

    local total = #chunks
    local seq = seqNumber or 1
    local messages = {}
    for part = 1, total do
        messages[part] = string.format("S|%d|%d/%d|%s", seq, part, total, chunks[part])
    end
    return messages
end

function Comms:DeserializePayload(payload)
    local quests = {}
    if not payload or payload == "" then
        return quests
    end

    for entry in payload:gmatch("[^;]+") do
        local idStr, dungeon, title = entry:match("^([^~]+)~([^~]*)~(.*)$")
        local questID = tonumber(idStr)
        if questID and questID > 0 then
            quests[questID] = {
                questID = questID,
                dungeon = (dungeon and dungeon ~= "") and dungeon or NS.L.UNKNOWN_DUNGEON,
                title = (title and title ~= "") and title or ("Quest #" .. tostring(questID)),
                pushable = true,
            }
        end
    end
    return quests
end

function Comms:BroadcastLocalQuests()
    if NS.state.testMode or not NS.Compat.IsInDungeonParty() then
        return
    end

    local localQuests = NS.Core:ScanLocalShareableDungeonQuests()
    NS.state.lastLocalSignature = NS.Core:BuildQuestsSignature(localQuests)

    self.seq = self.seq + 1
    local messages = self:SerializeQuestsToMessages(localQuests, self.seq)
    for _, msg in ipairs(messages) do
        NS.Compat.SendAddonMessage(self.PREFIX, msg, "PARTY")
    end
end

function Comms:ScheduleBroadcastLocalQuests()
    if self.pendingBroadcast then
        return
    end
    self.pendingBroadcast = true
    NS.Compat.After(self.BROADCAST_DEBOUNCE, function()
        Comms.pendingBroadcast = false
        Comms:BroadcastLocalQuests()
    end)
end

function Comms:RequestGroupSync(alsoSendOwn)
    if NS.state.testMode or not NS.Compat.IsInDungeonParty() then
        return
    end
    NS.Compat.SendAddonMessage(self.PREFIX, "H", "PARTY")
    if alsoSendOwn then
        NS.Compat.After(0.35, function()
            Comms:BroadcastLocalQuests()
        end)
    end
end

function Comms:HandleIncomingMessage(senderFullName, message)
    if not senderFullName or not message or message == "" then
        return false
    end

    local localPlayer = NS.Compat.GetLocalPlayerFullName()
    if localPlayer and senderFullName:lower() == localPlayer:lower() then
        return false
    end

    -- Ignorar mensajes de alguien que no pertenece al grupo actual
    if not NS.state.partyMembers[senderFullName] then
        return false
    end

    if message == "H" then
        local now = NS.Compat.GetTime()
        if (now - self.lastHelloReply) >= self.HELLO_COOLDOWN then
            self.lastHelloReply = now
            self:ScheduleBroadcastLocalQuests()
        end
        return true
    elseif message == "E" then
        self.reassembly[senderFullName] = nil
        NS.state.addonData[senderFullName] = {
            synced = true,
            quests = {},
        }
        NS.Core:RefreshUI()
        return true
    end

    local seqStr, partStr, totalStr, payload = message:match("^S|(%d+)|(%d+)/(%d+)|(.*)$")
    local seq = tonumber(seqStr)
    local part = tonumber(partStr)
    local total = tonumber(totalStr)

    if not seq or not part or not total or part < 1 or part > total then
        return false
    end

    local buf = self.reassembly[senderFullName]
    if not buf or buf.seq ~= seq or buf.total ~= total then
        buf = {
            seq = seq,
            total = total,
            parts = {},
            received = 0,
        }
        self.reassembly[senderFullName] = buf
    end

    if not buf.parts[part] then
        buf.received = buf.received + 1
    end
    buf.parts[part] = payload

    if buf.received == buf.total then
        local ordered = {}
        for i = 1, buf.total do
            ordered[i] = buf.parts[i] or ""
        end
        local fullPayload = table.concat(ordered, ";")
        self.reassembly[senderFullName] = nil

        NS.state.addonData[senderFullName] = {
            synced = true,
            quests = self:DeserializePayload(fullPayload),
        }
        NS.Core:RefreshUI()
        return true
    end

    return true
end

function Comms:OnAddonMessage(prefix, message, channel, sender)
    if prefix ~= self.PREFIX then
        return
    end
    if channel ~= "PARTY" and channel ~= "INSTANCE_CHAT" then
        return
    end
    if NS.state.testMode or not NS.Compat.IsInDungeonParty() then
        return
    end

    local senderFullName = NS.Compat.NormalizePlayerName(sender)
    if not senderFullName then
        return
    end

    self:HandleIncomingMessage(senderFullName, message)
end
