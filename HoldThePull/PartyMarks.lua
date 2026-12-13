local _, addon = ...
local markers = { TANK = 6, HEALER = 4 }
local buttons, clicked = {}, {}
local watching

local function markerFor(unit)
    if unit ~= "player" and not unit:match("^party[1-4]$") then return end
    return markers[UnitGroupRolesAssigned(unit)]
end

local function createButton(member)
    local button = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    button:SetSize(18, 18)
    button:SetPoint("TOPRIGHT", member, "TOPRIGHT", -1, -1)
    button:SetFrameStrata(member:GetFrameStrata())
    button:SetFrameLevel(member:GetFrameLevel() + 5)
    button:RegisterForClicks("LeftButtonUp")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type1", "raidtarget")
    button:SetAttribute("action", "set")

    local glow = button:CreateTexture(nil, "BACKGROUND")
    glow:SetAtlas("LootBanner-IconGlow")
    glow:SetBlendMode("ADD")
    glow:SetSize(32, 32)
    glow:SetPoint("CENTER")
    button.glow = glow
    button:SetScript("PostClick", function(self)
        if addon.access.inCombat() then return end
        clicked[self:GetAttribute("unit")] = true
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
        if marker and (db.keepMarkIcons or not clicked[unit]) then
            if not button then
                button = createButton(member)
                buttons[member] = button
            end
            button:SetAttribute("unit", unit)
            button:SetAttribute("marker", marker)
            button:SetNormalTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. marker)
            button.glow:SetShown(not clicked[unit])
            button:Show()
        elseif button then
            button:Hide()
        end
    end
end

local function update(reset)
    if reset and next(clicked) then clicked = {} end
    sync()
end

addon.partyMarks = { update = update, markerFor = markerFor }
