local _, ns = ...

local DEFAULTS = {
    schemaVersion = 1,
    locked = true,
    offsetX = 0,
    offsetY = -4,
}

local OFFSET_MIN = -300
local OFFSET_MAX = 300

local settingsControls = {}

local function Clamp(value, minValue, maxValue)
    if value < minValue then
        return minValue
    end
    if value > maxValue then
        return maxValue
    end
    return value
end

function ns.InitDB()
    if type(SoulShardCounterDB) ~= "table" then
        SoulShardCounterDB = {}
    end

    for key, defaultValue in pairs(DEFAULTS) do
        if SoulShardCounterDB[key] == nil then
            SoulShardCounterDB[key] = defaultValue
        end
    end

    ns.db = SoulShardCounterDB
end

function ns.SetPositionOffsets(offsetX, offsetY)
    local clampedX = Clamp(math.floor(offsetX + 0.5), OFFSET_MIN, OFFSET_MAX)
    local clampedY = Clamp(math.floor(offsetY + 0.5), OFFSET_MIN, OFFSET_MAX)

    ns.db.offsetX = clampedX
    ns.db.offsetY = clampedY

    if settingsControls.offsetX then
        settingsControls.offsetX:SetValue(clampedX)
    end
    if settingsControls.offsetY then
        settingsControls.offsetY:SetValue(clampedY)
    end

    if ns.ApplyPosition then
        ns.ApplyPosition()
    end
end

function ns.SetLocked(locked)
    ns.db.locked = locked and true or false

    if settingsControls.locked then
        settingsControls.locked:SetValue(ns.db.locked)
    end

    if ns.ApplyLockState then
        ns.ApplyLockState()
    end
end

function ns.ResetPosition()
    ns.SetPositionOffsets(DEFAULTS.offsetX, DEFAULTS.offsetY)
end

function ns.InitSettings()
    -- UNVERIFIED: Confirm Settings.RegisterVerticalLayoutCategory and slider helpers in 1.60.1.
    if not Settings or not Settings.RegisterVerticalLayoutCategory then
        return
    end

    local L = ns.L
    local category = Settings.RegisterVerticalLayoutCategory(L["ADDON_TITLE"])
    ns.settingsCategory = category

    local lockedSetting = Settings.RegisterAddOnSetting(
        category,
        "SoulShardCounter_Locked",
        "locked",
        ns.db,
        Settings.VarType.Boolean,
        L["LOCK_POSITION"],
        DEFAULTS.locked
    )
    lockedSetting:SetValueChangedCallback(function()
        if ns.ApplyLockState then
            ns.ApplyLockState()
        end
    end)
    Settings.CreateCheckbox(category, lockedSetting, L["LOCK_POSITION_DESC"])
    settingsControls.locked = lockedSetting

    local function CreateOffsetSlider(varName, key, label, tooltip, defaultValue)
        local setting = Settings.RegisterAddOnSetting(
            category,
            varName,
            key,
            ns.db,
            Settings.VarType.Number,
            label,
            defaultValue
        )
        setting:SetValueChangedCallback(function()
            if ns.ApplyPosition then
                ns.ApplyPosition()
            end
        end)

        local options = Settings.CreateSliderOptions(OFFSET_MIN, OFFSET_MAX, 1)
        if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
            options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
                return string.format("%d", value)
            end)
        end

        Settings.CreateSlider(category, setting, options, tooltip)
        settingsControls[key] = setting
    end

    CreateOffsetSlider(
        "SoulShardCounter_OffsetX",
        "offsetX",
        L["OFFSET_X"],
        L["OFFSET_X_DESC"],
        DEFAULTS.offsetX
    )
    CreateOffsetSlider(
        "SoulShardCounter_OffsetY",
        "offsetY",
        L["OFFSET_Y"],
        L["OFFSET_Y_DESC"],
        DEFAULTS.offsetY
    )

    Settings.RegisterAddOnCategory(category)
end

function ns.InitSlashCommands()
    SLASH_SOULSHARDCOUNTER1 = "/ssc"
    SLASH_SOULSHARDCOUNTER2 = "/soulshards"

    SlashCmdList["SOULSHARDCOUNTER"] = function(msg)
        local L = ns.L
        local command = string.lower(strtrim(msg or ""))

        if command == "lock" then
            ns.SetLocked(true)
            print(L["MSG_LOCKED"])
        elseif command == "unlock" then
            ns.SetLocked(false)
            print(L["MSG_UNLOCKED"])
        elseif command == "reset" then
            ns.ResetPosition()
            print(L["MSG_RESET"])
        elseif command == "" then
            if InCombatLockdown() then
                print(L["MSG_COMBAT_BLOCKED"])
                return
            end
            if Settings and Settings.OpenToCategory and ns.settingsCategory then
                Settings.OpenToCategory(ns.settingsCategory:GetID())
            else
                print(L["MSG_USAGE"])
            end
        else
            print(L["MSG_USAGE"])
        end
    end
end
