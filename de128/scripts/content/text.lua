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

-- A table whose fields read their words when used: fields maps a field name to a key, checked
-- while loading. Other fields of `base` stay plain values.
function text.live(fields, base)
    local handles = {}
    for field, key in pairs(fields) do handles[field] = text.get(key) end
    return setmetatable(base or {}, { __index = function(_, field)
        local handle = handles[field]
        return handle and sf2.text.read(handle) or nil
    end })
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
