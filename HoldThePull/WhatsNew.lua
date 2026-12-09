local addonName, addon = ...
local installedVersion, window, openMode, manualRequested
local inWorld, loading, combat, eligibleAt, readingSince, retryQueued
local frameName = "HoldThePullWhatsNewFrame"
local startDelay, readDelay, retryDelay = 5, 5, 1

local changes = table.concat({
    "Fixed an early Done when you sat down at full health or drank with hidden mana.",
    "Each distinct Hold banner can play a sound. After you reload your UI, you can still see the matching silent Done "
        .. "if the addon recognizes the original group and sender.",
    "Turn off Show What's New in General to skip automatic notes. Read them anytime with /htp whatsnew.",
    "Extras",
    "Fixed a case where Thank Buffers mistook a groupmate's buff for your own. "
        .. "It now uses the caster's full name for /thank.",
    "Turn on Show Fortitude Icon to see who has Fortitude on raid-style party frames.",
}, "\n\n")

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
    elseif UIParent:IsVisible() and outsideCombat() then
        -- Native Escape and both close buttons hide the window directly.
        rememberVersion()
    end
end

local function createWindow()
    local frame = CreateFrame("Frame", frameName, UIParent, "BasicFrameTemplateWithInset")
    frame:Hide()
    frame:SetSize(440, 280)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame.TitleText:SetText("What's New in Hold the Pull " .. installedVersion)

    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 20, -38)
    scroll:SetPoint("BOTTOMRIGHT", -42, 48)
    scroll.scrollBarHideable = true

    local content = CreateFrame("Frame", nil, scroll)
    local notes = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    notes:SetPoint("TOPLEFT")
    notes:SetWidth(scroll:GetWidth())
    notes:SetJustifyH("LEFT")
    notes:SetText(changes)
    content:SetSize(notes:GetWidth(), notes:GetStringHeight())
    scroll:SetScrollChild(content)

    local close = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    close:SetSize(100, 22)
    close:SetPoint("BOTTOM", 0, 14)
    close:SetText(CLOSE)
    close:SetScript("OnClick", function() frame:Hide() end)

    frame:SetScript("OnHide", onHide)
    table.insert(UISpecialFrames, frameName)
    return frame
end

local function open(mode)
    if not window then window = createWindow() end
    openMode = mode
    manualRequested = nil
    window:Show()
end

local function update()
    if not installedVersion or not inWorld or loading then return end
    if openMode and not window:IsVisible() then interrupt() end
    local db = HoldThePullDB
    local unseen = not db.seenVersions[installedVersion]
    local automatic = unseen and db.showWhatsNew
    if not manualRequested and not (openMode and unseen) and not automatic then return end

    local now, delay = GetTime(), retryDelay
    local safeToRead = outsideCombat()
    if not openMode and UIParent:IsVisible() then
        if manualRequested then
            open("manual")
        elseif now < eligibleAt then
            delay = eligibleAt - now
        elseif safeToRead and outsideInstance() then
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
        inWorld, eligibleAt = true, GetTime() + startDelay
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
    else
        return
    end
    update()
end

addon.whatsNew = { load = load, show = show, skipAutomatic = skipAutomatic, onEvent = onEvent }
