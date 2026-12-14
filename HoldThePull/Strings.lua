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
    outOfManaMessage = "Out of mana, need a drink.",
    fallbackPlayer = "Player",
    enabled = "Hold the Pull is on.",
    disabled = "Hold the Pull is off.",
    slashHelp = "- /htp opens Settings.\n- /htp test previews a break banner on your screen."
        .. "\n- /htp toggle turns alerts, banners, thanks and marks on or off."
        .. " Announce When Done and Announce When Interrupted still apply to breaks you've already announced."
        .. "\n- /htp marks hides or brings back all party mark icons, outside combat."
        .. "\n- /htp whatsnew opens What's New."
        .. "\n- /htp help lists these commands. You can also use /holdthepull.",
    anySpell = "Any Spell",
    unavailableSpell = "Previous spell unavailable",
    highestRank = "Highest Rank",
    spellWithRank = "%s (%s)",
    resetMessage = "Reset",
    resetMessageTooltip = "Restore the default message while you're out of combat.",
    longMessageHint = "Your full text stays in Settings, but only the part below fits in chat.",
    preview = "Preview Banner",
    previewButton = "Test",
    previewTooltip = "Show a sample banner only on your screen. It plays a sound if Play Sound for My Banner is on.",
    hideMark = "Hide this icon",
    hideAllMarks = "Hide all icons",
    marksHint = "Hidden until you leave the group completely."
        .. "\nBring them back with /htp marks or Show beside Bring Back Hidden Icons in Settings.",
    addonDisabled = "Turn on Hold the Pull in Settings first.",
    marksDisabled = "Turn on Tank & Healer Marks in Settings first.",
    marksPartyOnly = "Join a party to show or hide tank and healer icons.",
    marksCombat = "Wait until combat ends, then try again.",
    restoreMarks = "Bring Back Hidden Icons",
    restoreMarksButton = "Show",
    restoreMarksTooltip = "Outside combat, click Show to bring back party icons you hid"
        .. " or that hid after you clicked them. Type /htp marks to hide or show them all.",
    minimapOpen = "Left-click to open Settings.",
    minimapToggle = "Right-click to turn alerts, banners, thanks and marks on or off.",
    options = {
        message = { "Break Chat Line",
            'Edit the words after "Hold the pull," or clear them to send "Hold the pull."' },
        doneMessage = { "Done Chat Line",
            "Edit the message your group sees when you finish a break." },
        interruptedMessage = { "Interrupted Chat Line",
            "Edit the message your group sees when combat interrupts your break." },
        outOfManaMessage = { "Out of Mana Chat Line",
            "Edit the message your group sees when you're out of mana." },
    },
}

enUS.sections = {
    { name = "General",
        { "enabled", true, "Enable Hold the Pull",
            "Turn on your chosen alerts, banners, thanks and marks."
                .. " Announce When Done and Announce When Interrupted"
                .. " still apply to breaks you've already announced." },
        { "showWhatsNew", true, "Show What's New",
            "Show update notes after an update, when you're out of combat"
                .. " and not inside a dungeon, raid or battleground."
                .. " Type /htp whatsnew to read them any time. Turning this off skips the current update." },
    },
    { name = "Group Chat",
        { "partyChat", true, "Party Chat",
            "Send break and mana messages to your party."
                .. " If you only have an instance party, messages go to instance chat." },
        { "raidChat", true, "Raid Chat",
            "Send break and mana messages to your raid."
                .. " If you only have an instance raid, messages go to instance chat." },
    },
    { name = "Break Announcements",
        { "drinks", true, "Announce When Drinking",
            "Tell your group when you start a drink Hold the Pull recognizes." },
        { "foods", true, "Announce When Eating",
            "Tell your group when you start eating a food Hold the Pull recognizes." },
        { "ready", true, "Announce When Done",
            "Tell your group when you finish eating or drinking, or start moving." },
        { "announceInterrupted", true, "Announce When Interrupted",
            "Send your Interrupted message once when combat starts during an announced break."
                .. " If the game blocks chat at that moment, the message is skipped, not sent later." },
        { "message", enUS.defaultHold, unpack(enUS.options.message) },
        { "doneMessage", enUS.finishMessage, unpack(enUS.options.doneMessage) },
        { "interruptedMessage", enUS.interruptedMessage, unpack(enUS.options.interruptedMessage) },
    },
    { name = "Use In (Breaks and Banners)",
        { "dungeons", true, "Dungeons", "Use break messages and banners in dungeons." },
        { "raids", true, "Raids", "Use break messages and banners in raid instances." },
        { "openWorld", true, "World", "Use break messages and banners outside instances." },
    },
    { name = "Out of Mana",
        { "announceOutOfMana", false, "Enable Out of Mana Alerts",
            "Tell your group once when a spell fails because you don't have enough mana."
                .. " Works on mana-using classes only. It won't repeat until you drink or start a new fight." },
        { "watchedSpell", "", "Mana Check Spell",
            'Any Spell alerts on any "Not enough mana" error.'
                .. " Pick a spell to alert only when you also lack mana for it."
                .. " Highest Rank follows new ranks as you learn them. Your choice is shared by all your characters."
                .. " If chat is locked, Any Spell sends your message after the fight."
                .. " For a chosen spell, you must still lack mana for it." },
        { "outOfManaMessage", enUS.outOfManaMessage, unpack(enUS.options.outOfManaMessage) },
    },
    { name = "Use In (Out of Mana)",
        { "manaDungeons", true, "Dungeons", "Allow out-of-mana alerts in dungeons." },
        { "manaRaids", false, "Raids", "Allow out-of-mana alerts inside raid instances." },
        { "manaOpenWorld", true, "World", "Allow out-of-mana alerts outside instances." },
    },
    { name = "Banners", preview = true,
        { "sendBanner", true, "Send Banner to Group",
            "Send your break banner to group members who use Hold the Pull."
                .. " Inside an instance, your instance group gets it if you have one." },
        { "showOwnBanner", true, "Show My Own Banner",
            "Show your own break banner when you announce a break in a regular party."
                .. " Turn this off to hide it and mute its sound for you." },
        { "ownBannerSound", true, "Play Sound for My Banner",
            "Play a sound for your own banner and the preview."
                .. " You can still hear the preview when your banner is hidden." },
        { "showBanners", true, "Show Others' Banners",
            "Show break banners from other group members who use Hold the Pull." },
        { "otherBannerSound", true, "Play Sound for Others' Banners",
            "Play a sound when another player's banner appears." },
    },
    { name = "Thank Buffers",
        { "thankBuffers", false, "Enable Thank Buffers",
            "Try to thank players who give you a new buff, even when you're solo."
                .. " Skips buffs shorter than 30 seconds, Battle Shout and most nearby auras."
                .. " Waits five minutes before thanking the same player again." },
    },
    { name = "Use In (Thank Buffers)",
        { "thankDungeons", true, "Dungeons", "Thank players who buff you in dungeons." },
        { "thankRaids", true, "Raids", "Thank players who buff you in raid instances." },
        { "thankOpenWorld", true, "World", "Thank players who buff you outside instances." },
    },
    { name = "Tank & Healer Marks", restoreMarks = true,
        { "tankHealerMarks", false, "Enable Tank & Healer Marks", function()
            local db = HoldThePullDB
            return ("On party frames shown in the raid-frame style, tanks get %s and healers get %s."
                .. " Left-click an icon to ask the game to mark that player, even in combat."
                .. " If the game allows it, the new mark replaces a different one."
                .. " Outside combat, right-click to hide one or all icons until you leave the group.")
                :format(_G["RAID_TARGET_" .. db.tankMarker], _G["RAID_TARGET_" .. db.healerMarker])
        end },
        { "tankMarker", 6, "Tank Marker", "Choose the icon for players assigned to tank." },
        { "healerMarker", 4, "Healer Marker", "Choose the icon for players assigned to heal." },
        { "keepMarkIcons", false, "Keep Icons Showing",
            "Keep party icons visible after you left-click them."
                .. " When off, the icon hides after an out-of-combat click until the group changes"
                .. " or you bring icons back. In combat, clicking only marks the player." },
        { "showMarksInRaids", false, "Show Icons on Raid Frames",
            "Show your tank and healer icons on raid frames."
                .. " These icons only show roles, and clicking them does nothing." },
    },
    { name = "Access",
        { "minimap", true, "Show Minimap Button",
            "Show a button beside the minimap to open Settings or toggle alerts." },
        { "showCompartment", true, "Show in Addon Compartment",
            "List Hold the Pull in the numbered menu beside the minimap."
                .. " Reload the game interface to hide it after turning this off." },
    },
}
-- ChatFrameEditBoxTemplate visibleBytes limits the outgoing line, including the fixed opening.
local chatVisibleBytes = 255
local messageDefaults = { message = enUS.defaultHold, doneMessage = enUS.finishMessage,
    interruptedMessage = enUS.interruptedMessage, outOfManaMessage = enUS.outOfManaMessage }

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

local function warningMessage(name)
    name = name:gsub("|", "")
    return enUS.warning:format(name)
end

local function visibleChatLine(message)
    if #message <= chatVisibleBytes then return message end
    return (message:sub(1, chatVisibleBytes):gsub("[\128-\255]+", cleanUTF8))
end

local function chatHold()
    local message = HoldThePullDB and HoldThePullDB.message
    if type(message) ~= "string" or message == "" then message = enUS.defaultHold end
    return visibleChatLine(message)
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
