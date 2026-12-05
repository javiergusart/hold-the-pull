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
    if HoldThePullDB and HoldThePullDB.sound == false then return end
    local kit = SOUNDKIT and SOUNDKIT.RAID_WARNING
    if kit and PlaySound then PlaySound(kit) end
end

local function showWarning(message, silent)
    if addon.access.inCombat() then return end
    local color = warningColor()
    if RaidWarningUtil and RaidWarningUtil.AddMessage then
        RaidWarningUtil.AddMessage(message, color, warningSeconds)
    elseif type(print) == "function" then
        localMessage(message)
    else
        return
    end
    if not silent then playWarningSound() end
    return true
end

addon.banner = { show = showWarning }
