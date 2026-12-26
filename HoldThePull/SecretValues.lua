local _, addon = ...

local isSecret = issecretvalue or function() return false end
addon.isSecret = isSecret

function addon.readableBoolean(value)
    if not isSecret(value) and type(value) == "boolean" then return value end
end

-- Lua 5.1's xpcall drops arguments, so report the error through WoW's handler after pcall.
function addon.protect(fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok and geterrorhandler then pcall(geterrorhandler(), result) end
    return ok, result
end

function addon.isPositiveInteger(value)
    return not isSecret(value) and type(value) == "number" and value > 0 and value < math.huge and value % 1 == 0
end
