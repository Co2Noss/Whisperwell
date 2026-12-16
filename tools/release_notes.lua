-- Build GitHub/CurseForge release notes from the in-game Changes page.
-- Lua 5.1. Prints markdown for the current version only.

local function scriptDir()
    local src = debug.getinfo(1, "S").source
    if string.sub(src, 1, 1) == "@" then
        src = string.sub(src, 2)
    end
    return string.match(src, "^(.*)[/\\][^/\\]+$") or "."
end

local function loadChanges()
    local ns = {}
    local path = scriptDir() .. "/../Whisperwell/Changes.lua"
    local chunk, err = loadfile(path)
    if not chunk then
        error(err)
    end
    chunk("Whisperwell", ns)
    return ns
end

local function add(lines, text)
    lines[#lines + 1] = text
end

function WhisperwellReleaseNotes(entry)
    local lines = {}
    add(lines, "## Whisperwell " .. tostring(entry.version or ""))
    add(lines, "")
    if type(entry.tag) == "string" and entry.tag ~= "" then
        add(lines, entry.tag)
        add(lines, "")
    end
    local feats = type(entry.features) == "table" and entry.features or {}
    local fixes = type(entry.fixes) == "table" and entry.fixes or {}
    if #feats > 0 then
        add(lines, "### ADDITIONAL FEATURES")
        add(lines, "")
        for i = 1, #feats do
            local feat = feats[i]
            add(lines, "**" .. tostring(feat.title or "") .. "**")
            if type(feat.desc) == "string" and feat.desc ~= "" then
                add(lines, "")
                add(lines, feat.desc)
            end
            add(lines, "")
        end
    end
    if #fixes > 0 then
        add(lines, "### BUG FIXES")
        add(lines, "")
        for i = 1, #fixes do
            add(lines, "- " .. tostring(fixes[i]))
        end
        add(lines, "")
    end
    if #feats == 0 and #fixes == 0 and type(entry.notes) == "table" then
        for i = 1, #entry.notes do
            add(lines, "- " .. tostring(entry.notes[i]))
        end
        add(lines, "")
    end
    return table.concat(lines, "\n")
end

local invoked = arg and arg[0] and string.find(arg[0], "release_notes", 1, true)
if invoked then
    local ns = loadChanges()
    local entry = ns.CHANGES and ns.CHANGES[1]
    if type(entry) ~= "table" or entry.version ~= ns.VERSION then
        io.stderr:write("Current changelog entry does not match the build version.\n")
        os.exit(1)
    end
    io.write(WhisperwellReleaseNotes(entry))
end
