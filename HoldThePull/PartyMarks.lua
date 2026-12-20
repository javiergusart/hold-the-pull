local _, addon = ...
local L = addon.strings.enUS
local markerKeys = { TANK = "tankMarker", HEALER = "healerMarker" }
local markerZones = { dungeons = "markDungeons", raids = "markRaids", openWorld = "markOpenWorld" }
local iconPath = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
local partyMarkers, clicked = {}, {}
local resetPending = false
local hidden, hideAll = {}, false
local party, partyLayer, partyClicks, raidLayer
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

local function placeMarker(member, icon, button)
    local role = member.roleIcon
    -- Secure buttons need a frame anchor. Forever keeps the role height when it collapses the width.
    local corner, _, _, x, y = role:GetPoint()
    if addon.isSecret(corner) or not corner then return end
    local height = role:GetHeight()
    if addon.isSecret(x) or addon.isSecret(y) or addon.isSecret(height) then return end
    local size = member.GetBuffAuraSize and member:GetBuffAuraSize() or 12
    local offset = corner == "TOPRIGHT" and -height / 2 or height / 2
    x, y = x + offset, y - height - 2
    icon:SetSize(size, size)
    icon:SetPoint("TOP", member, corner, x, y)
    if button then
        button:SetSize(size, size)
        button:SetPoint("TOP", member, corner, x, y)
    end
    return true
end

local function prepareRaidIcon(member)
    if member.groupType ~= CompactRaidGroupTypeEnum.Raid or member.frameType == "flagged" then return end
    if not raidIcons[member] then
        raidIcons[member] = raidLayer:CreateTexture(nil, "OVERLAY")
    end
end

local function markersEnabled()
    local db = HoldThePullDB
    return db.enabled and db.tankHealerMarks and db[markerZones[addon.channels.zone()]]
end

local function syncRaid()
    local enabled = markersEnabled() and IsInRaid() or false
    local combat = addon.access.inCombat()
    if not raidLayer and (combat or not enabled) then return end
    local raid = CompactRaidFrameContainer
    if not raid then return end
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
    raidLayer:SetShown(enabled)
    if enabled then raid:ApplyToFrames("normal", prepareRaidIcon) end
    local visible = enabled and raid:IsVisible()
    for member, icon in pairs(raidIcons) do
        local marker = visible and member:IsVisible() and member.unit and markerFor(member.unit, true)
        if marker and placeMarker(member, icon) then
            icon:SetTexture(iconPath .. marker)
            icon:Show()
        else
            icon:Hide()
        end
    end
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

local function createButton(parent, icon)
    local button = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type1", "raidtarget")
    button:SetAttribute("action", "set")

    button:SetScript("PostClick", function(self, mouseButton)
        if addon.access.inCombat() then return end
        if mouseButton == "RightButton" then return openMenu(self) end
        local guid = memberID(self:GetAttribute("unit"))
        if guid then clicked[guid] = self:GetAttribute("marker") end
        if not HoldThePullDB.keepMarkIcons then
            self:Hide()
            icon:Hide()
        end
    end)
    return button
end

local function setupParty()
    partyClicks = CreateFrame("Frame", nil, UIParent, "SecureFrameTemplate")
    partyClicks:SetAllPoints(UIParent)
    partyClicks:SetFrameStrata("MEDIUM")
    RegisterStateDriver(partyClicks, "visibility", "[combat] hide; show")

    -- Compact party members and their aura overlays draw in LOW.
    partyLayer = CreateFrame("Frame", nil, UIParent)
    partyLayer:SetAllPoints(UIParent)
    partyLayer:SetFrameStrata("MEDIUM")
    party:HookScript("OnShow", sync)
    party:HookScript("OnHide", sync)
    hooksecurefunc(party, "RefreshMembers", sync)
end

function sync()
    local db = HoldThePullDB
    local combat = addon.access.inCombat()
    if not party then
        if combat or not db.tankHealerMarks then return end
        party = CompactPartyFrame
        if not party then return end
        setupParty()
    end
    local active = markersEnabled() and not hideAll and party:IsVisible() and IsInGroup() and not IsInRaid()
        and not EditModeManagerFrame:ArePartyFramesForcedShown()
    for _, member in ipairs(party.memberUnitFrames) do
        local row = partyMarkers[member]
        if not row then
            row = { icon = partyLayer:CreateTexture(nil, "OVERLAY") }
            partyMarkers[member] = row
        end
        if not combat and not row.button then
            row.button = createButton(partyClicks, row.icon)
        end
        if not combat or not row.placed then
            row.placed = placeMarker(member, row.icon, not combat and row.button)
        end
        local icon, unit = row.icon, member.unit
        local marker = active and row.placed and member:IsVisible() and unit and markerFor(unit)
        local guid = marker and memberID(unit)
        local clickedMarker = clicked[guid]
        local show = marker and not hidden[guid]
            and (db.keepMarkIcons or not clickedMarker or (not combat and clickedMarker ~= marker))
        if show then
            icon:SetTexture(iconPath .. marker)
            icon:Show()
        else
            icon:Hide()
        end
        if not combat then
            local button = row.button
            if show then
                button:SetAttribute("unit", unit)
                button:SetAttribute("marker", marker)
                button:Show()
            else
                button:Hide()
            end
        end
    end
end

local function update(reset)
    if resetPending or (reset and next(clicked)) then
        resetPending = addon.access.inCombat()
        if not resetPending then clicked = {} end
    end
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
    for _, row in pairs(partyMarkers) do
        if row.button and row.button:IsShown() then return hideAllIcons() end
    end
    restore()
end

addon.partyMarks = {
    update = update, rosterChanged = rosterChanged, markerFor = markerFor, iconPath = iconPath,
    syncParty = sync, restore = restore, toggle = toggle,
}
