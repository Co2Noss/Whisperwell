local _, ns = ...

-- Lightweight Tab-to-complete engine for the reply EditBox.
-- Draws from a curated WoW retail vocabulary plus locally learned frequent words
-- stored in WhisperwellDB.vocab (capped at MAX_LEARNED entries).

ns.Complete = {}

local MAX_LEARNED = 250

local PHRASES = {
    "on my way",
    "one sec",
    "thanks for the group!",
    "thanks for the invite!",
    "inv please",
    "summon please",
    "need lust",
    "ready check",
    "good luck!",
    "be right back",
    "good game!",
    "still need one?",
    "what key?",
    "on my alt",
    "crafting now",
    "sending order",
    "port please",
    "nice run!",
}

local WORDS = {
    "achievement", "affix", "alchemy", "alliance", "arena", "auction",
    "battleground", "blacksmithing", "bloodlust", "boss", "brb", "bress",
    "character", "commission", "cooldown", "crafting", "crest",
    "damage", "delve", "discord", "dungeon",
    "enchanting", "engineering", "enrage",
    "flask", "food", "friend",
    "guild", "gear", "group",
    "healer", "hearthstone", "heroic", "heroism", "horde", "housing",
    "ilvl", "inscription", "intermission", "interrupt", "invite",
    "jewelcrafting",
    "keystone", "kick",
    "leatherworking", "legendary", "loot", "lust",
    "macro", "mailbox", "materials", "midnight", "mining", "mythic",
    "normal",
    "party", "phase", "please", "portal", "potion", "profession", "pull",
    "quest", "queue",
    "raid", "ready", "reagent", "recraft", "repair", "rez", "roster", "run",
    "shaman", "silvermoon", "socket", "soothe", "stack", "summon", "sunwell",
    "tailoring", "talent", "tank", "thanks", "tier", "timer", "trinket",
    "upgrade",
    "vault", "vendor",
    "warband", "warlock", "whisper", "wipe", "world",
}

local function vocabTable()
    if type(WhisperwellDB) ~= "table" then
        return nil
    end
    if type(WhisperwellDB.vocab) ~= "table" then
        WhisperwellDB.vocab = {}
    end
    return WhisperwellDB.vocab
end

local function ignoreTable()
    if type(WhisperwellDB) ~= "table" then
        return nil
    end
    if type(WhisperwellDB.vocabIgnore) ~= "table" then
        WhisperwellDB.vocabIgnore = {}
    end
    return WhisperwellDB.vocabIgnore
end

local function normalizeWord(word)
    if type(word) ~= "string" then
        return nil
    end
    local trimmed = string.match(word, "^%s*(.-)%s*$")
    if not trimmed or #trimmed < 2 then
        return nil
    end
    local lo = string.lower(trimmed)
    if not string.match(lo, "^[a-z0-9'%-]+$") then
        return nil
    end
    return lo
end

function ns.Complete.LearnedList()
    local out = {}
    local vocab = vocabTable()
    if not vocab then
        return out
    end
    for k, count in pairs(vocab) do
        if type(k) == "string" and k ~= "" then
            out[#out + 1] = { word = k, count = tonumber(count) or 0 }
        end
    end
    table.sort(out, function(a, b)
        if a.count ~= b.count then
            return a.count > b.count
        end
        return a.word < b.word
    end)
    return out
end

function ns.Complete.RemoveLearned(word)
    local vocab = vocabTable()
    if not vocab or type(word) ~= "string" then
        return
    end
    local lo = string.lower(string.match(word, "^%s*(.-)%s*$") or "")
    if lo ~= "" then
        vocab[lo] = nil
    end
end

function ns.Complete.ClearLearned()
    if type(WhisperwellDB) ~= "table" then
        return
    end
    WhisperwellDB.vocab = {}
end

function ns.Complete.IgnoredList()
    local out = {}
    local ign = ignoreTable()
    if not ign then
        return out
    end
    for k, v in pairs(ign) do
        if v and type(k) == "string" and k ~= "" then
            out[#out + 1] = k
        end
    end
    table.sort(out)
    return out
end

function ns.Complete.IgnoreWord(word)
    local lo = normalizeWord(word)
    if not lo then
        return false
    end
    local ign = ignoreTable()
    if not ign then
        return false
    end
    ign[lo] = true
    local vocab = vocabTable()
    if vocab then
        vocab[lo] = nil
    end
    return true
end

function ns.Complete.UnignoreWord(word)
    local ign = ignoreTable()
    if not ign or type(word) ~= "string" then
        return
    end
    local lo = string.lower(string.match(word, "^%s*(.-)%s*$") or "")
    if lo ~= "" then
        ign[lo] = nil
    end
end

local function phraseIgnored(p, ign)
    if not ign then
        return false
    end
    if ign[p] then
        return true
    end
    local first = string.match(p, "^([a-z0-9'%-]+)")
    if first and ign[first] then
        return true
    end
    local last = string.match(p, "([a-z0-9'%-]+)[!?%.]*$")
    if last and ign[last] then
        return true
    end
    return false
end

local function pruneVocab(vocab)
    local keys = {}
    for k in pairs(vocab) do
        keys[#keys + 1] = k
    end
    if #keys <= MAX_LEARNED then
        return
    end
    table.sort(keys, function(a, b)
        local ca, cb = tonumber(vocab[a]) or 0, tonumber(vocab[b]) or 0
        if ca ~= cb then
            return ca < cb
        end
        return a < b
    end)
    local drop = #keys - MAX_LEARNED
    for i = 1, drop do
        vocab[keys[i]] = nil
    end
end

function ns.Complete.Learn(text)
    if type(text) ~= "string" or text == "" then
        return
    end
    if ns.Setting and ns.Setting("autocomplete") == false then
        return
    end
    local vocab = vocabTable()
    if not vocab then
        return
    end
    local ign = ignoreTable()
    -- Strip WoW hyperlinks and URLs before tokenizing.
    local clean = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    clean = string.gsub(clean, "|H.-|h(.-)|h", " ")
    clean = string.gsub(clean, "|r", "")
    clean = string.gsub(clean, "https?://%S+", " ")
    local added = false
    for word in string.gmatch(clean, "[A-Za-z][A-Za-z']+") do
        local lo = string.lower(word)
        if #lo >= 4 and #lo <= 24 and not (ign and ign[lo]) then
            vocab[lo] = (tonumber(vocab[lo]) or 0) + 1
            added = true
        end
    end
    if added then
        pruneVocab(vocab)
    end
end

-- Returns the remaining suffix to complete `text`, or nil if no match.
function ns.Complete.Suggest(text)
    if type(text) ~= "string" or #text < 2 then
        return nil
    end
    if ns.Setting and ns.Setting("autocomplete") == false then
        return nil
    end
    -- Do not suggest while typing a slash command.
    if string.sub(text, 1, 1) == "/" then
        return nil
    end

    local ign = ignoreTable()
    local lowerFull = string.lower(text)
    -- 1. Full-line prefix match against curated retail phrases (works with trailing space).
    for i = 1, #PHRASES do
        local p = PHRASES[i]
        if #p > #lowerFull and string.sub(p, 1, #lowerFull) == lowerFull and not phraseIgnored(p, ign) then
            return string.sub(p, #lowerFull + 1)
        end
    end

    if string.match(text, "%s$") then
        return nil
    end

    -- 2. Last word match against learned vocabulary (highest frequency first),
    --    then curated WoW words.
    local word = string.match(text, "([A-Za-z][A-Za-z']*)$")
    if not word or #word < 2 then
        return nil
    end
    local lo = string.lower(word)
    local vocab = vocabTable()
    if vocab then
        local bestWord, bestCount = nil, -1
        for k, count in pairs(vocab) do
            if type(k) == "string" and #k > #lo and string.sub(k, 1, #lo) == lo and not (ign and ign[k]) then
                local n = tonumber(count) or 0
                if n > bestCount or (n == bestCount and (not bestWord or k < bestWord)) then
                    bestWord = k
                    bestCount = n
                end
            end
        end
        if bestWord then
            return string.sub(bestWord, #lo + 1)
        end
    end

    for i = 1, #WORDS do
        local w = WORDS[i]
        if #w > #lo and string.sub(w, 1, #lo) == lo and not (ign and ign[w]) then
            return string.sub(w, #lo + 1)
        end
    end
    return nil
end
