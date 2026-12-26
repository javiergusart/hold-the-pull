local _, addon = ...
local strings = addon.strings
local L = strings.enUS
local defaults, tabs = {}, {}
local markerSettings = { tankMarker = true, healerMarker = true }
for _, section in ipairs(L.sections) do
    for _, option in ipairs(section) do
        local key, default = unpack(option)
        if section.tab and key ~= "watchedSpell" then
            defaults[key], tabs[key] = default, section.tab
        end
    end
end

local function normalizeName(text)
    if type(text) ~= "string" or text:find("[%z\1-\31\127|]") or text:find("\194[\128-\159]")
        or text:gsub("[\128-\255]+", strings.cleanUTF8) ~= text then
        return nil, L.profileNameInvalid
    end
    text = text:gsub("^ +", ""):gsub(" +$", ""):gsub(" +", " ")
    if text == "" then return nil, L.profileNameRequired end
    local _, length = text:gsub("[^\128-\191]", "")
    if length > 24 then return nil, L.profileNameLong end
    return text
end

local function validateName(text, excludeID)
    local name, problem = normalizeName(text)
    if not name then return nil, problem end
    for id, profile in pairs(HoldThePullDB.profiles) do
        if id ~= excludeID and profile.name:lower() == name:lower() then return nil, L.profileNameTaken end
    end
    return name
end

local function validMarker(value)
    return addon.isPositiveInteger(value) and value <= 8
end

local function validateValues(values)
    if type(values) ~= "table" then values = {} end
    for key in pairs(values) do
        if defaults[key] == nil then values[key] = nil end
    end
    for key, default in pairs(defaults) do
        local value = values[key]
        if strings.messageDefaults[key] then
            values[key] = strings.cleanMessage(key, value)
        elseif type(value) ~= type(default)
            or markerSettings[key] and not validMarker(value) then
            values[key] = default
        end
    end
    return values
end

local function validID(id)
    return addon.isPositiveInteger(id) and id < 2 ^ 53
end

-- Deleted IDs stay retired until the counter runs out, so other characters return to Default.
local function nextUnusedID(db)
    local id = db.nextProfileID
    if not validID(id) or db.profiles[id] then
        id = 2
        while db.profiles[id] do id = id + 1 end
    end
    if validID(id + 1) then db.nextProfileID = id + 1 end
    return id
end

local function validateProfiles(db)
    if type(db.profiles) ~= "table" then db.profiles = {} end
    local profiles, ids = db.profiles, {}
    local nextID = validID(db.nextProfileID) and db.nextProfileID or 2
    if type(profiles[1]) ~= "table" then profiles[1] = {} end
    profiles[1].name = L.defaultProfile
    for id, profile in pairs(profiles) do
        if validID(id) and type(profile) == "table" then
            ids[#ids + 1] = id
            if validID(id + 1) then nextID = math.max(nextID, id + 1) end
            profile.values = validateValues(profile.values)
        else
            profiles[id] = nil
        end
    end
    db.nextProfileID = nextID
    table.sort(ids)
    local used, unnamed = {}, {}
    for _, id in ipairs(ids) do
        local name = normalizeName(profiles[id].name)
        if name and not used[name:lower()] then
            profiles[id].name, used[name:lower()] = name, true
        else
            unnamed[#unnamed + 1] = id
        end
    end
    local number = 0
    for _, id in ipairs(unnamed) do
        local name
        repeat
            number = number + 1
            name = L.recoveredProfile:format(number)
        until not used[name:lower()]
        profiles[id].name, used[name:lower()] = name, true
    end
end

local function selectProfile(id)
    addon.character.profileID = id
    addon.profile = HoldThePullDB.profiles[id].values
end

local function load()
    local db = HoldThePullDB
    local fresh = type(db) ~= "table" or next(db) == nil
    if fresh or db.settingsVersion ~= 130 then
        if type(db) ~= "table" then db = {} end
        for key in pairs(db) do db[key] = nil end
        db.settingsVersion = 130
        HoldThePullDB, HoldThePullCharDB = db, nil
    elseif type(db.profilesVersion) == "number" and db.profilesVersion > 1 then
        strings.localMessage(L.newerProfiles)
        return nil
    end
    if db.profilesVersion == nil then
        local values = {}
        for key in pairs(defaults) do values[key] = db[key] end
        db.profiles, db.nextProfileID = { [1] = { values = values } }, 2
    end
    for key in pairs(defaults) do db[key] = nil end
    db.enabled, db.watchedSpell, db.profileID = nil, nil, nil
    validateProfiles(db)
    db.profilesVersion = 1
    if type(db.showWhatsNew) ~= "boolean" then db.showWhatsNew = true end
    if type(db.showCompartment) ~= "boolean" then db.showCompartment = true end
    if type(db.seenVersions) ~= "table" then db.seenVersions = {} end
    if type(db.minimap) ~= "table" then db.minimap = {} end
    local minimap = db.minimap
    minimap.hide = minimap.hide == true
    local position = minimap.minimapPos
    if type(position) ~= "number" or position ~= position or math.abs(position) == math.huge then
        minimap.minimapPos = nil
    end

    local character = type(HoldThePullCharDB) == "table" and HoldThePullCharDB or {}
    character.enabled = character.enabled ~= false
    if type(character.watchedSpell) ~= "string" then character.watchedSpell = "" end
    HoldThePullCharDB, addon.character = character, character
    local id = character.profileID
    selectProfile(validID(id) and db.profiles[id] and id or 1)
    return fresh
end

local outgoingMana = { announceOutOfMana = true, outOfManaMessage = true, ownMana = true, shareMana = true }
local function available(key)
    return not outgoingMana[key] or addon.power.canWatch()
end

local function allowed(id)
    if addon.access.inCombat() then
        strings.localMessage(L.profileCombat)
        return false
    end
    return id == addon.character.profileID and HoldThePullDB.profiles[id] ~= nil
end

local function replace(id)
    StaticPopup_Hide("HOLDTHEPULL_PROFILE_NEW")
    StaticPopup_Hide("HOLDTHEPULL_PROFILE_RENAME")
    StaticPopup_Hide("HOLDTHEPULL_PROFILE_DELETE")
    StaticPopup_Hide("HOLDTHEPULL_PROFILE_RESET")
    addon.discardMessageDrafts()
    addon.runtime.profileChanged(false)
    selectProfile(id)
    addon.settings.refresh()
end

local function switch(id)
    if not allowed(addon.character.profileID) or not HoldThePullDB.profiles[id] then return false end
    if id ~= addon.character.profileID then
        addon.settings.save()
        replace(id)
    end
    return true
end

local function create(id, text)
    if not allowed(id) then return false end
    local name, problem = validateName(text)
    if not name then return false, problem end
    addon.settings.save()
    local db, values = HoldThePullDB, {}
    for key in pairs(defaults) do values[key] = addon.profile[key] end
    local newID = nextUnusedID(db)
    db.profiles[newID] = { name = name, values = values }
    replace(newID)
    return true
end

local function rename(id, text)
    if not allowed(id) or id == 1 then return false end
    local name, problem = validateName(text, id)
    if not name then return false, problem end
    StaticPopup_Hide("HOLDTHEPULL_PROFILE_DELETE")
    StaticPopup_Hide("HOLDTHEPULL_PROFILE_RESET")
    HoldThePullDB.profiles[id].name = name
    addon.settings.refreshProfileList()
    return true
end

local function delete(id)
    if not allowed(id) or id == 1 then return false end
    HoldThePullDB.profiles[id] = nil
    replace(1)
    return true
end

local function reset(id, tab)
    if not allowed(id) then return false end
    if tab == "general" then
        strings.localMessage(L.profileResetHint)
        return true
    end
    local manual = not tab
    if tab == "all" then tab = nil end
    if not tab or tab == "breaks" then addon.discardMessageDrafts() end
    if tab ~= "extras" then addon.runtime.profileChanged(manual) end
    for key, default in pairs(defaults) do
        if (not tab or tabs[key] == tab) and available(key) then addon.profile[key] = default end
    end
    addon.settings.refresh(tab)
    return true
end

addon.profiles = {
    markerSettings = markerSettings, validMarker = validMarker,
    load = load, validateName = validateName, tabs = tabs, available = available, allowed = allowed,
    switch = switch, create = create, rename = rename, delete = delete, reset = reset,
}
