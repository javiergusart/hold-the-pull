local _, addon = ...
local localMessage = addon.strings.localMessage
local isSecret = addon.isSecret

-- Use the addon color if ChatTypeInfo["RAID_WARNING"] supplies no readable RGB values.
local RAID_WARNING_COLOR = { r = 1, g = 72 / 255, b = 9 / 255 }
local slotCount, lineWidth = 4, 800
local fadeIn, holdTime, fadeOut = 0.2, 2, 3

local function warningColor()
    local info = ChatTypeInfo.RAID_WARNING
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
    PlaySound(SOUNDKIT.RAID_WARNING)
end

-- Blizzard's RaidWarningFrame breaks after an addon adds text to it, so banners use a frame of their own.
local frame = CreateFrame("Frame", nil, UIParent)
frame:SetFrameStrata("HIGH")
frame:EnableMouse(false)
frame:SetSize(lineWidth, 100)
frame:SetPoint("TOP", UIParent, "TOP", 0, -182)

local slots = {}
for index = 1, slotCount do
    local text = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
    text:SetWidth(lineWidth)
    text:SetJustifyH("CENTER")
    if index == 1 then
        text:SetPoint("TOP", frame, "TOP", 0, 0)
    else
        text:SetPoint("TOP", slots[index - 1].text, "BOTTOM", 0, 0)
    end
    text:Hide()
    slots[index] = { text = text, generation = 0 }
end

local function release(slot)
    slot.shownAt = nil
    -- A handle from an earlier banner can't match the slot's next one.
    slot.generation = slot.generation + 1
    slot.text:Hide()
    for _, other in ipairs(slots) do
        if other.shownAt then return end
    end
    frame:SetScript("OnUpdate", nil)
end

local function fade()
    local now = GetTime()
    for _, slot in ipairs(slots) do
        if slot.shownAt then
            local age = now - slot.shownAt
            local left = fadeIn + holdTime + fadeOut - age
            if left <= 0 then
                release(slot)
            else
                slot.text:SetAlpha(math.min(1, age / fadeIn, left / fadeOut))
            end
        end
    end
end

local function display(slot, message)
    local color = warningColor()
    slot.text:SetText(message)
    slot.text:SetTextColor(color.r, color.g, color.b)
    slot.text:SetAlpha(0)
    slot.text:Show()
    frame:SetScript("OnUpdate", fade)
end

local function showLine(message)
    fade() -- OnUpdate stops while the UI is hidden, so finished banners can still hold a slot.
    for _, slot in ipairs(slots) do
        if not slot.shownAt then
            slot.shownAt = GetTime()
            if pcall(display, slot, message) then
                return { slot = slot, generation = slot.generation }
            end
            release(slot)
            return
        end
    end
end

local function hideWarning(handle)
    if handle and handle.slot.generation == handle.generation then release(handle.slot) end
end

local preview
local function hidePreview()
    hideWarning(preview)
    preview = nil
end

local soundKeys = { Hold = "holdSound", Done = "doneSound", Interrupted = "interruptedSound", Mana = "manaSound" }

local function showWarning(kind, unit, fullName, dismissible)
    local name = addon.channels.displayName(unit, fullName) or addon.strings.enUS.fallbackPlayer
    local message = addon.strings.warningMessage(name, kind)
    -- Every real Hold is dismissible. The preview isn't tied to a break.
    local isPreview = kind == "Hold" and not dismissible
    if isPreview then hidePreview() end
    local handle = showLine(message)
    if isPreview then preview = handle end
    if not handle then localMessage(message) end
    if addon.profile[soundKeys[kind]] then playWarningSound() end
    if dismissible then return handle end
end

local function enabled(direction, kind, zone)
    return addon.character.enabled and addon.profile[direction .. kind] and addon.channels.bannersEnabled(zone)
end

addon.banner = { show = showWarning, hide = hideWarning, hidePreview = hidePreview, enabled = enabled }
