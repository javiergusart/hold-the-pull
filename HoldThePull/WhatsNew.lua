local addonName, addon = ...
local installedVersion, pending, window

local changes = table.concat({
    "Fixed an immediate Done at full health or with hidden mana. "
        .. "Moving, finishing your refill, or losing the last food or drink buff still ends the alert.",
    "A fresh drink can get its own time estimate. Separate breaks can each play a Hold sound. "
        .. "A recent repeat stays quiet after a UI reload in the same group.",
    "Banners now recognize characters with surnames. Banners and /htp test follow your surname display setting.",
    "The Group Chat Line box is wider so you can see more of your custom message.",
    "Extras is now at the bottom of Settings. Your Thank Buffers setting carries over.",
    "Thank Buffers now tries to thank players who buff you, using their full character names, even when you're solo.",
    "Turn on the Fortitude icon in Extras to see who has the buff on raid-style party frames. It's off by default.",
}, "\n\n")

local function rememberVersion()
    local db = HoldThePullDB
    if db.seenVersions[installedVersion] then return end
    db.seenVersions[installedVersion] = true
    db.lastSeenVersion = installedVersion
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
    if freshInstall or not db.showWhatsNew then
        rememberVersion()
    elseif not db.seenVersions[version] then
        pending = "automatic"
    end
end

local function skipAutomatic()
    if not installedVersion then return end
    rememberVersion()
    if pending == "automatic" then
        pending = nil
        if window then window:Hide() end
    end
end

local function createWindow()
    local frame = CreateFrame("Frame", nil, UIParent, "BasicFrameTemplateWithInset")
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

    frame:SetScript("OnShow", function(self)
        if not pending then return end
        if addon.access.inCombat() then
            self:Hide()
            return
        end
        rememberVersion()
        pending = nil
    end)
    return frame
end

local function show(manual)
    if not installedVersion or (window and window:IsVisible()) then return end
    if manual then pending = "manual" end
    if not pending or addon.access.inCombat() then return end
    if not window then window = createWindow() end
    window:Show()
end

addon.whatsNew = { load = load, show = show, skipAutomatic = skipAutomatic }
