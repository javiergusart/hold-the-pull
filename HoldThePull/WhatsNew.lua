local addonName, addon = ...
local installedVersion, window, openMode, manualRequested
local inWorld, loading, combat, eligibleAt, readingSince, retryQueued, closedByGame
local frameName = "HoldThePullWhatsNewFrame"
local startDelay, readDelay, retryDelay = 5, 5, 1
local scrollTop, scrollBottom, scrollLeft, scrollRight = 42, 50, 26, 40

local changes = {
    { "New",
        "What's New opens after an update, once you've been in the world for at least five seconds.",
        "Automatic notes wait until loading is over and you're outside combat and instances with the menus closed.",
        "Fresh installs skip the automatic notes.",
        "Turn off Show What's New under General to skip the automatic notes.",
        "Use /htp whatsnew to open the notes yourself, even in combat or in an instance.",
        "Drag the What's New title bar to move the window.",
        "Drag the lower-right corner to resize the notes.",
        "What's New remembers its size and position across reloads.",
        "What's New stays on screen when the resolution or UI scale changes.",
        "Notes count as read across your characters after five uninterrupted seconds on screen outside combat.",
        "Click either Close button outside combat to mark the notes as read right away.",
        "Press Escape before the notes count as read and they can open again the next time you enter the world.",
        "Entering combat or closing Settings can interrupt your reading and leave the notes unread.",
        "Edit your Done chat line separately. The default is \"Done eating/drinking.\"",
        "Edit your Interrupted chat line separately. The default is \"Break interrupted, back in the fight.\"",
        "Hold, Done, and Interrupted have matching message boxes, each with its own Reset button.",
        "If your last food or drink buff ends in combat, Interrupted replaces Done in group chat.",
        "Interrupted uses the same group chat as Done and skips raid warnings.",
        "An interruption silently clears the matching Hold for groupmates who have updated the addon." },
    { "Improved",
        "The Hold message box now fills the space beside Reset.",
        "Hover over the Hold message in Settings to see your draft as it will appear in chat.",
        "Tooltips explain when the addon sends Done and which alerts can show a time estimate.",
        "Drink tooltips explain the 0% cutoff, what happens when WoW hides your mana, and the Key Heal check.",
        "Chat and banner tooltips explain when the addon uses raid warnings, group banners, and sounds.",
        "/htp help lists the commands and explains what each one does.",
        "Group banners and banner previews follow your WoW surname setting.",
        "Two breaks close together from the same player can each show a Hold banner and play its sound.",
        "Break alerts now require a group, so the Only When Grouped setting is gone. Commands and Extras"
            .. " still work solo.",
        "Installs from source show 1.1.0 in WoW's AddOns list.",
        "The addon does less work on unrelated buff updates, repeat Hold banners, and raid rosters with many active Holds." },
    { "Fixed",
        "Show in Addon Compartment adds the shortcut even if the addon list below the day/night icon is hidden.",
        "The Addon Compartment shortcut stays usable until you reload after turning the setting off.",
        "The minimap tooltip closes after combat if you moved away, even if the shortcut showed a tooltip elsewhere.",
        "Open World, Dungeons, and Raids now apply to Done as well as Hold.",
        "Hold banners recognize groupmates with surnames, including players who share a first name.",
        "A missing name in the group no longer blocks a banner from a groupmate the addon can identify.",
        "Entering combat keeps your Hold active while the food or drink buff is still up.",
        "The addon waits until combat ends to use health and mana to check for a refill.",
        "A break that lasts through combat can still end with the usual Done afterward.",
        "Standing up early outside combat still sends Done as usual.",
        "Dying by itself no longer ends a break.",
        "A loading screen by itself no longer ends a break.",
        "Changing groups mid-meal no longer ends the break on its own.",
        "Changing alert settings during a meal no longer ends the break on its own.",
        "A break you already announced can still send Done after you turn the addon off.",
        "Eating at full health no longer sends Done as soon as you sit down.",
        "A hidden mana reading no longer ends a drink early.",
        "If a drink runs out while WoW hides your mana, Done can wait until the amount is visible again.",
        "Losing one food or drink buff by itself leaves Hold active if another is still part of the meal.",
        "Done can wait for a clearer reading when WoW hides a buff that might still be part of the meal.",
        "A biscuit's refill finishes the break when both tracked bars are full and at least one actually refilled.",
        "A biscuit still checks both bars if you turn off new food or drink alerts during the break.",
        "A drop in maximum health or mana no longer counts as a refill.",
        "Movement during a hidden meal buff can finish the break once the addon confirms it was the same meal.",
        "A refreshed or replacement drink no longer inherits the previous drink's refill.",
        "Refreshing the same drink can cancel a queued Done.",
        "Starting another qualifying drink can keep Done quiet until the new break ends.",
        "The one-second wait when a buff expires survives combat, settings changes, group conversions,"
            .. " and UI reloads.",
        "If you change groups mid-break, a pending Done can wait until you return to the group that got Hold.",
        "If your regular and instance groups each got a Hold, each can get its own Done when you return.",
        "A short break can announce right away if none of your selected alerts can show a time estimate.",
        "An available raid warning can announce Hold right away without waiting for a banner estimate.",
        "If one drink ends while the addon is estimating, the next gets time to measure its own refill.",
        "A qualifying drink can still send a timed Hold if it refreshes during loading before the addon"
            .. " knows the zone.",
        "A new drink after loading uses its own mana readings to decide whether to send Hold and what wait to show.",
        "After /reload, a Hold you saw can still get a silent Done if the addon recognizes the original"
            .. " group and sender.",
        "After a matching Done, repeats of that Hold stay quiet for ten seconds, even across a reload in"
            .. " the same group." },
    { "Extras",
        "Extras is now at the bottom of Settings.",
        "Turn on Show Fortitude Icon to mark party members with Power Word: Fortitude or Prayer of Fortitude.",
        "The Fortitude icon works on Blizzard's raid-style party frames and starts off.",
        "The Fortitude icon follows your party layout and stays on screen and clear of role icons.",
        "The Fortitude icon updates when a party member comes back into range.",
        "The Fortitude icon updates when WoW makes party buffs readable again.",
        "The icon can clear when Fortitude ends, even if WoW can't check the party member's range.",
        "Thank Buffers now recognizes buffs from groupmates that it used to mistake for your own.",
        "Thank Buffers uses the caster's full character name, including their surname, for /thank.",
        "Thank Buffers now checks refreshed buffs as well as newly applied buffs.",
        "Thank Buffers retries after combat if the buff is still active and it couldn't look up the"
            .. " caster during combat." },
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
    if menuVisible and openMode == "automatic" then interrupt() end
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
            if openMode == "automatic" then interrupt() end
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
    if openMode == "automatic" then interrupt() end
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
