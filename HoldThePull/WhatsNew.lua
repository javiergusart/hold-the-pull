local addonName, addon = ...
local installedVersion, window, openMode, manualRequested
local inWorld, loading, combat, eligibleAt, readingSince, retryQueued, closedByGame
local frameName = "HoldThePullWhatsNewFrame"
local startDelay, readDelay, retryDelay = 5, 5, 1
local scrollTop, scrollBottom, scrollLeft, scrollRight = 42, 50, 26, 40

local changes = {
    { "New",
        "If your last food or drink buff ends in combat, Announce When Done uses Interrupted. The setting"
            .. " is on by default.",
        "Interrupted goes to the original group's enabled party, raid, or instance chat, even if Hold"
            .. " used a raid warning.",
        "Interrupted appears in chat without an addon prefix.",
        "Groupmates using the updated addon can see the matching Hold banner disappear silently when your"
            .. " break is interrupted.",
        "An interrupted break can clear its matching Hold after you turn off Send Banner to Group.",
        "An interrupted break can clear its matching Hold after your party becomes a raid or your raid"
            .. " becomes a party.",
        "Interrupted can still go out if you reload in combat and the addon confirms your meal buff is"
            .. " gone.",
        "Edit Done Chat Line under Chat. The default is \"Done eating/drinking.\"",
        "Edit Interrupted Chat Line under Chat. The default is \"Break interrupted, back in the fight.\"",
        "Press Enter or leave a chat field to save that line.",
        "Click Reset beside any chat line to restore that line's default.",
        "Leave any chat line blank to restore that line's default.",
        "What's New opens for an unread update at least five seconds after you enter the world.",
        "Automatic notes wait for loading to finish and the game interface to be visible.",
        "Automatic notes wait until you are outside combat and instances.",
        "Automatic notes wait for Settings and the game menu to close.",
        "Fresh installs skip the automatic notes.",
        "Show What's New under General starts on. Turn it off to skip automatic notes.",
        "Use /htp whatsnew to open the notes on demand, including in combat or in an instance.",
        "Scroll to read the full list of changes.",
        "Drag the title bar to move the notes. The window remembers its position.",
        "Drag the lower-right corner to resize the notes. The window remembers its size.",
        "The notes fit your screen when the resolution or UI scale changes.",
        "Five uninterrupted seconds on screen outside combat mark the notes as read across your"
            .. " characters.",
        "Click either Close button outside combat to mark the notes as read right away.",
        "Press Escape to dismiss the notes. If they're unread, they can reopen the next time you enter"
            .. " the world.",
        "Entering combat closes the notes. Unread notes can reopen once it is safe to read.",
        "Closing Settings dismisses the notes and keeps unread notes eligible to reopen." },
    { "Improved",
        "Solo break alerts always stay quiet. Only When Grouped is gone from General. It used to start"
            .. " on, and turning it off sent alerts to your own chat.",
        "Your other alert and shortcut choices carry over from 1.0.0, including your custom Group Chat"
            .. " Line.",
        "Banners, Preview Banner, and /htp test use your WoW surname setting.",
        "The chat boxes fill the space beside Reset.",
        "Hover over a chat line in Settings to read the full draft and see when the line is sent.",
        "The Party Chat Line and Raid Chat in Raids tooltips now explain that these settings also cover"
            .. " instance parties and raids.",
        "The Only Announce Below Mana % tooltip explains how hidden mana and the 0% cutoff affect drink"
            .. " alerts.",
        "The Key Heal tooltips explain how Only When Low on a Key Heal checks your selected spell.",
        "The Include Time to Full tooltip explains when the estimate fits and how the remaining buff time"
            .. " limits it.",
        "The Banner Countdown tooltip explains that the estimate on the banner stays the same.",
        "The Play Sound With Banner and Preview Banner tooltips say when you hear a sound.",
        "The Raid Warning When Lead or Assist tooltip explains when a Hold can use a raid warning.",
        "The Send Banner to Group and Show Banners From Others tooltips identify who can see or send"
            .. " those banners.",
        "/htp help lists each command on its own dash line.",
        "/htp toggle prints \"New alerts are on.\" or \"New alerts are off.\" A break you already"
            .. " announced can still send its finish.",
        "The AddOns list shows version 1.1.0 when you download the addon files directly from GitHub.",
        "The addon does less work when unrelated buffs change, a Hold banner repeats, or a raid roster"
            .. " has many active Holds." },
    { "Fixed",
        "Entering combat could send Done early. Hold now stays active while your food or drink buff lasts.",
        "Health or mana changes during a fight could count as a refill. Only gains outside combat now"
            .. " count toward a refill.",
        "Dying could send Done on its own. The addon now waits for the break to end.",
        "A loading screen could trigger Done early. The addon now checks whether the break has ended.",
        "A group change could trigger Done mid-break. Your original group now waits for the break to end.",
        "Turning off Enable HoldThePull could send Done early. A break you already announced now keeps"
            .. " tracking until it ends.",
        "Eating at full health could send Done as soon as you sat down. Done now waits for a real end to"
            .. " the break.",
        "An unreadable mana bar could trigger early Done. When the drink ends, Done can wait for WoW to"
            .. " show your mana again.",
        "When WoW cannot show a meal buff, losing another buff could send Done early. Hold now waits for"
            .. " the last meal buff.",
        "A biscuit that refills both bars could finish without a real gain. Both bars now need to be full"
            .. " and at least one must have risen.",
        "Turning off Announce When Eating or Announce When Drinking could change the refill rules"
            .. " mid-biscuit. An announced biscuit keeps both requirements.",
        "A drop in maximum health or mana could count as a refill. Done now requires an actual gain.",
        "Moving while WoW hid a meal buff could send Done too soon. The addon now waits to confirm you"
            .. " moved during the same meal.",
        "Moving as Hold appeared could send Done too soon. A later move can end the break even if you are"
            .. " still refilling.",
        "A refreshed or replacement drink could get credit for an earlier refill. It now needs its own"
            .. " refill.",
        "A waiting Done could go out after you refreshed or replaced the drink. It now waits for the"
            .. " renewed break to end.",
        "Combat, a settings change, a party-to-raid change, or reloading could cut short the one-second"
            .. " wait after your buff expired. The wait now carries through.",
        "Done could send in a zone with alerts off. It now follows Open World, Dungeons, and Raids under"
            .. " Where It's Active.",
        "You could miss a waiting Done after returning to the group that saw Hold. It can now arrive when"
            .. " that group is available again.",
        "If your regular group and instance group each saw a Hold, one could miss Done. Both groups can"
            .. " now get their own Done.",
        "Short Holds could wait for an estimate that had nowhere to appear. They now go out right away"
            .. " when no available alert can show it.",
        "A ready raid warning could wait for a banner's estimate. It now sends without that wait.",
        "A replacement drink could lose its chance to show an estimate. It now gets its own time to"
            .. " measure a refill.",
        "A drink that qualified before loading could lose its timed Hold if it refreshed before WoW"
            .. " showed your zone. The Hold can now go out.",
        "A new drink after loading could use readings from the previous drink. Its own mana now decides"
            .. " whether to send Hold and what wait to show.",
        "A second break from the same player could lose its banner and sound. Each new Hold can now show"
            .. " a banner and play a sound.",
        "Hold banners could miss groupmates with surnames. Full names now keep players with the same"
            .. " first name separate.",
        "One unreadable name in the group could block someone else's Hold banner. You can now see banners"
            .. " from groupmates the addon can identify.",
        "Reloading your UI could lose a matching Done banner. A silent Done can now appear if the addon"
            .. " recognizes the original group and sender in time.",
        "A repeat of a finished Hold could display and play its sound again. It now stays quiet for ten"
            .. " seconds, even across a reload in the same group.",
        "Show in Addon Compartment could fail to add the shortcut while WoW hid the list. It now"
            .. " registers one entry under the minimap's day/night icon.",
        "Turning off Show in Addon Compartment could leave an entry that ignored clicks. The shortcut now"
            .. " stays usable until you reload.",
        "The minimap tooltip could stay open after combat if another addon also showed the shortcut."
            .. " It now closes when you move away." },
    { "Extras",
        "Find Extras at the bottom of Settings.",
        "Your Thank Buffers choice carries over from 1.0.0.",
        "Turn on Show Fortitude Icon to see who has Power Word: Fortitude or Prayer of Fortitude on"
            .. " Blizzard's raid-style party frames. It starts off.",
        "The Fortitude icon follows your party layout.",
        "The Fortitude icon stays clear of party role icons.",
        "The Fortitude icon updates when a party member returns to range.",
        "The Fortitude icon updates when WoW lets the addon read a party member's buffs again.",
        "The Fortitude icon can clear when the buff ends even if WoW cannot check the party member's"
            .. " range.",
        "Thank Buffers recognizes groupmate buffs that it used to mistake for your own.",
        "Thank Buffers uses the caster's full name for /thank, so players who share a first name stay"
            .. " separate.",
        "Thank Buffers checks refreshed buffs as well as newly applied buffs.",
        "Thank Buffers can retry after combat if WoW hid the caster and the buff is still active.",
        "Thank Buffers can retry after combat if WoW blocked the buff check and the buff is still active." },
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
