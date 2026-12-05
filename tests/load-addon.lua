local installMinimapAPI = dofile("tests/minimap-api.lua")

return function(env)
    local addon = {}
    local onLoaded
    env.EventUtil = { ContinueOnAddOnLoaded = function(name, callback)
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
    local createMinimapFrame = installMinimapAPI(env)
    for line in io.lines("HoldThePull/HoldThePull_Camelot.toc") do
        local path = line:match("^%s*([^#%s][^%s]+)%s*$")
        if path then
            path = path:gsub("\\", "/")
            if path:match("%.lua$") then
                env.CreateFrame = path:match("^Libs/") and createMinimapFrame or createAddonFrame
                setfenv(assert(loadfile("HoldThePull/" .. path)), env)("HoldThePull", addon)
            else
                assert(path == "SettingsMessage.xml", "unexpected TOC entry " .. path)
                local xml = assert(io.open("HoldThePull/" .. path))
                local source = xml:read("*a")
                xml:close()
                assert(source:find('mixin="HoldThePullMessageControlMixin"', 1, true))
                assert(env.HoldThePullMessageControlMixin)
                env.HoldThePullMessageControlTemplate = source:gsub("<!%-%-.-%-%->", "")
            end
        end
    end
    return addon, assert(onLoaded)
end
