-- Park–Miller uses only integers that Lua 5.1 and LuaJIT represent exactly.
local modulus = 2147483647

return function(seed)
    if seed == nil then seed = os.getenv("HTP_TEST_SEED") or 1729 end
    local state = tonumber(seed)
    assert(state and state >= 1 and state < modulus and state == math.floor(state),
        "HTP_TEST_SEED must be an integer between 1 and 2147483646")
    return function(limit)
        assert(type(limit) == "number" and limit >= 1 and limit < modulus and limit == math.floor(limit),
            "expected a positive integer limit below 2147483647")
        state = state * 48271 % modulus
        return (state - 1) % limit + 1
    end
end
