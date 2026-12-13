local installMinimapAPI = dofile("tests/minimap-api.lua")

local entries
local function readEntries()
    local result = {}
    for line in io.lines("HoldThePull/HoldThePull_Camelot.toc") do
        local path = line:match("^%s*([^#%s][^%s]+)%s*$")
        if path then
            path = path:gsub("\\", "/")
            if path:match("%.lua$") then
                local chunk = assert(loadfile("HoldThePull/" .. path))
                result[#result + 1] = { chunk = chunk, library = path:match("^Libs/") }
            else
                assert(path == "SettingsMessage.xml", "unexpected TOC entry " .. path)
                local xml = assert(io.open("HoldThePull/" .. path))
                local source = xml:read("*a")
                xml:close()
                assert(source:find('mixin="HoldThePullMessageControlMixin"', 1, true))
                result[#result + 1] = { template = source:gsub("<!%-%-.-%-%->", "") }
            end
        end
    end
    return result
end

return function(env)
    local addon = {}
    local loaded, pending = {}, {}
    env.EventUtil = { ContinueOnAddOnLoaded = function(name, callback)
        assert(not pending[name])
        if loaded[name] then callback() else pending[name] = callback end
    end }
    env.CreateFromMixins = function(...)
        local result = {}
        for i = 1, select("#", ...) do
            for key, value in pairs(select(i, ...) or {}) do result[key] = value end
        end
        return result
    end
    local createAddonFrame = env.CreateFrame
    local createMinimapFrame = installMinimapAPI(env)
    if not entries then entries = readEntries() end
    for _, entry in ipairs(entries) do
        if entry.chunk then
            env.CreateFrame = entry.library and createMinimapFrame or createAddonFrame
            setfenv(entry.chunk, env)("HoldThePull", addon)
            setfenv(entry.chunk, _G)
        else
            assert(env.HoldThePullMessageControlMixin)
            env.HoldThePullMessageControlTemplate = entry.template
        end
    end
    assert(pending.HoldThePull)
    return addon, function(name)
        name = name or "HoldThePull"
        local callback = pending[name]
        loaded[name], pending[name] = true, nil
        if callback then callback() end
    end
end
