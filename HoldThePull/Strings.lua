local _, addon = ...

local enUS = {
    title = "HoldThePull",
    defaultHold = "Hold the pull, eating/drinking (food/mana break).",
    finishMessage = "Done eating/drinking.",
    interruptedMessage = "Break interrupted, back in the fight.",
    localPrefix = "[HoldThePull] ",
    warning = "Hold the pull. %s is eating/drinking.",
    timedWarning = "Hold the pull. %s is eating/drinking, ready in about %ds.",
    timedChatSuffix = " (ready in about %ds)",
    fallbackPlayer = "Player",
    enabled = "HoldThePull enabled.",
    disabled = "HoldThePull disabled.",
    slashHelp = "/htp opens Settings. /htp test previews the Hold banner on your screen."
        .. " /htp toggle switches new alerts on or off without canceling a pending Done."
        .. " /htp whatsnew opens the update notes."
        .. " /htp help shows these commands. /holdthepull works the same way.",
    noHeal = "None Selected",
    rankedSpell = "%s (%s)",
    manaPercent = "%d%%",
    resetMessage = "Reset",
    resetMessageTooltip = "Restore the default text for this chat line.",
    preview = "Preview Banner",
    previewButton = "Test",
    previewTooltip = "Show the banner on your screen with the configured sound.",
    minimapOpen = "Left-click to open settings.",
    minimapToggle = "Right-click to toggle alerts.",
    options = {
        message = { "Group Chat Line", "Edit the line sent when a break starts." },
        doneMessage = { "Done Chat Line", "Edit the line sent when a break ends outside combat." },
        interruptedMessage = { "Interrupted Chat Line",
            "Edit the line sent if your last food or drink buff ends in combat." },
    },
}

enUS.sections = {
    { name = "General",
        { "enabled", true, "Enable HoldThePull",
            "Enable new Holds, incoming banners and your selected Extras."
                .. " A break you already announced can still send Done when this is off." },
        { "showWhatsNew", true, "Show What's New",
            "Show unread notes when it is safe after an upgrade. Use /htp whatsnew to read them on demand." },
    },
    { name = "Announcements",
        { "drinks", true, "Announce When Drinking", "Announce drink breaks when your drink buff is recognized." },
        { "foods", true, "Announce When Eating", "Announce food breaks when your food buff is recognized." },
        { "ready", true, "Announce When Done",
            "Announce when your break ends. If your last meal buff ends during combat, use the Interrupted line." },
        { "chatTime", true, "Include Time to Full",
            "Include the estimated wait in the Hold chat line when it fits, up to the time left on the buff." },
        { "manaPercent", 60, "Only Announce Below Mana %",
            "Announce drinks below this mana percentage. Hidden mana can qualify. Set 0% to turn off drink alerts." },
        { "needMana", false, "Only When Low on a Key Heal",
            "Only announce a drink if WoW also reports too little power for your selected spell." },
        { "heal", 0, "Key Heal", "Choose a learned spell to use for the mana check." },
    },
    { name = "Chat",
        { "partyChat", true, "Party Chat Line", "Send the group chat line in parties." },
        { "raidChat", true, "Raid Chat in Raids", "Send the group chat line in raids." },
        { "raidWarning", false, "Raid Warning When Lead or Assist",
            "Use a raid warning for Hold when you lead or assist your regular raid and a warning is available." },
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
            "Include the estimated wait in Hold banners you send or receive. The number is set when Hold is sent." },
        { "sound", true, "Play Sound With Banner", "Play one sound for each distinct Hold banner." },
    },
    { name = "Where It's Active",
        { "dungeons", true, "Dungeons", "Allow group break alerts in dungeons." },
        { "raids", true, "Raids", "Allow group break alerts in raid instances." },
        { "openWorld", true, "Open World", "Allow group break alerts outside instances." },
    },
    { name = "Access",
        { "minimap", true, "Show Minimap Button", "Show the HoldThePull button beside the minimap." },
        { "showCompartment", true, "Show in Addon Compartment",
            "Adds HoldThePull to the list that opens from the numbered button below the minimap's day/night icon."
                .. " Turning this off takes effect after you reload your UI." },
    },
    { name = "Extras",
        { "thankBuffers", false, "Thank Buffers",
            "Try /thank when another player buffs you, even while solo. Skips battlegrounds and arenas." },
        { "fortitude", false, "Show Fortitude Icon",
            "See who already has Fortitude. A small icon appears beside party members when the addon detects"
                .. " Power Word: Fortitude or Prayer of Fortitude. Requires raid-style party frames." },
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
