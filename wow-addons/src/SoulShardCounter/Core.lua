local addonName, ns = ...

local SOUL_SHARD_ITEM_ID = 6265
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_Gem_Amethyst_02"

local displayFrame
local iconTexture
local countText
local pendingPositionUpdate = false

local eventFrame = CreateFrame("Frame")

local function GetAnchorFrame()
    return PlayerFrame or UIParent
end

local function UpdateIcon()
    if not iconTexture then
        return
    end
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(SOUL_SHARD_ITEM_ID)
    iconTexture:SetTexture(icon or FALLBACK_ICON)
end

local function UpdateCount()
    if not countText then
        return
    end

    local count = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(SOUL_SHARD_ITEM_ID)) or 0

    if issecretvalue and issecretvalue(count) then
        countText:SetText(count)
        countText:SetTextColor(1, 1, 1)
        return
    end

    countText:SetText(count)
    if count == 0 then
        countText:SetTextColor(1, 0.2, 0.2)
    else
        countText:SetTextColor(1, 1, 1)
    end
end

function ns.ApplyPosition()
    if not displayFrame or not ns.db then
        return
    end

    if InCombatLockdown() then
        pendingPositionUpdate = true
        eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end

    pendingPositionUpdate = false
    local anchor = GetAnchorFrame()
    displayFrame:ClearAllPoints()
    displayFrame:SetPoint("TOP", anchor, "BOTTOM", ns.db.offsetX, ns.db.offsetY)
end

function ns.ApplyLockState()
    if not displayFrame or not ns.db then
        return
    end

    local unlocked = not ns.db.locked
    displayFrame:EnableMouse(unlocked)
    displayFrame:SetMovable(unlocked)
end

local function CreateDisplayFrame()
    local anchor = GetAnchorFrame()

    displayFrame = CreateFrame("Frame", nil, anchor)
    displayFrame:SetSize(58, 24)
    displayFrame:SetClampedToScreen(true)
    displayFrame:RegisterForDrag("LeftButton")

    local background = displayFrame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0, 0, 0, 0.45)

    iconTexture = displayFrame:CreateTexture(nil, "ARTWORK")
    iconTexture:SetSize(18, 18)
    iconTexture:SetPoint("LEFT", displayFrame, "LEFT", 4, 0)
    iconTexture:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    countText = displayFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    countText:SetPoint("LEFT", iconTexture, "RIGHT", 5, 0)
    countText:SetPoint("RIGHT", displayFrame, "RIGHT", -4, 0)
    countText:SetJustifyH("CENTER")

    displayFrame:SetScript("OnDragStart", function(self)
        if ns.db.locked or InCombatLockdown() then
            return
        end
        self:StartMoving()
    end)

    displayFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()

        local parentAnchor = GetAnchorFrame()
        local frameCenterX = self:GetCenter()
        local frameTop = self:GetTop()
        local anchorCenterX = parentAnchor:GetCenter()
        local anchorBottom = parentAnchor:GetBottom()

        if frameCenterX and frameTop and anchorCenterX and anchorBottom then
            ns.SetPositionOffsets(frameCenterX - anchorCenterX, frameTop - anchorBottom)
        else
            ns.ApplyPosition()
        end
    end)

    displayFrame:SetScript("OnEnter", function(self)
        if ns.db.locked then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(ns.L["ADDON_TITLE"], 1, 1, 1)
        GameTooltip:AddLine(ns.L["DRAG_TOOLTIP"], nil, nil, nil, true)
        GameTooltip:Show()
    end)

    displayFrame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    UpdateIcon()
    ns.ApplyPosition()
    ns.ApplyLockState()
    UpdateCount()
end

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= addonName then
            return
        end

        self:UnregisterEvent("ADDON_LOADED")
        ns.InitDB()

        if UnitClassBase("player") ~= "WARLOCK" then
            return
        end

        ns.InitSettings()
        ns.InitSlashCommands()
        CreateDisplayFrame()

        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("BAG_UPDATE_DELAYED")
    elseif event == "PLAYER_ENTERING_WORLD" then
        UpdateIcon()
        UpdateCount()
    elseif event == "BAG_UPDATE_DELAYED" then
        UpdateCount()
    elseif event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        if pendingPositionUpdate then
            ns.ApplyPosition()
        end
    end
end)
