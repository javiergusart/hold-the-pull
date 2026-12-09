local _, addon = ...
local isSecret = addon.isSecret
local zoneSettings = { party = "dungeons", raid = "raids", none = "openWorld" }
local senderHomeID, lastDepartedHomeID, returnHomeID, senderSawSolo
local unidentifiedDelivery, restoredHomeID, olderHomeID
local senderInstanceID, instanceJoinPendingRoster

local function zone()
    local instanceType = "none"
    if IsInInstance then instanceType = select(2, IsInInstance()) end
    if not isSecret(instanceType) and type(instanceType) == "string" then
        return zoneSettings[instanceType], true
    end
end

local function zoneEnabled(zoneKey)
    return zoneKey and HoldThePullDB[zoneKey]
end

local function instanceMembership()
    if LE_PARTY_CATEGORY_INSTANCE then
        local instance = IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
        if not isSecret(instance) and type(instance) == "boolean" then return instance end
    else
        return false
    end
end

local function groupRoute(allowPartialDeparture, ...)
    local grouped = IsInGroup(...)
    if isSecret(grouped) or type(grouped) ~= "boolean" then return end
    local raid = IsInRaid(...)
    if isSecret(raid) or type(raid) ~= "boolean" then
        if allowPartialDeparture and not grouped then return "LOCAL" end
        return
    end
    if raid and not grouped then return end
    return raid and "RAID" or grouped and "PARTY" or "LOCAL"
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

local function validHomeID(id)
    return not isSecret(id) and type(id) == "string" and #id > 0 and #id <= 128
end

local function updateInstanceDeliveries(delivery, deferred, joined)
    local function update(owner)
        if owner and owner.route == "INSTANCE_CHAT" then
            owner.away = not joined or joined ~= owner.instance or nil
            return true
        end
    end
    local changed = update(delivery)
    for _, pending in pairs(deferred) do
        if update(pending.delivery) then changed = true end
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
    if event == "GROUP_LEFT" then
        if validHomeID(id) and senderInstanceID and id ~= senderInstanceID then return end
        if member ~= false and not validHomeID(id) then return end
        senderInstanceID = nil
        instanceJoinPendingRoster = nil
    elseif validHomeID(id) then
        senderInstanceID = id
        instanceJoinPendingRoster = member ~= true
    else
        return
    end
    return updateInstanceDeliveries(delivery, deferred, senderInstanceID)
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
    local grouped = IsInGroup()
    return (not isSecret(grouped) and grouped == false) or instanceMembership() == true
end

local function rememberHomeDeparture(delivery)
    delivery.away, delivery.laterHomes = true, delivery.laterHomes or {}
    delivery.afterHome = nil
end

local function observeSenderHome(event, category, id, homeFinish, activeHome, observed)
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
            -- Only the last observed departure can support a return before the current leave.
            if id == lastDepartedHomeID then
                returnHomeID = id
                return
            end
            if homeFinish(id) or (current and id == olderHomeID) then return end
        end
        if laterHomes then laterHomes[id] = true else identifyDelivery(id) end
        if current and current ~= id then
            lastDepartedHomeID = current
        elseif id == lastDepartedHomeID then
            lastDepartedHomeID = nil
        end
        senderHomeID, returnHomeID, senderSawSolo = id, nil, nil
        restoredHomeID = nil
        return true
    end
    local solo = (event == "GROUP_LEFT" or event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD"
        or event == "LOADING_SCREEN_DISABLED") and roster == "LOCAL" and outside
    local departure = event == "GROUP_LEFT" and explicitHome and validHomeID(id)
    if departure and id == returnHomeID then returnHomeID = nil end
    local leaving = current
    local namesOldHome = departure and laterHomes and not laterHomes[id] and id ~= leaving
        and id ~= lastDepartedHomeID and id ~= activeHome
    if namesOldHome then
        local pending = unidentifiedDelivery
        identifyDelivery(id)
        olderHomeID = id
        if solo and not leaving and not next(laterHomes) then leaving = id end
        if not solo then
            if not leaving then pending.away = true end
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

local function homeBreakAvailable(channel)
    -- Use a solo reading to separate breaks when the new home GUID is still unknown.
    return (senderHomeID or senderSawSolo) and (channel == "PARTY" or channel == "RAID")
        and homeRosterRoute() == channel
end

local function senderHome(channel)
    if senderHomeID and homeBreakAvailable(channel) then return senderHomeID end
end

local function admitDelivery(delivery)
    if delivery.route == "INSTANCE_CHAT" then
        delivery.instance = senderInstanceID
        instanceJoinPendingRoster = nil
    elseif delivery.home then
        returnHomeID = nil
    elseif senderSawSolo and homeBreakAvailable(delivery.route) then
        -- A late leave could name the previous unidentified home instead of this Hold's group.
        if unidentifiedDelivery and unidentifiedDelivery.laterHomes then delivery.needsJoin = true end
        delivery.afterHome = lastDepartedHomeID or true
        unidentifiedDelivery = delivery
    elseif senderHomeID == nil and (delivery.route == "PARTY" or delivery.route == "RAID")
        and homeRosterRoute() == delivery.route then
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
        for id, seen in pairs(laterHomes) do
            if validHomeID(id) and not isSecret(seen) and seen == true then homes[id] = true end
        end
        delivery.away, delivery.laterHomes = true, homes
        senderSawSolo, unidentifiedDelivery = true, delivery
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
    if senderHomeID == delivery.home then delivery.away = nil else delivery.away = true end
    return not delivery.away
end

local function textEnabled(channel)
    if channel == "INSTANCE_CHAT" then
        local raid = IsInRaid(LE_PARTY_CATEGORY_INSTANCE)
        if isSecret(raid) or type(raid) ~= "boolean" then return end
        channel = raid and "RAID" or "PARTY"
    end
    if channel == "PARTY" then return HoldThePullDB.partyChat end
    if channel == "RAID" then return HoldThePullDB.raidChat end
end

local function raidOfficer()
    local leader = UnitIsGroupLeader and UnitIsGroupLeader("player", _G.LE_PARTY_CATEGORY_HOME)
    if not isSecret(leader) and leader == true then return true end
    local assist = UnitIsGroupAssistant and UnitIsGroupAssistant("player")
    return not isSecret(assist) and assist == true
end

local function validName(name)
    if isSecret(name) or type(name) ~= "string" or name == "" or #name > 128 or name:find("%c")
        or name:find("^[ %-]") or name:find("[ %-]$") then return end
    local placeholder = UNKNOWNOBJECT
    if not isSecret(placeholder) and type(placeholder) == "string"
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

    local first = validName(readNameAPI(NameUtil and NameUtil.GetUnitFirstName, unit))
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

local function groupSize(raid)
    local instance = instanceMembership()
    if instance == nil then return end
    local category = instance and LE_PARTY_CATEGORY_INSTANCE or _G.LE_PARTY_CATEGORY_HOME
    local count = GetNumGroupMembers and GetNumGroupMembers(category)
    if instance then
        raid = IsInRaid(category)
        if isSecret(raid) or type(raid) ~= "boolean" then return end
    end
    if not isSecret(count) and type(count) == "number" and count >= 1 and count <= (raid and 40 or 5)
        and count % 1 == 0 then return count, instance end
end

local function observeRoster(channel, previous)
    if not (channel == "PARTY" or channel == "RAID" or channel == "INSTANCE_CHAT") then return end
    local raid = channel == "RAID"
    local count, instance = groupSize(raid)
    if not count then return previous, false end
    -- The count is category-specific. Skip numbered unit tokens here because they take no category argument.
    if instance then return { count = count }, not previous or previous.count ~= count end
    local slots = raid and count or count - 1
    local members, visible = { count = count }, {}
    for index = 1, slots do
        local name = unitFullName((raid and "raid" or "party") .. index)
        if name then
            local key = name:lower()
            if not visible[key] then
                members[#members + 1] = key
                visible[key] = true
            end
        end
    end
    if previous and previous.count == count then
        -- A missing name confirms a departure only when no unreadable slot can account for it.
        for _, key in ipairs(previous) do
            if not visible[key] then
                if #members == slots then return members, true end
                members[#members + 1] = key
            end
        end
        return members, false
    end
    return members, true
end

local function senderKey(sender)
    if not validName(sender) then return end
    if Ambiguate then sender = validName(readNameAPI(Ambiguate, sender, "none")) end
    return sender and sender:lower()
end

-- A false result confirms absence. An unreadable roster leaves an existing Hold paired.
local function rosterMember(key, channel)
    local player = unitFullName("player")
    if not player or key == player:lower() then return end
    local raid = channel == "RAID"
    local count, instance = groupSize(raid)
    if not count or instance then return end
    local matchedUnit, matchedName, unresolved
    for index = 1, raid and count or count - 1 do
        local unit = (raid and "raid" or "party") .. index
        local member = unitFullName(unit)
        if not member then
            unresolved = true
        elseif key == member:lower() then
            if matchedUnit then return end
            matchedUnit, matchedName = unit, member
        end
    end
    if matchedUnit then return matchedUnit, matchedName end
    if not unresolved then return false end
end

addon.channels = { zone = zone, zoneEnabled = zoneEnabled, route = route, textEnabled = textEnabled,
    instanceMembership = instanceMembership, observeSenderInstance = observeSenderInstance,
    observeInstanceRoster = observeInstanceRoster,
    restoreInstanceDelivery = restoreInstanceDelivery,
    senderInstance = function() return senderInstanceID end,
    pendingInstanceJoin = function() return instanceJoinPendingRoster end,
    raidOfficer = raidOfficer, homeRosterRoute = homeRosterRoute, senderKey = senderKey, validName = validName,
    rosterMember = rosterMember, unitFullName = unitFullName, displayName = displayName,
    observeSenderHome = observeSenderHome, senderHome = senderHome, inDeliveryHome = inDeliveryHome,
    homeBreakAvailable = homeBreakAvailable, admitDelivery = admitDelivery,
    homeHistory = function() return senderHomeID or restoredHomeID, lastDepartedHomeID end,
    restoreHomeHistory = restoreHomeHistory,
    pendingReturnHome = function() return returnHomeID end,
    restoreUnidentifiedDelivery = restoreUnidentifiedDelivery,
    validHomeID = validHomeID, outsideHome = outsideHome,
    observeRoster = observeRoster }
