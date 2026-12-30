local _, NS = ...

local ContextMenu = {}
NS.ContextMenu = ContextMenu

local legacyDropdownFrame = nil

local function OpenWithLegacyDropdown(owner, quest)
    if not EasyMenu or not CreateFrame then
        return
    end
    if not legacyDropdownFrame then
        legacyDropdownFrame = CreateFrame("Frame", "DungeonQuestSharerLegacyMenu", UIParent, "UIDropDownMenuTemplate")
    end

    local menuList = {
        {
            text = quest.title or "",
            isTitle = true,
            notCheckable = true,
        },
    }

    for _, holder in ipairs(quest.holders or {}) do
        local label = string.format(NS.L.REQUEST_FROM_PLAYER, holder.displayName or holder.fullName)
        menuList[#menuList + 1] = {
            text = label,
            notCheckable = true,
            func = function()
                NS.Whisper:RequestQuest(quest, holder)
            end,
        }
    end

    EasyMenu(menuList, legacyDropdownFrame, "cursor", 0, 0, "MENU")
end

function ContextMenu:OpenQuestMenu(owner, quest)
    if not quest or not quest.holders or #quest.holders == 0 then
        return
    end

    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner, function(_, rootDescription)
            rootDescription:CreateTitle(quest.title or "")
            for _, holder in ipairs(quest.holders) do
                local label = string.format(NS.L.REQUEST_FROM_PLAYER, holder.displayName or holder.fullName)
                rootDescription:CreateButton(label, function()
                    NS.Whisper:RequestQuest(quest, holder)
                end)
            end
        end)
        return
    end

    OpenWithLegacyDropdown(owner, quest)
end
