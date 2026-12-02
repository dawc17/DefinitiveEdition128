local sf2 = require("sf2")

-- DE128's words are Eclipse's own English text (localizations/eng.toml in the game), under
-- the game's keys, so one file holds every line. get() gives the text handle that
-- registration fields take; key() checks the key exists and gives the plain key that battle,
-- opponent and forge fields take; read() gives the words themselves.
local text = {}

function text.get(key)
    return sf2.text.get("core:localization/" .. key)
end

function text.key(key)
    text.get(key)
    return key
end

-- The words in the current language. Read when they are shown, not kept from loading: the
-- player can change the language after mods load.
function text.read(key)
    return sf2.text.read(text.get(key))
end

-- Tables whose fields hold words (text.live), rewritten in the player's language by refresh.
-- (Mod Lua has no metatables, so the words are plain fields.)
local live = {}

-- Fills `base` (or a new table) with words: fields maps a field name to a key, checked while
-- loading. Other fields of `base` stay as they are. text.refresh keeps them in the player's language.
function text.live(fields, base)
    local entry = { base = base or {}, handles = {} }
    for field, key in pairs(fields) do
        entry.handles[field] = text.get(key)
        entry.base[field] = sf2.text.read(entry.handles[field])
    end
    live[#live + 1] = entry
    return entry.base
end

-- Rewrites every text.live field in the current language. Call it before building a screen:
-- the player can change the language after mods load.
function text.refresh()
    for _, entry in ipairs(live) do
        for field, handle in pairs(entry.handles) do entry.base[field] = sf2.text.read(handle) end
    end
end

-- Registers a copy of a game text under the mod's own id in every language the game offers.
local function register_all(id, key, change)
    local source, handle = text.get(key), nil
    for _, language in ipairs(sf2.text.languages()) do
        local value = sf2.text.read(source, language)
        handle = sf2.text.register { id = id, language = language, value = change and change(value) or value }
    end
    return handle
end

-- Items and perks must name text the mod owns: this registers the game text under the
-- mod's own id, read while loading (so edits to eng.toml show after a restart). `change`, if
-- given, turns each language's words into the text registered.
function text.own(id, key, change)
    return register_all(id, key, change)
end

-- A game text with its {0} filled in and the original %% escapes resolved, registered under
-- this mod's own id (for texts the game keeps as one template for several ranks).
function text.fill(id, key, value)
    return register_all(id, key, function(words)
        return (words:gsub("{0}", tostring(value)):gsub("%%%%", "%%"))
    end)
end

return text
