local addonName, addon = ...
local installedVersion, window, openMode, manualRequested
local inWorld, loading, combat, eligibleAt, readingSince, retryQueued, closedByGame
local frameName = "HoldThePullWhatsNewFrame"
local startDelay, readDelay, retryDelay = 5, 5, 1
local scrollTop, scrollBottom, scrollLeft, scrollRight = 42, 50, 26, 40

local changes = {
    { "New",
        "If your last food or drink buff ends in combat, the addon can announce Interrupted in group"
            .. " chat instead of Done.",
        "Interrupted uses the same group chat as Done. The addon adds no prefix and never sends it as a"
            .. " raid warning.",
        "Groupmates using the updated addon see the matching Hold banner clear silently when your break"
            .. " is interrupted.",
        "You can edit the Done chat line. Its default is \"Done eating/drinking.\"",
        "You can edit the Interrupted chat line. Its default is \"Break interrupted, back in the"
            .. " fight.\"",
        "Hold, Done and Interrupted each have their own Reset button. Leaving a line blank also"
            .. " restores its default.",
        "After an update, What's New waits at least five seconds after you enter the world.",
        "Automatic notes wait until loading ends and you are outside combat and instances, with"
            .. " Settings and the game menu closed.",
        "Fresh installs skip the notes.",
        "Turn off Show What's New under General to skip automatic notes, or use /htp whatsnew to read"
            .. " them yourself.",
        "Drag the title bar to move the notes or the lower-right corner to resize them. Your size and"
            .. " position are saved.",
        "The notes stay on screen if your resolution or UI scale changes.",
        "Notes count as read across your characters after five uninterrupted seconds on screen outside"
            .. " combat, or when you click either Close button outside combat.",
        "Combat or closing Settings can interrupt your reading. Pressing Escape early leaves the notes"
            .. " unread for the next time you enter the world." },
    { "Improved",
        "Each distinct Hold from the same player can show a banner and play a sound, even for two"
            .. " breaks close together.",
        "Banners, Preview Banner and /htp test follow your WoW surname setting.",
        "The chat message boxes fill the space beside Reset. Hover over a row to read its full draft.",
        "Settings tooltips explain when breaks and time estimates are announced, how the mana and Key"
            .. " Heal checks work, and which banners play sound.",
        "/htp help now explains the update notes command and what happens to an announced break when"
            .. " you turn off alerts.",
        "Break alerts stay quiet while solo, even if you used solo chat messages in 1.0.0. Commands and"
            .. " optional Extras still work.",
        "Installs from source show 1.1.0 in WoW's AddOns list.",
        "The addon does less work on unrelated buff updates, repeat Hold banners, and raid rosters with"
            .. " many active Holds." },
    { "Fixed",
        "Entering combat keeps Hold active while your food or drink buff lasts. A break that ends"
            .. " outside combat still uses Done.",
        "Changes to health or mana during combat no longer count as a refill. Standing up early outside"
            .. " combat still sends normal Done.",
        "Death, loading, or changing groups or settings no longer ends a break on its own.",
        "Turning off new alerts still lets a break you already announced send its finish.",
        "Eating at full health no longer sends Done as soon as you sit down.",
        "Drinking while WoW hides your mana no longer sends Done early. If plain water runs out, Done"
            .. " can wait until your mana is visible.",
        "Losing one meal buff keeps Hold active if another is still part of that meal, even when WoW"
            .. " temporarily hides it.",
        "A biscuit that tracks both bars counts a refill only when both are full and at least one"
            .. " actually rose.",
        "The same biscuit keeps tracking both bars if you turn off new food or drink alerts mid-meal.",
        "A drop in maximum health or mana no longer counts as a refill.",
        "If you move while WoW hides a meal buff, Done can follow once the addon confirms it was the"
            .. " same meal.",
        "A refreshed or replacement drink no longer gets credit for a refill from the previous drink.",
        "Refreshing a drink or starting another while Done is waiting can hold the message until the"
            .. " break actually ends.",
        "The one-second wait after natural expiry survives combat, a settings change, a party-to-raid"
            .. " change or a UI reload.",
        "Open World, Dungeons and Raids each control Hold and Done in that zone.",
        "A waiting Done can reach the original group when you return. If your regular and instance"
            .. " groups each got a Hold, each can get its own Done.",
        "Short breaks can send Hold right away when none of the selected alerts can show a time"
            .. " estimate.",
        "An available raid warning no longer waits for a time estimate meant for a fallback banner.",
        "A replacement drink gets its own time to measure a refill for the estimate.",
        "A drink that qualified before loading can still send its timed Hold if it refreshes before WoW"
            .. " reports your zone.",
        "A new drink after loading uses its own mana readings to decide whether to announce and what"
            .. " wait to show.",
        "Hold banners recognize groupmates with surnames, including two players who share a first name.",
        "An unreadable name in the group no longer blocks a banner from someone the addon can identify.",
        "After a UI reload, you can still get a silent Done if the addon recognizes the original group"
            .. " and sender in time.",
        "Once your addon matches Done to a Hold, repeats of that Hold stay quiet for ten seconds, even"
            .. " across a reload in the same group.",
        "Turning on Show in Addon Compartment adds one shortcut under the minimap's day/night icon,"
            .. " even if the list was empty.",
        "Turning the shortcut off leaves it usable until you reload your UI.",
        "The minimap tooltip closes after combat if you moved away, even if the shortcut showed a"
            .. " tooltip elsewhere." },
    { "Extras",
        "Extras is now at the bottom of Settings and keeps your existing Thank Buffers choice.",
        "Show Fortitude Icon starts off. Turn it on to see who has Power Word: Fortitude or Prayer of"
            .. " Fortitude on Blizzard's raid-style party frames.",
        "The Fortitude icon follows your party layout and stays clear of role icons.",
        "The icon updates when a member returns to range or WoW lets the addon read their buffs again.",
        "The icon can clear when Fortitude ends even if WoW cannot check the party member's range.",
        "Thank Buffers can now thank groupmates whose buffs it used to mistake for your own.",
        "Thank Buffers uses the caster's full name for /thank, so players who share a first name stay"
            .. " separate.",
        "Thank Buffers now checks refreshed buffs as well as newly applied buffs.",
        "If combat hides the caster or prevents a buff lookup, Thank Buffers can try again after combat"
            .. " while the buff is still active." },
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
