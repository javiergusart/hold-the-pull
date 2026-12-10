local _, addon = ...

local enUS = {
    title = "HoldThePull",
    defaultHold = "Hold the pull, eating/drinking (food/mana break).",
    finishMessage = "Done eating/drinking.",
    interruptedMessage = "Break interrupted, back in the fight.",
    localPrefix = "[HoldThePull] ",
    warning = "Hold the pull. %s is eating or drinking.",
    timedWarning = "Hold the pull. %s is eating or drinking, ready in about %ds.",
    timedChatSuffix = " (ready in about %ds)",
    fallbackPlayer = "Player",
    enabled = "New alerts are on.",
    disabled = "New alerts are off.",
    slashHelp = "- /htp opens Settings.\n- /htp test previews a break banner on your screen."
        .. "\n- /htp toggle turns new alerts on or off. Your group can still hear when an announced break ends."
        .. "\n- /htp whatsnew opens What's New."
        .. "\n- /htp help lists these commands. You can also use /holdthepull.",
    noHeal = "None Selected",
    rankedSpell = "%s (%s)",
    manaPercent = "%d%%",
    resetMessage = "Reset",
    resetMessageTooltip = "Outside combat, click Reset to restore this message.",
    skippedNotesHint = "Turning this off skips the current version. Turn it back on for the next unread update.",
    preview = "Preview Banner",
    previewButton = "Test",
    previewTooltip = "Show a break banner on your screen. To hear it, turn on Play Sound With Banner.",
    minimapOpen = "Left-click to open Settings.",
    minimapToggle = "Right-click to turn new alerts on or off.",
    options = {
        message = { "Group Chat Line", "Choose what your group reads when a break starts." },
        doneMessage = { "Done Chat Line", "Choose what your group reads when a break ends normally." },
        interruptedMessage = { "Interrupted Chat Line",
            "Choose what your group reads if your last food or drink buff ends in combat." },
    },
}

enUS.sections = {
    { name = "General",
        { "enabled", true, "Enable HoldThePull",
            "Announce new breaks, show your group's banners and run the extras you enabled."
                .. " If you turn this off during a break, your group can still hear when it ends." },
        { "showWhatsNew", true, "Show What's New",
            "Show unread notes after an update. Use /htp whatsnew to read them any time." },
    },
    { name = "Announcements",
        { "drinks", true, "Announce When Drinking",
            "Tell your group when you start a drink that meets your mana settings." },
        { "foods", true, "Announce When Eating", "Tell your group when you start eating a food the addon recognizes." },
        { "ready", true, "Announce When Done",
            "Announce the end of your break. Use Interrupted Chat Line if your last meal buff ends in combat." },
        { "chatTime", true, "Include Time to Full",
            "Add the estimated wait to your Hold line if it fits, up to the time left on your meal buff." },
        { "manaPercent", 60, "Only Announce Below Mana %",
            "Announce drinks below this mana level. At 0%, drinks stay quiet."
                .. " Above 0%, a drink can still be announced if WoW hides your mana." },
        { "needMana", false, "Only When Low on a Key Heal",
            "Only announce a drink if WoW says you need more mana to cast your Key Heal." },
        { "heal", 0, "Key Heal", "Choose the spell that Only When Low on a Key Heal checks." },
    },
    { name = "Chat",
        { "partyChat", true, "Party Chat Line",
            "Send break messages in party chat, or instance chat for an instance party." },
        { "raidChat", true, "Raid Chat in Raids",
            "Send break messages in raid chat, or instance chat for an instance raid." },
        { "raidWarning", false, "Raid Warning When Lead or Assist",
            "Use a raid warning for your break message when you lead or assist your regular raid." },
        { "message", enUS.defaultHold, unpack(enUS.options.message) },
        { "doneMessage", enUS.finishMessage, unpack(enUS.options.doneMessage) },
        { "interruptedMessage", enUS.interruptedMessage, unpack(enUS.options.interruptedMessage) },
    },
    { name = "Banners", preview = true,
        { "sendBanner", true, "Send Banner to Group",
            "Send a banner to players who use Hold the Pull in your regular party or raid." },
        { "showBanners", true, "Show Banners From Others",
            "Show banners sent by other Hold the Pull users in your regular party or raid." },
        { "bannerCountdown", true, "Banner Countdown",
            "Show the estimated wait on break banners you send or receive. The number stays the same." },
        { "sound", true, "Play Sound With Banner", "Play a sound when a new break banner appears." },
    },
    { name = "Where It's Active",
        { "dungeons", true, "Dungeons", "Allow group break alerts in dungeons." },
        { "raids", true, "Raids", "Allow group break alerts in raid instances." },
        { "openWorld", true, "Open World", "Allow group break alerts outside instances." },
    },
    { name = "Access",
        { "minimap", true, "Show Minimap Button", "Show the HoldThePull button beside the minimap." },
        { "showCompartment", true, "Show in Addon Compartment",
            "Open the numbered button below the minimap's day/night icon to find HoldThePull."
                .. " Turning this off takes effect after you reload your UI." },
    },
    { name = "Extras",
        { "thankBuffers", false, "Thank Buffers",
            "Try /thank when another player casts a buff on you, even while solo."
                .. " Skips battlegrounds and ignores buffs from nearby auras and totems." },
        { "fortitude", false, "Show Fortitude Icon",
            "See who has Power Word: Fortitude or Prayer of Fortitude. This setting starts off."
                .. " The icon appears inside the top-right corner of each buffed player's Blizzard"
                .. " raid-style party frame."
                .. " Hover over the icon to see WoW's buff tooltip, with time left when available."
                .. " The icon can stay visible if WoW can't show the tooltip in combat." },
    },
}
-- ChatFrameEditBoxTemplate visibleBytes. The saved line is visible text, so this is the cap.
local chatVisibleBytes = 255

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

local function cleanMessage(text, default)
    default = default or enUS.defaultHold
    if type(text) ~= "string" then return default end
    text = text:gsub("[%z\r\n]", "")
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
    text = text:sub(1, chatVisibleBytes):gsub("[\128-\255]+", cleanUTF8)
    return text:find("%S") and text or default
end

local function warningMessage(name, seconds)
    if seconds then return enUS.timedWarning:format(name, seconds) end
    return enUS.warning:format(name)
end

local function chatHold(seconds)
    local message = HoldThePullDB and HoldThePullDB.message
    if type(message) ~= "string" or message == "" then message = enUS.defaultHold end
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
    messageDefaults = { message = enUS.defaultHold, doneMessage = enUS.finishMessage,
        interruptedMessage = enUS.interruptedMessage },
    chatVisibleBytes = chatVisibleBytes,
    cleanMessage = cleanMessage,
    warningMessage = warningMessage,
    chatHold = chatHold,
    localMessage = localMessage,
}
