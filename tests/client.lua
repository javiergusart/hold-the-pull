local loadAddon = dofile("tests/load-addon.lua")
local settings = dofile("tests/settings-api.lua")
local secret = {}
local frameTime = 1 / 60
local hold = "Hold the pull, eating/drinking."
local done = "Done eating/drinking, ready."

local function record(list)
    return function(value) list[#list + 1] = value end
end

-- PlaySound's third argument would stop overlapping banners from playing their own sounds.
local function recordSound(list)
    return function(...)
        local count = select("#", ...)
        local call = { ... }
        for index = 1, count do call[index] = tostring(call[index]) end
        list[#list + 1] = count == 1 and ... or table.concat(call, ", ")
    end
end

local function copySave(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = copySave(item) end
    return result
end

local function recordErrors(w)
    w.errors = {}
    w.reportError = record(w.errors)
    return w.errors
end

-- The addon contains errors from the handler, so an unexpected report has to end the run itself.
local function failOnReport(message)
    local ok, text = pcall(tostring, message)
    if not ok or type(text) ~= "string" then text = type(message) end
    io.stderr:write(debug.traceback("unexpected addon error: " .. text, 2), "\n")
    os.exit(1)
end

local function setCombat(w, active)
    w.combat = active
    w:event(active and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end

local hooked = setmetatable({}, { __mode = "k" })
local function secureHook(frame, name, callback)
    local seen = hooked[frame]
    if not seen then
        seen = {}
        hooked[frame] = seen
    end
    assert(not seen[name], "duplicate hook for " .. name)
    seen[name] = true
    local original = frame[name]
    if original then
        frame[name] = function(...)
            original(...)
            callback(...)
        end
    else
        frame[name] = callback
    end
end

-- Blizzard's raid warning frame breaks after an addon adds text to it. No scenario may use it.
local nativeWarningUses = 0
local function useNativeWarning()
    nativeWarningUses = nativeWarningUses + 1
    error("the addon used Blizzard's raid warning frame")
end
local nativeWarning = setmetatable({}, { __index = useNativeWarning, __newindex = useNativeWarning })

local function setBannerPoint(region, ...) region.point = { ... } end

-- Each banner line keeps its own state. Only the calls Forever allows here exist, so any other one fails.
local function createBannerLine(w, font)
    local line = { font = font, SetPoint = setBannerPoint }
    function line.SetWidth(_, width) line.width = width end
    function line.SetJustifyH(_, justify) line.justify = justify end
    function line.SetText(_, text)
        if w.bannerFailure then error("the banner text could not be set") end
        line.text = text
    end
    function line.SetTextColor(_, ...) line.color = { ... } end
    function line.SetAlpha(_, alpha) line.alpha = alpha end
    function line.Show()
        assert(not line.banner, "a visible banner was overwritten")
        line.banner = { text = line.text, color = line.color, line = line, hidden = false }
        w.banners[#w.banners + 1] = line.banner
        w.warnings[#w.warnings + 1] = line.text
    end
    function line.Hide()
        if line.banner then line.banner.hidden = true end
        line.banner = nil
    end
    return line
end

local function createBannerFrame(w, parent)
    local frame = { parent = parent, lines = {}, SetPoint = setBannerPoint }
    function frame:SetFrameStrata(strata) self.strata = strata end
    function frame:EnableMouse(enabled) self.mouse = enabled end
    function frame:SetSize(width, height) self.width, self.height = width, height end
    function frame:SetScript(script, fn) self[script] = fn end
    function frame:CreateFontString(_, _, font)
        self.lines[#self.lines + 1] = createBannerLine(w, font)
        return self.lines[#self.lines]
    end
    w.bannerFrame = frame
    return frame
end

-- Forever's HookScript returns whether it worked. hooksecurefunc returns nothing.
local function hookScript(frame, name, callback)
    if frame.rejectHook == name then return false end
    secureHook(frame, name, callback)
    return true
end

local function captureSends(w, results, attempts)
    attempts = attempts or { times = {} }
    local send = w.api.C_ChatInfo.SendAddonMessage
    w.api.C_ChatInfo.SendAddonMessage = function(prefix, payload, channel)
        attempts[#attempts + 1] = channel .. " " .. payload
        attempts.times[#attempts] = w.now
        local result = results[#attempts]
        if result and result ~= 0 then return result end
        return send(prefix, payload, channel)
    end
    return attempts
end

-- A boss-fight lock can start after the chat line and reject the shared banner.
local function lockDuringSend(w)
    w.markerFailure = function()
        w.locked, w.markerFailure = true, nil
        return w.api.Enum.SendAddonMessageResult.AddOnMessageLockdown
    end
end

local function setSpellBook(world, items)
    local api = world.api
    local book = api.C_SpellBook
    function book.GetNumSpellBookSkillLines() return 1 end
    function book.GetSpellBookSkillLineInfo()
        return { itemIndexOffset = 0, numSpellBookItems = #items }
    end
    function book.GetSpellBookItemInfo(slot, bank)
        assert(bank == api.Enum.SpellBookSpellBank.Player)
        local item = items[slot]
        return { spellID = item.spellID, name = item.name, subName = item.subName,
            isPassive = item.isPassive == true, itemType = item.itemType or api.Enum.SpellBookItemType.Spell }
    end
    function book.IsSpellBookItemLowRank(slot, bank)
        assert(bank == api.Enum.SpellBookSpellBank.Player)
        return items[slot].lowRank == true
    end
    function api.C_Spell.GetSpellPowerCost(id)
        for _, item in ipairs(items) do
            if item.spellID == id and item.cost ~= nil then
                return { { type = item.powerType or api.Enum.PowerType.Mana, cost = item.cost } }
            end
        end
    end
end

local function compareTimers(a, b)
    return a.at < b.at or (a.at == b.at and a.seq < b.seq)
end

local function client(db, change, startup, character)
    local w = {
        group = "PARTY", zone = "none", mana = 25, manaMax = 100,
        chat = {}, chatSentAt = {}, markers = {}, printed = {}, warnings = {}, banners = {}, sounds = {},
        emotes = {}, auras = {},
        now = 0, serverNow = 1000000, aurasSecret = false, secretSpells = {}, secretInstances = {},
        blockedCalls = 0, playerUnits = { player = true },
        selfUnits = { player = true }, controlledUnits = { pet = true },
        roster = { player = { "Mira" }, party1 = { "Lin" }, party2 = { "Paz", "Other" },
            raid1 = { "Mira" }, raid2 = { "Lin" }, raid3 = { "Paz", "Other" } },
        guids = {},
    }
    local frame, timers, timerSeq = { events = {} }, {}, 0
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:RegisterUnitEvent(event, unit) self.events[event] = unit end
    function frame:IsEventRegistered(event) return self.events[event] ~= nil end
    function frame:SetScript(script, fn) self[script] = fn end
    function w:event(event, ...)
        local registered = assert(frame.events[event], "event was not registered " .. event)
        if registered ~= true and registered ~= (...) then return end
        self.libraryEvent(event, ...)
        if event == "UNIT_AURA" and self.aurasSecret then
            local unit = ...
            frame:OnEvent(event, unit, secret)
        else
            frame:OnEvent(event, ...)
        end
    end
    function w:buffs(...)
        self.auras = { ... }
        self:event("UNIT_AURA", "player", { isFullUpdate = true })
    end
    function w.drink(_, id, expires)
        return { spellId = 430, name = "Drink", auraInstanceID = id or 1, expires = expires }
    end
    function w.food(_, id, expires)
        return { spellId = 433, name = "Food", auraInstanceID = id or 2, expires = expires }
    end
    function w:power(mana, event)
        self.mana = mana
        self:event(event or "UNIT_POWER_UPDATE", "player", "MANA")
    end
    function w:advance(seconds)
        local untilTime = self.now + seconds
        while #timers > 0 do
            table.sort(timers, compareTimers)
            if timers[1].at > untilTime then break end
            local timer = table.remove(timers, 1)
            self.serverNow = self.serverNow + (timer.at - self.now)
            self.now = timer.at
            timer.fn()
            self:drawFrame()
        end
        self.serverNow = self.serverNow + (untilTime - self.now)
        self.now = untilTime
        self:drawFrame()
    end
    function w:drawFrame()
        local banners = self.bannerFrame
        if banners.OnUpdate then banners:OnUpdate(frameTime) end
    end
    function w:nextFrame()
        self:advance(frameTime)
    end
    function w:set(key, value)
        if key == "enabled" then return self.addon.settings.set(key, value) end
        self.option.settings[key]:SetValue(value)
    end
    function w:receive(payload, sender, channel, prefix)
        self:event("CHAT_MSG_ADDON", prefix or "HoldPull", payload, channel or self.group, sender)
    end

    local function restrictedIndex(index)
        local aura = w.auras[index]
        return index == w.secretIndex or aura == secret or (aura ~= nil
            and (aura.auraInstanceID == secret or aura.spellId == secret or aura.name == secret))
    end

    local function unitName(unit)
        local fields = w.roster[unit]
        if fields then return unpack(fields) end
    end

    local function getUnitName(unit)
        local first, surname = unitName(unit)
        if first == secret or surname == secret then return secret end
        if first and surname and surname ~= "" then return first .. " " .. surname end
        return first
    end
    w.emotes.unitName = getUnitName

    local api = {
        HoldThePullDB = db, HoldThePullCharDB = character, SlashCmdList = {}, print = record(w.printed),
        CreateFrame = function(_, _, parent) return parent and createBannerFrame(w, parent) or frame end,
        PartyFrame = { HookScript = hookScript }, hooksecurefunc = secureHook,
        GetTime = function() return w.now end,
        GetServerTime = function() return w.serverNow end,
        geterrorhandler = function() return w.reportError or failOnReport end,
        issecretvalue = function(value) return value == secret end,
        UNKNOWNOBJECT = "Placeholder",
        IsInInstance = function() return w.zone ~= "none", w.zone end,
        IsInGroup = function(category)
            if category == 2 then return w.group == "INSTANCE_CHAT" end
            if category == 1 then return w.group == "PARTY" or w.group == "RAID" end
            return w.group ~= nil
        end,
        IsInRaid = function(category)
            if category == 2 then return w.instanceRaid == true end
            return w.group == "RAID"
        end,
        LE_PARTY_CATEGORY_HOME = 1,
        LE_PARTY_CATEGORY_INSTANCE = 2,
        LE_GAME_ERR_OUT_OF_MANA = "OUT_OF_MANA",
        GetNumGroupMembers = function() return 3 end,
        GetHomePartyInfo = function() return w.homeNames end,
        UnitGUID = function(unit) if w.roster[unit] then return w.guids[unit] or unit end end,
        C_PartyInfo = { IsGUIDInGroup = function(guid, category)
            assert(category == 2)
            return w.api.IsInGroup(category) == true
                and (not w.instanceTokens or w.instanceTokens[guid] == true)
        end },
        UnitName = unitName,
        GetUnitName = getUnitName,
        NameUtil = { GetUnitFirstName = function(unit) return (unitName(unit)) end },
        Ambiguate = function(name, mode) assert(mode == "none") return name end,
        RegionalUniqueNamesEnabled = function() return w.regionalNames == true end,
        C_PlayerInfo = { ShouldDisplaySurname = function(...)
            assert(select("#", ...) == 0)
            return w.showSurname == true
        end },
        UnitIsUnit = function(player, unit)
            assert(player == "player" and type(unit) == "string" and unit ~= "")
            return w.selfUnits[unit] == true
        end,
        UnitIsOwnerOrControllerOfUnit = function(player, unit)
            assert(player == "player" and type(unit) == "string" and unit ~= "")
            return w.controlledUnits[unit] == true
        end,
        UnitIsPlayer = function(unit)
            assert(type(unit) == "string" and unit ~= "")
            return w.playerUnits[unit] == true
        end,
        UnitClass = function() return "Priest", "PRIEST" end,
        UnitAffectingCombat = function(unit)
            assert(unit == "player")
            return w.combat == true
        end,
        InCombatLockdown = function() return w.combat == true end,
        UnitCastingInfo = function(unit) assert(unit == "player") return w.casting end,
        UnitChannelInfo = function(unit) assert(unit == "player") return w.channeling end,
        UnitIsDead = function(unit) assert(unit == "player") return w.dead == true end,
        UnitIsGhost = function(unit) assert(unit == "player") return w.ghost == true end,
        UnitIsDeadOrGhost = function(unit)
            assert(unit == "player")
            return w.dead == true or w.ghost == true
        end,
        UnitPowerMax = function(unit, kind) assert(unit == "player" and kind == 0) return w.manaMax end,
        C_UnitAuras = {
            GetAuraDataByAuraInstanceID = function(unit, id)
                if id == secret then w.secretInstanceLookup = true end
                assert(unit == "player" and type(id) == "number")
                if w.aurasSecret then return secret end
                for _, aura in ipairs(w.auras) do
                    if aura ~= secret and aura.auraInstanceID == id then return aura end
                end
            end,
            GetAuraDataByIndex = function(unit, index, filter)
                if unit ~= "player" then w.otherAuraRead = true end
                assert(unit == "player" and filter == "HELPFUL")
                if w.aurasSecret then return nil end
                if restrictedIndex(index) then w.secretAuraRead = true end
                assert(not restrictedIndex(index), "attempted to read restricted aura index")
                return w.auras[index]
            end,
            GetAuraDuration = function(unit, id)
                if unit ~= "player" then w.otherAuraRead = true end
                assert(unit == "player" and type(id) == "number")
                if w.aurasSecret then return secret end
                for _, aura in ipairs(w.auras) do
                    if aura.auraInstanceID == id then
                        return {
                            HasSecretValues = function() return false end,
                            HasExpired = function() return aura.expires ~= nil and aura.expires <= w.now end,
                            GetRemainingDuration = function()
                                return aura.expires and math.max(0, aura.expires - w.now) or 0
                            end,
                        }
                    end
                end
            end,
        },
        C_Secrets = {
            ShouldAurasBeSecret = function() return w.aurasSecret end,
            ShouldUnitAuraInstanceBeSecret = function(unit, id)
                assert(unit == "player" and type(id) == "number")
                return w.secretInstances[id] or false
            end,
            ShouldSpellAuraBeSecret = function(id) return w.secretSpells[id] or false end,
            ShouldUnitAuraIndexBeSecret = function(unit, index, filter)
                assert(unit == "player" and filter == "HELPFUL")
                return restrictedIndex(index)
            end,
        },
        C_EventUtils = { IsEventValid = function() return true end },
        C_Timer = { After = function(delay, fn)
            timerSeq = timerSeq + 1
            timers[#timers + 1] = { at = w.now + (delay == 0 and frameTime or delay), seq = timerSeq, fn = fn }
        end },
        C_RestrictedActions = { GetAddOnRestrictionState = function() return 0 end },
        C_ChatInfo = {
            PerformEmote = function(emote, target)
                w.emotes[#w.emotes + 1] = emote .. " " .. target
                if w.emoteError then error("restricted emote") end
                return w.emoteResult ~= false
            end,
            InChatMessagingLockdown = function() return w.locked == true end,
            AreOutgoingAddonChatMessagesRestricted = function() return true end,
            RegisterAddonMessagePrefix = function(prefix)
                assert(prefix == "HoldPull")
                return w.prefixResult or 0
            end,
            SendChatMessage = function(message, channel)
                local allowed = w.group and not w.locked and w.zone ~= "pvp" and w.zone ~= "arena"
                    and (channel == w.group
                        or (channel == "INSTANCE_CHAT" and w.api.IsInGroup(w.api.LE_PARTY_CATEGORY_INSTANCE) == true)
                        or (channel == "RAID_WARNING" and w.group == "RAID"))
                if not allowed then w.blockedCalls = w.blockedCalls + 1 end
                assert(allowed)
                w.chat[#w.chat + 1] = channel .. " " .. message
                w.chatSentAt[#w.chat] = w.now
            end,
            SendAddonMessage = function(prefix, payload, channel)
                local validChannel = ((channel == "PARTY" or channel == "RAID") and channel == w.group)
                    or (channel == "INSTANCE_CHAT" and w.api.IsInGroup(2) == true)
                local allowed = prefix == "HoldPull" and validChannel
                    and not w.locked and w.zone ~= "pvp"
                if not allowed then w.blockedCalls = w.blockedCalls + 1 end
                assert(allowed)
                if w.markerFailure then return w.markerFailure(payload, channel) end
                w.markers[#w.markers + 1] = channel .. " " .. payload
                return 0
            end,
        },
        Enum = {
            PowerType = { Mana = 0 },
            RegisterAddonMessagePrefixResult = { Success = 0, DuplicatePrefix = 1 },
            SendAddonMessageResult = { Success = 0, AddonMessageThrottle = 3, ChannelThrottle = 8, GeneralError = 9,
                AddOnMessageLockdown = 11 },
            AddOnRestrictionType = { Chat = 5 },
            SpellBookSpellBank = { Player = 0 },
            SpellBookItemType = { Spell = 1, FutureSpell = 2 },
        },
        C_SpellBook = { GetNumSpellBookSkillLines = function() return 0 end },
        C_Spell = { IsSpellUsable = function() return false, w.insufficient == true end },
        RaidWarningFrame = nativeWarning, RaidWarningUtil = nativeWarning,
        ChatTypeInfo = {},
        SOUNDKIT = { RAID_WARNING = 8959 },
        PlaySound = recordSound(w.sounds),
    }
    settings.install(api, w)
    api._G = api
    w.api, w.frame = setmetatable(api, { __index = _G }), frame
    if change then change(w) end
    local addon, loaded, libraryEvent = loadAddon(api)
    w.addon, w.libraryEvent = addon, libraryEvent
    -- Stage a pending Done at the addon boundary. A real chat lockdown drops it.
    local function deferDone(send)
        return function(delivery, ...)
            if not w.deferDone or delivery.interrupted then return send(delivery, ...) end
        end
    end
    addon.comms.done = deferDone(addon.comms.done)
    addon.comms.finishSeparateBanner = deferDone(addon.comms.finishSeparateBanner)
    if startup then
        startup(w, loaded)
    else
        loaded()
        w:event("PLAYER_LOGIN")
        if w.reloading then w:event("GROUP_ROSTER_UPDATE") end
        w:event("PLAYER_ENTERING_WORLD", not w.reloading, w.reloading == true)
    end
    return w
end

local assertions = 0
local function scenarioAssert(condition, ...)
    if condition then assertions = assertions + 1 end
    return assert(condition, ...)
end

local function expect(actual, ...)
    local expected = { ... }
    -- Fixtures can identify a recipient by unit. Compare the untouched emote with the player's name.
    if actual.unitName then
        for i, line in ipairs(expected) do
            local unit = line:match("^THANK (%S+)$")
            if unit then expected[i] = "THANK " .. assert(actual.unitName(unit)) end
        end
    end
    scenarioAssert(#actual == #expected, ("expected [%s], got [%s]"):format(
        table.concat(expected, ", "), table.concat(actual, ", ")))
    for index, value in ipairs(expected) do
        scenarioAssert(actual[index] == value, ("expected %s, got %s"):format(value, tostring(actual[index])))
    end
end

local function expectAudibleBanners(w, ...)
    expect(w.warnings, ...)
    local sounds = {}
    for index in ipairs({ ... }) do sounds[index] = 8959 end
    expect(w.sounds, unpack(sounds))
end

-- The banners on screen from top to bottom.
local function visibleBanners(w)
    local visible = {}
    for _, line in ipairs(w.bannerFrame.lines) do
        if line.banner then visible[#visible + 1] = line.text end
    end
    return visible
end

local function suite(selection)
    local registered, passed = 0, 0
    return function(name, run)
        registered = registered + 1
        if selection and not name:find(selection, 1, true) then return end
        local before = assertions
        local ok, reason = xpcall(run, debug.traceback)
        if not ok then error(name .. "\n" .. reason, 0) end
        assert(nativeWarningUses == 0, name .. " used Blizzard's raid warning frame")
        assert(assertions ~= before, name .. " ran no assertions")
        passed = passed + 1
    end, function(label, expectedCount)
        assert(registered == expectedCount,
            ("%s expected %d scenarios, registered %d"):format(label, expectedCount, registered))
        if selection then assert(passed > 0, "no scenarios match " .. selection) end
        print(("%s: %d passed"):format(label, passed))
    end
end

-- Nonempty scenario fixtures describe current preferences. Raw upgrade saves use fromSave.
local function current(db, change, startup, character)
    if type(db) == "table" and next(db) then
        db.settingsVersion = 130
        character = character or { watchedSpell = db.watchedSpell, enabled = db.enabled }
    end
    return client(db, change, startup, character)
end

return {
    new = current, fromSave = client, setSpellBook = setSpellBook,
    assert = scenarioAssert, expect = expect, expectAudibleBanners = expectAudibleBanners,
    visibleBanners = visibleBanners, suite = suite,
    copySave = copySave, setCombat = setCombat, captureSends = captureSends,
    lockDuringSend = lockDuringSend, recordErrors = recordErrors,
    secret = secret, hold = hold, done = done,
}
