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

-- UTF-8 for C1 controls, soft hyphens, fillers, joiners, line separators, text direction marks, variation
-- selectors, tags, annotation/shorthand/music controls, reserved invisible characters and the blank Braille pattern.
local hiddenCharacters = { "\194[\128-\159]", "\194\173", "\205\143", "\216\156", "\225\133[\159\160]",
    "\225\158[\180\181]", "\225\160[\139-\143]", "\226\128[\139-\143]",
    "\226\128[\168-\174]", "\226\129[\160-\175]", "\226\160\128", "\227\133\164",
    "\239\184[\128-\143]", "\239\187\191", "\239\190\160", "\243\160[\128-\191]",
    "\239\191[\176-\187]", "\240\155\178[\160-\163]", "\240\157\133[\179-\186]" }
local wideSpaces = { "\194\160", "\225\154\128", "\226\128[\128-\138]", "\226\128\175", "\226\129\159",
    "\227\128\128" }

local function normalizeName(text)
    if type(text) ~= "string" or text:find("[%z\1-\31\127|]")
        or text:gsub("[\128-\255]+", strings.cleanUTF8) ~= text then
        return nil, L.profileNameInvalid
    end
    for _, pattern in ipairs(hiddenCharacters) do
        if text:find(pattern) then return nil, L.profileNameInvalid end
    end
    for _, pattern in ipairs(wideSpaces) do text = text:gsub(pattern, " ") end
    local first, last = 1, #text
    while first <= last and text:byte(first) == 32 do first = first + 1 end
    while last >= first and text:byte(last) == 32 do last = last - 1 end
    if first > last then return nil, L.profileNameRequired end
    text = text:sub(first, last):gsub(" +", " ")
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

local lastID = 2 ^ 53 - 1
local function validID(id)
    return addon.isPositiveInteger(id) and id <= lastID
end

local function firstFreeID(profiles)
    local id = 2
    while profiles[id] do id = id + 1 end
    return id
end

local function nextUnusedID(db)
    local id = db.profileIDsExhausted and firstFreeID(db.profiles) or db.nextProfileID
    if id == lastID then db.profileIDsExhausted = true else db.nextProfileID = id + 1 end
    return id
end

-- IDs can repeat once the counter runs out. Generations do not while the saved count is intact, so a
-- character whose profile was deleted returns to Default. They count in decimal text with no upper limit.
local function validGeneration(generation)
    return type(generation) == "string"
        and (generation:find("^[1-9]%d*$") ~= nil or generation:find("^[1-9]%d*:[1-9]%d*$") ~= nil)
end

local function incrementDigits(digits)
    local index = #digits
    while index > 0 and digits:byte(index) == 57 do index = index - 1 end
    local zeros = ("0"):rep(#digits - index)
    if index == 0 then return "1" .. zeros end
    return digits:sub(1, index - 1) .. string.char(digits:byte(index) + 1) .. zeros
end

local function generationAfter(generation)
    local colon = generation:find(":", 1, true)
    if colon then return generation:sub(1, colon) .. incrementDigits(generation:sub(colon + 1)) end
    return incrementDigits(generation)
end

local function laterDigits(first, second)
    if #first ~= #second then return #first > #second end
    return first > second
end

local function laterGeneration(first, second)
    local firstColon, secondColon = first:find(":", 1, true), second:find(":", 1, true)
    if not firstColon and not secondColon then return laterDigits(first, second) end
    if not firstColon or not secondColon then return firstColon ~= nil end
    local firstStamp, secondStamp = first:sub(1, firstColon - 1), second:sub(1, secondColon - 1)
    if firstStamp ~= secondStamp then return laterDigits(firstStamp, secondStamp) end
    return laterDigits(first:sub(firstColon + 1), second:sub(secondColon + 1))
end

local function validateProfiles(db)
    if type(db.profiles) ~= "table" then db.profiles = {} end
    local profiles, ids = db.profiles, {}
    local nextID = validID(db.nextProfileID) and db.nextProfileID or 2
    local exhausted = db.profileIDsExhausted == true
        or type(db.nextProfileID) == "number" and db.nextProfileID > lastID
    local generation = validGeneration(db.profileGeneration) and db.profileGeneration
    local maxGeneration
    local damaged = {}
    if type(profiles[1]) ~= "table" then profiles[1] = {} end
    profiles[1].name = L.defaultProfile
    for id, profile in pairs(profiles) do
        if validID(id) and type(profile) == "table" then
            ids[#ids + 1] = id
            if id < lastID then nextID = math.max(nextID, id + 1) end
            if id == 1 then
                profile.generation = nil
            elseif not validGeneration(profile.generation) then
                if profile.generation ~= nil then damaged[id] = profile end
            elseif not maxGeneration or laterGeneration(profile.generation, maxGeneration) then
                maxGeneration = profile.generation
            end
            profile.values = validateValues(profile.values)
        else
            profiles[id] = nil
        end
    end
    -- If the count is lost or stale, start from the server time to avoid repeating deleted generations.
    if not generation or maxGeneration and not laterGeneration(generation, maxGeneration) then
        generation = ("%d:1"):format(GetServerTime())
        if maxGeneration and not laterGeneration(generation, maxGeneration) then
            generation = generationAfter(maxGeneration)
        end
    end
    for _, profile in pairs(damaged) do
        profile.generation, generation = generation, generationAfter(generation)
    end
    db.profileIDsExhausted = (exhausted or profiles[lastID] ~= nil) or nil
    db.nextProfileID = db.profileIDsExhausted and firstFreeID(profiles) or nextID
    db.profileGeneration = generation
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
    return damaged
end

local function selectProfile(id)
    local profile = HoldThePullDB.profiles[id]
    addon.character.profileID, addon.character.profileGeneration = id, profile.generation
    addon.profile = profile.values
end

local function newerThan(version, supported)
    return type(version) == "number" and version > supported
end

local function hasSavedProfile(profiles)
    if type(profiles) ~= "table" then return false end
    for id, profile in pairs(profiles) do
        if validID(id) and type(profile) == "table" and type(profile.values) == "table" then return true end
    end
    return false
end

local function load()
    local db = HoldThePullDB
    if type(db) == "table" and (newerThan(db.settingsVersion, 130) or newerThan(db.profilesVersion, 1)) then
        strings.localMessage(L.newerProfiles)
        return nil
    end
    local savedCharacter = HoldThePullCharDB
    local fresh = type(db) ~= "table" or next(db) == nil
    if fresh or db.settingsVersion ~= 130 then
        if type(db) ~= "table" then db = {} end
        for key in pairs(db) do db[key] = nil end
        db.settingsVersion = 130
        HoldThePullDB, HoldThePullCharDB = db, nil
    end
    if db.profilesVersion ~= 1 and not hasSavedProfile(db.profiles) then
        local hadProfiles = db.profiles ~= nil or db.profilesVersion ~= nil
            or db.nextProfileID ~= nil or db.profileGeneration ~= nil or db.profileIDsExhausted ~= nil
            or type(savedCharacter) == "table"
                and (savedCharacter.profileID ~= nil or savedCharacter.profileGeneration ~= nil)
        local values = {}
        for key in pairs(defaults) do values[key] = db[key] end
        db.profiles = { [1] = { values = values } }
        if not hadProfiles then db.profileGeneration = "1" end
    end
    for key in pairs(defaults) do db[key] = nil end
    db.enabled, db.watchedSpell, db.profileID = nil, nil, nil
    local damaged = validateProfiles(db)
    db.profilesVersion = 1
    if type(db.showWhatsNew) ~= "boolean" then db.showWhatsNew = true end
    if type(db.showCompartment) ~= "boolean" then db.showCompartment = true end
    if type(db.seenVersions) ~= "table" then db.seenVersions = {} end
    for version, seen in pairs(db.seenVersions) do
        if type(version) ~= "string" or seen ~= true then db.seenVersions[version] = nil end
    end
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
    local profile = validID(id) and db.profiles[id]
    if not profile or damaged[id] or id ~= 1 and profile.generation ~= character.profileGeneration then id = 1 end
    selectProfile(id)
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

local function replace(prepare)
    addon.runtime.profileChanged(false)
    local id, afterSelect = prepare()
    StaticPopup_Hide("HOLDTHEPULL_PROFILE_NEW")
    StaticPopup_Hide("HOLDTHEPULL_PROFILE_RENAME")
    StaticPopup_Hide("HOLDTHEPULL_PROFILE_DELETE")
    StaticPopup_Hide("HOLDTHEPULL_PROFILE_RESET")
    addon.discardMessageDrafts()
    selectProfile(id)
    if afterSelect then afterSelect() end
    addon.settings.refresh()
end

local function switch(id)
    if not allowed(addon.character.profileID) or not HoldThePullDB.profiles[id] then return false end
    if id ~= addon.character.profileID then
        replace(function()
            addon.settings.save()
            return id
        end)
    end
    return true
end

local function create(id, text)
    if not allowed(id) then return false end
    local name, problem = validateName(text)
    if not name then return false, problem end
    replace(function()
        addon.settings.save()
        local db, values = HoldThePullDB, {}
        for key in pairs(defaults) do values[key] = addon.profile[key] end
        local newID = nextUnusedID(db)
        db.profiles[newID] = { name = name, values = values, generation = db.profileGeneration }
        db.profileGeneration = generationAfter(db.profileGeneration)
        return newID
    end)
    return true
end

local function rename(id, text)
    if not allowed(id) or id == 1 then return false end
    local name, problem = validateName(text, id)
    if not name then return false, problem end
    StaticPopup_Hide("HOLDTHEPULL_PROFILE_NEW")
    StaticPopup_Hide("HOLDTHEPULL_PROFILE_DELETE")
    StaticPopup_Hide("HOLDTHEPULL_PROFILE_RESET")
    HoldThePullDB.profiles[id].name = name
    addon.settings.refreshProfileList()
    return true
end

local function delete(id)
    if not allowed(id) or id == 1 then return false end
    replace(function()
        return 1, function() HoldThePullDB.profiles[id] = nil end
    end)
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
    if tab ~= "extras" then addon.runtime.profileChanged(manual) end
    if not tab or tab == "breaks" then addon.discardMessageDrafts() end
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
