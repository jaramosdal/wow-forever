local _, NS = ...

local MainFrame = {}
NS.MainFrame = MainFrame

local FRAME_WIDTH = 340
local FRAME_HEIGHT = 360
local HEADER_HEIGHT = 24
local QUEST_ROW_HEIGHT = 24

MainFrame.frame = nil
MainFrame.headerPool = {}
MainFrame.questPool = {}

local function AcquireHeaderRow(parent, index)
    local row = MainFrame.headerPool[index]
    if not row then
        row = CreateFrame("Frame", nil, parent)
        row:SetHeight(HEADER_HEIGHT)

        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(true)
        bg:SetColorTexture(0.18, 0.14, 0.06, 0.65)
        row.bg = bg

        local text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        text:SetPoint("LEFT", row, "LEFT", 8, 0)
        text:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
        row.text = text

        MainFrame.headerPool[index] = row
    end
    row:Show()
    return row
end

local function AcquireQuestRow(parent, index)
    local row = MainFrame.questPool[index]
    if not row then
        row = CreateFrame("Button", nil, parent)
        row:SetHeight(QUEST_ROW_HEIGHT)
        row:RegisterForClicks("RightButtonUp")

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(true)
        hl:SetColorTexture(1, 0.85, 0.25, 0.18)

        local title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        title:SetPoint("LEFT", row, "LEFT", 16, 0)
        title:SetPoint("RIGHT", row, "RIGHT", -105, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        row.title = title

        local holdersText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        holdersText:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        holdersText:SetWidth(95)
        holdersText:SetJustifyH("RIGHT")
        holdersText:SetWordWrap(false)
        row.holdersText = holdersText

        row:SetScript("OnClick", function(self, button)
            if button == "RightButton" and self.questData then
                NS.ContextMenu:OpenQuestMenu(self, self.questData)
            end
        end)

        row:SetScript("OnEnter", function(self)
            if not self.questData or not GameTooltip then
                return
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.questData.title or "", 1, 0.82, 0)
            if self.questData.dungeonName then
                GameTooltip:AddLine(self.questData.dungeonName, 0.7, 0.7, 0.7)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(NS.L.HOLDERS_TOOLTIP_TITLE, 1, 1, 1)
            for _, holder in ipairs(self.questData.holders or {}) do
                GameTooltip:AddLine(" - " .. (holder.displayName or holder.fullName), 0.3, 0.9, 0.4)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(NS.L.RIGHT_CLICK_HINT, 0.4, 0.8, 1.0)
            GameTooltip:Show()
        end)

        row:SetScript("OnLeave", function()
            if GameTooltip then
                GameTooltip:Hide()
            end
        end)

        MainFrame.questPool[index] = row
    end
    row:Show()
    return row
end

local function HideUnusedRows(pool, fromIndex)
    for i = fromIndex, #pool do
        pool[i]:Hide()
        pool[i].questData = nil
    end
end

function MainFrame:SavePosition()
    if not self.frame or not NS.db then
        return
    end
    local point, _, relativePoint, x, y = self.frame:GetPoint(1)
    NS.db.framePoint = {
        point = point,
        relativePoint = relativePoint,
        x = x,
        y = y,
    }
end

function MainFrame:RestorePosition()
    if not self.frame then
        return
    end
    self.frame:ClearAllPoints()
    if NS.db and type(NS.db.framePoint) == "table" and NS.db.framePoint.point then
        local p = NS.db.framePoint
        self.frame:SetPoint(p.point, UIParent, p.relativePoint or p.point, p.x or 0, p.y or 0)
    else
        self.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    end
end

function MainFrame:Init()
    if self.frame or not CreateFrame then
        return
    end

    local frame = CreateFrame("Frame", "DungeonQuestSharerFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(f) f:StartMoving() end)
    frame:SetScript("OnDragStop", function(f)
        f:StopMovingOrSizing()
        MainFrame:SavePosition()
    end)

    if frame.TitleText then
        frame.TitleText:SetText(NS.L.WINDOW_TITLE)
    end

    -- Botón de refrescar manual
    local refreshBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    refreshBtn:SetSize(82, 20)
    refreshBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -28, -28)
    refreshBtn:SetText(NS.L.BUTTON_REFRESH)
    refreshBtn:SetScript("OnClick", function()
        NS.Core:ForceRefresh()
    end)
    frame.refreshBtn = refreshBtn

    -- Área de desplazamiento
    local scrollFrame = CreateFrame("ScrollFrame", "DungeonQuestSharerScrollFrame", frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -54)
    scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -32, 34)
    frame.scrollFrame = scrollFrame

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetWidth(FRAME_WIDTH - 48)
    content:SetHeight(1)
    scrollFrame:SetScrollChild(content)
    frame.content = content

    -- Texto de estado vacío / sincronizando
    local emptyText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    emptyText:SetPoint("CENTER", scrollFrame, "CENTER", 0, 10)
    emptyText:SetWidth(FRAME_WIDTH - 64)
    emptyText:SetJustifyH("CENTER")
    emptyText:SetText(NS.L.EMPTY_STATE)
    frame.emptyText = emptyText

    -- Pie de estado (sincronización / modo simulación)
    local footerText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    footerText:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, 10)
    footerText:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -14, 10)
    footerText:SetJustifyH("LEFT")
    footerText:SetWordWrap(false)
    frame.footerText = footerText

    self.frame = frame
    self:RestorePosition()
    frame:Hide()

    self:RegisterSlashCommands()
end

function MainFrame:Show()
    if not self.frame then
        self:Init()
    end
    if self.frame then
        self.frame:Show()
        self:Refresh()
    end
end

function MainFrame:Hide()
    if self.frame then
        self.frame:Hide()
    end
end

function MainFrame:Toggle()
    if not self.frame then
        self:Init()
    end
    if self.frame then
        if self.frame:IsShown() then
            self.frame:Hide()
        else
            self.frame:Show()
            self:Refresh()
        end
    end
end

function MainFrame:Refresh()
    if not self.frame then
        return
    end

    local content = self.frame.content
    local emptyText = self.frame.emptyText
    local footerText = self.frame.footerText
    local contentWidth = content:GetWidth()
    if not contentWidth or contentWidth < 100 then
        contentWidth = FRAME_WIDTH - 48
        content:SetWidth(contentWidth)
    end

    if not NS.state.inParty and not NS.state.testMode then
        HideUnusedRows(self.headerPool, 1)
        HideUnusedRows(self.questPool, 1)
        content:SetHeight(1)
        emptyText:SetText(NS.L.NOT_IN_PARTY_STATE)
        emptyText:Show()
        footerText:SetText("")
        return
    end

    local dungeonList, stats = NS.Core:GetCurrentGroupedQuests()
    local headerIdx = 0
    local questIdx = 0
    local yOffset = 0

    for _, group in ipairs(dungeonList) do
        headerIdx = headerIdx + 1
        local hRow = AcquireHeaderRow(content, headerIdx)
        hRow:ClearAllPoints()
        hRow:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -yOffset)
        hRow:SetWidth(contentWidth)
        hRow.text:SetText(string.format("%s %s", group.dungeonName, string.format(NS.L.QUEST_COUNT_FMT, #group.quests)))
        yOffset = yOffset + HEADER_HEIGHT + 2

        for _, quest in ipairs(group.quests) do
            questIdx = questIdx + 1
            local qRow = AcquireQuestRow(content, questIdx)
            qRow:ClearAllPoints()
            qRow:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -yOffset)
            qRow:SetWidth(contentWidth)
            qRow.questData = quest
            qRow.title:SetText(quest.title)

            local names = {}
            for _, holder in ipairs(quest.holders) do
                names[#names + 1] = holder.displayName
            end
            qRow.holdersText:SetText(table.concat(names, ", "))

            yOffset = yOffset + QUEST_ROW_HEIGHT
        end

        yOffset = yOffset + 6
    end

    HideUnusedRows(self.headerPool, headerIdx + 1)
    HideUnusedRows(self.questPool, questIdx + 1)
    content:SetHeight(math.max(1, yOffset))

    if #dungeonList == 0 then
        if NS.state.syncing then
            emptyText:SetText(NS.L.SYNCING_STATE)
        else
            emptyText:SetText(NS.L.EMPTY_STATE)
        end
        emptyText:Show()
    else
        emptyText:Hide()
    end

    if NS.state.testMode then
        footerText:SetText(string.format(NS.L.TEST_MODE_FOOTER, NS.state.testStep, NS.Core.TEST_STEPS_TOTAL))
    elseif stats.unsyncedCount > 0 then
        footerText:SetText(string.format(NS.L.UNSYNCED_FOOTER, stats.unsyncedCount))
    else
        footerText:SetText(string.format(NS.L.ALL_SYNCED_FOOTER, stats.syncedCount))
    end
end

function MainFrame:RegisterSlashCommands()
    SLASH_DUNGEONQUESTSHARER1 = "/dqs"
    SLASH_DUNGEONQUESTSHARER2 = "/dungeonquestsharer"
    SlashCmdList["DUNGEONQUESTSHARER"] = function(msg)
        local cmd = (msg or ""):lower():match("^%s*(.-)%s*$")
        if cmd == "" then
            MainFrame:Toggle()
        elseif cmd == "refresh" or cmd == "sync" then
            NS.Core:ForceRefresh()
        elseif cmd == "test" then
            NS.Core:AdvanceTestMode()
        elseif cmd == "test off" or cmd == "test stop" then
            NS.Core:StopTestMode()
        else
            NS:Print(NS.L.CMD_HELP)
        end
    end
end
