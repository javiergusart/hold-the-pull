local addonName, addon = ...
local settings = addon.settings
local runtime, comms, whatsNew = addon.runtime, addon.comms, addon.whatsNew
local runtimeOnlyEvents, manaEvents = runtime.runtimeOnlyEvents, addon.power.manaEvents
local protect = addon.protect

function addon.registerOptionalEvent(frame, event)
    local ok, registered = pcall(function()
        local valid = C_EventUtils and C_EventUtils.IsEventValid
        local supported = true
        if valid then supported = valid(event) end
        if not addon.isSecret(supported) and supported == true then
            local result = frame:RegisterEvent(event)
            if not addon.isSecret(result) and type(result) == "boolean" then return result end
            if frame.IsEventRegistered then return frame:IsEventRegistered(event) end
        end
    end)
    return ok and not addon.isSecret(registered) and registered == true
end

local frame = CreateFrame("Frame")
local startup = { homes = {}, instances = {} }

-- An error in one of these can't stop break alerts or leave the addon thinking you're still fighting.
local function finishCombatWork()
    protect(settings.register)
    protect(addon.spellBook.afterCombat)
    protect(addon.applyPendingMessage)
    protect(addon.minimap.afterCombat)
    protect(addon.access.afterCombat)
end

local function dispatch(event, arg1, arg2, ...)
    if event == "PLAYER_ROLES_ASSIGNED" then return end
    if event == "PLAYER_LOGIN" then
        protect(addon.power.login, frame)
    elseif event == "PLAYER_LOGOUT" then
        settings.save()
        if startup and startup.world then
            comms.restoreEntry(startup, true)
            runtime.restoreEntry(startup, true)
            startup = nil
        end
        runtime.save()
        comms.save(startup ~= nil)
        return
    elseif event == "PLAYER_REGEN_DISABLED" then
        addon.banner.hidePreview()
    elseif event == "PLAYER_REGEN_ENABLED" then
        finishCombatWork()
    end
    local handled, roster = comms.onEvent(event, arg1, arg2, ...)
    if not handled then runtime.onEvent(event, arg1, arg2, roster) end
end

-- Markers refresh last so an error in them can't stop breaks, banners or thanks.
local function refreshMarks(event, entered)
    if event == "PLAYER_ROLES_ASSIGNED" then
        addon.partyMarks.update(true)
    elseif event == "GROUP_ROSTER_UPDATE" or event == "GROUP_LEFT" then
        addon.partyMarks.rosterChanged()
    elseif entered or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED" then
        addon.partyMarks.update()
    end
end

-- Pass the event that settles startup. The caller still dispatches it and refreshes the markers.
local function enterWorld(recheck, event)
    if not startup or not startup.loaded or not startup.world then return end
    if not addon.isSecret(startup.reload) and startup.reload == true then
        -- Recheck incomplete or conflicting group readings before resuming a reload.
        local route = addon.channels.route()
        if not startup.sawRoster or route ~= startup.roster or route ~= startup.worldRoute then
            local savedRoute = runtime.savedRoute()
            local conflict = route and savedRoute and savedRoute ~= route and route ~= startup.roster
                and not startup.laterRechecked
            if not recheck or not route or conflict then
                if recheck and conflict then startup.laterRechecked = true end
                if (not recheck or conflict) and not startup.retry then
                    startup.retry = true
                    C_Timer.After(0, function()
                        if startup then startup.retry = nil end
                        enterWorld(true)
                    end)
                end
                return
            end
        end
    end
    local entry = startup
    startup = nil
    comms.restoreEntry(entry)
    runtime.restoreEntry(entry)
    dispatch("PLAYER_ENTERING_WORLD", entry.initial, entry.reload)
    if entry.combatEnded and event ~= "PLAYER_REGEN_ENABLED" and addon.access.inCombat() == false then
        entry.combatEnded = nil
        finishCombatWork()
    end
    if not event then refreshMarks("PLAYER_ENTERING_WORLD") end
end

for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
    frame:RegisterEvent(event)
end
if addon.registerOptionalEvent(frame, "LOADING_SCREEN_DISABLED") then
    addon.registerOptionalEvent(frame, "LOADING_SCREEN_ENABLED")
end
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("PLAYER_ROLES_ASSIGNED")
local groupEvents = { GROUP_JOINED = true, GROUP_FORMED = true, GROUP_LEFT = true }
for event in pairs(groupEvents) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent", function(_, event, arg1, ...)
    if event == "SPELLS_CHANGED" then
        addon.spellBook.scan()
        return
    elseif event == "SPELL_TEXT_UPDATE" then
        addon.spellBook.textUpdated(arg1)
        return
    elseif event == "ADDON_LOADED" then
        protect(addon.minimap.addonLoaded)
        return
    end
    if not startup and (runtimeOnlyEvents[event] or manaEvents[event]) then
        runtime.onEvent(event, arg1, ...)
        return
    end
    protect(whatsNew.onEvent, event)
    if event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then return end
    local entered
    if startup then
        if event == "GROUP_ROSTER_UPDATE" then
            startup.sawRoster, startup.roster = true, addon.channels.route()
            startup.instances[#startup.instances + 1] = { member = addon.channels.instanceMembership() }
            enterWorld()
            return
        elseif event == "PLAYER_ENTERING_WORLD" then
            if not startup.world then
                startup.world, startup.initial, startup.reload = true, arg1, ...
                startup.worldRoute = addon.channels.route()
            end
            enterWorld()
            return
        elseif groupEvents[event] then
            if addon.isSecret(arg1) or arg1 == nil then return end
            local group = addon.channels
            if arg1 == _G.LE_PARTY_CATEGORY_HOME then
                startup.instances[#startup.instances + 1] = { member = group.instanceMembership() }
                startup.homes[#startup.homes + 1] = { event = event, category = arg1, id = ...,
                    route = group.homeRosterRoute(), outside = group.outsideHome() }
                startup.sawRoster, startup.roster = true, group.route()
                enterWorld()
            elseif arg1 == _G.LE_PARTY_CATEGORY_INSTANCE then
                startup.instances[#startup.instances + 1] = { event = event, id = ...,
                    member = group.instanceMembership() }
            end
            return
        end
        if event == "PLAYER_REGEN_ENABLED" then startup.combatEnded = true end
        if not startup.loaded then return end
        if event ~= "PLAYER_LOGIN" and event ~= "PLAYER_LOGOUT" then
            enterWorld(true, event)
            if startup then return end
            entered = true
        end
    end
    dispatch(event, arg1, ...)
    refreshMarks(event, entered)
end)

EventUtil.ContinueOnAddOnLoaded(addonName, function()
    local freshInstall = settings.load()
    if freshInstall == nil then
        frame:SetScript("OnEvent", nil)
        return
    end
    protect(whatsNew.load, freshInstall)
    runtime.initialize()
    SLASH_HTP1 = "/htp"
    SLASH_HTP2 = "/holdthepull"
    SlashCmdList.HTP = addon.access.slashCommand
    frame:RegisterEvent("PLAYER_LOGOUT")
    comms.registerEvents(frame)
    runtime.registerEvents(frame)
    protect(settings.register)
    protect(addon.minimap.refresh)
    frame:RegisterEvent("ADDON_LOADED")
    startup.loaded = true
    EventUtil.ContinueOnAddOnLoaded("Blizzard_CompactRaidFrames", function()
        addon.partyMarks.initParty(not startup)
    end)
    enterWorld()
    -- Prepare the markers now in case a reload finishes during a fight.
    if startup then addon.partyMarks.updateParty() end
end)
