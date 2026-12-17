local _, addon = ...

local holdPrefix = "Hold the pull, "
local previousHold = "Hold the pull. Eating or drinking."
local enUS = {
    title = "HoldThePull",
    defaultHold = holdPrefix .. "eating/drinking.",
    finishMessage = "Done eating/drinking, ready.",
    interruptedMessage = "Break interrupted, back in the fight.",
    localPrefix = "HoldThePull:",
    warning = "Hold the pull, %s is eating/drinking.",
    outOfManaMessage = "Out of mana, need a drink.",
    fallbackPlayer = "Player",
    enabled = "Back on.",
    disabled = "Paused. Breaks you already announced can still send a final message.",
    slashHelp = "- /htp opens Settings.\n- /htp test previews a banner just for you. Use it between fights."
        .. "\n- /htp toggle pauses or resumes breaks, banners, thanks and markers."
        .. " Announced breaks can still finish.\n  Settings and toggle wait until combat ends."
        .. "\n- /htp marks hides or restores all party icons outside combat where markers are on."
        .. "\n- /htp whatsnew opens What's New, even during a fight."
        .. "\n- /htp help lists these commands. You can also use /holdthepull.",
    anySpell = "Any Spell",
    unavailableSpell = "Previous spell unavailable",
    highestRank = "Highest Rank",
    spellWithRank = "%s (%s)",
    resetMessage = "Reset",
    resetMessageTooltip = "Restore the default message while you're out of combat.",
    longMessageHint = "Your full text stays in Settings, but the addon sends only the part below.",
    preview = "Preview Banner",
    previewTooltip = "See a sample banner just for you, even solo. It uses your Hold the pull banner sound setting."
        .. " If you're in combat, try again after the fight.",
    worksIn = "Works In",
    bannerSounds = "Sound",
    bannerSoundsTooltip = "Play a sound when you see this banner.",
    resetSettings = "Reset HoldThePull to Default Settings",
    resetConfirm = "Are you sure you want to reset all HoldThePull settings?"
        .. "\n\nYour chat lines and spell choice will return to their defaults. HoldThePull will resume.",
    resetSettingsTooltip = "Outside combat, restore all defaults, including chat lines and your spell choice."
        .. " This resumes the addon and keeps your minimap button in place.",
    hideMark = "Hide this icon",
    hideAllMarks = "Hide all icons",
    marksHint = "Hidden until you leave the group or reload your interface."
        .. "\nTo bring back all icons, click Show under Tank & Healer Markers in Settings.",
    addonDisabled = "Type /htp toggle to resume first.",
    marksDisabled = "Turn on Tank & Healer Markers in Settings first.",
    marksPartyOnly = "/htp marks works only in a party. In raids, icons show roles.",
    marksCombat = "Wait until combat ends, then try again.",
    restoreMarks = "Bring Back Hidden Markers on Frames",
    restoreMarksButton = "Show",
    restoreMarksTooltip = "Outside combat, bring back hidden party icons wherever markers are on.",
    minimapOpen = "Left-click to open Settings.",
    minimapToggle = "Right-click to pause or resume breaks, banners, thanks and markers."
        .. "\nDuring a fight, both clicks wait until it ends.",
    options = {
        message = { "Break Chat Line",
            "Edit the words after the fixed opening."
                .. " Clear them and HoldThePull sends just the opening with a period." },
        doneMessage = { "Done Chat Line",
            "Edit the message your group sees when you finish a break." },
        interruptedMessage = { "Interrupted Chat Line",
            "Edit the message your group sees when combat interrupts your break." },
        outOfManaMessage = { "Out of Mana Chat Line",
            "Edit the message your group sees when you're out of mana." },
    },
}

enUS.sections = {
    { heading = true,
        { "showWhatsNew", true, "Show What's New",
            "After an update, show the notes in the open world, between fights and with menus closed."
                .. " Type /htp whatsnew to read them any time. Turning this off skips the current update." },
        { "minimap", true, "Show Minimap Button",
            "Left-click the minimap button for Settings or right-click to pause or resume the addon." },
        { "showCompartment", true, "Show in Addon Compartment",
            "List HoldThePull in the numbered menu beside the minimap."
                .. " Reload the game interface to hide it after turning this off." },
    },
    { name = "Breaks",
        { "breaksEnabled", true, "Enable Breaks",
            "Send break and mana messages in group chat. Everyone in your party or raid can read them,"
                .. " even without HoldThePull. Banners have their own settings."
                .. " You get one private chat notice if Forever blocks an announcement and it never goes out"
                .. " in chat or as a shared banner." },
        { "dungeons", true, "Dungeons", "Send break and mana messages in dungeons." },
        { "raids", true, "Raids", "Send break and mana messages in raid instances." },
        { "openWorld", true, "Open World", "Send break and mana messages outside instances." },
        { "meals", true, "Announce When Eating or Drinking",
            "Tell your group in chat when you start eating or drinking between fights."
                .. " Both use the same chat line. Banners have their own settings." },
        { "message", enUS.defaultHold, unpack(enUS.options.message) },
        { "ready", true, "Announce When Done",
            "If you announced a break in chat, tell your group when you finish or move away."
                .. " Skip the message if chat is blocked." },
        { "doneMessage", enUS.finishMessage, unpack(enUS.options.doneMessage) },
        { "announceInterrupted", true, "Announce When Interrupted",
            "Tell your group once if a fight starts during a break you announced in chat."
                .. " If the game blocks chat, skip the message." },
        { "interruptedMessage", enUS.interruptedMessage, unpack(enUS.options.interruptedMessage) },
        { "announceOutOfMana", false, "Announce When Out of Mana",
            "On a class that uses mana, tell your group when a spell fails for lack of mana, even in a fight."
                .. " If chat is blocked, send it when chat reopens only if you still lack mana for your chosen spell."
                .. " With Any Spell, send it only if you're still under about 30% mana."
                .. " Out of mana banners work even with this off." },
        { "outOfManaMessage", enUS.outOfManaMessage, unpack(enUS.options.outOfManaMessage) },
        { "watchedSpell", "", "Mana Check Spell",
            'Any Spell uses the game\'s "Not enough mana" message.'
                .. " Pick a spell to warn only if you also lack mana for it. Highest Rank follows new ranks."
                .. " Your characters share this choice for both chat and banners. You can change it with chat off." },
    },
    { name = "Banners", preview = true,
        { "bannersEnabled", true, "Enable Banners",
            "A banner looks like a raid warning but isn't one. Only group members with HoldThePull can see it."
                .. " Choose each banner separately, even with chat off." },
        { "bannerDungeons", true, "Dungeons", "Use banners in dungeons." },
        { "bannerRaids", true, "Raids", "Use banners in raid instances." },
        { "bannerOpenWorld", true, "Open World", "Use banners outside instances." },
        { "showOwnBanner", true, "Show to me",
            "In a group, see your own banners right away, even in combat or with sharing off." },
        { "ownHold", true, "Hold the pull",
            "See a banner when you start eating or drinking. It disappears when you finish or a fight cuts"
                .. " your break short. Leaving the group or dying clears it too. Pausing clears it if the addon"
                .. " hasn't sent it to your group yet." },
        { "ownDone", true, "Done", "See a banner when your meal ends or you move away." },
        { "ownInterrupted", true, "Interrupted", "See a banner when combat interrupts your break." },
        { "ownMana", true, "Out of mana",
            "See when a spell fails for lack of mana. Your saved Mana Check Spell applies even with chat off." },
        { "sendBanner", true, "Send to group",
            "Share your banners with groupmates who use HoldThePull."
                .. " In ordinary fights, chat and banners go out right away. If Forever blocks sharing during a"
                .. " dungeon or raid boss fight, you may have to wait until the boss dies. Blocked Done and"
                .. " Interrupted banners are skipped. Hold the pull goes out only if you're still on break."
                .. " Out of mana goes out only if you still lack mana for your chosen spell."
                .. " With Any Spell, it goes out only if you're still under about 30% mana."
                .. " You get one private chat notice if Forever blocks an announcement and it never goes out"
                .. " in chat or as a shared banner." },
        { "shareHold", true, "Hold the pull", "Share a banner when you start eating or drinking." },
        { "shareDone", true, "Done",
            "Share a banner when your meal ends or you move away. Skip it if sharing is blocked." },
        { "shareInterrupted", true, "Interrupted", "Share a banner when combat interrupts your break." },
        { "shareMana", true, "Out of mana",
            "Share a banner when a spell fails for lack of mana."
                .. " Your saved Mana Check Spell applies even with chat off." },
        { "showBanners", true, "Show from group",
            "See the banners other players in your group share with HoldThePull." },
        { "groupHold", true, "Hold the pull",
            "See when a group member starts eating or drinking. Their banner disappears when their Done arrives." },
        { "groupDone", true, "Done", "See when a group member finishes a break or moves away." },
        { "groupInterrupted", true, "Interrupted", "See when combat interrupts a group member's break." },
        { "groupMana", true, "Out of mana", "See when a group member lacks the mana to cast a spell." },
        { "holdSound", true, "Hold the pull", function()
            local muted = HoldThePullDB.mutedHoldSource
            if muted then
                local source = muted == "own" and "Your own Hold the pull banners and the preview"
                    or "Your group's Hold the pull banners"
                return source .. " are still muted. Change this to set the sound for all Hold the pull banners."
            end
            return "Play a sound for every Hold the pull banner you see, including the preview."
        end },
        { "doneSound", false, "Done", "Play a sound whenever you see a Done banner." },
        { "interruptedSound", false, "Interrupted", "Play a sound whenever you see an Interrupted banner." },
        { "manaSound", false, "Out of mana", "Play a sound whenever you see an Out of mana banner." },
    },
    { name = "Extras", heading = true },
    { name = "Thank Buffers",
        { "thankBuffers", false, "Enable Thank Buffers",
            "Try to thank players for new buffs with /thank, even solo. Skip the thank if their new buffs are gone."
                .. " Skip buffs under 30 seconds, Battle Shout and most buffs from standing nearby."
                .. " Wait five minutes before thanking the same player again." },
        { "thankDungeons", true, "Dungeons", "Thank players who buff you in dungeons." },
        { "thankRaids", true, "Raids", "Thank players who buff you in raid instances." },
        { "thankOpenWorld", true, "Open World", "Thank players who buff you outside instances." },
    },
    { name = "Tank & Healer Markers", restoreMarks = true,
        { "tankHealerMarks", false, "Enable Tank & Healer Markers", function()
            local db = HoldThePullDB
            return ("If you use raid frames for your party, tanks get %s and healers get %s."
                .. " Left-click between fights to request a mark. If allowed, it replaces the old mark."
                .. " Right-click between fights to hide icons. Raid group icons only show roles.")
                :format(_G["RAID_TARGET_" .. db.tankMarker], _G["RAID_TARGET_" .. db.healerMarker])
        end },
        { "markDungeons", true, "Dungeons", "Show tank and healer markers in dungeons." },
        { "markRaids", true, "Raids", "Show tank and healer markers in raid instances." },
        { "markOpenWorld", true, "Open World", "Show tank and healer markers outside instances." },
        { "tankMarker", 6, "Tank Marker", "Choose the icon for players assigned to tank." },
        { "healerMarker", 4, "Healer Marker", "Choose the icon for players assigned to heal." },
        { "keepMarkIcons", false, "Always Show Markers on Frames",
            "Keep party icons visible after a left-click outside combat."
                .. " During a fight, markers still show but can't be clicked until the fight ends." },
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

local warnings = {
    Hold = enUS.warning,
    Done = "%s is done eating/drinking, ready.",
    Interrupted = "%s's break was interrupted, back in the fight.",
    Mana = "%s is out of mana.",
}

local function warningMessage(name, kind)
    return warnings[kind]:format((name:gsub("|", "")))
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
    local body = message:gsub("[^\n]+", "|cffFF9C85%0|r")
    print("|cffFFD100" .. enUS.localPrefix .. "|r " .. body)
end

local blockedNames = {
    Hold = "Hold the pull message", Done = "Done message",
    Interrupted = "Interrupted message", Mana = "Out of mana warning",
}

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
    blockedMessage = function(kind)
        localMessage("Your " .. blockedNames[kind] .. " was blocked and didn't go out.")
    end,
}
