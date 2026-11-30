local _, ns = ...

-- English sentence is the key. A missing line stays English.
-- enGB and any locale without a catalog use the English source.
-- Secret values are never looked up.
ns.localeTables = {}

function ns.RegisterLocale(code, catalog)
    if type(code) ~= "string" or type(catalog) ~= "table" then
        return
    end
    ns.localeTables[code] = catalog
end

local function activeCatalog()
    local loc = GetLocale()
    if type(loc) ~= "string" or loc == "" or loc == "enUS" or loc == "enGB" then
        return nil
    end
    local cat = ns.localeTables[loc]
    if type(cat) ~= "table" then
        return nil
    end
    return cat
end

function ns.L(english)
    if type(issecretvalue) == "function" and issecretvalue(english) then
        return english
    end
    if type(english) ~= "string" or english == "" then
        return english
    end
    local cat = activeCatalog()
    if not cat then
        return english
    end
    local value = cat[english]
    if type(value) ~= "string" or value == "" then
        return english
    end
    return value
end

function ns.Lf(english, ...)
    local text = ns.L(english)
    if type(text) ~= "string" then
        return text
    end
    if select("#", ...) == 0 then
        return text
    end
    return string.format(text, ...)
end

function ns.Print(english)
    print("|cff0cd29fWhisperwell:|r " .. ns.L(english))
end
