local _, addon = ...
local isSecret = addon.isSecret

local spells = { [1243] = true, [1244] = true, [1245] = true, [2791] = true,
    [10937] = true, [10938] = true, [21562] = true, [21564] = true }
local partyUnits = { player = true, party1 = true, party2 = true, party3 = true, party4 = true }
local icons, known, hooks = {}, {}, {}
local enabled

local function restricted(predicate, ...)
    if not predicate then return false end
    local result = predicate(...)
    return isSecret(result) or result ~= false
end

-- A matching instance ID, true for an anonymous match, false for a different spell, or nil if unreadable.
local function match(aura)
    if isSecret(aura) or type(aura) ~= "table" then return end
    local spell = aura.spellId
    if isSecret(spell) or type(spell) ~= "number" then return end
    if not spells[spell] then return false end
    local id = aura.auraInstanceID
    if addon.isPositiveInteger(id) then return id end
    return true
end

local function scan(unit, knownInstanceRemoved)
    local bySpell = C_UnitAuras.GetUnitAuraBySpellID
    local uncertain = false
    if bySpell then
        local secretSpell = C_Secrets and C_Secrets.ShouldSpellAuraBeSecret
        for spell in pairs(spells) do
            if secretSpell and restricted(secretSpell, spell) then
                uncertain = true
            else
                local aura = bySpell(unit, spell)
                if isSecret(aura) or aura ~= nil then
                    local found = match(aura)
                    if found then return found end
                    uncertain = true
                end
            end
        end
    else
        local secretIndex = C_Secrets and C_Secrets.ShouldUnitAuraIndexBeSecret
        for index = 1, 255 do
            if secretIndex and restricted(secretIndex, unit, index, "HELPFUL") then
                uncertain = true
            else
                local aura = C_UnitAuras.GetAuraDataByIndex(unit, index, "HELPFUL")
                if not isSecret(aura) and aura == nil then break end
                local found = match(aura)
                if found then return found end
                if found == nil then uncertain = true end
            end
            if index == 255 then uncertain = true end
        end
    end
    if uncertain then return end
    -- A missing result is also possible for an invisible or distant party member.
    if unit ~= "player" and not knownInstanceRemoved then
        local visible, connected = UnitIsVisible(unit), UnitIsConnected(unit)
        if isSecret(visible) or visible ~= true or isSecret(connected) or connected ~= true then return end
        local inRange, checked = UnitInRange(unit)
        if isSecret(checked) or checked ~= true or isSecret(inRange) or inRange ~= true then return end
    end
    return false
end

local function readUpdate(unit, update, previous)
    if restricted(C_Secrets and C_Secrets.ShouldAurasBeSecret) or isSecret(update) then return end
    if not update then return scan(unit) end
    local full = update.isFullUpdate
    if isSecret(full) then return end
    if full then return scan(unit) end
    local added = update.addedAuras
    if not isSecret(added) and added then
        for _, aura in ipairs(added) do
            local found = match(aura)
            if found then return found end
        end
    end
    local updated, removed = update.updatedAuraInstanceIDs, update.removedAuraInstanceIDs
    if previous and not isSecret(removed) and removed then
        for _, id in ipairs(removed) do
            if not isSecret(id) and (previous == true or previous == id) then
                -- A different Fortitude rank or caster can still cover this member.
                return scan(unit, previous == id)
            end
        end
    end
    if previous == nil or (not isSecret(updated) and updated and #updated > 0) then return scan(unit) end
end

local function setShown(icon, shown)
    if icon.shown ~= shown then
        icon.texture:SetShown(shown)
        icon.shown = shown
    end
end

local function updateMember(member, icon, update, assignmentOnly)
    local unit = member.displayedUnit
    if isSecret(unit) then unit = nil end
    local guid
    if partyUnits[unit] then
        local ok, result = pcall(UnitGUID, unit)
        if ok and not isSecret(result) and type(result) == "string" and result ~= "" then guid = result end
    end
    if guid then
        if not assignmentOnly or guid ~= icon.guid or unit ~= icon.unit then
            local ok, observed = pcall(readUpdate, unit, update, known[guid])
            if ok and observed ~= nil then known[guid] = observed end
        end
        icon.guid = guid
    end
    icon.unit = unit
    setShown(icon, guid ~= nil and not not known[guid])
end

local function assignmentChanged(member)
    local icon = icons[member]
    if enabled and icon then updateMember(member, icon, nil, true) end
end

local iconSize = 12

local function iconAnchor(party)
    local editor = EditModeManagerFrame
    local horizontal = editor and editor.ShouldRaidFrameUseHorizontalRaidGroups
        and editor:ShouldRaidFrameUseHorizontalRaidGroups(party.groupType)
    if not isSecret(horizontal) and horizontal == true then
        -- The horizontal row reserves 14 units above its members for the party title.
        return "BOTTOMRIGHT", "TOPRIGHT", -1, 1
    end
    local right, screen = party:GetRight(), UIParent and UIParent:GetRight()
    if not isSecret(right) and type(right) == "number" and not isSecret(screen) and type(screen) == "number"
        and (right + iconSize + 1) * party:GetEffectiveScale() > screen * UIParent:GetEffectiveScale() then
        return "RIGHT", "LEFT", -1, 0
    end
    return "LEFT", "RIGHT", 1, 0
end

local function prepare()
    local party = CompactPartyFrame
    local members = party and party.memberUnitFrames
    if not members then return end
    local ok, point, relativePoint, x, y = pcall(iconAnchor, party)
    if not ok then return end
    for _, member in ipairs(members) do
        local icon = icons[member]
        if not icon then
            local overlay = CreateFrame("Frame", nil, member)
            overlay:SetSize(iconSize, iconSize)
            overlay:SetClampedToScreen(true)
            local texture = overlay:CreateTexture(nil, "OVERLAY")
            texture:SetAllPoints(overlay)
            texture:SetTexture("Interface\\Icons\\Spell_Holy_WordFortitude")
            texture:Hide()
            icon = { overlay = overlay, texture = texture, shown = false }
            icons[member] = icon
        end
        if icon.point ~= point then
            icon.overlay:ClearAllPoints()
            icon.overlay:SetPoint(point, member, relativePoint, x, y)
            icon.point = point
        end
    end
end

local refresh
local function partyGenerated()
    if enabled then refresh() end
end

local function layoutChanged(group)
    if group == CompactPartyFrame then partyGenerated() end
end

local function hook(name, callback, owner)
    local target = owner or _G
    if not hooks[name] and type(target[name]) == "function" and hooksecurefunc then
        hooksecurefunc(target, name, callback)
        hooks[name] = true
    end
end

function refresh()
    local active = HoldThePullDB and HoldThePullDB.enabled and HoldThePullDB.fortitude
    if not active and not enabled then return end
    enabled = active
    local retained = {}
    if enabled then
        local ok, locked = pcall(InCombatLockdown)
        if ok and not isSecret(locked) and not locked then
            hook("CompactUnitFrame_SetUnit", assignmentChanged)
            hook("CompactUnitFrame_UpdateUnitEvents", assignmentChanged)
            hook("CompactPartyFrame_Generate", partyGenerated)
            hook("CompactRaidGroup_UpdateLayout", layoutChanged)
            if PartyFrame then hook("OnAnyEditModeSystemAnchorChanged", partyGenerated, PartyFrame) end
            prepare()
        end
    end
    for member, icon in pairs(icons) do
        if enabled then
            updateMember(member, icon)
            if icon.guid then retained[icon.guid] = known[icon.guid] end
        else
            setShown(icon, false)
            icon.guid, icon.unit = nil, nil
        end
    end
    known = retained
end

local function onEvent(event, unit, update)
    if not enabled then return end
    if event == "UNIT_AURA" or event == "UNIT_IN_RANGE_UPDATE" then
        if isSecret(unit) or not partyUnits[unit] then return end
        if event == "UNIT_IN_RANGE_UPDATE" then
            if isSecret(update) or update ~= true then return end
            update = nil
        end
        for member, icon in pairs(icons) do
            local displayed = member.displayedUnit
            if not isSecret(displayed) and displayed == unit then updateMember(member, icon, update) end
        end
    elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD"
        or event == "PLAYER_REGEN_ENABLED" or event == "ADDON_RESTRICTION_STATE_CHANGED" then
        refresh()
    end
end

addon.fortitude = { refresh = refresh, onEvent = onEvent }
