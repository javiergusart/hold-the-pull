local addonName, addon = ...
local installedVersion, window, openMode, manualRequested
local inWorld, loading, combat, eligibleAt, readingSince, retryQueued, closedByGame
local frameName = "HoldThePullWhatsNewFrame"
local startDelay, readDelay, retryDelay = 5, 5, 1
local scrollTop, scrollBottom, scrollLeft, scrollRight = 42, 50, 26, 40

local changes = {
    { "New",
        "Turn Announce When Interrupted on or off separately from Announce When Done.",
        "When you upgrade, Announce When Interrupted starts with the same setting as Announce When Done."
            .. " Both are on for new installs." },
    { "Improved",
        'Your break message now starts with "Hold the pull." Edit the words after it in Group Chat Line.'
            .. ' The default is "Hold the pull. Eating or drinking."',
        "Settings and /htp help use clearer wording. The Show in Addon Compartment tooltip tells you"
            .. " where to find the shortcut." },
    { "Fixed",
        'If you wrote your own break message before 1.2.0, the upgrade removes repeated "Hold the pull"'
            .. " openings it finds. You can edit the remaining words in Group Chat Line.",
        "Players in your Dungeon Finder group who use Hold the Pull can now see your break banner"
            .. " when WoW allows addon messages.",
        "If WoW asks Hold the Pull to slow down, it can try to send your break banner once more about a second later.",
        "If a fight starts during a break you've announced, your group can see your Interrupted Chat Line"
            .. " the first time you move or start casting during that fight. Food and drink spells don't count."
            .. " If your break ends without either action, the message stays quiet.",
        "If WoW blocks your Interrupted Chat Line, your group won't see it after the fight.",
        "With Send Banner to Group on, you see your own banner when you announce a break in a regular party.",
        "Break banners leave out vertical bars from player names.",
        "If your food or drink would wear off too soon to fill your health or mana, Include Time to Full"
            .. " leaves the estimate out of your break message." },
    { "Extras",
        "Removed Show Fortitude Icon. To see your own Fortitude on raid-style frames, open Cooldown Settings"
            .. " in Edit Mode. On the Group Buffs tab, right-click Fortitude under Not Displayed"
            .. " and move it to Group Frame Buffs.",
        "The Thank Buffers tooltip puts the battleground reminder before the list of buffs it ignores.",
        "If an automatic /thank gives an error, Thank Buffers can try again the next time that player buffs you.",
        "Thank Buffers can still try to thank a player if the buff doesn't show who cast it.",
        "Thank Buffers needs the player's first and last name to try a /thank. Players who share a first name"
            .. " have separate cooldowns." },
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
