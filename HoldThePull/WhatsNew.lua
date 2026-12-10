local addonName, addon = ...
local installedVersion, window, openMode, manualRequested
local inWorld, loading, combat, eligibleAt, readingSince, retryQueued, closedByGame
local frameName = "HoldThePullWhatsNewFrame"
local startDelay, readDelay, retryDelay = 5, 5, 1
local scrollTop, scrollBottom, scrollLeft, scrollRight = 42, 50, 26, 40

local changes = {
    { "New",
        "If your last food or drink buff disappears in combat, your group can get Interrupted instead"
            .. " of Done. Announce When Done is on by default.",
        "Interrupted goes to the original group's enabled party, raid, or instance chat. It never uses"
            .. " a raid warning.",
        "Your group sees the Interrupted chat line without the addon's name in front.",
        "An interruption can silently clear a groupmate's matching Hold banner if their updated addon"
            .. " can still find it.",
        "An interruption can clear a Hold you already sent even after you turn off Send Banner to"
            .. " Group.",
        "An interruption can clear the original Hold if the same party becomes a raid or the same raid"
            .. " becomes a party.",
        "If you reload in combat, Interrupted can still go out when the addon confirms your last meal"
            .. " buff is gone.",
        "Under Chat, edit Done Chat Line to change “Done eating/drinking.”",
        "Under Chat, edit Interrupted Chat Line to change “Break interrupted, back in the fight.”",
        "Press Enter or leave the message box to save your edit. If you edit in combat, the new line"
            .. " takes effect when combat ends or you reload your UI.",
        "Outside combat, click Reset beside a message to restore that line's default.",
        "Leaving a message blank also restores its default.",
        "What's New shows unread update notes at least five seconds after you enter the world.",
        "Automatic notes wait until loading ends and the game screen is visible.",
        "Automatic notes wait until you're out of combat and outside instances.",
        "Automatic notes wait for Settings and the game menu to close.",
        "Fresh installs start quietly and skip the notes for the installed version.",
        "Show What's New starts on under General. Turning it off skips automatic notes for the current"
            .. " version.",
        "Turn Show What's New back on to see automatic notes with the next update you haven't read.",
        "Use /htp whatsnew to read the notes yourself, even in combat or an instance.",
        "Scroll through the notes under gold headings, with a dash beside each change.",
        "Drag the title bar to move the notes. The window remembers where you put it.",
        "Drag the lower-right corner to resize the notes. The window remembers its size.",
        "The window stays on screen when you change your resolution or UI scale.",
        "Five uninterrupted seconds of reading outside combat mark the notes as read for all your"
            .. " characters.",
        "Click either Close button outside combat to mark the notes as read sooner.",
        "Escape closes the notes. If they're still unread, they can reopen the next time you enter the"
            .. " world.",
        "Entering combat closes the notes. Unread notes can return when it's safe.",
        "Closing Settings can dismiss the notes without marking them as read." },
    { "Improved",
        "Hold waits up to one second for an estimate. If none is ready, Hold leaves out the time.",
        "A late update from WoW no longer adds a full second to Done if the addon knows when your"
            .. " buff ran out.",
        "Solo breaks are always quiet. Only When Grouped was removed from General. It used to start"
            .. " on, and turning it off printed alerts to your own chat.",
        "Your other settings carry over from 1.0.0, including your custom Group Chat Line.",
        "Two breaks close together from the same player can each show a Hold banner and play a sound.",
        "Hold banners, Preview Banner, and /htp test follow your WoW surname setting.",
        "Message boxes use the space beside Reset so you can see more of what you type.",
        "Hover over a chat message in Settings to see the text that will be saved. A blank box shows"
            .. " the default.",
        "The Party Chat Line tooltip now explains that an instance party uses instance chat.",
        "The Raid Chat in Raids tooltip now explains that an instance raid uses instance chat.",
        "The Only Announce Below Mana % tooltip explains what happens at 0% and when WoW hides your"
            .. " mana.",
        "The Key Heal tooltip tells you where your chosen spell is used.",
        "The Only When Low on a Key Heal tooltip explains that you must be short on mana for your"
            .. " chosen heal.",
        "The Include Time to Full tooltip says the estimate must fit in chat and can only count"
            .. " the time left on your buff.",
        "The Banner Countdown tooltip explains that the time shown on the banner stays the same.",
        "The Play Sound With Banner tooltip explains that a new Hold banner can play a sound.",
        "The Preview Banner tooltip tells you which setting turns on sound for the preview.",
        "The Raid Warning When Lead or Assist tooltip explains when a Hold can use a raid warning.",
        "The Send Banner to Group tooltip says who in your party or raid can receive your banner.",
        "The Show Banners From Others tooltip says whose banners you can see.",
        "/htp help lists each command on its own line.",
        "/htp toggle tells you whether new alerts are on or off. A break you already announced can"
            .. " still send its finish.",
        "WoW's AddOns list shows 1.1.0 even when you install the files directly from GitHub.",
        "Standing up or canceling early outside combat still sends normal Done when the break ends,"
            .. " even with mana missing.",
        "The addon does less work when unrelated buffs change, a Hold banner repeats, or a raid roster"
            .. " has many active Holds." },
    { "Fixed",
        "Entering combat could send Done too soon. Hold now stays active if your buff lasts through"
            .. " the fight, and ending the break afterward still uses Done.",
        "A fight could interfere with refill checks. Health or mana gained during combat no longer"
            .. " counts toward Done.",
        "Dying could send Done on its own. The addon now waits for the break to end.",
        "A loading screen could trigger Done early. The addon now checks whether the break actually"
            .. " ended.",
        "Changing groups could announce Done mid-break. The group that saw Hold now waits for a real"
            .. " finish.",
        "Turning off Enable HoldThePull could send Done early. An announced break now keeps going"
            .. " until it ends.",
        "Eating at full health could send Done as soon as you sat down. A full bar at the start no"
            .. " longer counts as a refill.",
        "Drinking while WoW hid your mana could send Done early. After the buff ends, Done can wait"
            .. " for a readable mana bar.",
        "Losing one food or drink buff could send Done early when WoW hid another. The addon now"
            .. " checks the rest of the meal.",
        "A biscuit could count as a refill without a gain. When it tracks both bars, both must be full"
            .. " and at least one must have risen for a refill to count.",
        "Done could stay quiet after your bars filled. The addon now checks for a refill while you’re"
            .. " still sitting.",
        "A quick refill just before Hold could go unreported. Done can now follow Hold when the same"
            .. " meal filled your bars.",
        "Turning off new food or drink alerts mid-biscuit could drop a bar from its refill check. An"
            .. " announced meal keeps tracking the bars it started with.",
        "A drop in maximum health or mana could look like a refill. Only an actual gain counts.",
        "Moving while WoW hid a meal buff could send Done too soon. Done now waits until the addon can"
            .. " confirm it was the same meal.",
        "Moving just as Hold appeared could immediately send Done. A later move can still end the"
            .. " break.",
        "A refreshed or replacement drink could get credit for an earlier refill. It now needs its own"
            .. " gain.",
        "A waiting Done could go out after you refreshed or replaced your drink. It can now wait until"
            .. " the renewed break ends.",
        "Combat, a settings change, a party becoming a raid, or a UI reload could cut short the usual"
            .. " one-second wait after the buff ran out. The wait now carries through.",
        "Done could go out in a zone with alerts off. It now follows Open World, Dungeons, and Raids"
            .. " under Where It's Active.",
        "A waiting Done could be lost when you left the group. It can now reach the original group"
            .. " when you return.",
        "One group could miss Done if your regular group and instance group each got a Hold. Each can"
            .. " now get its own finish.",
        "Short breaks could miss Hold while waiting for an estimate nobody would see. Hold can now go"
            .. " out as soon as the break qualifies.",
        "Hold and Done used to wait up to five seconds after another raid warning. That wait is gone.",
        "An available raid warning could wait for an estimate meant for a banner. The warning now goes"
            .. " out without that wait.",
        "A replacement drink could miss its estimate when the previous drink's time ran out. The new"
            .. " drink gets its own time to measure.",
        "Hold could wait twice for an estimate after a UI reload or a brief gap in what WoW showed."
            .. " When the addon recognizes the same break, it keeps the original deadline.",
        "Hold could give a time even after your health or mana dropped. It now waits for fresh gains"
            .. " before giving an estimate.",
        "A drink that qualified before loading could miss its timed Hold if it refreshed before WoW"
            .. " showed your zone. That Hold can now go out.",
        "A new drink after loading could use the previous drink's mana. Its own readings now decide"
            .. " whether to announce and what wait to show.",
        "Groupmates with surnames could miss banners. The addon now matches full names, including"
            .. " players who share a first name.",
        "One unreadable name could block another player's banner. Banners from groupmates the addon"
            .. " can identify still get through.",
        "Reloading could lose a matching Done banner. It can now appear silently if the addon"
            .. " recognizes the same group and sender in time.",
        "A repeat Hold could sound again after a matching Done banner. Once the addon matches the"
            .. " finish, repeats stay quiet for ten seconds, even across a reload in the same group.",
        "Show in Addon Compartment could miss your shortcut when WoW hid a list that already had"
            .. " entries. The shortcut can now join that list.",
        "Turning off Show in Addon Compartment could leave a shortcut that ignored clicks. It now"
            .. " works until you reload.",
        "The minimap tooltip could stay open after combat if another addon also showed the shortcut."
            .. " It now closes after combat if you've moved away." },
    { "Extras",
        "Find Extras at the bottom of Settings.",
        "Your Thank Buffers choice carries over from 1.0.0.",
        "Turn on Show Fortitude Icon to see who has Power Word: Fortitude or Prayer of Fortitude."
            .. " This setting starts off.",
        "The Fortitude icon appears inside the top-right corner of each buffed player's Blizzard"
            .. " raid-style party frame.",
        "Hover over the Fortitude icon to see WoW's buff tooltip, with time left when available."
            .. " The icon can stay visible if WoW can't show the tooltip in combat.",
        "You can click the party frame through the Fortitude icon.",
        "A fresh Fortitude buff can keep the icon visible past the old buff's end time.",
        "The Fortitude icon updates when a party member comes back into range.",
        "The Fortitude icon could stay on a party member after the buff ran out. It now rechecks"
            .. " at the end of the buff when WoW shows its time left.",
        "The Fortitude icon updates when WoW lets the addon see a party member's buffs again.",
        "When WoW reports that Fortitude ended, the icon can clear even if the player's range"
            .. " or other buffs are hidden.",
        "Thank Buffers can now thank groupmates whose buffs it used to mistake for your own.",
        "Thank Buffers skips buffs you get just by standing near a paladin or a shaman's totem."
            .. " Retribution Aura used to use up the thank for a later Blessing.",
        "Outside combat, Thank Buffers tries /thank as each player's buff lands. It used to wait"
            .. " two seconds between players.",
        "Reloading your UI could let Thank Buffers try again a little early. It now keeps the full"
            .. " five-minute wait.",
        "Thank Buffers uses the caster's full name for /thank, so players who share a first name stay"
            .. " separate.",
        "Thank Buffers checks refreshed buffs as well as newly applied buffs.",
        "Thank Buffers could miss a buff outside combat if the caster's name wasn't ready yet. It now"
            .. " checks the same buff once more.",
        "Thank Buffers can try again after combat if WoW hid the caster and the buff is still active.",
        "Thank Buffers can try again after combat if WoW blocked a buff check and the buff is still"
            .. " active." },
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
