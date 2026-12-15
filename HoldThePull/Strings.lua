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
    disabled = "Paused. Breaks you already announced can still send a final message.",
    slashHelp = "- /htp opens Settings.\n- /htp test previews a banner just for you."
        .. "\n- /htp toggle pauses or resumes breaks, banners, thanks and markers."
        .. " Announced breaks can still finish.\n  Settings, preview and toggle wait until combat ends."
        .. "\n- /htp marks hides or restores all party icons outside combat where markers are on."
        .. "\n- /htp whatsnew opens What's New, even during a fight."
        .. "\n- /htp help lists these commands. You can also use /holdthepull.",
    anySpell = "Any Spell",
    unavailableSpell = "Previous spell unavailable",
    highestRank = "Highest Rank",
    spellWithRank = "%s (%s)",
    resetMessage = "Reset",
    resetMessageTooltip = "Restore the default message while you're out of combat.",
    longMessageHint = "Your full text stays in Settings, but only the part below fits in chat.",
    preview = "Preview Banner",
    previewTooltip = "Show a sample banner only on your screen. It uses the sound setting for your own banner.",
    worksIn = "Works In",
    resetSettings = "Reset Hold the Pull to Default Settings",
    resetSettingsTooltip = "Outside combat, restore defaults and resume the addon. Your minimap button stays in place.",
    hideMark = "Hide this icon",
    hideAllMarks = "Hide all icons",
    marksHint = "Hidden until you leave the group or reload your interface."
        .. "\nTo bring back all icons, click Show under Tank & Healer Markers in Settings.",
    addonDisabled = "Type /htp toggle to resume Hold the Pull first.",
    marksDisabled = "Turn on Tank & Healer Markers in Settings first.",
    marksPartyOnly = "Join a party to show or hide tank and healer icons.",
    marksCombat = "Wait until combat ends, then try again.",
    restoreMarks = "Bring Back Hidden Markers on Frames",
    restoreMarksButton = "Show",
    restoreMarksTooltip = "Outside combat, click Show to bring back all hidden party icons."
        .. " Type /htp marks to hide them all or bring them back if none are showing.",
    minimapOpen = "Left-click to open Settings.",
    minimapToggle = "Right-click to pause or resume breaks, banners, thanks and markers."
        .. "\nBoth clicks take effect after the fight.",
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
    { name = "General", heading = true,
        { "showWhatsNew", true, "Show What's New",
            "Show update notes after an update, when you're out of combat"
                .. " and not inside a dungeon, raid or battleground."
                .. " Type /htp whatsnew to read them any time. Turning this off skips the current update." },
        { "minimap", true, "Show Minimap Button",
            "Left-click the minimap button for Settings or right-click to pause or resume the addon." },
        { "showCompartment", true, "Show in Addon Compartment",
            "List Hold the Pull in the numbered menu beside the minimap."
                .. " Reload the game interface to hide it after turning this off." },
    },
    { name = "Breaks",
        { "breaksEnabled", true, "Enable Breaks",
            "Send break and mana messages where you choose below. Banners have their own switch." },
        { "dungeons", true, "Dungeons", "Send break and mana messages in dungeons." },
        { "raids", true, "Raids", "Send break and mana messages in raid instances." },
        { "openWorld", true, "Open World", "Send break and mana messages outside instances." },
        { "drinks", true, "Announce When Drinking",
            "Allow break messages and banners when you start a drink Hold the Pull recognizes." },
        { "foods", true, "Announce When Eating",
            "Allow break messages and banners when you start eating a food Hold the Pull recognizes." },
        { "message", enUS.defaultHold, unpack(enUS.options.message) },
        { "ready", true, "Announce When Done",
            "Tell your group when you finish eating or drinking, or start moving." },
        { "doneMessage", enUS.finishMessage, unpack(enUS.options.doneMessage) },
        { "announceInterrupted", true, "Announce When Interrupted",
            "Send your interrupted message once if a fight starts during a break you've announced."
                .. " If the game blocks chat then, skip the message." },
        { "interruptedMessage", enUS.interruptedMessage, unpack(enUS.options.interruptedMessage) },
        { "announceOutOfMana", false, "Announce When Out of Mana",
            "Tell your group once when a spell fails because you don't have enough mana."
                .. " Works on mana-using classes only. It won't repeat until you drink or start a new fight."
                .. " Dying cancels a waiting alert." },
        { "outOfManaMessage", enUS.outOfManaMessage, unpack(enUS.options.outOfManaMessage) },
        { "watchedSpell", "", "Mana Check Spell",
            'Any Spell alerts on any "Not enough mana" error.'
                .. " Pick a spell to alert only when you also lack mana for it."
                .. " Highest Rank follows new ranks as you learn them. Your choice is shared by all your characters."
                .. " If the game blocks chat during a fight, Any Spell sends your message afterward."
                .. " For a chosen spell, you must still lack mana for it." },
    },
    { name = "Banners", preview = true,
        { "bannersEnabled", true, "Enable Banners",
            "Show or send break banners in your group, even when break chat is off." },
        { "bannerDungeons", true, "Dungeons", "Use break banners in dungeons." },
        { "bannerRaids", true, "Raids", "Use break banners in raid instances." },
        { "bannerOpenWorld", true, "Open World", "Use break banners outside instances." },
        { "showOwnBanner", true, "Show My Own Banner",
            "Show your own break banner even when you don't send it to your group." },
        { "ownBannerSound", true, "Play Sound",
            "Play a sound for your own banner and the preview."
                .. " The preview keeps this sound setting even when you hide your own banner." },
        { "sendBanner", true, "Send My Banner to Group",
            "Send your break banner to group members who use Hold the Pull."
                .. " Inside an instance, your instance group gets it if you have one." },
        { "showBanners", true, "Show Others' Banners",
            "Show break banners from other group members who use Hold the Pull." },
        { "otherBannerSound", true, "Play Sound",
            "Play a sound when a banner tells you another player has started a break." },
    },
    { name = "Extras", heading = true },
    { name = "Thank Buffers",
        { "thankBuffers", false, "Enable Thank Buffers",
            "Try to thank players who give you a new buff, even when you're solo."
                .. " Skips buffs shorter than 30 seconds, Battle Shout and most nearby auras."
                .. " Waits five minutes before thanking the same player again." },
        { "thankDungeons", true, "Dungeons", "Thank players who buff you in dungeons." },
        { "thankRaids", true, "Raids", "Thank players who buff you in raid instances." },
        { "thankOpenWorld", true, "Open World", "Thank players who buff you outside instances." },
    },
    { name = "Tank & Healer Markers", restoreMarks = true,
        { "tankHealerMarks", false, "Enable Tank & Healer Markers", function()
            local db = HoldThePullDB
            return ("If you use raid frames for your party, tanks get %s and healers get %s."
                .. " Left-click an icon to ask the game to mark that player, even in combat."
                .. " If the game allows it, the new mark replaces a different one."
                .. " In a raid group, icons only show roles. Clicking them does nothing."
                .. " Outside combat, right-click to hide one or all icons until you leave the group.")
                :format(_G["RAID_TARGET_" .. db.tankMarker], _G["RAID_TARGET_" .. db.healerMarker])
        end },
        { "markDungeons", true, "Dungeons", "Show tank and healer markers in dungeons." },
        { "markRaids", true, "Raids", "Show tank and healer markers in raid instances." },
        { "markOpenWorld", true, "Open World", "Show tank and healer markers outside instances." },
        { "tankMarker", 6, "Tank Marker", "Choose the icon for players assigned to tank." },
        { "healerMarker", 4, "Healer Marker", "Choose the icon for players assigned to heal." },
        { "keepMarkIcons", false, "Always Show Markers on Frames",
            "Keep party icons visible after you left-click them."
                .. " When off, the icon hides after an out-of-combat click until the group changes"
                .. " or you bring icons back. In combat, clicking only marks the player." },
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
