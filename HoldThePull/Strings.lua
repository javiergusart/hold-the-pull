local _, addon = ...

local holdPrefix = "Hold the pull, "
local previousHold = "Hold the pull. Eating or drinking."
local enUS = {
    title = "HoldThePull",
    defaultHold = holdPrefix .. "eating/drinking.",
    finishMessage = "Done eating/drinking, ready.",
    interruptedMessage = "Break interrupted, back in the fight.",
    localPrefix = "[HoldThePull] ",
    warning = "Hold the pull, %s is eating/drinking.",
    timedWarning = "Hold the pull, %s is eating/drinking, ready in about %ds.",
    timedChatSuffix = " (ready in about %ds)",
    fallbackPlayer = "Player",
    enabled = "New alerts are on.",
    disabled = "New alerts are off.",
    slashHelp = "- /htp opens Settings.\n- /htp test previews a break banner on your screen."
        .. "\n- /htp toggle turns new alerts on or off."
        .. " Announce When Done and Announce When Interrupted still apply to breaks you've already announced."
        .. "\n- /htp whatsnew opens What's New."
        .. "\n- /htp help lists these commands. You can also use /holdthepull.",
    noHeal = "None Selected",
    rankedSpell = "%s (%s)",
    manaPercent = "%d%%",
    resetMessage = "Reset",
    resetMessageTooltip = "Outside combat, click Reset to restore this message.",
    longMessageHint = "Only the text below fits in chat. Your full wording stays in Settings.",
    preview = "Preview Banner",
    previewButton = "Test",
    previewTooltip = "Show a break banner on your screen. To hear it, turn on Play Sound With Banner.",
    minimapOpen = "Left-click to open Settings.",
    minimapToggle = "Right-click to turn new alerts on or off.",
    options = {
        message = { "Group Chat Line",
            'Edit the words after the opening or clear them to send "Hold the pull."'
                .. " Any time estimate still appears." },
        doneMessage = { "Done Chat Line",
            "Choose what your group reads when your food or drink runs out or you stand up." },
        interruptedMessage = { "Interrupted Chat Line",
            "Choose what your group reads when a fight interrupts your break." },
    },
}

enUS.sections = {
    { name = "General",
        { "enabled", true, "Enable HoldThePull",
            "Announce new breaks, show your group's banners and run the extras you enabled."
                .. " Announce When Done and Announce When Interrupted still apply"
                .. " to breaks you've already announced." },
        { "showWhatsNew", true, "Show What's New",
            "Show unread notes after an update. Turning this off skips the current version."
                .. " Turn it back on for the next unread update. Use /htp whatsnew to read the notes any time." },
    },
    { name = "Announcements",
        { "drinks", true, "Announce When Drinking",
            "Tell your group when you start a drink that meets your mana settings." },
        { "foods", true, "Announce When Eating", "Tell your group when you start eating a food the addon recognizes." },
        { "ready", true, "Announce When Done",
            "Done posts when your food or drink runs out or you stand up." },
        { "announceInterrupted", true, "Announce When Interrupted",
            "Tell your group when combat interrupts your break." },
        { "chatTime", true, "Include Time to Full",
            "Add an estimate to your break message if it fits and your current food or drink can get you to full." },
        { "manaPercent", 60, "Only Announce Below Mana %",
            "Announce drinks below this mana level. At 0%, drinks stay quiet."
                .. " Above 0%, a drink can still be announced if WoW hides your mana." },
        { "needMana", false, "Only When Low on a Key Heal",
            "Choose a Key Heal first. Announce drinks only when you lack the mana or other resource to cast it." },
        { "heal", 0, "Key Heal", "Choose the spell to check before announcing a drink." },
    },
    { name = "Chat",
        { "partyChat", true, "Party Chat Line",
            "Send break messages to your regular party. If your only group is an instance party, use instance chat." },
        { "raidChat", true, "Raid Chat in Raids",
            "Send break messages to your regular raid. If your only group is an instance raid, use instance chat." },
        { "raidWarning", false, "Raid Warning When Lead or Assist",
            "When you lead or assist a regular raid, announce the start of your break with a raid warning"
                .. " instead of raid chat and a banner." },
        { "message", enUS.defaultHold, unpack(enUS.options.message) },
        { "doneMessage", enUS.finishMessage, unpack(enUS.options.doneMessage) },
        { "interruptedMessage", enUS.interruptedMessage, unpack(enUS.options.interruptedMessage) },
    },
    { name = "Banners", preview = true,
        { "sendBanner", true, "Send Banner to Group",
            "Send a banner to players who use Hold the Pull. Inside an instance, banners go to your instance group"
                .. " if you have one. Otherwise, they go to your regular party or raid." },
        { "showOwnBanner", true, "Show My Own Banner",
            "Show your own break banner in a regular party when Send Banner to Group is on."
                .. " Turn this off to hide the banner and mute its sound for you only." },
        { "showBanners", true, "Show Banners From Others",
            "Show banners sent to your regular party, regular raid, or instance group by other Hold the Pull users." },
        { "bannerCountdown", true, "Banner Countdown",
            "Show the estimated wait on break banners you send or receive. The number stays the same." },
        { "sound", true, "Play Sound With Banner",
            "Play a sound for each break banner you see, yours or a groupmate's." },
    },
    { name = "Where It's Active",
        { "dungeons", true, "Dungeons", "Allow group break alerts in dungeons." },
        { "raids", true, "Raids", "Allow group break alerts in raid instances." },
        { "openWorld", true, "Open World", "Allow group break alerts outside instances." },
    },
    { name = "Access",
        { "minimap", true, "Show Minimap Button", "Show the HoldThePull button beside the minimap." },
        { "showCompartment", true, "Show in Addon Compartment",
            "Open the numbered button beside the minimap to find HoldThePull."
                .. " Turning this off takes effect after you reload your UI." },
    },
    { name = "Extras",
        { "tankHealerMarks", false, "Tank & Healer Marks",
            "With raid-style party frames and assigned roles, click the glowing blue square to mark a tank"
                .. " or the green triangle to mark a healer. The icon hides after you click it." },
        { "tankMarker", 6, "Tank Marker", "Choose the marker for tanks. The default is Square." },
        { "healerMarker", 4, "Healer Marker", "Choose the marker for healers. The default is Triangle." },
        { "keepMarkIcons", false, "Keep Icons Showing",
            "Keep the icon visible after you click it. It stops glowing until the group or roles change." },
        { "showMarksInRaids", false, "Show in Raids",
            "Show tank and healer icons on compact raid frames. These icons are for display only." },
        { "thankBuffers", false, "Thank Buffers",
            "Try /thank when another player casts a buff on you, even while solo."
                .. " It doesn't send thanks in battlegrounds."
                .. " It skips buffs like those from nearby auras, totems and battle standards." },
    },
    { name = "Where It's Active",
        { "thankDungeons", true, "Dungeons", "Allow Thank Buffers in dungeons." },
        { "thankRaids", true, "Raids", "Allow Thank Buffers in raid instances." },
        { "thankOpenWorld", true, "Open World", "Allow Thank Buffers outside instances." },
    },
}
-- ChatFrameEditBoxTemplate visibleBytes limits the outgoing line, including the fixed opening.
local chatVisibleBytes = 255
local messageDefaults = { message = enUS.defaultHold, doneMessage = enUS.finishMessage,
    interruptedMessage = enUS.interruptedMessage }

local function continuation(byte, first, last)
    return byte and byte >= (first or 128) and byte <= (last or 191)
end

local function cleanUTF8(bytes)
    local result, index = {}, 1
    while index <= #bytes do
        local a, b, c, d = bytes:byte(index, index + 3)
        local width
        if a >= 194 and a <= 223 and continuation(b) then
            width = 2
        elseif a >= 224 and a <= 239 and continuation(b, a == 224 and 160, a == 237 and 159)
            and continuation(c) then
            width = 3
        elseif a >= 240 and a <= 244 and continuation(b, a == 240 and 144, a == 244 and 143)
            and continuation(c) and continuation(d) then
            width = 4
        end
        if width then result[#result + 1] = bytes:sub(index, index + width - 1) end
        index = index + (width or 1)
    end
    return table.concat(result)
end

local legacySeparators = {
    ["—"] = true, ["–"] = true, ["…"] = true,
    ["．"] = true, ["，"] = true, ["！"] = true, ["？"] = true, ["："] = true, ["；"] = true,
    ["。"] = true, ["、"] = true,
    ["\194\160"] = true, ["\225\154\128"] = true, ["\226\128\168"] = true, ["\226\128\169"] = true,
    ["\226\128\175"] = true, ["\226\129\159"] = true, ["\227\128\128"] = true,
}

-- Apostrophes and hyphens can continue the player's word directly after "pull".
local legacyWordJoiners = {
    ["‘"] = true, ["’"] = true, ["ʼ"] = true, ["＇"] = true,
    ["‐"] = true, ["‑"] = true,
}

local function legacySeparatorEnd(suffix, pos)
    local char, after = suffix:match("^([\194-\244][\128-\191]+)()", pos)
    if char and (legacySeparators[char] or char:match("^\226\128[\128-\138]$")) then return after end
end

local function legacySuffixStart(suffix, lastLetter)
    if suffix:lower():match("^hold the pull") then return 1 end
    local pos = 1
    while true do
        local nextPos = suffix:match("^[%s.,!?:;]+()", pos)
        if nextPos then
            pos = nextPos
        elseif suffix:sub(pos, pos) == "-" then
            local nextByte = suffix:sub(pos + 1, pos + 1)
            -- Preserve negative numbers and word-internal hyphens, such as "pull-up".
            if nextByte:match("%d") then break end
            if pos == 1 and nextByte:match("[%a\194-\244]") and not legacySeparatorEnd(suffix, pos + 1) then return end
            pos = pos + 1
        else
            local afterChar = legacySeparatorEnd(suffix, pos)
            if not afterChar then break end
            pos = afterChar
        end
    end
    if pos > 1 then return pos end

    local joinedWord = lastLetter == "l" and "^[A-Z]" or "^[A-Z][a-z]"
    -- AFK can run into an all-caps opening. Other all-caps words may be continuations, as in PULLEY.
    if suffix:match(joinedWord) or suffix:match("^AFK%f[%A]") then return 1 end
    -- Keep a joined UTF-8 suffix byte-for-byte, except apostrophes and hyphens inside a word.
    local firstChar = suffix:match("^([\194-\244][\128-\191]+)")
    if firstChar and not legacyWordJoiners[firstChar] then return 1 end
    if suffix:match("^[-'_][A-Za-z]") then return end
    if suffix:match("^[%d%p]") then return 1 end
end

local function holdSuffix(text, upgradingLegacy, allowBareOpening)
    local openingEnd = text:lower():match("^hold the pull()")
    if not openingEnd then return end
    local suffix = text:sub(openingEnd)
    if suffix:match("^%s*$") then return "" end

    local suffixStart
    if upgradingLegacy then
        suffixStart = legacySuffixStart(suffix, text:sub(openingEnd - 1, openingEnd - 1))
    else
        suffixStart = suffix:match("^%s*[.,!?:;]+%s*()")
    end
    if not suffixStart and allowBareOpening then suffixStart = suffix:match("^%s+()") end
    return suffixStart and suffix:sub(suffixStart)
end

local function cleanMessage(key, text, source)
    local default = messageDefaults[key]
    if type(text) ~= "string" then return default end
    local editingSuffix = source == "editor"
    if key == "message" and editingSuffix then
        if text == "" then return "Hold the pull." end
        if text == previousHold then return text end
    end
    text = text:gsub("[%z\r\n]", "")
    if text:find("|", 1, true) then
        local previous
        repeat
            previous = text
            text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
            text = text:gsub("|r", "")
            text = text:gsub("|n", "")
            text = text:gsub("|H.-|h(.-)|h", "%1")
            text = text:gsub("|T.-|t", "")
            text = text:gsub("|A.-|a", "")
            text = text:gsub("|K.-|k", "")
        until text == previous
        text = text:gsub("|", "")
    end
    local savedPrefix = key == "message" and not source and text:match("^Hold the pull[.,] ")
    if savedPrefix then
        text = text:sub(#savedPrefix + 1)
        if text == "" then return "Hold the pull." end
    elseif key == "message" then
        local upgradingLegacy = source == "legacy"
        local trimmed = text:gsub("^%s+", "")
        local suffix = holdSuffix(trimmed, upgradingLegacy, not editingSuffix)
        if not upgradingLegacy then text = trimmed end
        while suffix do
            if suffix == "" then return "Hold the pull." end
            text = suffix
            suffix = holdSuffix(text, upgradingLegacy)
        end
    end
    text = text:sub(1, chatVisibleBytes):gsub("[\128-\255]+", cleanUTF8)
    if not text:find("%S") then return default end
    return key == "message" and (savedPrefix or holdPrefix) .. text or text
end

local function warningMessage(name, seconds)
    name = name:gsub("|", "")
    if seconds then return enUS.timedWarning:format(name, seconds) end
    return enUS.warning:format(name)
end

local function visibleChatLine(message)
    if #message <= chatVisibleBytes then return message end
    return (message:sub(1, chatVisibleBytes):gsub("[\128-\255]+", cleanUTF8))
end

local function chatHold(seconds)
    local message = HoldThePullDB and HoldThePullDB.message
    if type(message) ~= "string" or message == "" then message = enUS.defaultHold end
    if #message > chatVisibleBytes then return visibleChatLine(message) end
    if not seconds or not HoldThePullDB.chatTime then return message end
    local withTime = message .. enUS.timedChatSuffix:format(seconds)
    if #withTime > chatVisibleBytes then return message end
    return withTime
end

local function localMessage(message)
    print(enUS.localPrefix .. message)
end

addon.strings = {
    enUS = enUS,
    messageDefaults = messageDefaults,
    holdPrefix = holdPrefix,
    previousHold = previousHold,
    chatVisibleBytes = chatVisibleBytes,
    visibleChatLine = visibleChatLine,
    cleanMessage = cleanMessage,
    warningMessage = warningMessage,
    chatHold = chatHold,
    localMessage = localMessage,
}
