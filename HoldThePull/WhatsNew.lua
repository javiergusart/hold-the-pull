local addonName, addon = ...
local installedVersion, window, openMode, manualRequested
local inWorld, loading, combat, eligibleAt, readingSince, retryQueued, closedByGame
local frameName = "HoldThePullWhatsNewFrame"
local startDelay, readDelay, retryDelay = 5, 5, 1
local scrollTop, scrollBottom, scrollLeft, scrollRight = 42, 50, 26, 40

local changes = {
    { false,
        "This is a big update! I've spent a lot of time ironing out the details. To everyone who's downloaded"
            .. " HoldThePull so far, thank you so much for your support. Feedback is always appreciated." },
    { "New",
        "Type /htp to open HoldThePull. Choose Breaks, Banners, Thank Buffers or Tank & Healer Markers in the"
            .. " list on the left. Each has its own page.",
        "Each feature now has a Works In row with Dungeons, Raids and Open World side by side. All three start"
            .. " checked. If you used Where It's Active, Breaks and Banners each keep your choices.",
        "Search Settings for a feature to find its Works In row. Searching for Banners also brings up the whole"
            .. " table.",
        "Enable Breaks controls group chat. Enable Banners works separately, even with chat off. Both start on."
            .. " Break and mana alerts stay quiet when you're solo or in a battleground.",
        "Everyone in your party or raid can read group chat. Only players with HoldThePull see banners. You can now"
            .. " see your own banners in both parties and raids without sharing them.",
        "The Banners page lists four events on the left. Read across each row to choose which banners you see"
            .. " for yourself, share with your group or see from others.",
        "The first three boxes in each row start checked. If you turned off Send Banner to Group or"
            .. " Show Banners From Others, that column stays off until you pick a banner.",
        "The Sound column replaces Play Sound With Banner. Check the events you want to hear. Each choice covers"
            .. " your banners and your group's. Only 'Hold the pull' starts with sound on. Your old mute carries"
            .. " over.",
        "Players on 1.2.2 can still see your Hold the pull banner. Update to 1.3.0 to see all four banners with"
            .. " names.",
        "Hold the pull still shows who starts eating or drinking. Your Hold the pull banner disappears when you"
            .. " finish your break or a fight cuts it short. Leaving the group or dying clears it too. Pausing clears"
            .. " it if the addon hasn't sent it to your group yet. Done now names the player who finished and clears"
            .. " their Hold the pull banner. You can see Done alongside their chat line and share it without sharing"
            .. " Hold the pull.",
        "When a fight cuts a break short, Interrupted now tells you whose break ended. Before, the start banner"
            .. " just disappeared.",
        "If a spell fails for lack of mana, the new Out of mana banner shows who needs a drink, even during a"
            .. " fight. The banner starts on. Its chat line starts off and says 'Out of mana, need a drink.'",
        "On a class that uses mana, turn on Announce When Out of Mana under Breaks to edit the new Out of Mana Chat"
            .. " Line. You can pick a Mana Check Spell for banners even with chat off.",
        "Any Spell listens for the game's 'Not enough mana' message. Choose a Mana Check Spell and rank to get"
            .. " alerts only when you also lack mana for that spell.",
        "Highest Rank follows new ranks as you learn them. Pick a specific rank to keep checking just that one.",
        "Your characters share one spell choice. If you see Previous spell unavailable, learn that spell or pick"
            .. " another option to get mana alerts.",
        "After a mana alert, you won't send another until you drink or start a new fight.",
        "When chat reopens, your group gets the blocked Out of mana message or banner only if you still lack"
            .. " mana for your chosen spell. With Any Spell, it sends the alert only if you're still under about"
            .. " 30% mana. Dying or leaving the group cancels the alert.",
        "If Forever blocks a group announcement and it never goes out, you get one private chat notice naming it."
            .. " There's no notice if the chat line or shared banner goes out, even later." },
    { "Improved",
        "Show What's New, Show Minimap Button and Show in Addon Compartment now share the main HoldThePull page."
            .. " Between fights, click Reset HoldThePull to Default Settings for a full reset.",
        "The full reset now asks you to confirm. Reset restores all defaults, including chat lines and your spell"
            .. " choice, and resumes the addon. It keeps your minimap button in place. Click Cancel or press Escape"
            .. " to keep your settings.",
        "Chat notices only you can see now start with 'HoldThePull:' in gold. The message is salmon. When you"
            .. " resume, you'll see 'HoldThePull: Back on.'",
        "The Enable HoldThePull checkbox is gone. Use /htp toggle or right-click the minimap button or addon"
            .. " compartment shortcut to pause or resume breaks, banners, thanks and markers. If the addon was off,"
            .. " it stays paused.",
        "Pausing now tells you that breaks you already announced can still send a final message. The minimap and"
            .. " addon compartment tooltips explain what a right-click turns on or off.",
        "The /htp help list now includes /htp marks. It explains that /htp and /htp toggle wait until combat"
            .. " ends. If you use /htp test or Preview Banner in combat, you'll see a reminder to try again"
            .. " afterward. You can still use /htp whatsnew during a fight.",
        "When you start eating or drinking between fights, chat and banners no longer wait up to a second for a"
            .. " time estimate.",
        "Announce When Eating or Drinking replaces two switches. If you set Only Announce Below Mana % to 0%, the"
            .. " new switch follows your old eating setting. Otherwise, it stays on if either switch was on.",
        "All three break announcements start on. Your saved Done and Interrupted choices carry over. You can still"
            .. " switch off either final message without muting the other.",
        "Only Announce Below Mana % and Only When Low on a Key Heal are gone. Drink announcements no longer"
            .. " depend on how much mana you have or whether you can cast a spell.",
        "Group Chat Line is now Break Chat Line. Eating and drinking still share one line. The opening words 'Hold"
            .. " the pull' stay fixed. Your edits carry over and the three default break messages haven't changed.",
        "Each chat line now sits under its announcement. Turn the announcement on to edit the line. Reset beside it"
            .. " still restores just that line between fights.",
        "Party Chat Line and Raid Chat in Raids are gone. Enable Breaks sends messages to your group in the"
            .. " places you choose.",
        "Old party and raid chat mutes carry over until you change Enable Breaks, change a Breaks location or reset"
            .. " the addon. Changing a location also clears its old mana mute.",
        "Your messages still go to your regular party or raid, or to instance chat if that's your only group."
            .. " Inside an instance, shared banners go to your instance group if you have one.",
        "Mana Check Spell replaces Key Heal. Your saved spell carries over at its highest rank. None Selected"
            .. " becomes Any Spell.",
        "Raid Warning When Lead or Assist is gone. Leaders and assistants now use raid chat like everyone else."
            .. " Banners look like raid warnings, but the addon never sends a raid warning.",
        "Banners follow your game's surname setting. The addon doesn't add your name to chat, and editing your chat"
            .. " lines doesn't change banners.",
        "Banner Countdown and Include Time to Full are gone. Break banners show who's eating or drinking without"
            .. " a timer. Chat no longer estimates how long you'll need.",
        "In ordinary fights, chat messages and shared banners go out right away. Your own banners appear"
            .. " right away, even when the game blocks sending.",
        "If Forever blocks sending during a dungeon or raid boss fight, your group may have to wait until the"
            .. " boss dies.",
        "The addon retries Hold the pull only while you're still on break. It skips blocked Done and"
            .. " Interrupted messages and their shared banners.",
        "The AddOns list now mentions mana alerts, chat and banners. The README and CurseForge page show all four"
            .. " alerts and explain when the game can block them." },
    { "Fixed",
        "You can read the full Announce When Eating or Drinking label. Checkboxes sit to the left of their"
            .. " labels, with chat lines and spell choices underneath.",
        "When you reopen Settings, the chat fields reset their alignment to the left. Break Chat Line reserves"
            .. " space for the fixed opening.",
        "If you scroll through chat lines during a fight, each box shows its own text or draft. Your edits still"
            .. " take effect after combat.",
        "Announce When Done tells your group when your meal ends or you move away, even if your mana isn't full. It"
            .. " still works if you stay seated, without the extra one-second wait.",
        "Done and Interrupted only post in chat for breaks you announced there. You can still see and share banners"
            .. " without sending a chat line.",
        "If combat cuts your break short, the addon tries to post Interrupted once when the fight starts, without"
            .. " waiting for the food or drink buff to disappear. It skips blocked chat and won't also send Done.",
        "If your break ends while you're away, you and your group won't get a late Done message or banner when"
            .. " you rejoin. Interrupted banners won't show up later if you rejoin, die or reload your interface."
            .. " Done chat and the Done and Interrupted banners stay quiet if you had them off when the break"
            .. " ended.",
        "Preview Banner replaces the Test button. It shows a sample only to you, even solo, paused or with banners"
            .. " off. It uses the Hold the pull banner sound setting even when you hide your own banners." },
    { "Extras",
        "If you use raid frames for your party, turn on Enable Tank & Healer Markers. Tanks get a square and"
            .. " healers get a triangle. You can change both icons. Markers start off.",
        "The party marker now sits just below the role icon on every frame size. It stays visible when you get"
            .. " close to a party member. It shows their role even if they have a different mark.",
        "Party markers used to update only after a fight. Now they follow tanks and healers during the fight,"
            .. " even when someone joins, changes roles or moves in the party list. Click to mark between fights.",
        "Left-click a party icon to request a mark. If the game allows it, the new mark replaces the old one."
            .. " Outside combat, the icon hides after a left-click unless Always Show Markers on Frames is on.",
        "Between fights, right-click to hide one or all party icons until you leave the group or reload your"
            .. " interface.",
        "Between fights, /htp marks hides all party icons or brings them back if none are showing. It leaves hidden"
            .. " icons alone where markers are off. Click Show on the Tank & Healer Markers page to restore them"
            .. " all.",
        "In a raid group, icons for assigned tanks and healers are for display only.",
        "Thank Buffers is now Enable Thank Buffers. It still starts off. You can now choose where to use /thank,"
            .. " solo or grouped. It skips Battle Shout and only thanks players whose new buffs are still active.",
        "Thank Buffers no longer thanks everyone around you when you log in, reload or leave a dungeon. It waits"
            .. " until it can tell who gave you a new buff." },
}

local function rememberVersion()
    local db = HoldThePullDB
    if db.seenVersions[installedVersion] then return end
    db.seenVersions[installedVersion] = true
    db.lastSeenVersion = installedVersion
end

local function outsideCombat()
    if combat then return false end
    local ok, locked = pcall(InCombatLockdown)
    if not ok or addon.isSecret(locked) or (locked ~= false and locked ~= nil) then return false end
    local readable, fighting = pcall(UnitAffectingCombat, "player")
    return readable and not addon.isSecret(fighting) and fighting == false
end

local function outsideInstance()
    local ok, inside, instanceType = pcall(IsInInstance)
    return ok and not addon.isSecret(inside) and not addon.isSecret(instanceType)
        and inside == false and instanceType == "none"
end

local function interrupt()
    openMode, readingSince = nil, nil
    if window then window:Hide() end
end

local function hideAutomatic()
    if openMode == "automatic" then interrupt() end
end

local function onHide(frame)
    if not openMode then return end
    openMode, readingSince = nil, nil
    if frame:IsShown() then
        -- Hiding UIParent also fires OnHide. Clear the child's shown flag before the UI comes back.
        frame:Hide()
    else
        -- Escape and WoW's own window cleanup both use CloseSpecialWindows.
        closedByGame = outsideCombat()
    end
end

local function clamp(value, default, low, high)
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then value = default end
    return math.min(math.max(value, low), high)
end

local function placeWindow(frame, saved)
    if type(saved) ~= "table" then saved = {} end
    local viewWidth, viewHeight = UIParent:GetWidth(), UIParent:GetHeight()
    local availableWidth, availableHeight = viewWidth - math.min(32, viewWidth / 2),
        viewHeight - math.min(32, viewHeight / 2)
    local maxWidth, maxHeight = math.min(860, availableWidth), math.min(660, availableHeight)
    local minWidth, minHeight = math.min(420, maxWidth), math.min(260, maxHeight)
    local width = clamp(saved.width, 620, minWidth, maxWidth)
    local height = clamp(saved.height, 380, minHeight, maxHeight)
    local roomX, roomY = (availableWidth - width) / 2, (availableHeight - height) / 2
    local x, y = clamp(saved.x, 0, -roomX, roomX), clamp(saved.y, 0, -roomY, roomY)

    frame:SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)
    frame:ClearAllPoints()
    frame:SetSize(width, height)
    frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
    HoldThePullDB.whatsNewWindow = { width = width, height = height, x = x, y = y }
end

local function createWindow()
    local frame = CreateFrame("Frame", frameName, UIParent, "BasicFrameTemplateWithInset")
    frame:Hide()
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetClampedToScreen(true)
    frame.TitleText:SetText("What's New in HoldThePull " .. installedVersion)

    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", scrollLeft, -scrollTop)
    scroll:SetPoint("BOTTOMRIGHT", -scrollRight, scrollBottom)

    local content = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(content)
    local rows = {}
    local function addRow(text, font, inset, gap)
        local label = content:CreateFontString(nil, "OVERLAY", font)
        label:SetJustifyH("LEFT")
        label:SetWordWrap(true)
        label:SetText(text)
        rows[#rows + 1] = { label = label, inset = inset, gap = gap }
        return label
    end
    local noteFont, noteInset = "GameFontHighlightMedium", 16
    for _, section in ipairs(changes) do
        if section[1] then addRow(section[1], "GameFontNormalLarge", 0, 17) end
        for index = 2, #section do
            local label = addRow(section[index], noteFont, noteInset, 7)
            local marker = content:CreateFontString(nil, "OVERLAY", noteFont)
            marker:SetJustifyH("LEFT")
            marker:SetPoint("TOPLEFT", label, "TOPLEFT", -noteInset, 0)
            marker:SetText("- ")
        end
    end

    local function reflow(_, width, height)
        local textWidth = math.max(1, width - scrollLeft - scrollRight)
        local textHeight = 0
        for _, row in ipairs(rows) do
            local label = row.label
            textHeight = textHeight + row.gap
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT", content, "TOPLEFT", row.inset, -textHeight)
            label:SetWidth(math.max(1, textWidth - row.inset))
            textHeight = textHeight + label:GetStringHeight()
        end
        textHeight = textHeight + 4
        content:SetSize(textWidth, textHeight)
        scroll:UpdateScrollChildRect()
        scroll.ScrollBar:SetShown(textHeight - (height - scrollTop - scrollBottom) >= 1)
    end
    frame:SetScript("OnSizeChanged", reflow)
    frame:SetScript("OnShow", function() scroll:SetVerticalScroll(0) end)

    local close = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    close:SetSize(100, 22)
    close:SetPoint("BOTTOM", 0, 14)
    close:SetText(CLOSE)
    local function dismiss()
        if not frame:IsVisible() then return end
        if outsideCombat() then rememberVersion() end
        interrupt()
    end
    close:SetScript("OnClick", dismiss)
    frame.CloseButton:SetScript("OnClick", dismiss)
    if SettingsPanel then SettingsPanel:HookScript("OnShow", hideAutomatic) end
    if GameMenuFrame then GameMenuFrame:HookScript("OnShow", hideAutomatic) end
    -- Settings hides itself before asking ToggleGameMenu to return to the game menu.
    EventRegistry:RegisterCallback("SettingsPanel.OnHide", interrupt)

    local movingOrSizing
    local function finishPositioning()
        if not movingOrSizing then return end
        movingOrSizing = nil
        frame:StopMovingOrSizing()
        frame:SetUserPlaced(false)
        local centerX, centerY = frame:GetCenter()
        local parentX, parentY = UIParent:GetCenter()
        placeWindow(frame, { width = frame:GetWidth(), height = frame:GetHeight(),
            x = centerX and parentX and centerX - parentX, y = centerY and parentY and centerY - parentY })
    end

    local titleBar = CreateFrame("Frame", nil, frame)
    titleBar:SetPoint("TOPLEFT", 4, -2)
    titleBar:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -28, -22)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        movingOrSizing = true
        frame:StartMoving()
    end)
    titleBar:SetScript("OnDragStop", finishPositioning)

    local grip = CreateFrame("Button", nil, frame, "PanelResizeButtonTemplate")
    grip:SetPoint("BOTTOMRIGHT", -10, 10)
    grip:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        movingOrSizing = true
        frame:StartSizing("BOTTOMRIGHT", true)
    end)
    grip:SetScript("OnMouseUp", finishPositioning)

    frame:SetScript("OnHide", function(self)
        finishPositioning()
        onHide(self)
    end)
    placeWindow(frame, HoldThePullDB.whatsNewWindow)
    table.insert(UISpecialFrames, frameName)
    return frame
end

local function open(mode)
    if window then
        placeWindow(window, HoldThePullDB.whatsNewWindow)
    else
        window = createWindow()
    end
    openMode = mode
    window:Show()
    if window:IsVisible() then manualRequested = nil end
end

local function update()
    if not installedVersion or not inWorld or loading then return end
    if openMode and not window:IsVisible() then interrupt() end
    local db = HoldThePullDB
    local unseen = not db.seenVersions[installedVersion]
    local automatic = unseen and db.showWhatsNew and not closedByGame
    if not manualRequested and not (openMode and unseen) and not automatic then return end

    local now, delay = GetTime(), retryDelay
    local safeToRead = outsideCombat()
    local menuVisible = (SettingsPanel and SettingsPanel:IsVisible()) or (GameMenuFrame and GameMenuFrame:IsVisible())
    if not openMode and UIParent:IsVisible() then
        if manualRequested then
            open("manual")
        elseif now < eligibleAt then
            delay = eligibleAt - now
        elseif safeToRead and not menuVisible and outsideInstance() then
            open("automatic")
        end
    end

    if openMode then
        if not unseen then return end
        if window:IsVisible() and safeToRead then
            readingSince = readingSince or GetTime()
            local remaining = readingSince + readDelay - now
            if remaining <= 0 then
                rememberVersion()
                return
            end
            delay = math.min(delay, remaining)
        else
            readingSince = nil
            hideAutomatic()
        end
    end

    if not retryQueued then
        retryQueued = true
        C_Timer.After(delay, function()
            retryQueued = nil
            update()
        end)
    end
end

local function load(freshInstall)
    local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version")
    if type(version) ~= "string" or not version:find("%S") then return end
    installedVersion = version
    local db = HoldThePullDB
    if type(db.seenVersions) ~= "table" then db.seenVersions = {} end
    if type(db.lastSeenVersion) == "string" then
        db.seenVersions[db.lastSeenVersion] = true
    end
    if freshInstall or not db.showWhatsNew then rememberVersion() end
    update()
end

local function show()
    if not installedVersion then return end
    if openMode and window:IsVisible() then
        openMode = "manual"
        return
    end
    manualRequested = true
    update()
end

local function skipAutomatic()
    if not installedVersion then return end
    rememberVersion()
    hideAutomatic()
end

local function onEvent(event)
    if event == "PLAYER_LOGIN" then
        eligibleAt = GetTime() + startDelay
    elseif event == "PLAYER_ENTERING_WORLD" then
        inWorld, eligibleAt, closedByGame = true, GetTime() + startDelay, nil
        interrupt()
    elseif event == "PLAYER_LEAVING_WORLD" then
        inWorld = nil
        interrupt()
    elseif event == "LOADING_SCREEN_ENABLED" then
        loading = true
        interrupt()
    elseif event == "LOADING_SCREEN_DISABLED" then
        loading = nil
    elseif event == "PLAYER_REGEN_DISABLED" then
        combat = true
        interrupt()
    elseif event == "PLAYER_REGEN_ENABLED" then
        combat = nil
    elseif event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
        if window then placeWindow(window, HoldThePullDB.whatsNewWindow) end
        return
    else
        return
    end
    update()
end

addon.whatsNew = { load = load, show = show, skipAutomatic = skipAutomatic, onEvent = onEvent }
