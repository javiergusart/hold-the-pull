local _, addon = ...
local isSecret = addon.isSecret
local zoneSettings = { party = "dungeons", raid = "raids", none = "openWorld" }
local bannerZones = { dungeons = "bannerDungeons", raids = "bannerRaids", openWorld = "bannerOpenWorld" }
local homeRoutes = { PARTY = true, RAID = true }
local senderHomeID, lastDepartedHomeID, returnHomeID, senderSawSolo
local unidentifiedDelivery, restoredHomeID, olderHomeID
local senderInstanceID, instanceJoinPendingRoster

local partyUnits, raidUnits = {}, {}
for i = 1, 4 do partyUnits[i] = "party" .. i end
for i = 1, 40 do raidUnits[i] = "raid" .. i end

local function zone()
    local instanceType = "none"
    if IsInInstance then instanceType = select(2, IsInInstance()) end
    if not isSecret(instanceType) and type(instanceType) == "string" then
        return zoneSettings[instanceType], true
    end
end

local function breaksEnabled(zoneKey)
    return addon.profile.breaksEnabled and addon.profile[zoneKey]
end

local function bannersEnabled(zoneKey)
    return addon.profile.bannersEnabled and addon.profile[bannerZones[zoneKey]]
end

local function readableBoolean(value)
    if not isSecret(value) and type(value) == "boolean" then return value end
end

local function instanceMembership()
    if not LE_PARTY_CATEGORY_INSTANCE then return false end
    return readableBoolean(IsInGroup(LE_PARTY_CATEGORY_INSTANCE))
end

local function groupRoute(allowPartialDeparture, ...)
    local grouped = readableBoolean(IsInGroup(...))
    if grouped == nil then return end
    local raid = readableBoolean(IsInRaid(...))
    if raid == nil then
        if allowPartialDeparture and not grouped then return "LOCAL" end
    elseif grouped then
        return raid and "RAID" or "PARTY"
    elseif not raid then
        return "LOCAL"
    end
end

local function route()
    local instance = instanceMembership()
    if instance == false then
        local channel = groupRoute(false)
        local home = _G.LE_PARTY_CATEGORY_HOME
        if not home or groupRoute(false, home) == channel then return channel end
        return
    end
    if instance == true and _G.LE_PARTY_CATEGORY_HOME then
        local home = groupRoute(true, _G.LE_PARTY_CATEGORY_HOME)
        return home == "LOCAL" and "INSTANCE_CHAT" or home
    end
end

local function homeRosterRoute()
    local home = _G.LE_PARTY_CATEGORY_HOME
    if home then return groupRoute(true, home) end
    if instanceMembership() == false then return groupRoute(true) end
end

local function bannerRoute()
    local instance = instanceMembership()
    if instance == nil then return end
    if instance then
        local inside = IsInInstance and readableBoolean(IsInInstance())
        if inside == nil then return end
        if inside then return "INSTANCE_CHAT" end
    end
    local home = homeRosterRoute()
    if homeRoutes[home] then return home end
end

local function validHomeID(id)
    return not isSecret(id) and type(id) == "string" and #id > 0 and #id <= 128
end

local function updateInstanceDelivery(delivery, joined)
    if delivery and delivery.markerRoster and (not delivery.markerInstance or delivery.markerInstance ~= joined) then
        delivery.markerRoster = nil
    end
    if delivery and delivery.route == "INSTANCE_CHAT" then
        delivery.away = not joined or joined ~= delivery.instance or nil
        return true
    end
end

local function updateInstanceDeliveries(delivery, deferred, joined)
    local changed = updateInstanceDelivery(delivery, joined)
    for _, pending in pairs(deferred) do
        if updateInstanceDelivery(pending.delivery, joined) then changed = true end
    end
    return changed
end

local function observeInstanceRoster(delivery, member, deferred)
    if member == true then
        instanceJoinPendingRoster = nil
    elseif member == false and not instanceJoinPendingRoster then
        senderInstanceID = nil
        updateInstanceDeliveries(delivery, deferred)
    end
end

local function observeSenderInstance(event, id, delivery, member, deferred)
    if not validHomeID(id) then id = nil end
    if event == "GROUP_LEFT" then
        if (id and senderInstanceID and id ~= senderInstanceID) or (not id and member ~= false) then return end
        id = nil
    elseif not id then
        return
    end
    senderInstanceID, instanceJoinPendingRoster = id, id and member ~= true
    return updateInstanceDeliveries(delivery, deferred, id)
end

local function restoreInstanceDelivery(delivery, instance, pendingRoster)
    if validHomeID(instance) then delivery.instance = instance end
    if not delivery.away then
        senderInstanceID = delivery.instance
        instanceJoinPendingRoster = senderInstanceID and not isSecret(pendingRoster) and pendingRoster == true
    end
end

local function identifyDelivery(id)
    if unidentifiedDelivery then
        unidentifiedDelivery.home, unidentifiedDelivery.afterHome = id, nil
        unidentifiedDelivery.away, unidentifiedDelivery.needsName = nil, nil
        unidentifiedDelivery.needsJoin = nil
        unidentifiedDelivery.laterHomes = nil
        unidentifiedDelivery = nil
    end
end

local function outsideHome()
    return readableBoolean(IsInGroup()) == false or instanceMembership() == true
end

local function rememberHomeDeparture(delivery)
    delivery.away, delivery.laterHomes = true, delivery.laterHomes or {}
    delivery.afterHome = nil
end

local function rememberLaterHome(homes, id)
    if homes[""] or homes[id] then return end
    local count = 0
    for _ in pairs(homes) do
        count = count + 1
        if count == 40 then
            -- After overflow, a missing ID can no longer identify the original group.
            for key in pairs(homes) do homes[key] = nil end
            homes[""] = true
            return
        end
    end
    homes[id] = true
end

local function observeSenderHome(event, category, id, homeFinish, delivery, observed, toldHomes)
    local home = _G.LE_PARTY_CATEGORY_HOME
    if isSecret(home) or home == nil then return end
    local explicitHome = not isSecret(category) and category == home
    local laterHomes = unidentifiedDelivery and unidentifiedDelivery.laterHomes
    local current = senderHomeID or restoredHomeID
    local roster, outside
    if observed then
        roster, outside = observed.route, observed.outside
    else
        roster = homeRosterRoute()
        outside = roster == "LOCAL" and outsideHome()
    end
    if event == "GROUP_JOINED" or event == "GROUP_FORMED" then
        if explicitHome and unidentifiedDelivery and unidentifiedDelivery.away and not laterHomes then
            unidentifiedDelivery = nil
        end
        if not explicitHome or not validHomeID(id) then return end
        if id == senderHomeID then
            returnHomeID = nil
            return roster == "PARTY" or roster == "RAID"
        end
        if (current and current ~= id) or (unidentifiedDelivery and not laterHomes) then
            -- A finish owed to an earlier group needs the leave as confirmation. Otherwise follow the join.
            if id == lastDepartedHomeID and (not current or homeFinish(id)
                or (delivery and delivery.previousHome == id)) then
                returnHomeID = id
                return
            end
            if homeFinish(id) or (current and id == olderHomeID) then return end
        end
        if laterHomes then rememberLaterHome(laterHomes, id) else identifyDelivery(current or id) end
        if current and current ~= id then
            lastDepartedHomeID = current
        elseif id == lastDepartedHomeID then
            lastDepartedHomeID = nil
        end
        senderHomeID, returnHomeID, senderSawSolo = id, nil, nil
        restoredHomeID = nil
        return true
    end
    local solo = roster == "LOCAL" and outside
    local departure = event == "GROUP_LEFT" and explicitHome and validHomeID(id)
    if departure and id == returnHomeID then returnHomeID = nil end
    local leaving = current
    -- After a switch and reload, the old Hold survives only in this meal's history.
    local unnamed = toldHomes[1] and toldHomes[1].how
    local visits = laterHomes or (unnamed and toldHomes)
    local namesOldHome = departure and visits and not visits[""] and not visits[id] and id ~= leaving
        and id ~= lastDepartedHomeID and not (delivery and id == delivery.home)
    if namesOldHome then
        local pending = unidentifiedDelivery
        identifyDelivery(id)
        if unnamed then
            toldHomes[id], toldHomes[1] = unnamed, nil
        elseif pending ~= delivery then
            olderHomeID = id
        end
        if solo and not leaving and not next(visits) then leaving = id end
        if not solo then
            if pending and not senderHomeID then pending.away = true end
            return true
        end
    end
    if departure and not leaving and unidentifiedDelivery and not laterHomes and (senderSawSolo or solo) then
        leaving = id
        if id == lastDepartedHomeID then
            if not solo then return end
        elseif unidentifiedDelivery.needsJoin and not solo then
            olderHomeID = id
            return
        elseif solo or unidentifiedDelivery.afterHome then
            identifyDelivery(id)
        end
    end
    if solo or (departure and id == leaving) then
        -- Keep the previous visit available for matching a later named leave.
        if restoredHomeID and not laterHomes and (not departure or id == restoredHomeID) then
            identifyDelivery(restoredHomeID)
        end
        if unidentifiedDelivery then
            if unidentifiedDelivery.afterHome then unidentifiedDelivery.away = true end
            if solo then rememberHomeDeparture(unidentifiedDelivery) end
        end
        lastDepartedHomeID = leaving or lastDepartedHomeID
        senderHomeID, returnHomeID = not solo and returnHomeID or false, nil
        senderSawSolo = solo
        restoredHomeID = nil
        return true
    end
end

local function matchesHomeRoute(channel)
    return homeRoutes[channel] and homeRosterRoute() == channel
end

local function senderHome(channel)
    if senderHomeID and matchesHomeRoute(channel) then return senderHomeID end
end

local function admitDelivery(delivery)
    if delivery.route == "INSTANCE_CHAT" then
        delivery.instance = senderInstanceID
        instanceJoinPendingRoster = nil
    elseif delivery.home then
        returnHomeID = nil
    elseif not senderHomeID and matchesHomeRoute(delivery.route) then
        if senderSawSolo then
            -- A late leave could name the previous unidentified home instead of this Hold's group.
            if unidentifiedDelivery and unidentifiedDelivery.laterHomes then delivery.needsJoin = true end
            delivery.afterHome = lastDepartedHomeID or true
        end
        unidentifiedDelivery = delivery
    end
end

local function restoreHomeHistory(current, departed)
    -- A saved home can corroborate its leave. A live join still establishes the route.
    if senderHomeID == nil and validHomeID(current) then restoredHomeID = current end
    if not lastDepartedHomeID and validHomeID(departed)
        and (not senderHomeID or (validHomeID(current) and senderHomeID == current)) then
        lastDepartedHomeID = departed
    end
end

local function restoreUnidentifiedDelivery(delivery, afterHome, laterHomes)
    if laterHomes then
        local homes = {}
        if not isSecret(laterHomes[""]) and laterHomes[""] == true then
            homes[""] = true
        else
            for id, seen in pairs(laterHomes) do
                if validHomeID(id) and not isSecret(seen) and seen == true then rememberLaterHome(homes, id) end
                if homes[""] then break end
            end
        end
        delivery.away, delivery.laterHomes = true, homes
        senderSawSolo, unidentifiedDelivery = not restoredHomeID, delivery
        return
    end
    if senderSawSolo and homeRosterRoute() == "LOCAL" and outsideHome() then rememberHomeDeparture(delivery) end
    if not afterHome or delivery.laterHomes then
        if not delivery.laterHomes then delivery.away = nil end
        unidentifiedDelivery = delivery
        return
    end
    delivery.afterHome = afterHome
    if senderHomeID == nil then
        if not lastDepartedHomeID and type(afterHome) == "string" then lastDepartedHomeID = afterHome end
        senderSawSolo, unidentifiedDelivery, delivery.needsName = true, delivery, true
    elseif delivery.away or senderHomeID == false or senderHomeID == afterHome then
        delivery.away = true
    else
        delivery.home, delivery.afterHome = senderHomeID, nil
    end
end

local function inDeliveryHome(delivery)
    if not delivery.home then return not (delivery.away or delivery.needsName or delivery.needsJoin) end
    if senderHomeID == nil then return not delivery.away end
    delivery.needsName = nil
    delivery.away = senderHomeID ~= delivery.home or nil
    return not delivery.away
end

local function chatRoute(channel)
    if channel == "INSTANCE_CHAT" then return readableBoolean(IsInRaid(LE_PARTY_CATEGORY_INSTANCE)) ~= nil end
    return homeRoutes[channel]
end

local space, hyphen = string.byte(" "), string.byte("-")
local function validName(name)
    if isSecret(name) or type(name) ~= "string" or name == "" or #name > 128 or name:find("%c") then return end
    local first, last = name:byte(1), name:byte(-1)
    if first == space or first == hyphen or last == space or last == hyphen then return end
    local placeholder = UNKNOWNOBJECT
    if not isSecret(placeholder) and type(placeholder) == "string" and #name == #placeholder
        and name:lower() == placeholder:lower() then return end
    return name
end

local function readNameAPI(fn, ...)
    if type(fn) == "function" then
        local ok, value = pcall(fn, ...)
        if ok and not isSecret(value) then return value end
    end
end

local function unitFullName(unit)
    local get = GetUnitName or (NameUtil and NameUtil.FormatUnitNameForDisplay)
    return validName(readNameAPI(get, unit))
end

local function displayName(unit, full)
    full = full or unitFullName(unit)
    local showFull = readNameAPI(RegionalUniqueNamesEnabled) == false
        or readNameAPI(C_PlayerInfo and C_PlayerInfo.ShouldDisplaySurname) == true
    if showFull and full then return full end

    local first = unit and validName(readNameAPI(NameUtil and NameUtil.GetUnitFirstName, unit))
    if showFull then return first end
    if first and full and first ~= full then return first end
    local name = first or full
    if not name then return end
    local separators = Constants and Constants.CharacterNameSeparatorConsts
    local separator = separators and separators.CHARACTERNAME_SURNAME_SEPARATOR
    if isSecret(separator) or type(separator) ~= "string" or separator == "" then separator = " " end
    local split = name:find(separator, 1, true)
    if split then return validName(name:sub(1, split - 1)) end
    return name
end

local function rosterSlots(channel)
    local raid = channel == "RAID"
    local instance = instanceMembership()
    if instance == nil then return end
    local category = instance and LE_PARTY_CATEGORY_INSTANCE or _G.LE_PARTY_CATEGORY_HOME
    local count = GetNumGroupMembers and GetNumGroupMembers(category)
    if instance then
        raid = readableBoolean(IsInRaid(category))
        if raid == nil then return end
    end
    if not isSecret(count) and type(count) == "number" and count >= 1 and count <= (raid and 40 or 5)
        and count % 1 == 0 then
        -- Numbered unit tokens have no category argument. Only the instance count can be trusted in overlap.
        if instance then return count end
        return count, raid and raidUnits or partyUnits, raid and count or count - 1
    end
end

local function senderKey(sender)
    if not validName(sender) then return end
    if Ambiguate then sender = validName(readNameAPI(Ambiguate, sender, "none")) end
    return sender and sender:lower()
end

local function bannerRoster(channel)
    local instance = instanceMembership()
    if instance == nil then return end
    if channel ~= "INSTANCE_CHAT" then
        if homeRosterRoute() ~= channel then return end
        if not instance then return rosterSlots(channel) end
        local count = GetNumGroupMembers and GetNumGroupMembers(_G.LE_PARTY_CATEGORY_HOME)
        local names = readNameAPI(GetHomePartyInfo)
        if isSecret(count) or type(count) ~= "number" or count % 1 ~= 0 or count < 1
            or count > (channel == "RAID" and 40 or 5) or type(names) ~= "table" or #names ~= count - 1 then return end
        return count, nil, count - 1, names
    end
    if not instance then return end
    local count = rosterSlots(channel)
    -- Use the active slots and check category membership before trusting a name.
    if count then
        local raid = readableBoolean(IsInRaid(LE_PARTY_CATEGORY_INSTANCE))
        if raid ~= nil then return count, raid and raidUnits or partyUnits, raid and count or count - 1 end
    end
end

local function bannerSlot(channel, units, index, names)
    if names then
        local name = names[index]
        return senderKey(name), nil, validName(name)
    end
    local unit = units[index]
    if channel == "INSTANCE_CHAT" then
        local guid = readNameAPI(UnitGUID, unit)
        local inGroup = C_PartyInfo and C_PartyInfo.IsGUIDInGroup
        if type(guid) ~= "string" or guid == "" or readNameAPI(inGroup, guid, LE_PARTY_CATEGORY_INSTANCE) ~= true then
            return
        end
    end
    local name = unitFullName(unit)
    return name and name:lower(), unit, name
end

local function scanRoster(channel, count, units, slots, names)
    local visible = {}
    local members = { count = count, complete = true }
    for index = 1, slots do
        local key = bannerSlot(channel, units, index, names)
        if key then
            local unique = visible[key] == nil
            if unique then members[#members + 1] = key end
            visible[key] = unique
        else
            members.complete = false
        end
    end
    return members, visible
end

local function observeRoster(channel, previous, viewer, snapshot)
    if not homeRoutes[channel] and channel ~= "INSTANCE_CHAT" then return end
    local count, units, slots, names
    if viewer then count, units, slots, names = bannerRoster(channel)
    else count, units, slots = rosterSlots(channel) end
    if not count then return previous, false end
    if not slots then return { count = count }, not previous or previous.count ~= count end
    local members, visible
    if snapshot and snapshot.units == units and snapshot.count == count then
        -- Comms has finished checking recipients. Keep only the list for the next update.
        members, visible = snapshot, snapshot.visible
        members.visible, members.viewer, members.units = nil, nil, nil
    else
        members, visible = scanRoster(channel, count, units, slots, names)
    end
    if viewer then
        members.viewer, members.visible, members.units = viewer:lower(), visible, units
        members.complete = members.complete and #members == slots
        if visible[members.viewer] then visible[members.viewer] = false end
    end
    if previous and previous.count == count then
        -- A missing name confirms a departure only when no unreadable slot can account for it.
        for _, key in ipairs(previous) do
            if visible[key] == nil then
                if #members == slots then return members, true end
                members[#members + 1] = key
            end
        end
        return members, false
    end
    return members, true
end

local function rosterMember(key, channel)
    local viewer = unitFullName("player")
    if not viewer or key == viewer:lower() then return end
    local _, units, slots, names = bannerRoster(channel)
    if not slots then return end
    local unit, fullName, unresolved
    for index = 1, slots do
        local candidate, token, name = bannerSlot(channel, units, index, names)
        if not candidate then
            unresolved = true
        elseif candidate == key then
            if fullName then return end
            unit, fullName = token, name
        end
    end
    if fullName then return fullName, unit end
    if not unresolved then return false end
end

addon.channels = { zone = zone, breaksEnabled = breaksEnabled, bannersEnabled = bannersEnabled,
    route = route, bannerRoute = bannerRoute,
    chatRoute = chatRoute,
    doneMuted = function(key)
        local profile = addon.profile
        return not profile.ready or not profile.breaksEnabled or profile[key] == false
    end,
    instanceMembership = instanceMembership, observeSenderInstance = observeSenderInstance,
    observeInstanceRoster = observeInstanceRoster,
    restoreInstanceDelivery = restoreInstanceDelivery,
    senderInstance = function() return senderInstanceID end,
    pendingInstanceJoin = function() return instanceJoinPendingRoster end,
    homeRosterRoute = homeRosterRoute, senderKey = senderKey, validName = validName,
    rosterMember = rosterMember, unitFullName = unitFullName, displayName = displayName,
    observeSenderHome = observeSenderHome, senderHome = senderHome, inDeliveryHome = inDeliveryHome,
    admitDelivery = admitDelivery, identifyDelivery = identifyDelivery,
    homeHistory = function() return senderHomeID or restoredHomeID, lastDepartedHomeID end,
    restoreHomeHistory = restoreHomeHistory,
    pendingReturnHome = function() return returnHomeID end,
    restoreUnidentifiedDelivery = restoreUnidentifiedDelivery,
    validHomeID = validHomeID, outsideHome = outsideHome,
    partyUnits = partyUnits, raidUnits = raidUnits, observeRoster = observeRoster }
