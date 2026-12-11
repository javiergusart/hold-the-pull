local _, addon = ...

local function observe(sample, now, current, maximum)
    local previous = sample.current
    if not current or maximum ~= sample.maximum or not previous or current < previous then
        sample.current, sample.maximum = current, maximum
        sample.gainAt, sample.rate = nil, nil
    elseif current > previous then
        local previousGain = sample.gainAt
        if previousGain and now > previousGain then
            sample.rate = (current - previous) / (now - previousGain)
        else
            sample.rate = nil
        end
        sample.current, sample.gainAt = current, now
    end
end

local function displaySeconds(seconds)
    if seconds and seconds >= 1 and seconds <= 3600 then return seconds end
end

local function estimate(samples, now, gainDeadline)
    local chatSeconds, bannerSeconds, waiting = 0, 0, false
    for _, sample in pairs(samples) do
        local current = sample.current
        if not current then return end
        local missing = sample.maximum - current
        if missing > 0 then
            local expires = sample.expires
            if not expires or expires <= now then return end
            local rate = sample.rate
            if rate and (not gainDeadline or sample.gainAt <= gainDeadline) then
                local projected, remaining = missing / rate, expires - now
                local seconds = math.floor(projected + 0.5)
                bannerSeconds = math.max(bannerSeconds, math.min(seconds, math.floor(remaining)))
                if projected > remaining then
                    chatSeconds = nil
                elseif chatSeconds then
                    chatSeconds = math.max(chatSeconds, seconds)
                end
            else
                waiting = true
            end
        end
    end
    if waiting then return nil, nil, true end
    return displaySeconds(chatSeconds), displaySeconds(bannerSeconds)
end

addon.timing = { observe = observe, estimate = estimate }
