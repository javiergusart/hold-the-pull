local installMinimapAPI = dofile("tests/minimap-api.lua")

local entries
local function readEntries()
    local result = {}
    for line in io.lines("HoldThePull/HoldThePull_Camelot.toc") do
        local path = line:match("^%s*([^#%s][^%s]+)%s*$")
        if path then
            path = path:gsub("\\", "/")
            local chunk = assert(loadfile("HoldThePull/" .. path))
            result[#result + 1] = { chunk = chunk, library = path:match("^Libs/") }
        end
    end
    return result
end

return function(env)
    local addon = {}
    local onLoaded
    env.EventUtil = { ContinueOnAddOnLoaded = function(name, callback)
        if name == "Blizzard_CompactRaidFrames" then return callback() end
        assert(name == "HoldThePull" and not onLoaded)
        onLoaded = callback
    end }
    env.CreateFromMixins = function(...)
        local result = {}
        for i = 1, select("#", ...) do
            for key, value in pairs(select(i, ...) or {}) do result[key] = value end
        end
        return result
    end
    local createAddonFrame = env.CreateFrame
    local createMinimapFrame, libraryEvent = installMinimapAPI(env)
    if not entries then entries = readEntries() end
    for _, entry in ipairs(entries) do
        env.CreateFrame = entry.library and createMinimapFrame or createAddonFrame
        setfenv(entry.chunk, env)("HoldThePull", addon)
        setfenv(entry.chunk, _G)
    end
    return addon, assert(onLoaded), libraryEvent
end
