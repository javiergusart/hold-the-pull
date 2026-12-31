local _, addon = ...

local holdPrefix = "Hold the pull, "
local enUS = {
    title = "HoldThePull",
    defaultHold = holdPrefix .. "eating/drinking.",
    finishMessage = "Done eating/drinking, ready.",
    interruptedMessage = "Break interrupted, back in the fight.",
    localPrefix = "HoldThePull:",
    warning = "Hold the pull, %s is eating/drinking.",
    outOfManaMessage = "Out of mana, need a drink.",
    fallbackPlayer = "Player",
    defaultProfile = "Default",
    recoveredProfile = "Profile %d",
    profileNameRequired = "Enter a profile name.",
    profileNameInvalid = "Don't use the vertical bar, tabs, line breaks or other hidden characters in a profile name.",
    profileNameLong = "Use 24 characters or fewer.",
    profileNameTaken = "A profile with this name already exists.",
    newerProfiles = "Couldn't start. Your profiles need a newer version of HoldThePull. Your settings haven't changed.",
    profile = "Profile",
    profileStatus = "Active profile: %s · %s",
    running = "Running",
    profileTooltip = "Choose the settings this character uses. New copies your current profile."
        .. " Mana Check Spell and Pause stay with this character."
        .. " Your shortcuts and What's New settings apply to all characters.",
    profileHint = "All characters start on Default. Changes apply to every character using this profile.",
    profileCombat = "You can change or reset profiles after combat.",
    newProfile = "New",
    createProfile = "Create",
    renameProfile = "Rename",
    deleteProfile = "Delete",
    newPrompt = "New Profile\n\nCopy the settings from “%s” into a new profile.",
    renamePrompt = "Rename Profile\n\nChoose a new name for “%s”.",
    deletePrompt = "Delete “%s” and its settings? Characters using this profile will switch to Default.",
    profileResetHint = "Use Reset Active Profile on General to reset this profile.",
    enabled = "Back on.",
    paused = "Paused",
    disabled = "Paused. If you announced a break in chat, your group can still get a Done or Interrupted chat message.",
    pendingPause = "Will pause after combat.",
    pendingResume = "Will resume after combat.",
    toggleCanceled = "Pending toggle canceled.",
    groupBannerError = "Hold the Pull couldn't start group banners. You can still use chat and see your own banners.",
    slashHelp = "- /htp opens Settings.\n- /htp test previews a banner just for you. Use it between fights."
        .. "\n- /htp toggle pauses or resumes breaks, banners, thanks and markers."
        .. " Breaks you already announced in chat can still send a final chat message while paused."
        .. "\n  Settings and toggle wait until combat ends."
        .. " Two toggle requests during the same fight cancel each other."
        .. "\n- /htp marks hides or restores all party markers outside combat where markers are on."
        .. " If any marker is still showing, the first run hides them all and the next run brings them back."
        .. "\n- /htp whatsnew opens What's New, even during a fight."
        .. "\n- /htp help lists these commands and prints your active profile and whether HoldThePull is"
        .. " Running or Paused. You can also use /holdthepull.",
    anySpell = "Any Spell",
    unavailableSpell = "Previous Spell Unavailable",
    highestRank = "Highest Rank",
    spellWithRank = "%s (%s)",
    resetMessage = "Reset",
    resetMessageTooltip = "Between fights, restore the default text for just this chat line.",
    longMessageHint = "Your full text stays in Settings, but the addon sends only the part below.",
    preview = "Preview Banner",
    previewTooltip = "Try a demo banner just for you, even when you're solo. It works while paused,"
        .. " with banners off or with no locations checked under Works In. It uses your Hold the Pull"
        .. " sound setting. If you're in combat, try again after the fight.",
    worksIn = "Works In",
    general = "General",
    extras = "Extras",
    viewChangelog = "View Changelog",
    bannerSounds = "Sound",
    bannerSoundsTooltip = "Play a sound when you see a banner, whether it's yours or a group member's.",
    resetSettings = "Reset Active Profile",
    resetConfirm = "Reset “%s” to its default settings?"
        .. "\n\nThis replaces its custom chat lines and settings for every character using this profile."
        .. " Your Mana Check Spell, Pause state and account settings stay the same."
        .. " On Warriors and Rogues, resets preserve the profile's Out of Mana chat line"
        .. " and its choices for chat, Show to Me and Send to Group.",
    resetSettingsTooltip = "Between fights, reset the active profile for every character using it."
        .. " Your Mana Check Spell, Pause state and account settings stay the same."
        .. " On Warriors and Rogues, resets preserve the profile's Out of Mana chat line"
        .. " and its choices for chat, Show to Me and Send to Group.",
    hideMark = "Hide this marker",
    hideAllMarks = "Hide all markers",
    addonDisabled = "Type /htp toggle to resume first.",
    marksDisabled = "Turn on Tank & Healer Markers in Settings first.",
    marksPartyOnly = "/htp marks works only in a party. In raids, right-click a marker to hide it."
        .. " To bring hidden markers back between fights, click Show on Extras.",
    marksZoneDisabled = "Tank & Healer Markers are off in this zone.",
    marksCompactPartyOnly = "Party markers need Blizzard's Use Raid-Style Party Frames turned on in Edit Mode.",
    marksEditMode = "Close Edit Mode, then try again.",
    marksCombat = "Wait until combat ends, then try again.",
    restoreMarks = "Bring Back Hidden Markers on Frames",
    restoreMarksButton = "Show",
    restoreMarksTooltip = "Between fights, click Show to bring back hidden party and raid markers"
        .. " wherever markers are on.",
    minimapOpen = "Left-click to open Settings.",
    minimapToggle = "Right-click to pause or resume breaks, banners, thanks and markers."
        .. "\nIn combat, both actions wait until the fight ends."
        .. " Two toggle requests during the same fight cancel each other.",
    options = {
        message = { "Break Chat Line",
            "Edit the words after the fixed opening."
                .. " Clear them and HoldThePull sends just the opening with a period." },
        doneMessage = { "Done Chat Line",
            "Edit the message your group sees when you finish a break." },
        interruptedMessage = { "Interrupted Chat Line",
            "Edit the message your group sees when combat interrupts your break." },
        outOfManaMessage = { "Out of Mana Chat Line",
            "Edit the message your group sees when a spell fails for lack of mana." },
    },
}

local blockedNotice = "If HoldThePull detects a block and neither the chat line nor the shared banner goes out,"
    .. " you get one private notice. The alert must still be on when HoldThePull checks."
    .. " Look for 'HoldThePull:' in gold. Changing Mana Check Spell cancels a waiting mana alert"
    .. " and its private notice. Switching profiles, Reset Active Profile, All Settings and Defaults"
    .. " on Breaks or Banners cancel all waiting alerts and their notices."

enUS.sections = {
    { heading = true,
        { "showWhatsNew", true, "Show What's New",
            "Show update notes between fights in the open world when Options and the Game Menu are closed."
                .. " Turning this off skips the current update's notes. Type /htp whatsnew to read them any time." },
        { "minimap", true, "Show Minimap Button",
            "Left-click the minimap button for Settings or right-click to pause or resume the addon." },
        { "showCompartment", true, "Show in Addon Compartment",
            "List HoldThePull in the numbered menu beside the minimap."
                .. " If you turn this off, reload your interface to hide it." },
    },
    { name = "Breaks", tab = "breaks",
        { "breaksEnabled", true, "Enable Breaks",
            "Everyone in your party or raid can read the messages you choose here. Stays off in battlegrounds."
                .. " Banners work separately. Both stay quiet when you're solo."
                .. " Messages go out right away in ordinary fights. During a dungeon or raid boss fight,"
                .. " Forever can block them. " .. blockedNotice },
        { "dungeons", true, "Dungeons", "Use your selected chat messages in dungeons." },
        { "raids", true, "Raids", "Use your selected chat messages in raid instances." },
        { "openWorld", true, "Open World", "Use your selected chat messages outside instances, even in a raid group." },
        { "meals", true, "Announce When Eating or Drinking",
            "Tell your group when you start eating or drinking between fights. Both use the same chat line."
                .. " If chat is blocked, HoldThePull tries again only while you're still on break." },
        { "message", enUS.defaultHold, unpack(enUS.options.message) },
        { "ready", true, "Announce When Done",
            "If you announced a break in chat, tell your group when your food or drink runs out or you move away."
                .. " If you eat and drink together, Done waits until both have finished or you move away."
                .. " You don't need full mana. HoldThePull skips the message if chat is blocked." },
        { "doneMessage", enUS.finishMessage, unpack(enUS.options.doneMessage) },
        { "announceInterrupted", true, "Announce When Interrupted",
            "Tell your group once if a fight starts during a break you announced in chat."
                .. " If the game blocks chat, HoldThePull skips the message." },
        { "interruptedMessage", enUS.interruptedMessage, unpack(enUS.options.interruptedMessage) },
        { "announceOutOfMana", true, "Announce When Out of Mana",
            "Tell your group when a spell fails for lack of mana, even in combat."
                .. " You can send another alert after you drink, start a new fight, use Reset Active Profile"
                .. " or log in again."
                .. " When chat reopens, HoldThePull sends a blocked alert only if you still lack mana"
                .. " for your chosen spell."
                .. " If the alert can't go out, Any Spell checks again later and tells your group if you're still low."
                .. " Banners work even with chat off." },
        { "outOfManaMessage", enUS.outOfManaMessage, unpack(enUS.options.outOfManaMessage) },
        { "watchedSpell", "", "Mana Check Spell",
            "Any Spell uses the game's \"Not enough mana\" message."
                .. " Pick a spell to warn only when you also lack mana for that spell."
                .. " You don't have to cast the spell you picked. Highest Rank follows new ranks."
                .. " Mana Check Spell is saved separately for each character. If your class uses mana and you see"
                .. " Previous Spell Unavailable, learn the missing spell or rank, choose another spell or select"
                .. " Any Spell to get alerts again. To change it, enable a mana alert in at least one location"
                .. " for chat, Show to Me or Send to Group." },
    },
    { name = "Banners", tab = "banners", preview = true,
        { "bannersEnabled", true, "Enable Banners",
            "A banner looks like a raid warning but isn't one. Only group members with HoldThePull can see it."
                .. " Choose what you see and share, even with chat off. Stays off in battlegrounds."
                .. " When you're solo, try Preview Banner." },
        { "bannerDungeons", true, "Dungeons", "Use banners in dungeons." },
        { "bannerRaids", true, "Raids", "Use banners in raid instances." },
        { "bannerOpenWorld", true, "Open World", "Use banners outside instances, even in a raid group." },
        own = { "Show to Me",
            "You can see your own Hold the Pull, Done, Interrupted and Out of Mana banners"
                .. " even when sharing is blocked." },
        { "ownHold", true, "Hold the Pull",
            "See a banner when you start eating or drinking. It normally lasts five seconds but clears sooner"
                .. " if you finish, enter combat, die or leave the group."
                .. " Pausing clears it if HoldThePull hasn't told your group yet." },
        { "ownDone", true, "Done", "See a banner when your meal ends or you move away." },
        { "ownInterrupted", true, "Interrupted", "See a banner when combat interrupts your break." },
        { "ownMana", true, "Out of Mana",
            "See when a spell fails for lack of mana. You can see another banner after you drink,"
                .. " start a new fight, use Reset Active Profile or log in again."
                .. " Your saved Mana Check Spell applies even with chat off." },
        share = { "Send to Group",
            "Share banners with group members who use HoldThePull, even with chat off."
                .. " In ordinary fights, chat and shared banners go out right away."
                .. " During a dungeon or raid boss fight, Forever can block both. " .. blockedNotice },
        { "shareHold", true, "Hold the Pull",
            "Share a banner when you start eating or drinking."
                .. " If sharing is blocked, HoldThePull tries again only while you're still on break." },
        { "shareDone", true, "Done",
            "Share a banner when your meal ends or you move away. HoldThePull skips it if sharing is blocked." },
        { "shareInterrupted", true, "Interrupted",
            "Share a banner when combat interrupts your break. HoldThePull skips it if sharing is blocked." },
        { "shareMana", true, "Out of Mana",
            "Share a banner when a spell fails for lack of mana."
                .. " You can share another banner after you drink, start a new fight, use Reset Active Profile"
                .. " or log in again."
                .. " After a block, HoldThePull shares it only if you still lack mana for your chosen spell."
                .. " If the alert can't go out, Any Spell checks again later and tells your group if you're still low."
                .. " This works even with chat off." },
        group = { "Show from Group",
            "See the banners your group shares with HoldThePull, even if you don't share yours." },
        { "groupHold", true, "Hold the Pull",
            "See when a group member starts eating or drinking."
                .. " A matching Done or Interrupted alert clears their break banner if it's still on screen." },
        { "groupDone", true, "Done", "See when a group member finishes a break or moves away." },
        { "groupInterrupted", true, "Interrupted", "See when combat interrupts a group member's break." },
        { "groupMana", true, "Out of Mana", "See when a group member lacks the mana to cast a spell." },
        { "holdSound", true, "Hold the Pull",
            "Play a sound for every Hold the Pull banner you see, including the preview." },
        { "doneSound", true, "Done", "Play a sound whenever you see a Done banner." },
        { "interruptedSound", true, "Interrupted", "Play a sound whenever you see an Interrupted banner." },
        { "manaSound", true, "Out of Mana", "Play a sound whenever you see an Out of Mana banner." },
    },
    { name = "Thank Buffers", tab = "extras", extra = true,
        { "thankBuffers", false, "Enable Thank Buffers",
            "Automatically thank players for new buffs, even solo. HoldThePull uses /thank between fights"
                .. " while the buff is still active. It skips most buffs under 30 seconds, Battle Shout and most buffs"
                .. " from standing nearby. It waits five minutes before thanking the same player again."
                .. " Stays off in battlegrounds." },
        { "thankDungeons", true, "Dungeons", "Thank players who buff you in dungeons." },
        { "thankRaids", true, "Raids", "Thank players who buff you in raid instances." },
        { "thankOpenWorld", true, "Open World", "Thank players who buff you outside instances, even in a raid group." },
    },
    { name = "Tank & Healer Markers", tab = "extras", extra = true, restoreMarks = true,
        { "tankHealerMarks", false, "Enable Tank & Healer Markers", function()
            local db = addon.profile
            return ("Use Blizzard's raid frames in parties and raids to see %s for tanks and %s for healers."
                .. " In a party, turn on Blizzard's Use Raid-Style Party Frames in Edit Mode."
                .. " Between fights, right-click a marker to hide it or hide all markers."
                .. " In a party, you can also left-click to request a mark. If allowed, it replaces the old one."
                .. " In combat, you can see the markers but can't click them."
                .. " First-time marker setup waits until combat ends. Stays off in battlegrounds.")
                :format(_G["RAID_TARGET_" .. db.tankMarker], _G["RAID_TARGET_" .. db.healerMarker])
        end },
        { "markDungeons", true, "Dungeons", "Show tank and healer markers in dungeons." },
        { "markRaids", true, "Raids", "Show tank and healer markers in raid instances." },
        { "markOpenWorld", true, "Open World",
            "Show tank and healer markers outside instances, even in a raid group." },
        { "tankMarker", 6, "Tank Marker", "Choose the marker for tanks." },
        { "healerMarker", 4, "Healer Marker", "Choose the marker for healers." },
        { "keepMarkIcons", false, "Keep Party Markers After Left-Click",
            "Turn this on to keep a party marker on the frame after you left-click it."
                .. " If you leave it off, HoldThePull hides the marker you clicked."
                .. " You can still hide markers with /htp marks or by right-clicking a marker and choosing"
                .. " \"Hide this marker\" or \"Hide all markers\". This setting doesn't affect raid markers."
                .. " In combat, you can see the markers but can't click them."
                .. " First-time marker setup waits until combat ends." },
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

local function holdSuffix(text, allowBareOpening)
    local openingEnd = text:lower():match("^hold the pull()")
    if not openingEnd then return end
    local suffix = text:sub(openingEnd)
    if suffix:match("^%s*$") then return "" end

    local suffixStart = suffix:match("^%s*[.,!?:;]+%s*()")
    if not suffixStart and allowBareOpening then suffixStart = suffix:match("^%s+()") end
    return suffixStart and suffix:sub(suffixStart)
end

local function cleanMessage(key, text, source)
    local default = messageDefaults[key]
    if type(text) ~= "string" then return default end
    local editingSuffix = source == "editor"
    if key == "message" and editingSuffix and not text:find("%S") then return "Hold the pull." end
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
        text = text:gsub("^%s+", "")
        local suffix = holdSuffix(text, not editingSuffix)
        while suffix do
            if suffix == "" then return "Hold the pull." end
            text = suffix
            suffix = holdSuffix(text)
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
    return warnings[kind]:format((name:gsub("|", "||")))
end

local function visibleChatLine(message)
    if #message <= chatVisibleBytes then return message end
    return (message:sub(1, chatVisibleBytes):gsub("[\128-\255]+", cleanUTF8))
end

local function chatHold()
    return visibleChatLine(addon.profile.message)
end

local function localMessage(message)
    local body = message:gsub("[^\n]+", "|cffFF9C85%0|r")
    print("|cffFFD100" .. enUS.localPrefix .. "|r " .. body)
end

local blockedNames = {
    Hold = "Hold the pull alert", Done = "Done alert",
    Interrupted = "Interrupted alert", Mana = "Out of mana alert",
}

addon.strings = {
    enUS = enUS,
    messageDefaults = messageDefaults,
    holdPrefix = holdPrefix,
    chatVisibleBytes = chatVisibleBytes,
    visibleChatLine = visibleChatLine,
    holdSuffix = holdSuffix,
    cleanMessage = cleanMessage,
    cleanUTF8 = cleanUTF8,
    warningMessage = warningMessage,
    chatHold = chatHold,
    localMessage = localMessage,
    blockedMessage = function(kind)
        localMessage("Your " .. blockedNames[kind] .. " was blocked and didn't go out.")
    end,
}
