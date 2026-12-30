local _, ns = ...

local L = setmetatable({}, {
    __index = function(_, key)
        return key
    end,
})

L["ADDON_TITLE"] = "SoulShardCounter"
L["LOCK_POSITION"] = "Lock position"
L["LOCK_POSITION_DESC"] = "Lock the Soul Shard counter frame. Uncheck to drag it with the left mouse button."
L["OFFSET_X"] = "Horizontal offset"
L["OFFSET_X_DESC"] = "Horizontal offset relative to the bottom of the Player Frame."
L["OFFSET_Y"] = "Vertical offset"
L["OFFSET_Y_DESC"] = "Vertical offset relative to the bottom of the Player Frame."
L["DRAG_TOOLTIP"] = "Drag with left click to reposition."
L["MSG_LOCKED"] = "SoulShardCounter: Position locked."
L["MSG_UNLOCKED"] = "SoulShardCounter: Position unlocked. Drag the counter to move it."
L["MSG_RESET"] = "SoulShardCounter: Position reset to default."
L["MSG_COMBAT_BLOCKED"] = "SoulShardCounter: Cannot open settings during combat."
L["MSG_USAGE"] = "SoulShardCounter commands: /ssc [lock | unlock | reset]"

ns.L = L
