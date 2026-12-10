local _, addon = ...
local isSecret = addon.isSecret

local spells = { [1243] = true, [1244] = true, [1245] = true, [2791] = true,
    [10937] = true, [10938] = true, [21562] = true, [21564] = true }
local partyUnits = { player = true, party1 = true, party2 = true, party3 = true, party4 = true }
local icons, available, known, hooks = {}, {}, {}, {}
local noMembers = {}
local enabled, layoutLocked
local helpful = "HELPFUL"

local function restricted(predicate, ...)
    if not predicate then return false end
    local result = predicate(...)
    return isSecret(result) or result ~= false
end

local function expired(expires)
    return expires and expires <= GetTime()
end

-- A live spell with optional instance ID and expiry, false for no match, or nil if unreadable.
local function match(aura, expectedSpell, previous, secretSpell)
    if isSecret(aura) or type(aura) ~= "table" then return end
    local spell = aura.spellId
    if isSecret(spell) or type(spell) ~= "number" then return end
    if expectedSpell and spell ~= expectedSpell then return end
    if not spells[spell] then return false end
    if secretSpell and restricted(secretSpell, spell) then return end
    local id = aura.auraInstanceID
    if isSecret(id) or type(id) ~= "number" or not (id > 0 and id < math.huge) then id = nil end
    local sameAura = previous and previous.spell == spell and (not id or not previous.id or id == previous.id)
    local expires = aura.expirationTime
    if isSecret(expires) or type(expires) ~= "number" or not (expires > 0 and expires < math.huge) then
        expires = sameAura and previous.expires or nil
    end
    if expired(expires) then
        -- A still-listed expired buff can hide its timer later. Retain its elapsed deadline until it disappears.
        if sameAura and expired(previous.expires) then return end
        return false
    end
    return spell, id, expires
end

local function findSpellAura(unit, spell, bySpell, secretSpell, previous)
    if secretSpell and restricted(secretSpell, spell) then return end
    local aura = bySpell(unit, spell)
    if not isSecret(aura) and aura == nil then return false end
    return match(aura, spell, previous)
end

local function findAura(unit, expectedSpell, previous)
    if not C_UnitAuras then return end
    local bySpell = C_UnitAuras.GetUnitAuraBySpellID
    local secretSpell = C_Secrets and C_Secrets.ShouldSpellAuraBeSecret
    local uncertain = false
    if bySpell then
        if expectedSpell then return findSpellAura(unit, expectedSpell, bySpell, secretSpell, previous) end
        for spell in pairs(spells) do
            local found, id, expires = findSpellAura(unit, spell, bySpell, secretSpell, previous)
            if found then return found, id, expires end
            if found == nil then uncertain = true end
        end
    elseif C_UnitAuras.GetBuffDataByIndex then
        local secretIndex = C_Secrets and C_Secrets.ShouldUnitAuraIndexBeSecret
        for index = 1, 255 do
            if secretIndex and restricted(secretIndex, unit, index, helpful) then
                uncertain = true
            else
                local aura = C_UnitAuras.GetBuffDataByIndex(unit, index, helpful)
                if not isSecret(aura) and aura == nil then break end
                local found, id, expires = match(aura, expectedSpell, previous, secretSpell)
                if found then return found, id, expires end
                if found ~= false then uncertain = true end
            end
            if index == 255 then uncertain = true end
        end
    else
        return
    end
    if not uncertain then return false end
end

local function scan(unit, previous, knownInstanceRemoved)
    local spell, id, expires = findAura(unit, nil, previous)
    if spell ~= false then return spell, id, expires end
    -- A missing result is also possible for an invisible or distant party member.
    if unit ~= "player" and not knownInstanceRemoved then
        local visible, connected = UnitIsVisible(unit), UnitIsConnected(unit)
        if isSecret(visible) or visible ~= true or isSecret(connected) or connected ~= true then return end
        local inRange, checked = UnitInRange(unit)
        if isSecret(checked) or checked ~= true or isSecret(inRange) or inRange ~= true then return end
    end
    return false
end

local function readUpdate(unit, update, guid)
    local previous = known[guid]
    if restricted(C_Secrets and C_Secrets.ShouldAurasBeSecret) or isSecret(update) then return end
    if not update then return scan(unit, previous) end
    local full = update.isFullUpdate
    if isSecret(full) then return end
    if full then return scan(unit, previous) end
    local checkRemoval, knownRemoval
    local removed = update.removedAuraInstanceIDs
    if previous and not isSecret(removed) and removed then
        for _, id in ipairs(removed) do
            if not isSecret(id) and (not previous.id or previous.id == id) then
                checkRemoval, knownRemoval = true, previous.id ~= nil
                if knownRemoval then
                    known[guid] = false
                    previous = nil
                end
                break
            end
        end
    end
    local added = update.addedAuras
    if not isSecret(added) and added then
        for _, aura in ipairs(added) do
            local spell, id, expires = match(aura, nil, previous)
            if spell then return spell, id, expires end
        end
    end
    local updated = update.updatedAuraInstanceIDs
    if checkRemoval or previous == nil or (not isSecret(updated) and updated and #updated > 0) then
        return scan(unit, previous, knownRemoval)
    end
end

local function memberUnit(member)
    local unit = member.displayedUnit
    if isSecret(unit) then return end
    if unit == nil then unit = member.unit end
    if not isSecret(unit) and partyUnits[unit] then return unit end
end

local function memberGUID(unit)
    if not unit then return end
    local ok, guid = pcall(UnitGUID, unit)
    if ok and not isSecret(guid) and type(guid) == "string" and guid ~= "" then return guid end
end

local function partyMembers()
    local party = CompactPartyFrame
    if party then
        local grouped, raid = IsInGroup(), IsInRaid()
        if not isSecret(grouped) and grouped == true and not isSecret(raid) and raid == false then
            return party.memberUnitFrames or noMembers
        end
    end
    return noMembers
end

local function contains(members, member)
    for _, current in ipairs(members) do
        if current == member then return true end
    end
    return false
end

local function memberVisible(member)
    local party = CompactPartyFrame
    if not party then return false end
    local partyVisible, visible = party:IsVisible(), member:IsVisible()
    return not isSecret(partyVisible) and partyVisible == true and not isSecret(visible) and visible == true
end

local function ownsTooltip(tooltip, frame)
    if not tooltip then return false end
    local owned = tooltip:IsOwned(frame)
    return not isSecret(owned) and owned == true
end

local function closeTooltip(frame)
    local tooltip = GameTooltip
    if ownsTooltip(tooltip, frame) then tooltip:Hide() end
end

local function setShown(icon, shown)
    if icon.shown ~= shown then
        icon.shown = shown
        if not shown then closeTooltip(icon.frame) end
        icon.frame:SetShown(shown)
    end
end

local function tooltipInstance(icon)
    local observation = known[icon.guid]
    if not icon.shown or not observation or not contains(partyMembers(), icon.member) or not memberVisible(icon.member)
        or memberUnit(icon.member) ~= icon.unit or memberGUID(icon.unit) ~= icon.guid
        or restricted(C_Secrets and C_Secrets.ShouldAurasBeSecret) then return end
    local _, id = findAura(icon.unit, observation.spell, observation)
    if id and not restricted(C_Secrets and C_Secrets.ShouldUnitAuraInstanceBeSecret, icon.unit, id) then return id end
end

local function updateTooltip(icon, entering)
    local frame, tooltip = icon.frame, GameTooltip
    if not tooltip or (not entering and not ownsTooltip(tooltip, frame)) then return end
    local ok, id = pcall(tooltipInstance, icon)
    if ok and id and tooltip.SetUnitBuffByAuraInstanceID then
        if entering then
            local owned = pcall(tooltip.SetOwner, tooltip, frame, "ANCHOR_RIGHT")
            if not owned or not ownsTooltip(tooltip, frame) then
                closeTooltip(frame)
                return
            end
        end
        local called, shown = pcall(tooltip.SetUnitBuffByAuraInstanceID, tooltip, icon.unit, id, helpful)
        if called and not isSecret(shown) and shown == true then return end
    end
    closeTooltip(frame)
end

local updateMember
local function scheduleExpiry(guid, observation)
    local function recheck()
        if known[guid] ~= observation then return end
        local remaining = observation.expires - GetTime()
        if remaining > 0 then
            C_Timer.After(remaining, recheck)
            return
        end
        local members = partyMembers()
        for member, icon in pairs(icons) do
            if contains(members, member) then
                local unit = memberUnit(member)
                if icon.guid == guid or memberGUID(unit) == guid then updateMember(member, icon, unit) end
            elseif icon.guid == guid then
                setShown(icon, false)
            end
        end
    end
    C_Timer.After(math.max(0, observation.expires - GetTime()), recheck)
end

function updateMember(member, icon, unit, update, assignmentOnly)
    local guid = memberGUID(unit)
    local changed = unit ~= icon.unit or guid ~= icon.guid
    if guid and (changed or not assignmentOnly) then
        local ok, spell, id, expires = pcall(readUpdate, unit, update, guid)
        if ok then
            local previous = known[guid]
            if not id and expires and previous and previous.spell == spell and previous.expires == expires then
                id = previous.id
            end
            if spell and (not previous or previous.spell ~= spell or previous.id ~= id
                or previous.expires ~= expires) then
                local observation = { spell = spell, id = id, expires = expires }
                known[guid] = observation
                if expires then scheduleExpiry(guid, observation) end
            elseif spell == false then
                known[guid] = false
            end
        end
    end
    if changed then closeTooltip(icon.frame) end
    icon.guid, icon.unit = guid, unit
    local observation = guid and known[guid]
    setShown(icon, not not observation and not expired(observation.expires) and memberVisible(member))
    if icon.shown then updateTooltip(icon, false) end
end

local function assignmentChanged(member)
    local icon = icons[member]
    if not enabled or not icon then return end
    if contains(partyMembers(), member) then
        updateMember(member, icon, memberUnit(member), nil, true)
    else
        setShown(icon, false)
    end
end

local function createIcon()
    local frame = CreateFrame("Frame", nil, UIParent)
    local icon = { frame = frame, shown = false }
    frame:SetSize(12, 12)
    frame:SetFrameStrata("MEDIUM")
    local texture = frame:CreateTexture(nil, "OVERLAY")
    texture:SetAllPoints(frame)
    texture:SetTexture("Interface\\Icons\\Spell_Holy_WordFortitude")
    local setClicks = frame.SetMouseClickEnabled or frame.EnableMouse
    local setMotion = frame.SetMouseMotionEnabled or frame.EnableMouseMotion
    if setClicks and setMotion then
        frame:SetScript("OnEnter", function() updateTooltip(icon, true) end)
        frame:SetScript("OnLeave", closeTooltip)
        -- Installing hover scripts can enable clicks. Keep targeting on the party frame.
        setClicks(frame, false)
        setMotion(frame, true)
    end
    frame:SetScript("OnUpdate", function()
        local member = icon.member
        if not contains(partyMembers(), member) or not memberVisible(member) then
            setShown(icon, false)
            return
        end
        local unit = memberUnit(member)
        if unit ~= icon.unit then updateMember(member, icon, unit, nil, true) end
        if icon.shown then updateTooltip(icon, false) end
    end)
    frame:Hide()
    return icon
end

local function prepare(members)
    for _, member in ipairs(members) do
        if not icons[member] then
            local icon = table.remove(available) or createIcon()
            icon.frame:ClearAllPoints()
            icon.frame:SetPoint("TOPRIGHT", member, "TOPRIGHT", -2, -2)
            icon.member = member
            icons[member] = icon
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
    if not active then
        if enabled then
            enabled = false
            for _, icon in pairs(icons) do
                setShown(icon, false)
                icon.guid, icon.unit = nil, nil
            end
            known = {}
        end
        return
    end
    enabled = true
    local members = partyMembers()
    for member, icon in pairs(icons) do
        if not contains(members, member) then
            setShown(icon, false)
            if members[1] then
                icon.member, icon.guid, icon.unit = nil, nil, nil
                icons[member] = nil
                available[#available + 1] = icon
            end
        end
    end
    if not layoutLocked then
        local ok, locked = pcall(InCombatLockdown)
        if ok and not isSecret(locked) and not locked then
            hook("CompactUnitFrame_SetUnit", assignmentChanged)
            hook("CompactUnitFrame_UpdateUnitEvents", assignmentChanged)
            hook("CompactPartyFrame_Generate", partyGenerated)
            hook("CompactRaidGroup_UpdateLayout", layoutChanged)
            if PartyFrame then hook("OnAnyEditModeSystemAnchorChanged", partyGenerated, PartyFrame) end
            prepare(members)
        end
    end
    if not members[1] then return end
    local retained = {}
    for _, member in ipairs(members) do
        local icon, unit = icons[member], memberUnit(member)
        if icon then updateMember(member, icon, unit) end
        local guid = icon and icon.guid or memberGUID(unit)
        if guid then retained[guid] = known[guid] end
    end
    known = retained
end

local function onEvent(event, unit, update)
    if event == "PLAYER_REGEN_DISABLED" then
        layoutLocked = true
    elseif event == "PLAYER_REGEN_ENABLED" then
        layoutLocked = false
    end
    if not enabled then return end
    if event == "UNIT_AURA" or event == "UNIT_IN_RANGE_UPDATE" then
        if isSecret(unit) or not partyUnits[unit] then return end
        if event == "UNIT_IN_RANGE_UPDATE" then
            if isSecret(update) or update ~= true then return end
            update = nil
        end
        local members = partyMembers()
        for _, member in ipairs(members) do
            if not icons[member] then
                refresh()
                break
            end
        end
        for member, icon in pairs(icons) do
            if contains(members, member) then
                local displayed = memberUnit(member)
                if displayed == unit then
                    updateMember(member, icon, displayed, update)
                elseif displayed ~= icon.unit then
                    updateMember(member, icon, displayed, nil, true)
                end
            else
                setShown(icon, false)
            end
        end
    elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD"
        or event == "PLAYER_REGEN_ENABLED" or event == "ADDON_RESTRICTION_STATE_CHANGED"
        or event == "GROUP_JOINED" or event == "GROUP_FORMED" or event == "GROUP_LEFT" then
        refresh()
    end
end

addon.fortitude = { refresh = refresh, onEvent = onEvent }
