local _, addon = ...

local function observe(sample, now, current, maximum)
    if not current or maximum ~= sample.maximum or not sample.current or current < sample.current then
        sample.current, sample.maximum = current, maximum
        sample.gainAt, sample.rate = nil, nil
    elseif current > sample.current then
        local previousGain = sample.gainAt
        if previousGain and now > previousGain then
            sample.rate = (current - sample.current) / (now - previousGain)
        else
            sample.rate = nil
        end
        sample.current, sample.gainAt = current, now
    end
end

local function estimate(samples, now, gainDeadline)
    local longest, waiting = 0, false
    for _, sample in pairs(samples) do
        if not sample.current then return end
        local missing = sample.maximum - sample.current
        if missing > 0 then
            local expires = sample.expires
            if not expires or expires <= now then return end
            if sample.rate and (not gainDeadline or sample.gainAt <= gainDeadline) then
                local seconds = math.floor(missing / sample.rate + 0.5)
                longest = math.max(longest, math.min(seconds, math.floor(expires - now)))
            else
                waiting = true
            end
        end
    end
    if waiting then return nil, true end
    if longest >= 1 and longest <= 3600 then return longest end
end

addon.timing = { observe = observe, estimate = estimate }
