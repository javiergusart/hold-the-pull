local _, addon = ...

local enUS = {
    title = "HoldThePull",
    defaultHold = "Hold the pull, eating/drinking (food/mana break).",
    finishMessage = "Done eating/drinking.",
    localPrefix = "[HoldThePull] ",
    warning = "Hold the pull. %s is eating/drinking.",
    timedWarning = "Hold the pull. %s is eating/drinking, ready in about %ds.",
    timedChatSuffix = " (ready in about %ds)",
    fallbackPlayer = "Player",
    enabled = "HoldThePull enabled.",
    disabled = "HoldThePull disabled.",
    slashHelp = "/htp opens settings. Use /htp test for a local preview or /htp toggle to switch alerts."
        .. " /htp whatsnew opens update notes.",
    noHeal = "None Selected",
    rankedSpell = "%s (%s)",
    manaPercent = "%d%%",
    resetMessage = "Reset",
    resetMessageTooltip = "Restore the default group chat line.",
    preview = "Preview Banner",
    previewButton = "Test",
    previewTooltip = "Show the banner on your screen with the configured sound.",
    minimapOpen = "Left-click to open settings.",
    minimapToggle = "Right-click to toggle alerts.",
    options = {
        message = { "Group Chat Line", "Edit the line sent when a break starts." },
    },
}

enUS.sections = {
    { name = "General",
        { "enabled", true, "Enable HoldThePull", "Send break alerts and show banners from other players." },
        { "onlyGrouped", true, "Only When Grouped", "Announce breaks only while in a party or raid." },
        { "showWhatsNew", true, "Show What's New",
            "Show update notes after an upgrade. Use /htp whatsnew to read them anytime." },
    },
    { name = "Announcements",
        { "drinks", true, "Announce When Drinking", "Announce drink breaks when your drink buff is recognized." },
        { "foods", true, "Announce When Eating", "Announce food breaks when your food buff is recognized." },
        { "ready", true, "Announce When Done",
            "Send Done when you start moving, finish refilling, or lose the last food or drink buff." },
        { "chatTime", true, "Include Time to Full",
            "Show the estimated time to full in the group chat line when known." },
        { "manaPercent", 60, "Only Announce Below Mana %",
            "Announce drinks below this mana percentage. Hidden mana can qualify. Set 0% to turn off drink alerts." },
        { "needMana", false, "Only When Low on a Key Heal",
            "Announce drinks when you cannot afford the selected heal." },
        { "heal", 0, "Key Heal", "Choose a learned spell to use for the mana check." },
    },
    { name = "Chat",
        { "partyChat", true, "Party Chat Line", "Send the group chat line in parties." },
        { "raidChat", true, "Raid Chat in Raids", "Send the group chat line in raids." },
        { "raidWarning", false, "Raid Warning When Lead or Assist",
            "Send a raid warning if you lead the raid or assist." },
        { "message", enUS.defaultHold, unpack(enUS.options.message) },
    },
    { name = "Banners", preview = true,
        { "sendBanner", true, "Send Banner to Group", "Send a break banner to addon users in your party or raid." },
        { "showBanners", true, "Show Banners From Others", "Show break banners from other group members." },
        { "bannerCountdown", true, "Banner Countdown", "Show the estimated time to full in the banner when known." },
        { "sound", true, "Play Sound With Banner", "Play one sound for each distinct Hold banner." },
    },
    { name = "Where It's Active",
        { "dungeons", true, "Dungeons", "Allow break announcements in dungeons." },
        { "raids", true, "Raids", "Allow break announcements in raids." },
        { "openWorld", true, "Open World", "Allow break announcements in the open world." },
    },
    { name = "Access",
        { "minimap", true, "Show Minimap Button", "Show the HoldThePull button beside the minimap." },
        { "showCompartment", true, "Show in Addon Compartment",
            "Turn this off to disable the shortcut. An existing entry stays visible until you reload the UI." },
    },
    { name = "Extras",
        { "thankBuffers", false, "Thank Buffers", "Tries /thank when another player buffs you." },
        { "fortitude", false, "Show Fortitude Icon",
            "Show an icon on raid-style party frames while Fortitude is active." },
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

local function cleanMessage(text)
    if type(text) ~= "string" then return enUS.defaultHold end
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
    return text:find("%S") and text or enUS.defaultHold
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
    chatVisibleBytes = chatVisibleBytes,
    cleanMessage = cleanMessage,
    warningMessage = warningMessage,
    chatHold = chatHold,
    localMessage = localMessage,
}
