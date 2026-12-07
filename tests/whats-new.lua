local client = dofile("tests/client.lua")
local test, report = client.suite()
local function noop() end

local function session(db, version)
    local w = { db = db, created = 0, windows = {}, text = {} }
    local api = {
        HoldThePullDB = db, UIParent = {}, CLOSE = "Close",
        C_AddOns = { GetAddOnMetadata = function(name, key)
            if name == "HoldThePull" and key == "Version" then return version end
        end },
    }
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
            Show = function(self)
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
    local addon = { access = { inCombat = function() return w.combat end } }
    setfenv(assert(loadfile("HoldThePull/WhatsNew.lua")), setmetatable(api, { __index = _G }))("HoldThePull", addon)
    w.api, w.notes = api, addon.whatsNew
    return w
end

local assert = client.assert
test("a fresh install waits for startup and shows the version and player changes", function()
    local w = session({}, "1.1.0")
    w.notes.show()
    assert(w.created == 0)
    w.notes.load()
    assert(w.created == 0 and w.db.lastSeenVersion == nil)
    w.notes.show()
    assert(#w.windows == 1 and w.windows[1].shown and w.db.lastSeenVersion == "1.1.0")
    local text = table.concat(w.text, "\n")
    for _, change in ipairs({ "1.1.0", "surnames", "hyphenated", "/htp test", "Group Chat Line",
        "Extras", "Thank Buffers", "Fortitude", "raid-style party frames", "off by default" }) do
        assert(text:find(change, 1, true), change)
    end
end)

test("closing the popup keeps it closed through later events and a reload", function()
    local w = session({}, "1.1.0")
    w.notes.load()
    w.notes.show()
    w.close:OnClick()
    w.notes.show()
    assert(#w.windows == 1 and not w.windows[1].shown)

    local reload = session(w.db, "1.1.0")
    reload.notes.load()
    reload.notes.show()
    assert(reload.created == 0)
end)

test("an update records the installed version only when its popup becomes visible", function()
    local w = session({ lastSeenVersion = "1.1.0" }, "1.1.1")
    w.uiHidden = true
    w.notes.load()
    w.notes.show()
    w.notes.show()
    assert(w.db.lastSeenVersion == "1.1.0" and #w.windows == 1)
    w:revealUI()
    assert(w.db.lastSeenVersion == "1.1.1")
end)

test("combat defers creation and preserves the previous version until the retry", function()
    local w = session({ lastSeenVersion = "1.0.0" }, "1.1.0")
    w.combat = true
    w.notes.load()
    w.notes.show()
    assert(w.created == 0 and w.db.lastSeenVersion == "1.0.0")
    w.combat = false
    w.notes.show()
    assert(#w.windows == 1 and w.windows[1].shown and w.db.lastSeenVersion == "1.1.0")
end)

test("missing version metadata leaves the previous version alone", function()
    local w = session({ lastSeenVersion = "1.0.0" }, nil)
    w.notes.load()
    w.notes.show()
    assert(w.created == 0 and w.db.lastSeenVersion == "1.0.0")
end)

test("a missing metadata API leaves the popup closed", function()
    local w = session({}, "1.1.0")
    w.api.C_AddOns = nil
    w.notes.load()
    w.notes.show()
    assert(w.created == 0 and w.db.lastSeenVersion == nil)
end)

report("What's New", 6)
