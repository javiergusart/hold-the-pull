local addonName, addon = ...
local settings = addon.settings
local runtime, comms = addon.runtime, addon.comms

function addon.registerOptionalEvent(frame, event)
    local ok, registered = pcall(function()
        local utils = C_EventUtils
        if addon.isSecret(utils) then return end
        local valid = utils and utils.IsEventValid
        if addon.isSecret(valid) then return end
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
local function dispatch(event, arg1, ...)
    if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED" then
        addon.whatsNew.show()
    end
    if event == "PLAYER_LOGIN" then
        settings.finishMigration()
    elseif event == "PLAYER_LOGOUT" then
        settings.save()
        if startup and startup.world then runtime.restoreEntry(startup) end
        runtime.save()
        if not startup then comms.save() end
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        settings.register()
        addon.applyPendingMessage()
        addon.minimap.afterCombat()
        addon.access.afterCombat()
    end
    if not comms.onEvent(event, arg1, ...) then runtime.onEvent(event, arg1, ...) end
end

local function enterWorld(recheck)
    if not startup or not startup.loaded or not startup.world then return end
    if not addon.isSecret(startup.reload) and startup.reload == true then
        -- Recheck incomplete or conflicting group readings before resuming a reload.
        local route = addon.channels.route()
        if not startup.sawRoster or route ~= startup.roster or route ~= startup.worldRoute then
            local savedRoute = runtime.savedRoute()
            if not recheck or not route or (savedRoute and savedRoute ~= route and route ~= startup.roster
                and route ~= startup.laterRoute) then
                if recheck then startup.laterRoute = route end
                if not recheck and not startup.retry then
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
    for _, home in ipairs(entry.homes) do comms.onEvent(home.event, home.category, home.id) end
    runtime.restoreEntry(entry)
    dispatch("PLAYER_ENTERING_WORLD", entry.initial, entry.reload)
end

frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
addon.registerOptionalEvent(frame, "UNIT_IN_RANGE_UPDATE")
local groupEvents = { GROUP_JOINED = true, GROUP_FORMED = true, GROUP_LEFT = true }
for event in pairs(groupEvents) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent", function(_, event, arg1, ...)
    addon.fortitude.onEvent(event, arg1, ...)
    if event == "UNIT_IN_RANGE_UPDATE" then return end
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
        if not startup.loaded then return end
        if event ~= "PLAYER_LOGIN" and event ~= "PLAYER_LOGOUT" then
            enterWorld(true)
            if startup then return end
        end
    end
    dispatch(event, arg1, ...)
end)

EventUtil.ContinueOnAddOnLoaded(addonName, function()
    settings.load()
    addon.fortitude.refresh()
    addon.whatsNew.load()
    runtime.initialize()
    SLASH_HTP1 = "/htp"
    SLASH_HTP2 = "/holdthepull"
    SlashCmdList.HTP = addon.access.slashCommand
    frame:RegisterEvent("PLAYER_LOGIN")
    frame:RegisterEvent("PLAYER_LOGOUT")
    comms.registerEvents(frame)
    runtime.registerEvents(frame)
    settings.register()
    addon.minimap.refresh()
    startup.loaded = true
    enterWorld()
end)
