local client = dofile("tests/client.lua")
local test, report = client.suite(arg and arg[1])
local generator = dofile("tests/generator.lua")
local function noop() end

local function session(db, version)
    local w = client.new(db, nil, function(world, loaded) world.load = loaded end)
    w.db, w.created, w.windows, w.text = db, 0, {}, {}
    local api = w.api
    api.CLOSE = "Close"
    api.C_AddOns = { GetAddOnMetadata = function(name, key)
        if name == "HoldThePull" and key == "Version" then return version end
    end }
    local function setText(_, text) table.insert(w.text, text) end
    local function fontString()
        return { SetText = setText, SetPoint = noop, SetWidth = noop, SetJustifyH = noop,
            GetWidth = function() return 360 end, GetStringHeight = function() return 150 end }
    end
    function api.CreateFrame(kind, _, parent)
        w.created = w.created + 1
        local widget = {
            SetPoint = noop, SetSize = noop, SetFrameStrata = noop, EnableMouse = noop, SetScrollChild = noop,
            GetWidth = function() return 360 end, CreateFontString = fontString, SetText = setText,
            SetScript = function(self, script, fn) self[script] = fn end,
            Hide = function(self) self.shown = false end,
            IsVisible = function(self) return self.shown and not w.uiHidden end,
            Show = function(self)
                if self.shown then return end
                self.shown = true
                if not w.uiHidden and self.OnShow then self:OnShow() end
            end,
        }
        if parent == api.UIParent then
            widget.TitleText = fontString()
            table.insert(w.windows, widget)
        elseif kind == "Button" then
            w.close = widget
        end
        return widget
    end
    function w:revealUI()
        self.uiHidden = false
        for _, window in ipairs(self.windows) do
            if window.shown and window.OnShow then window:OnShow() end
        end
    end
    return w
end

local function loginCounts(db, ...)
    local counts = {}
    for _, version in ipairs({ ... }) do
        local w = session(db, version)
        w.load()
        w:event("PLAYER_LOGIN")
        w:event("PLAYER_ENTERING_WORLD", true, false)
        for _, window in ipairs(w.windows) do client.assert(window.shown) end
        counts[#counts + 1] = #w.windows
    end
    return counts
end

local assert = client.assert
test("a missing save records the installed version without opening a window", function()
    local w = session(nil, "1.1.0")
    assert(w.api.HoldThePullDB == nil)
    w.load()
    local db = w.api.HoldThePullDB
    assert(db.lastSeenVersion == "1.1.0" and db.seenVersions["1.1.0"])
    w:event("PLAYER_LOGIN")
    w:event("PLAYER_ENTERING_WORLD", true, false)
    assert(w.created == 0)
    w.api.SlashCmdList.HTP("whatsnew")
    assert(#w.windows == 1 and w.windows[1]:IsVisible())
    client.expect(loginCounts(db, "1.1.0", "1.1.1", "1.1.0"), 0, 1, 0)
end)

test("a 1.0.0 save without version fields sees the upgrade at login", function()
    local w = session({ enabled = true, manaPercent = 45, minimap = { hide = true } }, "1.1.0")
    w.addon.whatsNew.show()
    assert(w.created == 0)
    w.load()
    assert(w.created == 0 and w.db.lastSeenVersion == nil)
    w:event("PLAYER_LOGIN")
    assert(#w.windows == 1 and w.windows[1].shown and w.db.lastSeenVersion == "1.1.0")
    local text = table.concat(w.text, "\n")
    for _, change in ipairs({ "What's New in Hold the Pull 1.1.0", "full health", "hidden mana", "distinct Hold",
        "reload your UI", "matching silent Done", "Show What's New", "/htp whatsnew", "\n\nExtras\n\n",
        "Thank Buffers", "mistook a groupmate's buff for your own", "caster's full name", "Show Fortitude Icon",
        "raid-style party frames" }) do
        assert(text:find(change, 1, true), change)
    end
end)

test("closing the popup keeps it closed through later events and a reload", function()
    local w = session({ enabled = true }, "1.1.0")
    w.load()
    w:event("PLAYER_LOGIN")
    w.close:OnClick()
    w:event("PLAYER_ENTERING_WORLD", true, false)
    assert(#w.windows == 1 and not w.windows[1].shown)

    local reload = session(w.db, "1.1.0")
    reload.load()
    reload:event("PLAYER_LOGIN")
    assert(reload.created == 0)
end)

test("missing version metadata leaves the previous version alone", function()
    local w = session({ lastSeenVersion = "1.0.0" }, nil)
    w.load()
    w:event("PLAYER_LOGIN")
    assert(w.created == 0 and w.db.lastSeenVersion == "1.0.0")
end)

test("a missing metadata API leaves the popup closed", function()
    local w = session({}, "1.1.0")
    w.api.C_AddOns = nil
    w.load()
    w:event("PLAYER_LOGIN")
    assert(w.created == 0 and w.db.lastSeenVersion == nil)
end)

for _, initial in ipairs({ "fresh", "legacy", "version history" }) do
    test("9d6abd1 What's New shows each visible version once across " .. initial .. " saves", function()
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
            w.uiHidden, w.combat = hidden, combat
            w.load()
            if not db then
                db = w.api.HoldThePullDB
                seen[version], last = true, version
            end
            w:event("PLAYER_LOGIN")
            w:event("PLAYER_ENTERING_WORLD", true, false)
            local newVersion = not seen[version]
            if combat then
                assert(w.created == 0 and db.lastSeenVersion == last)
                w.combat = false
                w:event("PLAYER_REGEN_ENABLED")
            end
            assert(#w.windows == (newVersion and 1 or 0))
            if newVersion then
                assert(w.windows[1].shown)
                if hidden then
                    assert(db.lastSeenVersion == last)
                    if reveal then w:revealUI() end
                end
                if not hidden or reveal then seen[version], last = true, version end
            end
            assert(db.lastSeenVersion == last)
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

test("turning automatic notes back on applies to the next unseen version", function()
    local db = { showWhatsNew = false, lastSeenVersion = "1.0.0" }
    local w = session(db, "1.1.0")
    w.load()
    w:event("PLAYER_LOGIN")
    assert(w.created == 0 and db.showWhatsNew == false and db.lastSeenVersion == "1.1.0")
    w:set("showWhatsNew", true)
    w:event("PLAYER_ENTERING_WORLD", true, false)
    assert(w.created == 0)
    client.expect(loginCounts(db, "1.1.0", "1.0.0", "1.1.1", "1.1.0"), 0, 0, 1, 0)
end)

test("manual notes reopen the same window with automatic notes off", function()
    local w = session({ showWhatsNew = false }, "1.1.0")
    w.load()
    w:event("PLAYER_LOGIN")
    assert(w.created == 0)
    local slash = w.api.SlashCmdList.HTP
    slash("  WhatsNew ")
    assert(#w.windows == 1 and w.windows[1]:IsVisible())
    slash("whatsnew")
    w.close:OnClick()
    w:event("PLAYER_ENTERING_WORLD", true, false)
    assert(not w.windows[1]:IsVisible())
    slash("whatsnew")
    assert(#w.windows == 1 and w.windows[1]:IsVisible() and w.db.showWhatsNew == false)
end)

test("turning off automatic notes cancels a combat-deferred upgrade", function()
    local w = session({ lastSeenVersion = "1.0.0" }, "1.1.0")
    w.load()
    w.combat = true
    w:event("PLAYER_LOGIN")
    w:event("PLAYER_ENTERING_WORLD", true, false)
    assert(w.created == 0 and w.db.lastSeenVersion == "1.0.0")
    w:set("showWhatsNew", false)
    w:set("showWhatsNew", true)
    client.setCombat(w, false)
    assert(w.created == 0 and w.db.lastSeenVersion == "1.1.0")
    client.expect(loginCounts(w.db, "1.1.0"), 0)
end)

test("turning off automatic notes cancels a window behind the hidden UI", function()
    local w = session({ lastSeenVersion = "1.0.0" }, "1.1.0")
    w.uiHidden = true
    w.load()
    w:event("PLAYER_LOGIN")
    assert(w.db.lastSeenVersion == "1.0.0")
    w:set("showWhatsNew", false)
    w:set("showWhatsNew", true)
    w:revealUI()
    w:event("PLAYER_ENTERING_WORLD", true, false)
    assert(#w.windows == 1 and not w.windows[1]:IsVisible() and w.db.lastSeenVersion == "1.1.0")
    client.expect(loginCounts(w.db, "1.1.0"), 0)
end)

test("manual requests during combat survive an opt-out and open once afterward", function()
    local w = session({ enabled = true }, "1.1.0")
    w.load()
    w.combat = true
    w:event("PLAYER_LOGIN")
    w:event("PLAYER_ENTERING_WORLD", true, false)
    local slash = w.api.SlashCmdList.HTP
    slash("whatsnew")
    w:set("showWhatsNew", false)
    slash("whatsnew")
    assert(w.created == 0)
    client.setCombat(w, false)
    assert(#w.windows == 1 and w.windows[1]:IsVisible())
    w.close:OnClick()
    w:event("PLAYER_REGEN_ENABLED")
    assert(#w.windows == 1 and not w.windows[1]:IsVisible())
end)

test("revealing the UI in combat defers an unseen popup until combat ends", function()
    local w = session({ lastSeenVersion = "1.0.0" }, "1.1.0")
    w.uiHidden = true
    w.load()
    w:event("PLAYER_LOGIN")
    w:event("PLAYER_ENTERING_WORLD", true, false)
    w.combat = true
    w:revealUI()
    assert(not w.windows[1]:IsVisible() and w.db.lastSeenVersion == "1.0.0")
    client.setCombat(w, false)
    assert(w.windows[1]:IsVisible() and w.db.lastSeenVersion == "1.1.0")
end)

test("manually reading an older version preserves existing history", function()
    local db = { lastSeenVersion = "1.1.1", seenVersions = { ["1.1.0"] = true } }
    local w = session(db, "1.1.0")
    w.load()
    w:event("PLAYER_LOGIN")
    assert(w.created == 0)
    w.api.SlashCmdList.HTP("whatsnew")
    assert(#w.windows == 1 and w.windows[1]:IsVisible() and db.lastSeenVersion == "1.1.1")
    client.expect(loginCounts(db, "1.1.1", "1.1.0"), 0, 0)
end)

report("What's New", 15)
