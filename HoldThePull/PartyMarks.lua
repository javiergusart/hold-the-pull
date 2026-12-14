local _, addon = ...
local markerKeys = { TANK = "tankMarker", HEALER = "healerMarker" }
local iconPath = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
local buttons, clicked = {}, {}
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

local function sizeMarker(member, icon, glow)
    local size = member.GetBuffAuraSize and member:GetBuffAuraSize() or 12
    icon:SetSize(size, size)
    if glow then
        local diameter = size * 1.6
        glow:SetSize(diameter, diameter)
    end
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

local function syncRaid()
    local db = HoldThePullDB
    local enabled = db.enabled and db.tankHealerMarks and db.showMarksInRaids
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

local function createButton(member)
    local button = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    button:SetPoint("TOPRIGHT", member, "TOPRIGHT", -2, -2)
    button:SetFrameStrata(member:GetFrameStrata())
    button:SetFrameLevel(member:GetFrameLevel() + 5)
    button:RegisterForClicks("LeftButtonUp")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type1", "raidtarget")
    button:SetAttribute("action", "set-unmarked")

    local glow = button:CreateTexture(nil, "BACKGROUND")
    glow:SetAtlas("GarrLanding-CircleGlow")
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0.35)
    glow:SetPoint("CENTER")
    button.glow = glow
    button:SetScript("PostClick", function(self)
        if addon.access.inCombat() then return end
        clicked[self:GetAttribute("unit")] = self:GetAttribute("marker")
        glow:Hide()
        if not HoldThePullDB.keepMarkIcons then self:Hide() end
    end)
    return button
end

local function sync()
    local db = HoldThePullDB
    local enabled = db.enabled and db.tankHealerMarks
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
    local active = enabled and party:IsVisible() and IsInGroup() and not IsInRaid()
        and not EditModeManagerFrame:ArePartyFramesForcedShown()
    for _, member in ipairs(party.memberUnitFrames) do
        local button, unit = buttons[member], member.unit
        local marker = active and member:IsVisible() and unit and markerFor(unit)
        local pending = clicked[unit] ~= marker
        if marker and (db.keepMarkIcons or pending) then
            if not button then
                button = createButton(member)
                buttons[member] = button
            end
            sizeMarker(member, button, button.glow)
            button:SetAttribute("unit", unit)
            button:SetAttribute("marker", marker)
            button:SetNormalTexture(iconPath .. marker)
            button.glow:SetShown(pending)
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

addon.partyMarks = { update = update, markerFor = markerFor, iconPath = iconPath }
