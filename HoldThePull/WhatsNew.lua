local addonName, addon = ...
local installedVersion, window, openMode, manualRequested
local inWorld, loading, combat, eligibleAt, readingSince, pendingRetry, closedByGame
local frameName = "HoldThePullWhatsNewFrame"
local startDelay, readDelay, retryDelay, combatDelay = 5, 5, 1, 3
local scrollTop, scrollBottom, scrollLeft, scrollRight = 42, 50, 26, 40

local function releaseNotes()
    return {
        { false,
            "This is a big update! Thanks for your patience while I worked on it. You can now save different"
                .. " setups in profiles, see who needs mana, choose which alerts to share and spot your tank"
                .. " and healer during a fight." },
        { "Profiles and a fresh start",
            "Version 1.3.0 gives everyone a fresh start with clean defaults. HoldThePull clears all data saved"
                .. " by earlier versions, including custom chat lines, shortcut settings, minimap button"
                .. " position and What's New history. From 1.3.0 onward, your settings and profiles carry"
                .. " forward.",
            "Break messages, banners and sounds start on, even if you muted them before. All four banners use"
                .. " the raid warning sound by default. Mana messages start on for classes that use mana."
                .. " Automatic thanks and markers start off.",
            "Type /htp toggle to pause HoldThePull for this character.",
            "Every character starts on Default. Changes apply to every character using that profile. Type /htp"
                .. " and open General to choose a profile. New copies your current profile and selects the"
                .. " copy.",
            "Rename keeps everyone on the same profile. Delete switches you to Default. Other characters using"
                .. " the deleted profile return to Default at their next login. You can edit Default, but you"
                .. " can't rename or delete it.",
            "Each character starts with HoldThePull running and Mana Check Spell set to Any Spell. Your"
                .. " profile choice, spell and Pause state stay with that character. Your shortcuts and What's"
                .. " New settings apply to all characters.",
            "Change profiles between fights. Switching profiles cancels waiting alerts and ends any break"
                .. " HoldThePull is currently announcing." },
        { "Where to find your settings",
            "Open Options, select AddOns, then choose HoldThePull to see its settings. Use the tabs at the top"
                .. " of any page to switch between General, Breaks, Banners and Extras. General shows"
                .. " Paused when you pause the addon. You can still change your settings.",
            "General has Show What's New, Show Minimap Button and Show in Addon Compartment. Breaks combines"
                .. " Announcements and Chat. Extras puts Thank Buffers and Tank & Healer Markers on one page.",
            "Where It's Active is now a separate Works In row for each feature. Dungeons, Raids and Open World"
                .. " all start checked. Raids means raid instances. For a raid group outdoors, choose Open World.",
            "Search Settings by feature name to find its Works In row. Clear all three boxes to turn off that"
                .. " feature everywhere. You can still preview a banner.",
            "Click View Changelog beside Show What's New to open the taller notes window, even with automatic"
                .. " notes turned off." },
        { "Breaks and group chat",
            "In a party or raid, you can use chat, banners or both. Break and mana alerts stay quiet when"
                .. " you're solo or in a battleground.",
            "Enable Breaks replaces Party Chat Line and Raid Chat in Raids. Messages go to your regular party"
                .. " or raid, or to instance chat if that's your only group. Everyone there can read them, even"
                .. " without the addon.",
            "Raid Warning When Lead or Assist is gone. Raid leaders and assistants use raid chat like"
                .. " everyone else.",
            "Announce When Eating or Drinking replaces the separate switches for food and drink. Between"
                .. " fights, Hold the Pull goes out as soon as you start a meal the addon recognizes.",
            "HoldThePull now recognizes Alterac Spring Water, Blessed Sunfruit Juice, Green Tea, Fizzy"
                .. " Energy Drink and Skum's Bucket. It also recognizes Blessed Sunfruit, Ketharas' Hyjal Stew,"
                .. " Egg Nog, Windblossom Berries, the Dim Sum effect from Festival Dumplings, Refreshing Red Apple"
                .. " and Restorative Bread. It now recognizes Brain Food, the mana buff from Raw Sagefish"
                .. " and Raw Greater Sagefish. Field Rations, Iron Rations and Essence Mango already worked"
                .. " in English and now work in every game language.",
            "Only Announce Below Mana % and Only When Low on a Key Heal are gone. You can announce a drink at"
                .. " any mana level.",
            "Include Time to Full and Banner Countdown are gone. Chat and banners no longer show a timer or"
                .. " wait a second for an estimate.",
            "Announce When Done tells your group when your meal ends or you move away, even if you stay seated"
                .. " or still need mana. If you eat and drink together, Done waits until both have finished or"
                .. " you move away.",
            "Announce When Interrupted tries once as soon as a fight cuts your break short. It no longer"
                .. " waits for the food or drink buff to disappear. Done won't follow.",
            "All three break announcements start on. You can turn Done and Interrupted off separately. They"
                .. " only post in chat if you announced the break there, even after a reload.",
            "If you finish after leaving a group, rejoining won't send a late Done. Interrupted won't replay"
                .. " after death, a group change or a reload. Turning an alert back on won't replay a missed finish.",
            "If you switch parties mid-break and the game identifies both parties, each hears Hold the Pull"
                .. " once, even if you switch back. The party you're with when you finish gets Done."
                .. " If you go solo mid-break and you're in a group when it ends, the addon may skip both"
                .. " group messages when it can't tell who heard Hold the Pull."
                .. " If it skips them, you can still see your own Done or Interrupted banner on your screen."
                .. " If your party becomes a raid, the raid gets the Done message and the shared Done banner.",
            "If you rejoin a party that heard Hold the Pull, it can still get Done or Interrupted in chat"
                .. " when your break ends, even while you're paused.",
            "If you resume during a meal you started while paused, HoldThePull tells your group right away."
                .. " Done follows when you finish. This also works if you switch or reset your profile while paused.",
            "If you reload into a fight or combat starts during a loading screen, HoldThePull checks your meal"
                .. " after the fight. If you died or the meal is gone, the break ends without a late Done."
                .. " Otherwise, Done goes out when you finish." },
        { "Editing your messages",
            "Group Chat Line is now Break Chat Line. Food and drink share it. Edit the words after 'Hold the"
                .. " pull' or clear them to send 'Hold the pull.' The three default break messages haven't changed."
                .. " The addon doesn't add your name to chat.",
            "Each chat line sits below its announcement. To edit it, turn on Enable Breaks, choose at least"
                .. " one location and turn on the announcement. Done and Interrupted also require Announce When"
                .. " Eating or Drinking. Between fights, click Reset beside a line to restore just that line.",
            "Checkboxes now sit to the left of their labels so the full names fit. Chat lines stay aligned"
                .. " when you reopen Settings, with room for the fixed opening.",
            "Scrolling during a fight keeps each draft in the right box. Edits take effect after combat."
                .. " Hover over any chat-line label to see what fits in chat.",
            "Switching profiles saves your edits to the profile you're leaving. New saves them before copying"
                .. " that profile." },
        { "Banners and sounds",
            "Enable Banners works even with chat off. Banners look like raid warnings and only players with"
                .. " HoldThePull see them. Names follow your game's surname setting. Editing chat lines doesn't"
                .. " change banners.",
            "Up to four banners fit in HoldThePull's own area near the top of your screen. When all four slots"
                .. " are full, the next banner appears in private chat. You still hear the banner sound if it's on."
                .. " The area stays in one spot and is separate from Blizzard's raid warnings, so banners never push"
                .. " out your leader's warning. The two can overlap unless you move raid warnings in Edit Mode.",
            "Find Hold the Pull, Done, Interrupted or Out of Mana on the left. Read across to choose what you"
                .. " see, share and hear. All available boxes start checked. Hover over a heading for help.",
            "Show to Me lets you see your own banners in parties and raids without sharing them. Banners normally"
                .. " last five seconds. Your break banner clears sooner if you finish, enter combat, die or leave"
                .. " the group. Pausing clears your break banner if HoldThePull hasn't told your group yet. You"
                .. " see it once per break while you stay in the same group, even if a boss fight blocks sharing"
                .. " and you reload or start another drink before the first one ends.",
            "If your party becomes a raid as you start a new meal, the old break banner clears. Switching groups"
                .. " while you drink no longer leaves your break banner on screen after you finish.",
            "Send to Group replaces Send Banner to Group. Inside an instance, banners go to your instance"
                .. " group if you have one. You can share Done or Interrupted without sharing Hold the Pull.",
            "Show from Group replaces Show Banners From Others. Done and Interrupted name the player whose break"
                .. " ended. A matching alert clears their break banner if it's still on screen. You can see Done"
                .. " even if you missed Hold the Pull. With both players on 1.3.0, late alerts from an earlier"
                .. " break won't clear a newer banner.",
            "Players on 1.2.2 can still see Hold the Pull. Update to 1.3.0 to see all four banners.",
            "Sound replaces Play Sound With Banner. Uncheck any alert you want to mute. Your choice covers"
                .. " your banners and your group's.",
            "Preview Banner replaces Test. Only you see the sample, even solo, paused or with banners off. It"
                .. " uses your Hold the Pull sound setting. During combat, Preview Banner and /htp test ask you to"
                .. " try again after the fight." },
        { "Out of Mana",
            "When a spell fails for lack of mana, a new banner shows who needs a drink, even during a fight."
                .. " Between fights, a failed spell won't trigger a new alert during a meal HoldThePull recognizes."
                .. " To use banners alone, turn off Announce When Out of Mana under Breaks. The new Out of"
                .. " Mana Chat Line defaults to 'Out of mana, need a drink.'",
            "Mana Check Spell replaces Key Heal. To change it, enable a mana alert in at least one location"
                .. " for chat, Show to Me or Send to Group."
                .. " Any Spell uses the game's 'Not enough mana' message. Warriors and Rogues can still see"
                .. " and hear their group's mana alerts.",
            "Pick a spell to limit alerts to times when you also lack mana for that spell. Highest Rank"
                .. " follows new ranks as you learn them. Pick a specific rank to keep checking it.",
            "Your Mana Check Spell keeps working if you reload your interface during a fight, whether you"
                .. " chose a specific rank or Highest Rank.",
            "Mana Check Spell is saved separately for each character. If your class uses mana and you see"
                .. " Previous Spell Unavailable, learn the missing spell or rank, choose another spell or"
                .. " select Any Spell to get alerts again.",
            "Reloading your interface or switching profiles won't repeat a mana alert. You can send another"
                .. " after you drink, start a new fight, reset your active profile or log in again. You won't"
                .. " send one while dead or a ghost." },
        { "Ordinary fights and boss fights",
            "In ordinary fights, group chat and shared banners go out right away. During dungeon and raid boss"
                .. " fights, WoW Forever can block them. You can still see your own banners, including Done"
                .. " and Interrupted, even if sharing was blocked before you started your break.",
            "When the block ends, Hold the Pull goes out only if you're still on break. The addon skips"
                .. " blocked Done and Interrupted messages and shared banners.",
            "A blocked Out of Mana alert goes to the same group only if you still lack mana for your chosen spell."
                .. " With Any Spell, the addon checks whether you still lack mana for the spell in your"
                .. " spellbook with a cost closest to 30% of your maximum mana, from 10% to 36%."
                .. " If it can't find a suitable spell, it skips the alert.",
            "Drinking, pausing, dying, reloading your interface, leaving the group or"
                .. " starting a new fight cancels a waiting mana alert.",
            "Changing Mana Check Spell cancels a waiting mana alert and its private notice. Switching"
                .. " profiles, Reset Active Profile, All Settings and Defaults on Breaks or Banners cancel all"
                .. " waiting alerts and their notices.",
            "If Forever blocks an alert and neither the chat line nor the shared banner goes out, HoldThePull"
                .. " checks whether the alert is still on. If it is, you get one private chat notice. The"
                .. " notice can appear even during the block.",
            "Blocked alert notices start with a gold 'HoldThePull:' followed by salmon text. For example,"
                .. " 'HoldThePull: Your Out of mana alert was blocked and didn't go out.'" },
        { "Tank & Healer Markers",
            "Turn on Enable Tank & Healer Markers to see a square for each assigned tank and a triangle for"
                .. " each assigned healer. Change either marker with Tank Marker or Healer Marker.",
            "In parties and raids, markers appear only on Blizzard's raid frames."
                .. " In a party, turn on Blizzard's Use Raid-Style Party Frames in Edit Mode."
                .. " They sit just below the role icons at every frame size and follow players who join,"
                .. " change roles or move in the list."
                .. " During a fight, you can see the markers but can't click them."
                .. " First-time marker setup waits until combat ends.",
            "Between fights, left-click a party marker to request a mark. If the game allows it, the new mark"
                .. " replaces the old one. The marker hides after the click unless Keep Party Markers After"
                .. " Left-Click is on. A left-clicked party marker comes back when the party changes outside"
                .. " combat. If the party changes during a fight, it waits until the fight ends to reappear.",
            "Between fights, right-click a party or raid marker. 'Hide this marker' keeps it hidden for that"
                .. " player even if someone joins, leaves or changes roles. 'Hide all markers' includes players"
                .. " who join later.",
            "Leaving the group completely or reloading brings markers back. On Extras, find Bring Back Hidden"
                .. " Markers on Frames. Between fights, click Show to bring back hidden party and raid markers"
                .. " wherever markers are on. In a party, /htp marks hides all enabled markers or brings them"
                .. " back if none are showing." },
        { "Thank Buffers",
            "On Extras, turn on Enable Thank Buffers to thank players for new buffs with /thank, solo or"
                .. " grouped. You can now choose where it works.",
            "You won't thank everyone around you when you log in, reload or leave a dungeon. The addon skips"
                .. " Battle Shout, most buffs under 30 seconds and most buffs you get by standing nearby.",
            "Thanks wait until you finish fighting, casting or channeling. If the addon can't identify the"
                .. " player or none of their new buffs are left, it skips the thank. Otherwise it tries once"
                .. " and waits five minutes before thanking that player again." },
        { "Shortcuts and reset",
            "The Enable HoldThePull checkbox is gone. Use /htp toggle or right-click either shortcut to pause"
                .. " or resume all four features for this character. While paused, no new automatic banners"
                .. " appear or go out. If you announced a break in chat, your group can still get a Done or"
                .. " Interrupted chat message.",
            "Left-click the minimap button or Addon Compartment shortcut for Settings. Between fights, hover"
                .. " over either shortcut to see what both clicks do. Both clicks, /htp and /htp toggle wait"
                .. " until combat ends. Two toggle requests during the same fight cancel each other. When you"
                .. " resume, you'll see 'HoldThePull: Back on.'",
            "Type /htp help to see your active profile and all commands, including /htp marks. You can also"
                .. " use /holdthepull. Read the notes any time with /htp whatsnew, even during a fight.",
            "The AddOns list now mentions mana alerts and both ways to share them. The guides on GitHub and"
                .. " CurseForge show all four alerts and explain boss fights.",
            "Between fights, choose Reset Active Profile on General and confirm to restore that profile's"
                .. " settings and chat lines for everyone using it. You keep your selected profile, Mana Check"
                .. " Spell, Pause state and account settings. Other profiles stay the same.",
            "Defaults on Breaks, Banners or Extras resets only that tab's profile settings. Defaults on"
                .. " General changes nothing. For HoldThePull, All Settings resets only the active profile."
                .. " If you've already sent a mana alert, All Settings won't let you send another right away."
                .. " On Warriors and Rogues, resets preserve the profile's Out of Mana chat line and its"
                .. " choices for chat, Show to Me and Send to Group." },
        { "Fixed",
            "Shared banners now reach other players in your group who have HoldThePull." },
        { "Feedback and bug reports",
            "Thanks for playing with Hold the Pull! I'd love to hear what works for your group and what could"
                .. " be better. If you run into a bug, tell me what happened and what you expected.",
            "GitHub Issues https://github.com/javiergusart/hold-the-pull/issues",
            "CurseForge https://www.curseforge.com/wow/addons/hold-the-pull" },
    }
end

local function rememberVersion()
    local db = HoldThePullDB
    if not installedVersion or db.seenVersions[installedVersion] == true then return end
    db.seenVersions[installedVersion] = true
end

local function outsideCombat()
    if combat or addon.access.inCombat() then return false end
    local readable, fighting = pcall(UnitAffectingCombat, "player")
    if readable and not addon.isSecret(fighting) and type(fighting) == "boolean" then return not fighting end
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
    local minWidth, minHeight = math.min(420, maxWidth), math.min(520, maxHeight)
    local width = clamp(saved.width, 620, minWidth, maxWidth)
    local height = clamp(saved.height, minHeight, minHeight, maxHeight)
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
    frame.TitleText:SetText("What's New in HoldThePull" .. (installedVersion and " " .. installedVersion or ""))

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
    for _, section in ipairs(releaseNotes()) do
        if section[1] then addRow(section[1], "GameFontNormalLarge", 0, 17) end
        for index = 2, #section do
            local label = addRow(section[index], noteFont, noteInset, 7)
            local marker = content:CreateFontString(nil, "OVERLAY", noteFont)
            marker:SetJustifyH("LEFT")
            marker:SetPoint("TOPLEFT", label, "TOPLEFT", -noteInset, 0)
            marker:SetText("- ")
        end
    end

    local function layoutRows(textWidth)
        local textHeight = 0
        for _, row in ipairs(rows) do
            local label = row.label
            textHeight = textHeight + row.gap
            if row.top ~= textHeight then
                row.top = textHeight
                label:ClearAllPoints()
                label:SetPoint("TOPLEFT", content, "TOPLEFT", row.inset, -textHeight)
            end
            label:SetWidth(math.max(1, textWidth - row.inset))
            textHeight = textHeight + label:GetStringHeight()
        end
        return textHeight + 4
    end

    local lastWidth, textHeight
    local function reflow(_, width, height)
        local textWidth = math.max(1, width - scrollLeft - scrollRight)
        if lastWidth ~= textWidth then
            lastWidth, textHeight = textWidth, layoutRows(textWidth)
            content:SetSize(textWidth, textHeight)
        end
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
    SettingsPanel:HookScript("OnShow", hideAutomatic)
    GameMenuFrame:HookScript("OnShow", hideAutomatic)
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

local function update(combatRecheck)
    if not inWorld or loading or (combat and not manualRequested) then return end
    if openMode and not window:IsVisible() then interrupt() end
    local db = HoldThePullDB
    local unseen = installedVersion and db.seenVersions[installedVersion] ~= true
    local automatic = unseen and db.showWhatsNew and not closedByGame
    if not manualRequested and not (openMode and unseen) and not automatic then return end

    local now, delay = GetTime(), retryDelay
    local safeToRead = outsideCombat()
    local menuVisible = SettingsPanel:IsVisible() or GameMenuFrame:IsVisible()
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

    if pendingRetry then return end
    -- Combat can still read true on PLAYER_REGEN_ENABLED. Recheck once without polling through a fight.
    local confirmedCombat = safeToRead == false and not manualRequested
    if confirmedCombat and combatRecheck then return end
    local function retry()
        if pendingRetry ~= retry then return end
        pendingRetry = nil
        update(confirmedCombat)
    end
    pendingRetry = retry
    C_Timer.After(confirmedCombat and combatDelay or delay, retry)
end

local function load(freshInstall)
    local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version")
    if type(version) ~= "string" or not version:find("%S") then return end
    installedVersion = version
    if freshInstall or not HoldThePullDB.showWhatsNew then rememberVersion() end
    update()
end

local function show()
    if openMode and window:IsVisible() then
        openMode = "manual"
        return
    end
    manualRequested = true
    update()
end

local function skipAutomatic()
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
        combat, pendingRetry = nil, nil
    elseif event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
        if window and window:IsShown() then placeWindow(window, HoldThePullDB.whatsNewWindow) end
        return
    else
        return
    end
    update()
end

addon.whatsNew = { load = load, show = show, skipAutomatic = skipAutomatic, onEvent = onEvent }
