local _, addon = ...

local isSecret = issecretvalue or function() return false end
addon.isSecret = isSecret

function addon.isPositiveInteger(value)
    return not isSecret(value) and type(value) == "number" and value > 0 and value < math.huge and value % 1 == 0
end
