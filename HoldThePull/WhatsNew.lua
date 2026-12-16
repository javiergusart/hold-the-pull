local addonName, addon = ...
local installedVersion, window, openMode, manualRequested
local inWorld, loading, combat, eligibleAt, readingSince, retryQueued, closedByGame
local frameName = "HoldThePullWhatsNewFrame"
local startDelay, readDelay, retryDelay = 5, 5, 1
local scrollTop, scrollBottom, scrollLeft, scrollRight = 42, 50, 26, 40

local changes = {
    { "New",
        "In a party or raid, you can use chat, banners or both.",
        "Hold the pull shows who starts eating or drinking. Done tells you who's ready. Interrupted means a"
            .. " fight cut the break short.",
        "Out of mana shows whose spell failed for lack of mana. For a chat message too, turn on Announce When"
            .. " Out of Mana under Breaks.",
        "Any Spell listens for the game's 'Not enough mana' message. Pick a spell and rank to warn only when you"
            .. " also lack mana for that spell.",
        "Your characters share one spell choice. If you see Previous spell unavailable, learn that spell or"
            .. " pick another option to get mana alerts.",
        "Mana chat starts off and uses the locations you choose under Breaks.",
        "Choose which banners you see for yourself, share with your group or see from others. All four start"
            .. " on for each choice.",
        "Banners use your surname setting.",
        "Under Banner sounds, only Hold the pull starts with sound on. Your old mutes carry over." },
    { "Improved",
        "Break messages now post right away without the one-second wait.",
        "Your group gets one mana alert until you drink or start a new fight.",
        "If the game blocks a mana message, the addon waits for chat to reopen in the same group. Dying cancels"
            .. " the alert. If you picked a spell, you must still lack mana for it.",
        "Raid Warning When Lead or Assist is gone. Banners look like raid warnings. Only players with Hold"
            .. " the Pull see them. Everyone can read group chat.",
        "You can share and see banners during ordinary fights. Your own banners appear right away.",
        "Forever blocked automatic party messages in seven 5-player dungeon boss fights."
            .. " The addon skips blocked Done messages and shared Done banners."
            .. " Raid boss fights haven't been tested.",
        "Banner Countdown is gone. Break banners now show who is eating or drinking without a timer.",
        "Include Time to Full is gone. Your break message no longer estimates how long you'll need.",
        "Announce When Eating or Drinking replaces two switches. If either was on, the new switch is on for"
            .. " both.",
        "Only Announce Below Mana % is gone. If you set it to 0%, the new switch follows your old eating"
            .. " setting.",
        "Only When Low on a Key Heal is gone. Drink announcements no longer check whether you can cast a spell.",
        "Mana Check Spell replaces Key Heal for mana alerts. Your saved spell carries over. None Selected becomes"
            .. " Any Spell.",
        "Settings now fit on one scrolling page under General and Extras.",
        "Use /htp toggle or right-click the minimap button to pause or resume. Breaks you already announced can"
            .. " still send a final message.",
        "Breaks, Banners, Thank Buffers and Tank & Healer Markers each have their own Works In settings.",
        "Breaks and Banners start on in all three locations. You can turn either one off without changing the"
            .. " other.",
        "Party Chat Line and Raid Chat in Raids are gone. Enable Breaks sends messages to your group where you"
            .. " allow them.",
        "Old chat mutes carry over until you change Enable Breaks or a Breaks location. Changing a location"
            .. " also clears its old mana mute.",
        "Group Chat Line is now Break Chat Line.",
        "Turn on an announcement to edit its chat line. Eating and drinking share the same line.",
        "Between fights, click Reset Hold the Pull to Default Settings at the bottom of Settings."
            .. " This also resets your chat lines and spell choice.",
        "The README and CurseForge page explain what Hold the Pull can do in WoW Forever." },
    { "Fixed",
        "Thank Buffers no longer thanks everyone around you when you log in, reload or leave a dungeon.",
        "Announce When Done tells your group when your meal ends or you move away. It no longer waits"
            .. " for full mana, which the game hides.",
        "If a fight starts during a break you announced in chat, your interrupted message posts once. If the"
            .. " game blocks chat, the addon skips that message.",
        "Preview Banner shows a sample only to you. It uses the Hold the pull sound setting even when you"
            .. " hide your own banners." },
    { "Extras",
        "Thank Buffers is now Enable Thank Buffers. It works solo or grouped and checks the buffs you still"
            .. " have after a fight.",
        "Thank Buffers skips Battle Shout.",
        "Under Extras, turn on Enable Tank & Healer Markers to see role icons if you use raid frames for your"
            .. " party. It starts off.",
        "Left-click a party icon to request a mark, even during a fight. If the game allows it, the new mark"
            .. " replaces the old one.",
        "Outside combat, the icon hides after a left-click unless Always Show Markers on Frames is on.",
        "Between fights, right-click to hide one or all icons until you leave the group or reload your interface.",
        "Between fights, use /htp marks where markers are on. It hides all party icons or brings them back"
            .. " if none are showing. Click Show in Settings to restore them all.",
        "Party icons update after the fight if roles or group members change during combat.",
        "In a raid, icons for assigned tanks and healers are for display only.",
        "The minimap and addon compartment tooltips now explain what a right-click turns on or off." },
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
    frame.TitleText:SetText("What's New in Hold the Pull " .. installedVersion)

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
    for sectionIndex, section in ipairs(changes) do
        addRow(section[1], "GameFontNormalLarge", 0, sectionIndex == 1 and 0 or 17)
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
