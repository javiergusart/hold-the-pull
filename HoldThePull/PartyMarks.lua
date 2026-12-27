local _, addon = ...
local L = addon.strings.enUS
local markerKeys = { TANK = "tankMarker", HEALER = "healerMarker" }
local markerZones = { dungeons = "markDungeons", raids = "markRaids", openWorld = "markOpenWorld" }
local iconPath = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
local partyMarkers, raidMarkers = {}, {}
local clicked = {}
local resetPending = false
local hidden, hideAll = {}, false
local party, partyLayer, partyClicks, partyDriver
local raidLayer, raidClicks, raidDriver, raidReady
local partyHooks, partyParentHooks, raidHooks = {}, {}, {}

local function markerFor(unit, raid)
    if raid then
        if not unit:match("^raid%d+$") then return end
    elseif unit ~= "player" and not unit:match("^party[1-4]$") then
        return
    end
    local role = UnitGroupRolesAssigned(unit)
    if addon.isSecret(role) or type(role) ~= "string" then return end
    local key = markerKeys[role]
    return key and addon.profile[key]
end

local function missingAnchorValue(value)
    return addon.isSecret(value) or value == nil
end

local function placeMarker(member, icon, button)
    local role = member.roleIcon
    -- Secure buttons need a frame anchor. Forever keeps the role height when it collapses the width.
    local corner, _, _, x, y = role:GetPoint()
    if missingAnchorValue(corner) or missingAnchorValue(x) or missingAnchorValue(y) then return end
    local height = role:GetHeight()
    if missingAnchorValue(height) then return end
    local size = member:GetBuffAuraSize()
    local offset = corner == "TOPRIGHT" and -height / 2 or height / 2
    x, y = x + offset, y - height - 2
    local frameHeight = member:GetHeight()
    if not missingAnchorValue(frameHeight) then
        local available = frameHeight + y
        if available <= 0 then return end
        if available < size then size = available end
    end
    -- Convert marker offsets and the clamped size to UIParent coordinates.
    local memberScale, parentScale = member:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not missingAnchorValue(memberScale) and memberScale > 0
        and not missingAnchorValue(parentScale) and parentScale > 0 then
        local ratio = memberScale / parentScale
        x, y, size = x * ratio, y * ratio, size * ratio
    end
    icon:SetSize(size, size)
    icon:SetPoint("TOP", member, corner, x, y)
    if button then
        button:SetSize(size, size)
        button:SetPoint("TOP", member, corner, x, y)
    end
    return true
end

local function markersEnabled()
    local profile = addon.profile
    return addon.character.enabled and profile.tankHealerMarks and profile[markerZones[addon.channels.zone()]]
end

local update

local function hideAllIcons()
    if addon.access.inCombat() then return end
    hideAll = true
    update()
end

-- Slots can change when someone leaves. Keep manual hides with the player.
local function memberID(unit)
    local guid = UnitGUID(unit)
    if not addon.isSecret(guid) then return guid end
end

local function openMenu(button)
    if addon.access.inCombat() then return end
    local guid = memberID(button:GetAttribute("unit"))
    MenuUtil.CreateContextMenu(button, function(_, menu)
        if guid then
            menu:CreateButton(L.hideMark, function()
                if addon.access.inCombat() then return end
                hidden[guid] = true
                update()
            end)
        end
        menu:CreateButton(L.hideAllMarks, hideAllIcons)
    end)
end

local function createButton(icon, raid)
    if raid then
        local button = CreateFrame("Button", nil, raidClicks)
        button:RegisterForClicks("RightButtonUp")
        button:SetPassThroughButtons("LeftButton")
        button:SetScript("OnClick", openMenu)
        return button
    end

    local button = CreateFrame("Button", nil, partyClicks, "SecureActionButtonTemplate")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("*type1", "raidtarget")
    button:SetAttribute("action", "set")

    button:SetScript("PostClick", function(self, mouseButton)
        if mouseButton == "RightButton" then return openMenu(self) end
        if addon.access.inCombat() then return end
        if not addon.profile.keepMarkIcons then
            local guid = memberID(self:GetAttribute("unit"))
            if guid then clicked[guid] = self:GetAttribute("marker") end
            self:Hide()
            icon:Hide()
        end
    end)
    return button
end

local function createLayers()
    -- Compact party members and their aura overlays draw in LOW.
    local art = CreateFrame("Frame", nil, UIParent)
    art:SetAllPoints(UIParent)
    art:SetFrameStrata("MEDIUM")
    local clicks = CreateFrame("Frame", nil, UIParent, "SecureFrameTemplate")
    clicks:SetAllPoints(UIParent)
    clicks:SetFrameStrata("MEDIUM")
    return art, clicks
end

local function hideInCombat(clicks)
    RegisterStateDriver(clicks, "visibility", "[combat] hide; show")
    return true
end

-- HookScript returns false when it fails. hooksecurefunc returns nothing.
local function hookFrame(hooks, frame, name, hook, fn)
    if not hooks[name] then
        if hook(frame, name, fn) == false then return false end
        hooks[name] = true
    end
    return true
end

local function syncMember(member, row, active, combat, raid)
    local icon, unit = row.icon, member.unit
    local marker = active and (raid or member:IsVisible()) and unit and markerFor(unit, raid)
    local guid = marker and memberID(unit)
    local click = not raid and clicked[guid]
    if not combat and click and marker and click ~= marker then clicked[guid], click = nil, nil end
    local show = marker and not hidden[guid] and (addon.profile.keepMarkIcons or not click)
    local button
    if not combat then
        if show and not row.button then row.button = createButton(icon, raid) end
        button = row.button
    end
    if raid and not combat and not show then row.placed = nil end
    if (show or not raid) and (not combat or not row.placed) then
        row.placed = placeMarker(member, icon, show and button or nil)
    end
    if show and row.placed then
        icon:SetTexture(iconPath .. marker)
        icon:Show()
        if button then
            button:SetAttribute("unit", unit)
            if not raid then button:SetAttribute("marker", marker) end
            button:Show()
        end
    else
        icon:Hide()
        if button then button:Hide() end
    end
end

-- Refreshes while markers are off skip rows that are already hidden. Buttons and positions wait until combat ends.
local function hideRows(rows, iconsActive, buttonsActive, combat)
    local hideButtons = buttonsActive and not combat
    if iconsActive or hideButtons then
        for _, row in pairs(rows) do
            if iconsActive then row.icon:Hide() end
            if not combat then row.placed = nil end
            if hideButtons and row.button then row.button:Hide() end
        end
    end
    return false, buttonsActive and combat
end

local syncParty

-- A failed setup keeps what it made, so the next refresh only adds what's missing.
local function setupParty(frame)
    if not partyLayer then partyLayer, partyClicks = createLayers() end
    if not partyDriver then partyDriver = hideInCombat(partyClicks) end
    for _, member in ipairs(frame.memberUnitFrames) do
        if not partyMarkers[member] then
            partyMarkers[member] = { icon = partyLayer:CreateTexture(nil, "OVERLAY") }
        end
    end
    if hookFrame(partyHooks, frame, "OnShow", frame.HookScript, syncParty)
        and hookFrame(partyHooks, frame, "OnHide", frame.HookScript, syncParty)
        and hookFrame(partyHooks, frame, "RefreshMembers", hooksecurefunc, syncParty) then
        party = frame
    end
end

-- A refresh can run before Blizzard creates PartyFrame.
local function hookPartyParent()
    local frame = _G.PartyFrame
    if frame then hookFrame(partyParentHooks, frame, "OnShow", frame.HookScript, syncParty) end
end

local function partyFramesForcedShown()
    local editMode = _G.EditModeManagerFrame
    return editMode and type(editMode.ArePartyFramesForcedShown) == "function"
        and editMode:ArePartyFramesForcedShown() and true or false
end

local function raidFramesForcedShown()
    local editMode = _G.EditModeManagerFrame
    return editMode and type(editMode.AreRaidFramesForcedShown) == "function"
        and editMode:AreRaidFramesForcedShown() and true or false
end

local partyIconsActive, partyButtonsActive
function syncParty()
    hookPartyParent()
    local combat = addon.access.inCombat()
    if not party then
        if combat or not addon.profile.tankHealerMarks then return end
        local frame = CompactPartyFrame
        if not frame then return end
        setupParty(frame)
        if not party then return end
    end
    if hideAll or not addon.character.enabled or not addon.profile.tankHealerMarks
        or IsInRaid() or not IsInGroup() then
        partyIconsActive, partyButtonsActive = hideRows(partyMarkers, partyIconsActive, partyButtonsActive, combat)
        return
    end
    partyIconsActive, partyButtonsActive = true, true
    local active = markersEnabled() and party:IsVisible() and not partyFramesForcedShown()
    for member, row in pairs(partyMarkers) do
        syncMember(member, row, active, combat, false)
    end
end

local function initParty(refresh)
    hookPartyParent()
    if refresh then syncParty() end
end

local visibleRaidRows = {}
local function prepareRaidIcon(member)
    local unit = member.unit
    if member.groupType ~= CompactRaidGroupTypeEnum.Raid or not unit or not unit:match("^raid%d+$")
        or not member:IsVisible() then
        return
    end
    -- Combined groups can show a player only in the Main Tank or Main Assist row.
    if member.frameType == "flagged" and visibleRaidRows[unit] then return end
    visibleRaidRows[unit] = member
    if not raidMarkers[member] then
        raidMarkers[member] = { icon = raidLayer:CreateTexture(nil, "OVERLAY") }
    end
end

local raidIconsActive, raidButtonsActive
local syncRaid
local editModeRaidMethods = { "SetRaidFramesShown", "RefreshRaidFrames", "ResetRaidFrames" }
local editModeEventsRegistered, editModeAccount
local editModeHooks = {}

local function hookEditMode()
    if not editModeEventsRegistered then
        local registry = _G.EventRegistry
        if registry and type(registry.RegisterCallback) == "function" then
            registry:RegisterCallback("EditMode.Enter", syncRaid)
            registry:RegisterCallback("EditMode.Exit", syncRaid)
            editModeEventsRegistered = true
        end
    end
    local editMode = _G.EditModeManagerFrame
    local account = editMode and editMode.AccountSettings
    if type(account) ~= "table" then return end
    if account ~= editModeAccount then editModeAccount, editModeHooks = account, {} end
    for _, method in ipairs(editModeRaidMethods) do
        if type(account[method]) == "function" then
            hookFrame(editModeHooks, account, method, hooksecurefunc, syncRaid)
        end
    end
end

local function setupRaid(frame)
    if not raidLayer then raidLayer, raidClicks = createLayers() end
    if not raidDriver then raidDriver = hideInCombat(raidClicks) end
    -- Blizzard refreshes the size after separate raid groups finish assigning units.
    raidReady = hookFrame(raidHooks, frame, "OnShow", frame.HookScript, syncRaid)
        and hookFrame(raidHooks, frame, "OnHide", frame.HookScript, syncRaid)
        and hookFrame(raidHooks, frame, "RefreshSize", hooksecurefunc, syncRaid)
end

function syncRaid()
    local combat = addon.access.inCombat()
    if hideAll or not markersEnabled() or not IsInRaid() then
        if raidIconsActive then raidLayer:SetShown(false) end
        raidIconsActive, raidButtonsActive = hideRows(raidMarkers, raidIconsActive, raidButtonsActive, combat)
        return
    end
    if not raidReady and combat then return end
    local raid = CompactRaidFrameContainer
    if not raid then return end
    if not raidReady then
        setupRaid(raid)
        if not raidReady then return end
    end
    if not combat then hookEditMode() end
    raidIconsActive, raidButtonsActive = true, true
    raidLayer:SetShown(true)
    for unit in pairs(visibleRaidRows) do visibleRaidRows[unit] = nil end
    local active = raid:IsVisible() and not raidFramesForcedShown()
    if active then raid:ApplyToFrames("normal", prepareRaidIcon) end
    for member, row in pairs(raidMarkers) do
        syncMember(member, row, active and visibleRaidRows[member.unit] == member, combat, true)
    end
end

function update(reset)
    if resetPending or (reset and next(clicked)) then
        resetPending = addon.access.inCombat()
        if not resetPending then clicked = {} end
    end
    syncParty()
    syncRaid()
end

local function rosterChanged()
    if not IsInGroup() then hidden, hideAll = {}, false end
    update(true)
end

local function restore()
    if addon.access.inCombat() then return addon.strings.localMessage(L.marksCombat) end
    hidden, hideAll, clicked = {}, false, {}
    update()
end

local function toggle()
    if addon.access.inCombat() then return addon.strings.localMessage(L.marksCombat) end
    if not addon.character.enabled then return addon.strings.localMessage(L.addonDisabled) end
    if not addon.profile.tankHealerMarks then return addon.strings.localMessage(L.marksDisabled) end
    if not IsInGroup() or IsInRaid() then return addon.strings.localMessage(L.marksPartyOnly) end
    if not markersEnabled() then return addon.strings.localMessage(L.marksZoneDisabled) end
    local frame = party or CompactPartyFrame
    if not frame or not frame:IsVisible() then return addon.strings.localMessage(L.marksCompactPartyOnly) end
    if partyFramesForcedShown() then return end
    for _, row in pairs(partyMarkers) do
        if row.button and row.button:IsShown() then return hideAllIcons() end
    end
    restore()
end

addon.partyMarks = {
    update = update, updateParty = syncParty, rosterChanged = rosterChanged, iconPath = iconPath,
    initParty = initParty, restore = restore, toggle = toggle,
}
