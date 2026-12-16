local _, addon = ...
local L = addon.strings.enUS
local markerKeys = { TANK = "tankMarker", HEALER = "healerMarker" }
local markerZones = { dungeons = "markDungeons", raids = "markRaids", openWorld = "markOpenWorld" }
local iconPath = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
local buttons, clicked = {}, {}
local hidden, hideAll = {}, false
local watching, raidLayer
local raidIcons = {}

local function markerFor(unit, raid)
    if raid then
        if not unit:match("^raid%d+$") then return end
    elseif unit ~= "player" and not unit:match("^party[1-4]$") then
        return
    end
    local key = markerKeys[UnitGroupRolesAssigned(unit)]
    return key and HoldThePullDB[key]
end

local function sizeMarker(member, icon)
    local size = member.GetBuffAuraSize and member:GetBuffAuraSize() or 12
    icon:SetSize(size, size)
    return size
end

local function updateRaidIcon(member)
    if member.groupType ~= CompactRaidGroupTypeEnum.Raid or member.frameType == "flagged" then return end
    local icon = raidIcons[member]
    local marker = member:IsVisible() and member.unit and markerFor(member.unit, true)
    if not marker then
        if icon then icon:Hide() end
        return
    end
    if not icon then
        icon = raidLayer:CreateTexture(nil, "OVERLAY")
        icon:SetPoint("TOPRIGHT", member, "TOPRIGHT", -2, -2)
        raidIcons[member] = icon
    end
    sizeMarker(member, icon)
    icon:SetTexture(iconPath .. marker)
    icon:Show()
end

local function markersEnabled()
    local db = HoldThePullDB
    return db.enabled and db.tankHealerMarks and db[markerZones[addon.channels.zone()]]
end

local function syncRaid()
    local enabled = markersEnabled()
    if not enabled and not raidLayer then return end
    if addon.access.inCombat() then return end
    local raid = CompactRaidFrameContainer
    if not enabled or not IsInRaid() or not raid then
        if raidLayer then raidLayer:Hide() end
        return
    end
    if not raidLayer then
        raidLayer = CreateFrame("Frame", nil, UIParent)
        raidLayer:SetAllPoints(UIParent)
        raidLayer:SetFrameStrata(raid:GetFrameStrata())
        raidLayer:SetFrameLevel(raid:GetFrameLevel() + 5)
        raid:HookScript("OnShow", syncRaid)
        raid:HookScript("OnHide", syncRaid)
        -- Blizzard refreshes the size after separate raid groups finish assigning units.
        hooksecurefunc(raid, "RefreshSize", syncRaid)
    end
    raidLayer:SetShown(raid:IsVisible())
    if raidLayer:IsShown() then raid:ApplyToFrames("normal", updateRaidIcon) end
end

local sync

local function hideAllIcons()
    if addon.access.inCombat() then return end
    hideAll = true
    sync()
end

-- Party slots can change when someone leaves. Keep manual hides with the player.
local function memberID(unit)
    local guid = UnitGUID(unit)
    if not addon.isSecret(guid) then return guid end
end

local function openMenu(button)
    local guid = memberID(button:GetAttribute("unit"))
    MenuUtil.CreateContextMenu(button, function(_, menu)
        menu:CreateTitle(L.marksHint)
        if guid then
            menu:CreateButton(L.hideMark, function()
                if addon.access.inCombat() then return end
                hidden[guid] = true
                sync()
            end)
        end
        menu:CreateButton(L.hideAllMarks, hideAllIcons)
    end)
end

local function createButton(member)
    local button = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    button:SetFrameStrata(member:GetFrameStrata())
    button:SetFrameLevel(member:GetFrameLevel() + 5)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type1", "raidtarget")
    button:SetAttribute("action", "set")

    button:SetScript("PostClick", function(self, mouseButton)
        if addon.access.inCombat() then return end
        if mouseButton == "RightButton" then return openMenu(self) end
        clicked[self:GetAttribute("unit")] = self:GetAttribute("marker")
        if not HoldThePullDB.keepMarkIcons then self:Hide() end
    end)
    return button
end

function sync()
    local db = HoldThePullDB
    local enabled = markersEnabled()
    if not enabled and not watching then return end
    if addon.access.inCombat() then return end
    local party = CompactPartyFrame
    if not party then return end
    if not watching then
        watching = true
        party:HookScript("OnShow", sync)
        party:HookScript("OnHide", sync)
        hooksecurefunc(party, "RefreshMembers", sync)
    end
    local active = enabled and not hideAll and party:IsVisible() and IsInGroup() and not IsInRaid()
        and not EditModeManagerFrame:ArePartyFramesForcedShown()
    for _, member in ipairs(party.memberUnitFrames) do
        local button, unit = buttons[member], member.unit
        local marker = active and member:IsVisible() and unit and markerFor(unit)
        if marker and not hidden[memberID(unit)] and (db.keepMarkIcons or clicked[unit] ~= marker) then
            if not button then
                button = createButton(member)
                buttons[member] = button
            end
            local size = sizeMarker(member, button)
            -- Leave room for the role badge, a large debuff and the power bar.
            if member.roleIcon and member:GetHeight() >= 21 + size + 1.5 * size + 10 then
                button:SetPoint("TOP", member.roleIcon, "BOTTOM", 0, -2)
            else
                button:SetPoint("TOP", member, "TOPRIGHT", -2 - size / 2, -2)
            end
            button:SetAttribute("unit", unit)
            button:SetAttribute("marker", marker)
            button:SetNormalTexture(iconPath .. marker)
            button:Show()
        elseif button then
            button:Hide()
        end
    end
end

local function update(reset)
    if reset and next(clicked) then clicked = {} end
    sync()
    syncRaid()
end

local function rosterChanged()
    if not IsInGroup() then hidden, hideAll = {}, false end
    update(true)
end

local function restore()
    if addon.access.inCombat() then return addon.strings.localMessage(L.marksCombat) end
    hidden, hideAll, clicked = {}, false, {}
    sync()
end

local function toggle()
    if addon.access.inCombat() then return addon.strings.localMessage(L.marksCombat) end
    if not HoldThePullDB.enabled then return addon.strings.localMessage(L.addonDisabled) end
    if not HoldThePullDB.tankHealerMarks then return addon.strings.localMessage(L.marksDisabled) end
    if not IsInGroup() or IsInRaid() then return addon.strings.localMessage(L.marksPartyOnly) end
    if not markersEnabled() then return end
    for _, button in pairs(buttons) do
        if button:IsShown() then return hideAllIcons() end
    end
    restore()
end

addon.partyMarks = {
    update = update, rosterChanged = rosterChanged, markerFor = markerFor, iconPath = iconPath,
    restore = restore, toggle = toggle,
}
