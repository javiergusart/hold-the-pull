local client = dofile("tests/client.lua")
local generator = dofile("tests/generator.lua")
local test, report = client.suite(arg and arg[1])
local assert = client.assert
local function noop() end

local function installWindowAPI(w, version)
    local api = w.api
    api.CLOSE = "Close"
    api.UISpecialFrames = {}
    api.GameMenuEscPriority = { AddOn = 8 }
    local escapeHandlers = {}
    api.RegisterGameMenuEscHandler = function(priority, handler)
        assert(priority == api.GameMenuEscPriority.AddOn)
        table.insert(escapeHandlers, handler)
    end
    api.C_AddOns = { GetAddOnMetadata = function(name, key)
        if name == "HoldThePull" and key == "Version" then return version end
    end }

    local frames, windows, text = {}, {}, {}
    w.frames, w.windows, w.text = frames, windows, text
    local scripts = {
        SetFrameStrata = noop, SetFrameLevel = noop, EnableMouse = noop,
        SetJustifyV = noop, SetTextColor = noop, UpdateScrollChildRect = noop,
    }
    function scripts:SetJustifyH(justify) self.justifyH = justify end
    function scripts:SetWordWrap(wrap) self.wordWrap = wrap end
    function scripts:SetScript(event, handler) self[event] = handler end
    function scripts:GetScript(event) return self[event] end
    function scripts:HookScript(event, handler)
        local previous = self:GetScript(event)
        self:SetScript(event, function(...)
            if previous then previous(...) end
            handler(...)
        end)
    end
    function scripts:IsShown() return self.shown end
    function scripts:IsVisible() return self:IsShown() and (not self.parent or self.parent:IsVisible()) end
    function scripts:SetShown(shown)
        local wasVisible = self:IsVisible()
        self.shown = shown
        if wasVisible == self:IsVisible() then return end
        local function notify(frame, event)
            local handler = frame:GetScript(event)
            if handler then handler(frame) end
            for _, child in ipairs(frame.children) do
                if child:IsShown() then notify(child, event) end
            end
        end
        notify(self, shown and "OnShow" or "OnHide")
    end
    function scripts:Show() self:SetShown(true) end
    function scripts:Hide() self:SetShown(false) end
    function scripts:GetName() return self.name end
    function scripts:SetText(value)
        self.text = value
        if self.kind == "Button" and value == api.CLOSE then w.close = self end
    end
    function scripts:GetText() return self.text end
    function scripts:SetPoint(point, relative, relativePoint, x, y)
        if type(relative) == "number" then x, y, relative, relativePoint = relative, relativePoint, nil, nil end
        self.points[point] = { point, relative or self.parent, relativePoint or point, x or 0, y or 0 }
    end
    function scripts:GetPoint()
        local _, point = next(self.points)
        if point then return unpack(point, 1, 5) end
    end
    function scripts:ClearAllPoints() self.points = {} end
    function scripts:SetSize(width, height)
        if self.width == width and self.height == height then return end
        self.width, self.height = width, height
        if self.OnSizeChanged then self:OnSizeChanged(width, height) end
    end
    function scripts:SetWidth(width) self:SetSize(width, self.height) end
    function scripts:SetHeight(height) self:SetSize(self.width, height) end
    function scripts:GetWidth()
        local topLeft, bottomRight = self.points.TOPLEFT, self.points.BOTTOMRIGHT
        if topLeft and bottomRight then return self.parent:GetWidth() + bottomRight[4] - topLeft[4] end
        return self.width
    end
    function scripts:GetHeight()
        local topLeft, bottomRight = self.points.TOPLEFT, self.points.BOTTOMRIGHT
        if topLeft and bottomRight then return self.parent:GetHeight() + topLeft[5] - bottomRight[5] end
        return self.height
    end
    function scripts:GetSize() return self:GetWidth(), self:GetHeight() end
    function scripts:GetCenter()
        if self == api.UIParent then return self.width / 2, self.height / 2 end
        local _, relative, _, x, y = self:GetPoint()
        local cx, cy = relative:GetCenter()
        return cx + x, cy + y
    end
    function scripts:SetUserPlaced(enabled) self.userPlaced = enabled end
    function scripts:SetClampedToScreen(enabled) self.clamped = enabled end
    function scripts:SetMovable(enabled) self.movable = enabled end
    function scripts:IsMovable() return self.movable end
    function scripts:SetResizable(enabled) self.resizable = enabled end
    function scripts:IsResizable() return self.resizable end
    function scripts:SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)
        self.resizeBounds = { minWidth, minHeight, maxWidth, maxHeight }
    end
    function scripts:RegisterForDrag(...) self.dragButtons = { ... } end
    function scripts:StartMoving() if self.movable then self.moving = true end end
    function scripts:StartSizing(point) if self.resizable then self.sizing = point end end
    function scripts:StopMovingOrSizing() self.moving, self.sizing = nil, nil end
    function scripts:SetScrollChild(child) self.scrollChild = child end
    function scripts:GetVerticalScrollRange() return math.max(0, self.scrollChild:GetHeight() - self:GetHeight()) end
    function scripts:SetVerticalScroll(offset) self.verticalScroll = offset end
    function scripts:GetVerticalScroll() return self.verticalScroll end
    function scripts:GetStringHeight()
        local lines = 0
        local plain = (self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        for line in (plain .. "\n"):gmatch("(.-)\n") do
            lines = lines + (self.wordWrap and math.max(1, math.ceil(#line * 6 / math.max(self.width, 1))) or 1)
        end
        return 14 * lines
    end
    local function widget(kind, name, parent)
        local frame = setmetatable({ kind = kind, name = name, parent = parent,
            shown = true, width = 0, height = 0, children = {}, points = {} }, { __index = scripts })
        if name then api[name] = frame end
        if parent then parent.children[#parent.children + 1] = frame end
        frames[#frames + 1] = frame
        return frame
    end
    function scripts:CreateFontString(name, _, font)
        local label = widget("FontString", name, self)
        label.font = font
        text[#text + 1] = label
        return label
    end
    api.UIParent = widget("Frame", "UIParent")
    api.UIParent:SetSize(1440, 900)
    api.SettingsPanel = widget("Frame", "SettingsPanel", api.UIParent)
    api.GameMenuFrame = widget("Frame", "GameMenuFrame", api.UIParent)
    api.SettingsPanel:Hide()
    api.GameMenuFrame:Hide()
    local register = api.EventRegistry.RegisterCallback
    function api.EventRegistry:RegisterCallback(event, fn, owner)
        if event == "SettingsPanel.OnHide" then
            api.SettingsPanel:HookScript("OnHide", fn)
        else
            register(self, event, fn, owner)
        end
    end
    local openSettings = api.Settings.OpenToCategory
    api.Settings.OpenToCategory = function(...)
        openSettings(...)
        api.SettingsPanel:Show()
    end
    local createAddonFrame = api.CreateFrame
    function api.CreateFrame(kind, name, parent, template)
        if not parent then return createAddonFrame(kind, name, parent, template) end
        local frame = widget(kind, name, parent)
        if template == "BasicFrameTemplateWithInset" then
            frame.TitleText = frame:CreateFontString()
            frame.CloseButton = widget("Button", nil, frame)
            frame.CloseButton:SetScript("OnClick", function() frame:Hide() end)
            windows[#windows + 1] = frame
        elseif template == "PanelResizeButtonTemplate" then
            w.grip = frame
        elseif template == "UIPanelScrollFrameTemplate" then
            frame.ScrollBar = widget("Slider", nil, frame)
        end
        return frame
    end
    function w.closeSpecialWindows()
        local closed
        for _, name in pairs(api.UISpecialFrames) do
            local frame = api[name]
            if frame and frame:IsShown() then
                frame:Hide()
                closed = true
            end
        end
        return closed
    end
    function w.escape()
        for _, handler in ipairs(escapeHandlers) do
            if handler() then return true end
        end
        return w:closeSpecialWindows()
    end
    function w:closeSettings()
        assert(api.SettingsPanel:IsVisible())
        api.SettingsPanel:Hide()
        if not self:escape() then api.GameMenuFrame:Show() end
    end
end

local function session(db, version, create)
    local w = (create or client.new)(db, function(world) installWindowAPI(world, version) end,
        function(world, loaded) world.load = loaded end)
    w.db = db
    function w:login(reload)
        self:event("PLAYER_LOGIN")
        if reload then self:event("GROUP_ROSTER_UPDATE") end
        self:event("PLAYER_ENTERING_WORLD", not reload, reload == true)
    end
    function w:visible()
        for _, frame in ipairs(self.windows) do
            if frame:IsVisible() then return true end
        end
        return false
    end
    function w:manual() self.api.SlashCmdList.HTP("whatsnew") end
    return w
end

local function loginCounts(db, ...)
    local counts = {}
    for _, version in ipairs({ ... }) do
        local w = session(db, version)
        w.load()
        w:login()
        w:advance(5)
        counts[#counts + 1] = w:visible() and 1 or 0
        w:advance(5)
        w:event("PLAYER_LOGOUT")
        db = client.copySave(w.api.HoldThePullDB)
    end
    return counts, db
end

local function expectLogins(db, versions, counts)
    local actual, save = loginCounts(db, unpack(versions))
    client.expect(actual, unpack(counts))
    return save
end

local function assertUnseen(w, version, previous)
    assert(w.db.lastSeenVersion == previous and not w.db.seenVersions[version])
end

local function assertSeen(w, version)
    assert(w.db.lastSeenVersion == version and w.db.seenVersions[version] == true)
end

local function upgrade(save)
    local w = session(save or { lastSeenVersion = "1.0.0" }, "1.1.0")
    w.load()
    return w
end

test("a missing save records the installed version without opening a window", function()
    local w = session(nil, "1.1.0")
    assert(w.api.HoldThePullDB == nil)
    w.load()
    local db = w.api.HoldThePullDB
    assert(db.lastSeenVersion == "1.1.0" and db.seenVersions["1.1.0"])
    w:login()
    w:advance(15)
    assert(#w.windows == 0)
    w:manual()
    assert(#w.windows == 1 and w:visible())
    expectLogins(db, { "1.1.0", "1.1.1", "1.1.0" }, { 0, 1, 0 })
end)

test("a 1.2.2 account starts with clean defaults and sees the 1.3.0 notes", function()
    local w = session({ enabled = false, minimap = { hide = true }, showWhatsNew = false,
        lastSeenVersion = "1.2.2", seenVersions = { ["1.2.2"] = true } }, "1.3.0", client.fromSave)
    w.load()
    local db = w.api.HoldThePullDB
    assert(w.api.HoldThePullCharDB.enabled and not db.minimap.hide and db.showWhatsNew)
    assert(not db.seenVersions["1.2.2"])
    assertUnseen(w, "1.3.0", nil)
    assert(w.api.SlashCmdList.HTP)
    w:login()
    w:advance(5)
    assert(w:visible() and #w.windows == 1)
    assertUnseen(w, "1.3.0", nil)
end)

test("a flat 130 account keeps its reading history across profiles and characters", function()
    local w = session({ settingsVersion = 130, lastSeenVersion = "1.3.0",
        seenVersions = { ["1.2.2"] = true, ["1.3.0"] = true } }, "1.3.0", client.fromSave)
    w.load()
    w:login()
    w:advance(5)
    assert(#w.windows == 0)
    assert(w.addon.profiles.create(1, "Raid"))
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:advance(5)
    assert(#w.windows == 0)
    assertSeen(w, "1.3.0")
    w:event("PLAYER_LOGOUT")
    expectLogins(client.copySave(w.api.HoldThePullDB), { "1.3.0", "1.2.2", "1.3.1" }, { 0, 0, 1 })
end)

local function visibleNotes(w)
    local notes = {}
    for _, label in ipairs(w.text) do
        local text = label:GetText()
        if text and text ~= "- " and label:IsVisible() then notes[#notes + 1] = text end
    end
    return notes
end

test("View Changelog opens the notes beside an unchecked Show What's New setting", function()
    local w = upgrade({ showWhatsNew = false })
    w:login()
    w.api.SlashCmdList.HTP("")
    local row = dofile("tests/settings-api.lua").findRow(w.option.pages[1], "Show What's New")
    assert(row.buttonText == "View Changelog" and not w:visible())
    row.buttonClick()
    assert(w:visible() and w.api.SettingsPanel:IsVisible() and not w.db.showWhatsNew)
end)

test("the upgrade notes match the published version, headings and items in order", function()
    local version
    for line in io.lines("HoldThePull/HoldThePull_Camelot.toc") do
        version = line:match("^## Version: (%d+%.%d+%.%d+)$") or version
    end
    assert(version, "missing version in the addon manifest")
    local w = session({ lastSeenVersion = "1.1.0" }, version)
    w.load()
    w:login()
    w:advance(5)

    local expected = { "What's New in HoldThePull " .. version }
    local inRelease = false
    for line in io.lines("CHANGELOG.md") do
        if line:match("^## ") then
            if inRelease then break end
            inRelease = line:match("^## v(%S+)") == version
        elseif inRelease and line ~= "" then
            expected[#expected + 1] = assert(line:match("^### (.+)$") or line:match("^- (.+)$"), line)
        end
    end
    assert(#expected > 1, "missing " .. version .. " notes in CHANGELOG.md")
    client.expect(visibleNotes(w), unpack(expected))
    for _, path in ipairs({ "README.md", "docs/curseforge-description.md" }) do
        local guide = assert(io.open(path))
        local text = guide:read("*a")
        guide:close()
        assert(text:find(version, 1, true), path .. " is missing version " .. version)
    end
end)

test("Close counts as read before five seconds and keeps the notes closed through reload", function()
    local w = upgrade()
    w:login()
    w:advance(5)
    assert(w:visible())
    assertUnseen(w, "1.1.0", "1.0.0")
    local close = w.close or w.windows[1].CloseButton
    close:GetScript("OnClick")(close, "LeftButton")
    assertSeen(w, "1.1.0")
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:advance(10)
    assert(#w.windows == 1 and not w:visible())
    w:event("PLAYER_LOGOUT")
    local reload = upgrade(client.copySave(w.db))
    reload:login(true)
    reload:advance(10)
    assert(#reload.windows == 0)
end)

test("Escape closes the notes and preserves their actual reading time", function()
    local w = upgrade()
    w:login()
    w:advance(5)
    local frame = assert(w.api.HoldThePullWhatsNewFrame)
    assert(frame:IsVisible() and w:escape() and not frame:IsShown())
    assertUnseen(w, "1.1.0", "1.0.0")
    w:advance(6)
    assert(not w:visible())
    w:manual()
    w:advance(5)
    assert(frame:IsVisible() and w:escape() and not frame:IsShown())
    assertSeen(w, "1.1.0")
    local count = 0
    for _, name in pairs(w.api.UISpecialFrames) do
        if name == frame:GetName() then count = count + 1 end
    end
    assert(count == 1)
    expectLogins(w.db, { "1.1.0" }, { 0 })
end)

for _, order in ipairs({ "settings first", "automatic notes first", "manual notes over settings" }) do
    test("closing Settings returns to the game menu without acknowledging unread notes: " .. order, function()
        local w = upgrade()
        w:login()
        if order == "automatic notes first" then
            w:advance(5)
            assert(w:visible())
        end
        w.api.SlashCmdList.HTP("")
        w:advance(order == "settings first" and 5 or 0.25)
        if order == "manual notes over settings" then
            w:manual()
            assert(w:visible())
        elseif order == "settings first" then
            assert(not w:visible())
        end
        w:closeSettings()
        assert(w.api.GameMenuFrame:IsVisible() and not w:visible())
        w:advance(7)
        assertUnseen(w, "1.1.0", "1.0.0")
        assert(not w:visible())
        w.api.GameMenuFrame:Hide()
        w:advance(1)
        assert(w:visible())
        w:advance(5)
        assertSeen(w, "1.1.0")
    end)
end

test("Settings and the game menu dismiss automatic notes even after they count as read", function()
    for _, openMenu in ipairs({
        function(w) w.api.SlashCmdList.HTP("") end,
        function(w) w.api.GameMenuFrame:Show() end,
    }) do
        for _, manual in ipairs({ true, false }) do
            local w = upgrade()
            w:login()
            w:advance(10.25)
            assert(w:visible())
            assertSeen(w, "1.1.0")
            if manual then w:manual() end
            openMenu(w)
            assert(w:visible() == manual)
        end
    end
end)

test("the title bar Close button acknowledges notes the player chose to dismiss", function()
    local w = upgrade()
    w:login()
    w:advance(5.25)
    local x = w.api.HoldThePullWhatsNewFrame.CloseButton
    x:GetScript("OnClick")(x, "LeftButton")
    assert(not w:visible())
    assertSeen(w, "1.1.0")
end)

test("the game closing special windows at death leaves interrupted notes unread", function()
    local w = upgrade()
    w:login()
    w:advance(5.25)
    assert(w:visible())
    w:event("PLAYER_DEAD")
    assert(w:closeSpecialWindows())
    w:advance(10)
    assert(not w:visible())
    assertUnseen(w, "1.1.0", "1.0.0")
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:advance(5)
    assert(w:visible())
    assertUnseen(w, "1.1.0", "1.0.0")
    w:advance(5)
    assertSeen(w, "1.1.0")
end)

test("automatic notes wait five seconds from the later world entry and five visible seconds to record", function()
    local w = upgrade()
    w:event("PLAYER_LOGIN")
    w:advance(2)
    w:event("PLAYER_ENTERING_WORLD", true, false)
    w:advance(4.875)
    assert(not w:visible())
    w:advance(0.125)
    assert(w:visible())
    w:advance(4.875)
    assertUnseen(w, "1.1.0", "1.0.0")
    w:advance(0.125)
    assertSeen(w, "1.1.0")
    assert(w:visible())
end)

test("combat defers automatic notes through the login delay", function()
    local w = upgrade()
    client.setCombat(w, true)
    w:login()
    w:advance(8)
    assert(#w.windows == 0)
    assertUnseen(w, "1.1.0", "1.0.0")
    client.setCombat(w, false)
    w:advance(1)
    assert(w:visible())
    assertUnseen(w, "1.1.0", "1.0.0")
    w:advance(5)
    assertSeen(w, "1.1.0")
end)

test("reloading in combat rechecks once and then waits for combat to end", function()
    local w = upgrade()
    w.combat = true
    w:login(true)
    local inCombatLockdown, checks = w.api.InCombatLockdown, 0
    function w.api.InCombatLockdown()
        checks = checks + 1
        return inCombatLockdown()
    end
    w:advance(60)
    assert(checks == 1, "expected one combat recheck after reload, got " .. checks)
    assert(#w.windows == 0)
    w:manual()
    assert(w:visible() and w:escape())
    assertUnseen(w, "1.1.0", "1.0.0")
    client.setCombat(w, false)
    assert(w:visible())
end)

test("automatic notes recover when the combat flag clears after PLAYER_REGEN_ENABLED", function()
    for _, duration in ipairs({ 2.875, 60 }) do
        local w = upgrade()
        w.combat = true
        w:login(true)
        w:advance(duration)
        local fighting = true
        function w.api.UnitAffectingCombat() return fighting end
        client.setCombat(w, false)
        w:advance(1)
        assert(not w:visible())
        fighting = false
        w:advance(3)
        assert(w:visible() and #w.windows == 1, "notes stayed closed after " .. duration .. "s of combat")
    end
end)

test("combat hides unread notes and invalidates the previous reading timer", function()
    local w = upgrade()
    w:login()
    w:advance(5)
    assert(w:visible())
    w:advance(3)
    client.setCombat(w, true)
    assert(not w:visible())
    w:advance(1)
    client.setCombat(w, false)
    w:advance(1)
    assert(w:visible() and #w.windows == 1)
    assertUnseen(w, "1.1.0", "1.0.0")
    w:advance(5)
    assertSeen(w, "1.1.0")
end)

test("combat hides read notes and later safe time does not reopen them", function()
    local w = upgrade()
    w:login()
    w:advance(10)
    assertSeen(w, "1.1.0")
    assert(w:visible())
    client.setCombat(w, true)
    assert(not w:visible())
    client.setCombat(w, false)
    w:advance(6)
    assert(not w:visible() and #w.windows == 1)
end)

test("querying combat at the display deadline catches a fight before the combat event", function()
    local w = upgrade()
    w:login()
    w:advance(4.875)
    w.combat = true
    w:advance(0.125)
    assert(not w:visible())
    assertUnseen(w, "1.1.0", "1.0.0")
    client.setCombat(w, false)
    w:advance(1)
    assert(w:visible())
end)

for _, zone in ipairs({ "party", "raid", "pvp", "arena", "scenario" }) do
    test("automatic notes wait outside " .. zone .. " and restart the entry delay", function()
        local w = upgrade()
        w.zone = zone
        w:login()
        w:advance(12)
        assert(not w:visible())
        assertUnseen(w, "1.1.0", "1.0.0")
        w:event("PLAYER_LEAVING_WORLD")
        w.zone = "none"
        w:event("PLAYER_ENTERING_WORLD", false, false)
        w:advance(4.875)
        assert(not w:visible())
        w:advance(0.125)
        assert(w:visible())
    end)
end

test("unclear instance status blocks automatic notes until the zone is known", function()
    local w = upgrade()
    local readInstance = w.api.IsInInstance
    function w.api.IsInInstance() return false, nil end
    w:login()
    w:advance(8)
    assert(not w:visible())
    assertUnseen(w, "1.1.0", "1.0.0")
    w.api.IsInInstance = readInstance
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:advance(5)
    assert(w:visible())
end)

test("login during a loading screen waits until the screen ends", function()
    local w = upgrade()
    w:event("LOADING_SCREEN_ENABLED")
    w:login()
    w:advance(9)
    assert(not w:visible())
    assertUnseen(w, "1.1.0", "1.0.0")
    w:event("LOADING_SCREEN_DISABLED")
    w:advance(1)
    assert(w:visible())
end)

test("loading interrupts reading and entering the next world cancels stale timers", function()
    local w = upgrade()
    w:login()
    w:advance(7)
    assert(w:visible())
    w:event("LOADING_SCREEN_ENABLED")
    assert(not w:visible())
    w:event("PLAYER_LEAVING_WORLD")
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:event("LOADING_SCREEN_DISABLED")
    w:advance(3)
    assert(not w:visible())
    assertUnseen(w, "1.1.0", "1.0.0")
    w:advance(2)
    assert(w:visible())
    w:advance(4.875)
    assertUnseen(w, "1.1.0", "1.0.0")
    w:advance(0.125)
    assertSeen(w, "1.1.0")
end)

test("hidden UI prevents display and breaks the continuous reading interval", function()
    local w = session({ lastSeenVersion = "1.1.0" }, "1.1.1")
    w.api.UIParent:Hide()
    w.load()
    w:login()
    w:advance(8)
    assert(not w:visible())
    assertUnseen(w, "1.1.1", "1.1.0")
    w.api.UIParent:Show()
    w:advance(1)
    assert(w:visible())
    w.api.UIParent:Hide()
    w:advance(4)
    assert(not w:visible())
    assertUnseen(w, "1.1.1", "1.1.0")
    w.api.UIParent:Show()
    w:advance(1)
    assert(w:visible())
    assertUnseen(w, "1.1.1", "1.1.0")
    w:advance(5)
    assertSeen(w, "1.1.1")
end)

test("missing version metadata leaves the previous version alone", function()
    local w = session({ lastSeenVersion = "1.0.0" }, nil)
    w.load()
    w:login()
    w:advance(10)
    w:manual()
    assert(#w.windows == 0 and w.db.lastSeenVersion == "1.0.0")
end)

test("a missing metadata API leaves the popup closed", function()
    local w = session({}, "1.1.0")
    w.api.C_AddOns = nil
    w.load()
    w:login()
    w:advance(10)
    w:manual()
    assert(#w.windows == 0 and w.db.lastSeenVersion == nil)
end)

test("repeat logins and downgrades skip versions already displayed", function()
    local save = expectLogins({}, { "1.1.0", "1.1.0", "1.1.1", "1.1.0" }, { 0, 0, 1, 0 })
    assert(save.lastSeenVersion == "1.1.1" and save.seenVersions["1.1.0"] and save.seenVersions["1.1.1"])
end)

test("an account with only lastSeenVersion remembers it through downgrade and reupgrade", function()
    local save = expectLogins({ lastSeenVersion = "1.1.0" }, { "1.1.1", "1.1.0", "1.1.1" }, { 1, 0, 0 })
    assert(save.lastSeenVersion == "1.1.1" and save.seenVersions["1.1.0"] and save.seenVersions["1.1.1"])
end)

test("leaving the UI hidden keeps the version eligible for the next login", function()
    local db = { lastSeenVersion = "1.1.0" }
    local w = session(db, "1.1.1")
    w.api.UIParent:Hide()
    w.load()
    w:login()
    w:advance(20)
    assert(not w:visible())
    assertUnseen(w, "1.1.1", "1.1.0")
    expectLogins(db, { "1.1.0", "1.1.1", "1.1.1" }, { 0, 1, 0 })
end)

test("turning automatic notes back on applies to the next unseen version", function()
    local db = { showWhatsNew = false, lastSeenVersion = "1.0.0" }
    local w = upgrade(db)
    w:login()
    w:advance(10)
    assert(#w.windows == 0 and db.showWhatsNew == false)
    assertSeen(w, "1.1.0")
    w:set("showWhatsNew", true)
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:advance(10)
    assert(#w.windows == 0)
    expectLogins(db, { "1.1.0", "1.0.0", "1.1.1", "1.1.0" }, { 0, 0, 1, 0 })
end)

test("manual notes reopen the same window with automatic notes off and in an instance", function()
    local w = upgrade({ showWhatsNew = false })
    w.zone = "party"
    w:login()
    assert(#w.windows == 0)
    w.api.SlashCmdList.HTP("  WhatsNew ")
    assert(#w.windows == 1 and w:visible())
    w:manual()
    local close = w.close or w.windows[1].CloseButton
    close:GetScript("OnClick")(close, "LeftButton")
    w:advance(10)
    assert(not w:visible())
    w:manual()
    assert(#w.windows == 1 and w:visible() and w.db.showWhatsNew == false)
end)

test("turning off automatic notes cancels a combat-deferred upgrade", function()
    local w = upgrade()
    client.setCombat(w, true)
    w:login()
    w:advance(6)
    assert(not w:visible())
    assertUnseen(w, "1.1.0", "1.0.0")
    w:set("showWhatsNew", false)
    w:set("showWhatsNew", true)
    client.setCombat(w, false)
    w:advance(6)
    assert(not w:visible())
    assertSeen(w, "1.1.0")
    expectLogins(w.db, { "1.1.0" }, { 0 })
end)

test("turning off automatic notes cancels an upgrade while the UI is hidden", function()
    local w = upgrade()
    w.api.UIParent:Hide()
    w:login()
    w:advance(6)
    assertUnseen(w, "1.1.0", "1.0.0")
    w:set("showWhatsNew", false)
    w:set("showWhatsNew", true)
    w.api.UIParent:Show()
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:advance(6)
    assert(not w:visible())
    assertSeen(w, "1.1.0")
    expectLogins(w.db, { "1.1.0" }, { 0 })
end)

test("manual notes open in combat and only start counting after combat ends", function()
    local w = upgrade()
    w.zone = "party"
    client.setCombat(w, true)
    w:login()
    w:manual()
    assert(w:visible())
    w:advance(8)
    assert(w:visible())
    assertUnseen(w, "1.1.0", "1.0.0")
    client.setCombat(w, false)
    w:advance(4.875)
    assertUnseen(w, "1.1.0", "1.0.0")
    w:advance(0.125)
    assertSeen(w, "1.1.0")
    client.setCombat(w, true)
    assert(not w:visible())
end)

test("a manual request during load and combat survives an automatic opt-out", function()
    local w = upgrade()
    client.setCombat(w, true)
    w:login()
    w:event("LOADING_SCREEN_ENABLED")
    w:manual()
    w:set("showWhatsNew", false)
    w:manual()
    w:advance(7)
    assert(not w:visible())
    w:event("LOADING_SCREEN_DISABLED")
    w:advance(1)
    assert(w:visible() and #w.windows == 1)
    assertSeen(w, "1.1.0")
    assert(w:escape())
    client.setCombat(w, false)
    w:advance(10)
    assert(not w:visible())
end)

test("Escape while fighting leaves the manual notes eligible for a later automatic display", function()
    local w = upgrade()
    client.setCombat(w, true)
    w:login()
    w:manual()
    assert(w:visible() and w:escape())
    assertUnseen(w, "1.1.0", "1.0.0")
    client.setCombat(w, false)
    w:advance(5)
    assert(w:visible() and #w.windows == 1)
    assertUnseen(w, "1.1.0", "1.0.0")
end)

test("a manual request behind the hidden UI opens without waiting for automatic eligibility", function()
    local w = upgrade()
    w.zone = "party"
    w.api.UIParent:Hide()
    w:login()
    w:manual()
    w:advance(1)
    assert(not w:visible())
    assertUnseen(w, "1.1.0", "1.0.0")
    w.api.UIParent:Show()
    w:advance(1)
    assert(w:visible())
    assertUnseen(w, "1.1.0", "1.0.0")
end)

test("revealing the UI in combat still waits for automatic notes", function()
    local w = upgrade()
    w.api.UIParent:Hide()
    w:login()
    w:advance(6)
    client.setCombat(w, true)
    w.api.UIParent:Show()
    w:advance(6)
    assert(not w:visible())
    assertUnseen(w, "1.1.0", "1.0.0")
    client.setCombat(w, false)
    w:advance(1)
    assert(w:visible())
    w:advance(5)
    assertSeen(w, "1.1.0")
end)

test("manually reading an older version preserves existing history", function()
    local db = { lastSeenVersion = "1.1.1", seenVersions = { ["1.1.0"] = true } }
    local w = upgrade(db)
    w:login()
    w:advance(6)
    assert(not w:visible())
    w:manual()
    assert(w:visible() and #w.windows == 1)
    w:advance(6)
    assert(db.lastSeenVersion == "1.1.1")
    expectLogins(db, { "1.1.1", "1.1.0" }, { 0, 0 })
end)

local function notesScroll(w)
    for _, frame in ipairs(w.frames) do
        if frame.kind == "ScrollFrame" and frame:IsVisible() then return frame end
    end
end

local function assertNotesLayout(scroll)
    local content = assert(scroll.scrollChild)
    local headings, rows, markers = {}, {}, {}
    for _, label in ipairs(content.children) do
        if label.kind == "FontString" and label:IsVisible() then
            if label:GetText() == "- " then
                local point, note, relativePoint, x, y = label:GetPoint()
                assert(point == "TOPLEFT" and relativePoint == "TOPLEFT" and x == -16 and y == 0)
                assert(label.justifyH == "LEFT" and not markers[note])
                markers[note] = label
            else
                rows[#rows + 1] = label
            end
        end
    end

    local textHeight = 0
    for index, label in ipairs(rows) do
        local heading, marker = label.font == "GameFontNormalLarge", markers[label]
        local inset = heading and 0 or 16
        if heading then
            headings[#headings + 1] = label:GetText()
            assert(not marker)
        else
            assert(label.font == "GameFontHighlightMedium" and marker and marker.font == label.font, label:GetText())
        end
        markers[label] = nil

        textHeight = textHeight + (heading and (index == 1 and 0 or 17) or 7)
        local point, relative, relativePoint, x, y = label:GetPoint()
        assert(point == "TOPLEFT" and relative == content and relativePoint == "TOPLEFT")
        assert(x == inset and y == -textHeight and label:GetWidth() == scroll:GetWidth() - inset)
        assert(label.justifyH == "LEFT" and label.wordWrap)
        textHeight = textHeight + label:GetStringHeight()
    end
    client.expect(headings,
        "Profiles and a fresh start", "Where to find your settings", "Breaks and group chat",
        "Editing your messages", "Banners and sounds", "Out of Mana", "Ordinary fights and boss fights",
        "Tank & Healer Markers", "Thank Buffers", "Shortcuts and reset", "Fixed", "Feedback and bug reports")
    assert(next(markers) == nil and content:GetHeight() == textHeight + 4)
    return content:GetHeight()
end

test("the notes keep their hanging dashes and scroll correctly through resize", function()
    local w = upgrade()
    w:login()
    w:manual()
    local scroll = assert(notesScroll(w))
    local frame = w.api.HoldThePullWhatsNewFrame
    -- Exercise scrolling even when the release notes fit on one screen.
    for _, label in ipairs(scroll.scrollChild.children) do
        if label.font == "GameFontHighlightMedium" and label:GetText() ~= "- " then
            label:SetText(string.rep(label:GetText() .. " ", 10))
        end
    end
    frame:SetWidth(frame:GetWidth() - 1)
    local defaultHeight = assertNotesLayout(scroll)
    local defaultRange = scroll:GetVerticalScrollRange()
    assert(scroll.ScrollBar:IsShown() == (defaultRange > 0) and scroll:GetVerticalScroll() == 0)

    local minWidth, minHeight, maxWidth, maxHeight = unpack(frame.resizeBounds)
    frame:SetHeight(maxHeight)
    assert(assertNotesLayout(scroll) == defaultHeight and scroll:GetVerticalScrollRange() < defaultRange)
    frame:SetSize(minWidth, minHeight)
    assert(assertNotesLayout(scroll) > defaultHeight)
    local narrowRange = scroll:GetVerticalScrollRange()
    assert(narrowRange > defaultRange and scroll.ScrollBar:IsShown())
    frame:SetSize(maxWidth, maxHeight)
    assert(assertNotesLayout(scroll) <= defaultHeight)
    local wideRange = scroll:GetVerticalScrollRange()
    assert(wideRange <= defaultRange and scroll.ScrollBar:IsShown() == (wideRange > 0))

    frame:SetSize(minWidth, minHeight)
    scroll:SetVerticalScroll(scroll:GetVerticalScrollRange())
    assert(w:escape())
    w:manual()
    assert(scroll:GetVerticalScroll() == 0)
end)

local function position(frame, ui)
    local centerX, centerY = frame:GetCenter()
    local screenX, screenY = ui:GetCenter()
    return centerX - screenX, centerY - screenY
end

local function assertOnScreen(w)
    local frame, ui = w.api.HoldThePullWhatsNewFrame, w.api.UIParent
    local width, height = frame:GetSize()
    local x, y = position(frame, ui)
    assert(width > 0 and height > 0 and width <= ui:GetWidth() and height <= ui:GetHeight())
    assert(math.abs(x) + width / 2 <= ui:GetWidth() / 2)
    assert(math.abs(y) + height / 2 <= ui:GetHeight() / 2)
end

test("the notes open at 620 by 520 and grow short saved windows without losing their position", function()
    local w = upgrade()
    w:login()
    w:manual()
    local frame = w.api.HoldThePullWhatsNewFrame
    assert(frame:GetWidth() == 620 and frame:GetHeight() == 520)

    local saved = { width = 700, height = 380, x = 35, y = -50 }
    w = upgrade({ whatsNewWindow = saved })
    w:login(true)
    w:manual()
    frame = w.api.HoldThePullWhatsNewFrame
    local x, y = position(frame, w.api.UIParent)
    assert(frame:GetWidth() == 700 and frame:GetHeight() == 520 and x == 35 and y == -50)
    assert(w.db.whatsNewWindow.height == 520)
end)

test("dragging and resizing persist the window geometry across a UI reload", function()
    local w = upgrade()
    w:login()
    w:manual()
    local frame, ui = w.api.HoldThePullWhatsNewFrame, w.api.UIParent
    assert(frame:IsMovable() and frame:IsResizable() and frame.clamped)
    local drag
    for _, widget in ipairs(frame.children) do
        if widget:GetScript("OnDragStart") then drag = widget end
    end
    assert(drag and drag.dragButtons[1] == "LeftButton")
    drag:GetScript("OnDragStart")(drag, "LeftButton")
    assert(frame.moving)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", ui, "CENTER", 72, -46)
    drag:GetScript("OnDragStop")(drag, "LeftButton")
    assert(not frame.moving)

    local grip = assert(w.grip)
    grip:GetScript("OnMouseDown")(grip, "LeftButton")
    assert(frame.sizing == "BOTTOMRIGHT")
    local minWidth, minHeight, maxWidth, maxHeight = unpack(frame.resizeBounds)
    local width = math.floor((minWidth + maxWidth) / 2)
    local height = math.floor((minHeight + maxHeight) / 2)
    frame:SetSize(width, height)
    grip:GetScript("OnMouseUp")(grip, "LeftButton")
    assert(not frame.sizing)
    assert(w:escape())
    w:event("PLAYER_LOGOUT")

    local saved = w.db.whatsNewWindow
    assert(saved.width == width and saved.height == height and saved.x == 72 and saved.y == -46)
    local reload = upgrade(client.copySave(w.db))
    reload:login(true)
    reload:manual()
    local reopened = reload.api.HoldThePullWhatsNewFrame
    local x, y = position(reopened, reload.api.UIParent)
    assert(reopened:GetWidth() == width and reopened:GetHeight() == height and x == 72 and y == -46)
end)

test("saved size and position are clamped again when the display or UI scale changes", function()
    local w = upgrade({ whatsNewWindow = { width = 2000, height = 1000, x = -6000, y = 6000 } })
    w:login()
    w:manual()
    assertOnScreen(w)
    local ui, frame = w.api.UIParent, w.api.HoldThePullWhatsNewFrame
    ui:SetSize(960, 640)
    w:event("DISPLAY_SIZE_CHANGED")
    assertOnScreen(w)
    ui:SetSize(680, 500)
    w:event("UI_SCALE_CHANGED")
    assertOnScreen(w)
    assert(frame:IsVisible())
end)

test("display and scale changes while hidden keep saved window geometry intact", function()
    local w = upgrade({ whatsNewWindow = { width = 750, height = 600, x = 48, y = -30 } })
    w:login()
    w:manual()
    local ui, frame = w.api.UIParent, w.api.HoldThePullWhatsNewFrame
    assert(frame:GetWidth() == 750 and frame:GetHeight() == 600)
    assert(w:escape())
    assert(not frame:IsShown())

    ui:SetSize(640, 480)
    w:event("DISPLAY_SIZE_CHANGED")
    w:event("UI_SCALE_CHANGED")
    local saved = w.db.whatsNewWindow
    assert(saved.width == 750 and saved.height == 600 and saved.x == 48 and saved.y == -30)

    ui:SetSize(1440, 900)
    w:manual()
    local x, y = position(frame, ui)
    assert(frame:GetWidth() == 750 and frame:GetHeight() == 600 and x == 48 and y == -30)
end)

for _, event in ipairs({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
    test(event .. " leaves the group's active drink announcement alone", function()
        local w = upgrade()
        w.zone = "party"
        w:login()
        w:buffs(w:drink(81, 30))
        local hold, done = "PARTY " .. client.hold, "PARTY " .. client.done
        client.expect(w.chat, hold)
        w:nextFrame()
        w.auras = {}
        w:event(event)
        w:advance(1.01)
        client.expect(w.chat, hold)
        w:event("UNIT_AURA", "player", { isFullUpdate = true })
        w:advance(1.01)
        client.expect(w.chat, hold, done)
    end)
end

test("malformed and non-finite window saves still open with usable geometry", function()
    for _, geometry in ipairs({ "invalid", {}, { width = "600", height = false, x = 0 / 0, y = -math.huge },
        { width = math.huge, height = 0 / 0, x = client.secret, y = {} },
        { width = -400, height = -50, x = 0, y = 0 } }) do
        local w = upgrade({ lastSeenVersion = "1.0.0", watchedSpell = "Flash Heal", whatsNewWindow = geometry })
        w:login()
        w:manual()
        assert(w:visible() and w.option.settings.watchedSpell:GetValue() == "Flash Heal")
        assertOnScreen(w)
    end
end)

for _, initial in ipairs({ "fresh", "lastSeenVersion only", "version history" }) do
    test("9d6abd1 What's New shows each read version once across " .. initial .. " saves", function()
        local random = generator()
        local versions = { "1.1.0", "1.1.1", ("1.%d.%d"):format(1 + random(6), random(20)) }
        local last = initial ~= "fresh" and versions[1] or nil
        local seen, db = {}, nil
        if last then
            seen[last] = true
            db = { lastSeenVersion = last }
        end
        if initial == "version history" then
            db.seenVersions = { [versions[3]] = true }
            seen[versions[3]] = true
        end

        local function login(version, hidden, combat, reveal)
            local w = session(db, version)
            if hidden then w.api.UIParent:Hide() end
            w.load()
            if combat then client.setCombat(w, true) end
            if not db then
                db = w.api.HoldThePullDB
                seen[version], last = true, version
            end
            w:login()
            w:advance(5)
            assert(w:visible() == (not seen[version] and not hidden and not combat))
            assert(db.lastSeenVersion == last)
            if combat then client.setCombat(w, false) end
            if hidden and reveal then w.api.UIParent:Show() end

            local visible = not seen[version] and (not hidden or reveal)
            w:advance(1)
            assert(w:visible() == visible)
            assert(db.lastSeenVersion == last)
            w:advance(5)
            if visible then seen[version], last = true, version end
            assert(db.lastSeenVersion == last)
            for _, candidate in ipairs(versions) do
                assert((db.seenVersions[candidate] == true) == (seen[candidate] == true))
            end
            w:event("PLAYER_LOGOUT")
            db = client.copySave(db)
        end

        local initialDB, initialSeen, initialLast = client.copySave(db), client.copySave(seen), last
        for _, first in ipairs({ versions[1], versions[2] }) do
            for _, second in ipairs({ versions[1], versions[2] }) do
                for _, third in ipairs({ versions[1], versions[2] }) do
                    db, seen, last = client.copySave(initialDB), client.copySave(initialSeen), initialLast
                    login(first, false, false)
                    login(second, false, false)
                    login(third, false, false)
                end
            end
        end
        db, seen, last = initialDB, initialSeen, initialLast
        login(versions[1], false, false)
        login(versions[2], true, true, false)
        login(versions[1], false, false)
        login(versions[2], true, true, true)
        login(versions[2], false, false)
        login(versions[1], false, false)
        for _ = 1, 12 do login(versions[random(#versions)], random(2) == 1, random(2) == 1, random(2) == 1) end
    end)
end

local interruptions = {
    { "combat", function(w) client.setCombat(w, true) end, function(w) client.setCombat(w, false) end },
    { "loading", function(w) w:event("LOADING_SCREEN_ENABLED") end,
        function(w) w:event("LOADING_SCREEN_DISABLED") end },
    { "hidden UI", function(w) w.api.UIParent:Hide() end, function(w) w.api.UIParent:Show() end },
    { "Settings close", function(w)
        w.api.SlashCmdList.HTP("")
        w:closeSettings()
    end, function(w) w.api.GameMenuFrame:Hide() end },
    { "game closes special windows", function(w) assert(w:closeSpecialWindows()) end,
        function(w)
            w:event("PLAYER_ENTERING_WORLD", false, false)
            w:advance(5)
        end },
}

local readingCases = 0
for _, mode in ipairs({ "automatic", "manual" }) do
    for _, elapsed in ipairs({ 0, 2.5, 4.875 }) do
        for _, interruption in ipairs(interruptions) do
            readingCases = readingCases + 1
            local cause, blockReading, restoreReading = unpack(interruption)
            test(("NOTES-READING %s / %gs / %s"):format(mode, elapsed, cause), function()
                local w = upgrade()
                w:login()
                if mode == "manual" then w:manual() else w:advance(5) end
                w:advance(elapsed)
                assert(w:visible())
                assertUnseen(w, "1.1.0", "1.0.0")

                blockReading(w)
                w:advance(6)
                assert(not w:visible())
                assertUnseen(w, "1.1.0", "1.0.0")

                restoreReading(w)
                local delay = 0
                while not w:visible() and delay < 1 do
                    w:advance(0.125)
                    delay = delay + 0.125
                end
                assert(w:visible() and #w.windows == 1)
                w:advance(4.75)
                assertUnseen(w, "1.1.0", "1.0.0")
                w:advance(0.25)
                assertSeen(w, "1.1.0")
            end)
        end
    end
end
assert(readingCases == 30)

report("What's New", 55 + readingCases)
