local _, addon = ...
local localMessage = addon.strings.localMessage
local isSecret = addon.isSecret

-- RaidWarningFrameMixin:OnEvent hands ChatTypeInfo["RAID_WARNING"] to AddMessage.
-- Use the addon color if the client supplies no readable RGB values.
local RAID_WARNING_COLOR = { r = 1, g = 72 / 255, b = 9 / 255 }
local warningSeconds = 5

local function warningColor()
    local info = ChatTypeInfo and ChatTypeInfo.RAID_WARNING
    if not isSecret(info) and type(info) == "table"
        and not isSecret(info.r) and type(info.r) == "number"
        and not isSecret(info.g) and type(info.g) == "number"
        and not isSecret(info.b) and type(info.b) == "number" then
        return info
    end
    return RAID_WARNING_COLOR
end

-- Blizzard's native warning handler calls PlaySound with SOUNDKIT.RAID_WARNING (8959).
local function playWarningSound()
    local kit = SOUNDKIT and SOUNDKIT.RAID_WARNING
    if kit and PlaySound then PlaySound(kit) end
end

local function messageCounter(frame)
    if isSecret(frame) or type(frame) ~= "table" then return end
    local counter = frame.messageCounter
    if not isSecret(counter) and type(counter) == "number" then return counter end
end

local function findWarning(frame, before)
    local current = _G.RaidWarningFrame
    if isSecret(current) or frame ~= current then return end
    local order, list = messageCounter(frame), frame.GetSortedMessages
    if order ~= before + 1 or isSecret(list) or type(list) ~= "function" then return end
    local ok, messages = pcall(list, frame)
    if not ok or isSecret(messages) or type(messages) ~= "table" then return end
    local match
    for _, slot in ipairs(messages) do
        if not isSecret(slot) and type(slot) == "table" then
            local slotOrder = slot.messageOrder
            if not isSecret(slotOrder) and slotOrder == order then
                if match then return end
                match = slot
            end
        end
    end
    if match then return { frame = frame, slot = match, order = order } end
end

local function hideWarning(handle)
    if not handle then return end
    local frame = _G.RaidWarningFrame
    if isSecret(frame) or frame ~= handle.frame then return end
    -- Blizzard reuses the FontString after it expires or gets evicted.
    local slot = handle.slot
    if isSecret(slot) then return end
    local order, hide = slot.messageOrder, slot.Hide
    if not isSecret(order) and order == handle.order and not isSecret(hide) and type(hide) == "function" then
        pcall(hide, slot)
    end
end

local soundKeys = { Hold = "holdSound", Done = "doneSound", Interrupted = "interruptedSound", Mana = "manaSound" }

local function showWarning(kind, unit, fullName, dismissible)
    local name = addon.channels.displayName(unit, fullName) or addon.strings.enUS.fallbackPlayer
    local message = addon.strings.warningMessage(name, kind)
    local color = warningColor()
    local handle
    if RaidWarningUtil and RaidWarningUtil.AddMessage then
        local frame = dismissible and _G.RaidWarningFrame
        local before = messageCounter(frame)
        -- A raid warning from a boss fight can leave secret text on this frame. Adding a line then errors.
        if not pcall(RaidWarningUtil.AddMessage, message, color, warningSeconds) then localMessage(message) end
        if before then handle = findWarning(frame, before) end
    elseif type(print) == "function" then
        localMessage(message)
    else
        return
    end
    if addon.profile[soundKeys[kind]] then playWarningSound() end
    return true, handle
end

local function enabled(direction, kind, zone)
    return addon.character.enabled and addon.profile[direction .. kind] and addon.channels.bannersEnabled(zone)
end

addon.banner = { show = showWarning, hide = hideWarning, enabled = enabled }
