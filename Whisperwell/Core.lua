local addonName, ns = ...

ns.ADDON = addonName
ns.AWAY_GAP = 900
ns.DEFAULTS = {
    side = "right",
    grow = "right",
    flyout = "right",
    cardWidth = 280,
    cardHeight = 220,
    preview = true,
    maxTiles = 6,
    maxConvos = 30,
    maxLines = 80,
    awayOn = false,
    awayText = "I'm away right now. I'll get back to you soon.",
    look = "match",
    theme = "AUTO",
    font = "__global",
    messageSize = 12,
    nameSize = 14,
    outline = "__global",
    windows = "one",
    showLogo = true,
    showSearch = true,
    showClear = true,
    hubW = 640,
    hubH = 440,
    listW = 220,
    soloW = 340,
    soloH = 380,
    clock = "24",
    soundIn = "whisper",
    soundOut = "off",
    soundInFile = "",
    soundOutFile = "",
    popOnSend = true,
    flashTaskbar = true,
    showMinimap = true,
    showStrip = true,
    showGear = true,
    minimapAngle = 45,
}

ns.convos = {}
ns.listeners = {}
ns.seq = 0
ns.awaySent = {}

function ns.Plain(v)
    if v == nil then return false end
    if type(issecretvalue) == "function" and issecretvalue(v) then return false end
    return true
end

local HOST_NAMES = { "EllesmereUI", "EUICoreStandaloneChat", "EUIStandaloneChat" }

function ns.Host()
    if type(ns.host) == "table" then
        return ns.host
    end
    for i = 1, #HOST_NAMES do
        local host = _G[HOST_NAMES[i]]
        if type(host) == "table" and type(host.RegisterPlugin) == "function" then
            ns.host = host
            return host
        end
    end
    return nil
end

local function addonOn(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name) then
        return true
    end
    if not (C_AddOns and C_AddOns.GetAddOnEnableState) then
        return false
    end
    local state = C_AddOns.GetAddOnEnableState(name)
    return type(state) == "number" and state > 0
end

local function standaloneChat()
    if addonOn("EUIStandaloneChat") then
        return true
    end
    if not (C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetAddOnInfo) then
        return false
    end
    for i = 1, C_AddOns.GetNumAddOns() do
        local name = C_AddOns.GetAddOnInfo(i)
        if type(name) == "string"
            and string.find(name, "Standalone", 1, true)
            and string.find(name, "Chat", 1, true)
            and addonOn(name) then
            return true
        end
    end
    return false
end

function ns.ChatReady()
    if ns.chatReady then
        return true
    end
    local chatAddon = addonOn("EllesmereUIChat")
    local suite = addonOn("EllesmereUI") and chatAddon
    -- A standalone Chat package keeps its own core, sometimes under the
    -- EllesmereUIChat folder and sometimes as EUIStandaloneChat.
    if suite or standaloneChat() or (chatAddon and ns.Host()) then
        ns.chatReady = true
        return true
    end
    return false
end

function ns.RequireChat()
    if ns.ChatReady() then
        return true
    end
    if not ns.toldChat then
        ns.toldChat = true
        print("|cff0cd29fWhisperwell:|r Enable EllesmereUI Chat in the suite, or install the standalone EllesmereUI Chat addon.")
    end
    return false
end

function ns.OnChange(fn)
    ns.listeners[#ns.listeners + 1] = fn
end

function ns.Fire(key, what)
    if what == "settings" and ns.Restyle then
        ns.Restyle()
    end
    for i = 1, #ns.listeners do
        ns.listeners[i](key, what)
    end
end

function ns.InitDB()
    if type(WhisperwellDB) ~= "table" then
        WhisperwellDB = {}
    end
    if type(WhisperwellDB.settings) ~= "table" then
        WhisperwellDB.settings = {}
    end
    if type(WhisperwellDB.notes) ~= "table" then
        WhisperwellDB.notes = {}
    end
    if type(WhisperwellDB.chars) ~= "table" then
        WhisperwellDB.chars = {}
    end
end

function ns.Setting(key)
    local settings = WhisperwellDB and WhisperwellDB.settings
    if settings and settings[key] ~= nil then
        return settings[key]
    end
    return ns.DEFAULTS[key]
end

function ns.SetSetting(key, value, quiet)
    ns.InitDB()
    WhisperwellDB.settings[key] = value
    if not quiet then
        ns.Fire(nil, "settings")
    end
end

function ns.PlayerGUID()
    local guid = UnitGUID("player")
    if not ns.Plain(guid) or type(guid) ~= "string" or guid == "" then
        return nil
    end
    return guid
end

function ns.RealmToken(realm)
    if not ns.Plain(realm) or type(realm) ~= "string" or realm == "" then
        realm = nil
        if type(GetNormalizedRealmName) == "function" then
            realm = GetNormalizedRealmName()
        end
        if not ns.Plain(realm) or type(realm) ~= "string" or realm == "" then
            realm = GetRealmName() or ""
        end
    end
    return (string.gsub(realm, "[%s%-]", ""))
end

-- Retail character key. "First Last" is not a character name here.
function ns.ToonKey(name)
    if not ns.Plain(name) or type(name) ~= "string" or name == "" then
        return nil
    end
    local base, realm = string.match(name, "^([^%-]+)%-(.+)$")
    if not base then
        base = name
    end
    if string.find(base, " ", 1, true) then
        return nil
    end
    if base == "" then
        return nil
    end
    realm = ns.RealmToken(realm)
    if realm == "" then
        return nil
    end
    return base .. "-" .. realm
end

-- Name-Realm of this character, same shape WIM uses for a history slot.
-- A secret unit id cannot be a saved key, so the name is preferred.
function ns.PlayerKey()
    local name, realm
    if type(UnitFullName) == "function" then
        name, realm = UnitFullName("player")
    end
    if not ns.Plain(name) or type(name) ~= "string" or name == "" then
        name = UnitName("player")
    end
    if not ns.Plain(name) or type(name) ~= "string" or name == "" then
        return ns.PlayerGUID()
    end
    if not ns.Plain(realm) or type(realm) ~= "string" or realm == "" then
        realm = nil
    end
    if realm then
        return ns.ToonKey(name .. "-" .. realm)
    end
    return ns.ToonKey(name)
end

function ns.Bucket()
    ns.InitDB()
    local id = ns.PlayerKey()
    if not id then return nil end
    local chars = WhisperwellDB.chars
    local bucket = chars[id]
    if type(bucket) ~= "table" then
        bucket = {}
        chars[id] = bucket
    end
    if type(bucket.convos) ~= "table" then
        bucket.convos = {}
    end
    return bucket, id
end

function ns.Save(c)
    if not c or c.demo then return end
    if c.bn and not ns.Plain(c.bn) then return end
    local bucket = ns.Bucket()
    if not bucket then return end
    bucket.convos[c.key] = c
end

function ns.SaveAll()
    for _, c in pairs(ns.convos) do
        ns.Save(c)
    end
end

function ns.Get(key)
    return ns.convos[key]
end

function ns.List()
    local out = {}
    for _, c in pairs(ns.convos) do
        if type(c.msgs) == "table" and #c.msgs > 0 then
            out[#out + 1] = c
        end
    end
    table.sort(out, function(a, b)
        if (a.pinned == true) ~= (b.pinned == true) then
            return a.pinned == true
        end
        return (a.at or 0) > (b.at or 0)
    end)
    return out
end

function ns.Unread()
    local n = 0
    for _, c in pairs(ns.convos) do
        n = n + (c.unread or 0)
    end
    return n
end

function ns.Note(c)
    if not c or c.bn then return nil end
    local notes = WhisperwellDB and WhisperwellDB.notes
    return notes and notes[c.name] or nil
end

function ns.SetNote(c, text)
    if not c or c.bn or c.demo then return end
    ns.InitDB()
    if type(text) ~= "string" or text == "" then
        WhisperwellDB.notes[c.name] = nil
    else
        WhisperwellDB.notes[c.name] = text
    end
    ns.Fire(c.key, "note")
end

function ns.ShortName(c, limit)
    local full = ns.DisplayName(c)
    local base = string.match(full, "^([^%-]+)") or full
    limit = limit or 8
    if limit < 1 then
        limit = 1
    end
    if string.len(base) <= limit then
        return base
    end
    if limit == 1 then
        return string.sub(base, 1, 1)
    end
    return string.sub(base, 1, limit - 1) .. "."
end

local EMOTES = {
    { ":'(", "\240\159\152\162" },
    { ":-)", "\240\159\152\138" },
    { ":-(", "\240\159\153\129" },
    { ";-)", "\240\159\152\137" },
    { ":-D", "\240\159\152\131" },
    { ":-P", "\240\159\152\155" },
    { ":-p", "\240\159\152\155" },
    { "</3", "\240\159\146\148" },
    { ":)", "\240\159\152\138" },
    { ":(", "\240\159\153\129" },
    { ";)", "\240\159\152\137" },
    { ":D", "\240\159\152\131" },
    { ":P", "\240\159\152\155" },
    { ":p", "\240\159\152\155" },
    { ":O", "\240\159\152\174" },
    { ":o", "\240\159\152\174" },
    { "xD", "\240\159\152\134" },
    { "XD", "\240\159\152\134" },
    { "<3", "\226\157\164" },
    { ":|", "\240\159\152\144" },
}

local function emoticonEdge(text, index, length)
    local before = index > 1 and string.sub(text, index - 1, index - 1) or ""
    local after = string.sub(text, index + length, index + length)
    if string.match(before, "%w") then
        return false
    end
    if string.match(after, "%w") then
        return false
    end
    return true
end

function ns.Emote(text)
    if type(text) ~= "string" or text == "" then
        return text or ""
    end
    local out = text
    for i = 1, #EMOTES do
        local token = EMOTES[i][1]
        local glyph = EMOTES[i][2]
        local startAt = 1
        local tokenLen = string.len(token)
        local glyphLen = string.len(glyph)
        while true do
            local found = string.find(out, token, startAt, true)
            if not found then
                break
            end
            if emoticonEdge(out, found, tokenLen) then
                out = string.sub(out, 1, found - 1) .. glyph .. string.sub(out, found + tokenLen)
                startAt = found + glyphLen
            else
                startAt = found + 1
            end
        end
    end
    return out
end

function ns.DisplayName(c)
    if not c then return "" end
    if c.bn then
        return c.tag or "Battle.net"
    end
    local name = c.name
    if type(name) ~= "string" or name == "" then
        return ""
    end
    local base, realm = string.match(name, "^([^%-]+)%-(.+)$")
    if not base or not realm or realm == "" then
        return name
    end
    local mine = ns.RealmToken(nil)
    if mine ~= "" and ns.RealmToken(realm) == mine then
        return base
    end
    return base .. "-" .. realm
end

function ns.ClassColor(class)
    if type(class) == "string" and class ~= "" and C_ClassColor and C_ClassColor.GetClassColor then
        local color = C_ClassColor.GetClassColor(class)
        if color and color.GetRGB then
            return color:GetRGB()
        end
        if color and color.r then
            return color.r, color.g, color.b
        end
    end
    local colors = RAID_CLASS_COLORS
    local entry = colors and class and colors[class]
    if entry then
        return entry.r, entry.g, entry.b
    end
    if ns.Accent then
        return ns.Accent()
    end
    return 12 / 255, 210 / 255, 157 / 255
end

local CLASS_ICON = {
    DEATHKNIGHT = "Interface\\AddOns\\Whisperwell\\Media\\Classes\\deathknight.tga",
    DEMONHUNTER = "Interface\\AddOns\\Whisperwell\\Media\\Classes\\demonhunter.tga",
    DRUID = "Interface\\AddOns\\Whisperwell\\Media\\Classes\\druid.tga",
    EVOKER = "Interface\\AddOns\\Whisperwell\\Media\\Classes\\evoker.tga",
    HUNTER = "Interface\\AddOns\\Whisperwell\\Media\\Classes\\hunter.tga",
    MAGE = "Interface\\AddOns\\Whisperwell\\Media\\Classes\\mage.tga",
    MONK = "Interface\\AddOns\\Whisperwell\\Media\\Classes\\monk.tga",
    PALADIN = "Interface\\AddOns\\Whisperwell\\Media\\Classes\\paladin.tga",
    PRIEST = "Interface\\AddOns\\Whisperwell\\Media\\Classes\\priest.tga",
    ROGUE = "Interface\\AddOns\\Whisperwell\\Media\\Classes\\rogue.tga",
    SHAMAN = "Interface\\AddOns\\Whisperwell\\Media\\Classes\\shaman.tga",
    WARLOCK = "Interface\\AddOns\\Whisperwell\\Media\\Classes\\warlock.tga",
    WARRIOR = "Interface\\AddOns\\Whisperwell\\Media\\Classes\\warrior.tga",
}

function ns.ApplyClassIcon(tex, class)
    if not tex then
        return false
    end
    local path = type(class) == "string" and CLASS_ICON[class]
    if path and tex.SetTexture then
        tex:SetTexCoord(0, 1, 0, 1)
        if tex.SetVertexColor then
            tex:SetVertexColor(1, 1, 1)
        end
        tex:SetTexture(path)
        tex:Show()
        return true
    end
    local atlas
    if type(class) == "string" and class ~= "" and type(GetClassAtlas) == "function" then
        local ok, result = pcall(GetClassAtlas, class)
        if ok and type(result) == "string" and result ~= "" then
            atlas = result
        end
    end
    if atlas and tex.SetAtlas then
        local ok = pcall(tex.SetAtlas, tex, atlas)
        if ok then
            tex:Show()
            return true
        end
    end
    local coords = CLASS_ICON_TCOORDS and type(class) == "string" and CLASS_ICON_TCOORDS[class]
    if coords then
        tex:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
        tex:Show()
        return true
    end
    tex:Hide()
    return false
end

local function utf8Take(text, count)
    local out = {}
    local i = 1
    local n = 0
    while i <= #text and n < count do
        local b = string.byte(text, i)
        local len = 1
        if b >= 240 then
            len = 4
        elseif b >= 224 then
            len = 3
        elseif b >= 192 then
            len = 2
        end
        out[#out + 1] = string.sub(text, i, i + len - 1)
        i = i + len
        n = n + 1
    end
    return out
end

function ns.Initials(c)
    local name
    if c.bn then
        name = c.tag
        if type(name) ~= "string" or name == "" then
            return "Bn"
        end
    else
        name = ns.DisplayName(c)
    end
    if type(name) ~= "string" or name == "" then
        return "?"
    end
    local chars = utf8Take(name, 2)
    if not chars[1] then
        return "?"
    end
    if not chars[2] then
        return chars[1]
    end
    local second = chars[2]
    if string.find(second, "^%a$") then
        second = string.lower(second)
    end
    return chars[1] .. second
end

function ns.IsOpen(key)
    if ns.Hub and ns.Hub.Showing and ns.Hub.Showing(key) then
        return true
    end
    if ns.Side and ns.Side.Showing and ns.Side.Showing(key) then
        return true
    end
    return false
end

function ns.Forget(c, quiet)
    if not c then return end
    ns.convos[c.key] = nil
    local bucket = ns.Bucket()
    if bucket and bucket.convos then
        bucket.convos[c.key] = nil
    end
    if not quiet then
        ns.Fire(c.key, "forget")
    end
end

function ns.ForgetLoose()
    for _, c in pairs(ns.List()) do
        if not c.pinned then
            ns.Forget(c, true)
        end
    end
    ns.Fire(nil, "forget")
end

local demoGen = 0

local DEMO_LINES = {
    { name = "Liriel-Area52", class = "MAGE", text = "The well is open if you want a look." },
    { name = "Thorn-Stormrage", class = "DRUID", text = "On my way. Two minutes." },
    { name = "Vesper-MoonGuard", class = "WARLOCK", text = "Did you see that beam?" },
    { name = "Kael-Silvermoon", class = "PALADIN", text = "Pin this one. I will be right there." },
    { name = "Liriel-Area52", class = "MAGE", text = "Bring the spare key." },
}

function ns.ClearDemo()
    demoGen = demoGen + 1
    local any = false
    local list = ns.List()
    for i = 1, #list do
        if list[i].demo then
            any = true
            ns.Forget(list[i], true)
        end
    end
    if any then
        ns.Fire(nil, "forget")
    end
    return any
end

function ns.PlayDemo()
    ns.ClearDemo()
    local gen = demoGen
    local function step(i)
        if gen ~= demoGen then
            return
        end
        local line = DEMO_LINES[i]
        if not line then
            return
        end
        local key = "demo:" .. line.name
        local c = ns.convos[key]
        if not c then
            c = { key = key, name = line.name, demo = true, msgs = {}, unread = 0 }
            ns.convos[key] = c
        end
        c.class = line.class
        ns.Add(c, line.text, false)
        if i < #DEMO_LINES then
            C_Timer.After(1.5, function()
                step(i + 1)
            end)
        end
    end
    print("|cff0cd29fWhisperwell:|r Demo whispers are arriving beside the chat. Nothing is saved or sent.")
    step(1)
end

function ns.Pin(c, on)
    if not c then return end
    c.pinned = on and true or nil
    ns.Save(c)
    ns.Fire(c.key, "pin")
end

function ns.Read(c)
    if c and (c.unread or 0) > 0 then
        c.unread = 0
        ns.Save(c)
        ns.Fire(c.key, "read")
    end
end

local function learnClass(c, guid)
    if not ns.Plain(guid) or type(guid) ~= "string" or guid == "" then
        return
    end
    if type(GetPlayerInfoByGUID) ~= "function" then
        return
    end
    local _, class = GetPlayerInfoByGUID(guid)
    if ns.Plain(class) and type(class) == "string" and class ~= "" then
        c.class = class
    end
end

local function trim()
    local list = ns.List()
    local keep = ns.Setting("maxConvos") or 30
    local real = 0
    for i = 1, #list do
        local c = list[i]
        if not c.demo then
            real = real + 1
            if real > keep and not c.pinned then
                ns.Forget(c, true)
            end
        end
    end
end

local function make(key, name, bn)
    local c = ns.convos[key]
    if c then
        return c
    end
    c = { key = key, name = name, bn = bn, msgs = {}, unread = 0 }
    ns.convos[key] = c
    return c
end

function ns.Add(c, text, me)
    ns.seq = ns.seq + 1
    c.at = ns.seq
    c.msgs[#c.msgs + 1] = { t = time(), me = me and true or nil, text = text }
    local cap = ns.Setting("maxLines") or 80
    while #c.msgs > cap do
        table.remove(c.msgs, 1)
    end
    if me or ns.IsOpen(c.key) then
        c.unread = 0
    else
        c.unread = (c.unread or 0) + 1
    end
    ns.Save(c)
    trim()
    if not c.demo then
        ns.PlayWhisperSound(me and "out" or "in")
        if not me then
            ns.FlashTaskbar()
        end
    end
    ns.Fire(c.key, me and "sent" or "heard")
    if me and not c.demo and ns.Setting("popOnSend") ~= false and not InCombatLockdown() then
        if ns.Hub and ns.Hub.Focus then
            ns.Hub.Focus(c.key)
        end
    end
end

local loadedId

local function adoptBucket(bucket, list)
    for key, c in pairs(bucket.convos) do
        local bnId = string.match(key, "^bn:(%d+)$")
        local forever = type(c) == "table" and type(c.name) == "string"
            and not bnId
            and string.find(c.name, " ", 1, true)
            and not string.find(c.name, "-", 1, true)
        if type(c) == "table" and type(c.msgs) == "table" and #c.msgs > 0 and type(c.name) == "string" and not forever and not ns.convos[key] then
            c.key = key
            c.demo = nil
            if bnId then
                c.bn = tonumber(bnId)
            else
                c.bn = nil
            end
            for i = 1, #c.msgs do
                local line = c.msgs[i]
                if type(line) == "table" then
                    line.hist = true
                end
            end
            ns.convos[key] = c
            list[#list + 1] = c
        elseif not ns.convos[key] then
            bucket.convos[key] = nil
        end
    end
end

function ns.Load()
    local bucket, id = ns.Bucket()
    if not bucket or not id or loadedId == id then return end
    local chars = WhisperwellDB.chars
    if loadedId and loadedId ~= id and type(chars[loadedId]) == "table" and type(chars[loadedId].convos) == "table" then
        for key, c in pairs(chars[loadedId].convos) do
            if bucket.convos[key] == nil then
                bucket.convos[key] = c
            end
        end
        chars[loadedId] = nil
    end
    local guid = ns.PlayerGUID()
    if guid and guid ~= id and type(chars[guid]) == "table" and type(chars[guid].convos) == "table" then
        for key, c in pairs(chars[guid].convos) do
            if bucket.convos[key] == nil then
                bucket.convos[key] = c
            end
        end
        chars[guid] = nil
    end
    local list = {}
    adoptBucket(bucket, list)
    table.sort(list, function(a, b)
        return (a.at or 0) < (b.at or 0)
    end)
    for i = 1, #list do
        ns.seq = ns.seq + 1
        list[i].at = ns.seq
    end
    loadedId = id
    ns.SaveAll()
end

local function battleTag(id)
    if not (C_BattleNet and C_BattleNet.GetAccountInfoByID) then
        return nil
    end
    local info = C_BattleNet.GetAccountInfoByID(id)
    if type(info) ~= "table" then
        return nil
    end
    local tag = info.battleTag
    if not ns.Plain(tag) or type(tag) ~= "string" then
        return nil
    end
    return string.match(tag, "^[^#]+")
end

local toldLocked = false

function ns.Locked()
    return C_ChatInfo and type(C_ChatInfo.InChatMessagingLockdown) == "function"
        and C_ChatInfo.InChatMessagingLockdown() == true
end

function ns.Send(c, text)
    if not c or type(text) ~= "string" then
        return false
    end
    text = string.match(text, "^%s*(.-)%s*$")
    if not text or text == "" then
        return false
    end
    if c.demo then
        print("|cff0cd29fWhisperwell:|r That conversation is a demo. Nothing was sent.")
        return false
    end
    if ns.Locked() then
        if not toldLocked then
            toldLocked = true
            print("|cff0cd29fWhisperwell:|r Chat is locked during this fight. Whispers can be sent again after it.")
        end
        return false
    end
    if c.bn then
        if not (C_BattleNet and C_BattleNet.SendWhisper) then
            return false
        end
        C_BattleNet.SendWhisper(c.bn, text)
    else
        C_ChatInfo.SendChatMessage(text, "WHISPER", nil, c.name)
    end
    ns.awaySent[c.key] = GetTime()
    return true
end

local function awayNow()
    local afk = UnitIsAFK("player")
    if not ns.Plain(afk) then
        return false
    end
    return afk == true
end

local function maybeAway(c)
    if not ns.Setting("awayOn") or not awayNow() then
        return
    end
    local now = GetTime()
    local last = ns.awaySent[c.key]
    if last and now - last < ns.AWAY_GAP then
        return
    end
    local text = ns.Setting("awayText")
    if type(text) ~= "string" or text == "" then
        text = ns.DEFAULTS.awayText
    end
    ns.Send(c, text)
end

local function heard(event, ...)
    local text = select(1, ...)
    if not ns.Plain(text) or type(text) ~= "string" or text == "" then
        return
    end
    local me = event == "CHAT_MSG_WHISPER_INFORM" or event == "CHAT_MSG_BN_WHISPER_INFORM"
    local c
    if event == "CHAT_MSG_BN_WHISPER" or event == "CHAT_MSG_BN_WHISPER_INFORM" then
        local id = select(13, ...)
        if not ns.Plain(id) or type(id) ~= "number" then
            return
        end
        local tag = battleTag(id)
        c = make("bn:" .. id, tag or "Battle.net", id)
        if tag then
            c.tag = tag
            c.name = tag
        end
    else
        local sender = select(2, ...)
        local key = ns.ToonKey(sender)
        if not key then
            return
        end
        c = make(key, key, nil)
        learnClass(c, select(12, ...))
    end
    ns.Add(c, text, me)
    if me then
        ns.awaySent[c.key] = GetTime()
    else
        maybeAway(c)
    end
end

local function hideFromChat(_, _, text)
    if not ns.Plain(text) or type(text) ~= "string" or text == "" then
        return false
    end
    return true
end

local function addChatFilter(event, fn)
    if ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter then
        ChatFrameUtil.AddMessageEventFilter(event, fn)
    end
    if ChatFrame_AddMessageEventFilter and ChatFrame_AddMessageEventFilter ~= (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) then
        ChatFrame_AddMessageEventFilter(event, fn)
    end
end

function ns.Listen()
    if ns.listening then return end
    ns.listening = true
    local frame = ns.eventFrame
    for _, event in ipairs({
        "CHAT_MSG_WHISPER",
        "CHAT_MSG_WHISPER_INFORM",
        "CHAT_MSG_BN_WHISPER",
        "CHAT_MSG_BN_WHISPER_INFORM",
    }) do
        frame:RegisterEvent(event)
        addChatFilter(event, hideFromChat)
    end
    ns.OnChatEvent = heard
end

function ns.Invite(c)
    if not c or c.bn or c.demo or type(c.name) ~= "string" then
        return
    end
    if C_PartyInfo and C_PartyInfo.InviteUnit then
        C_PartyInfo.InviteUnit(c.name)
    end
end

function ns.Ignore(c)
    if not c or c.bn or c.demo or type(c.name) ~= "string" then
        return
    end
    if C_FriendList and C_FriendList.AddOrDelIgnore then
        C_FriendList.AddOrDelIgnore(c.name)
    end
end

function ns.ShowTip(owner, c)
    if not c then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local r, g, b = ns.ClassColor(c.class)
    GameTooltip:SetText(ns.DisplayName(c), r, g, b)
    local note = ns.Note(c)
    if type(note) == "string" and note ~= "" then
        GameTooltip:AddLine(note, 0.8, 0.8, 0.8, true)
    end
    local last = c.msgs[#c.msgs]
    if last and type(last.text) == "string" then
        local prefix = last.me and "You: " or ""
        GameTooltip:AddLine(prefix .. ns.Emote(last.text), 1, 1, 1, true)
    end
    GameTooltip:AddLine("Click to open. Right-click for more.", 0.6, 0.6, 0.6, true)
    GameTooltip:SetFrameStrata("TOOLTIP")
    GameTooltip:Show()
end

local function soundPath(path, fallback)
    if type(path) ~= "string" or path == "" then
        path = fallback or ""
    end
    path = string.gsub(path, "/", "\\")
    path = string.match(path, "^%s*(.-)%s*$") or ""
    if path == "" then
        return nil
    end
    if not string.find(path, "\\", 1, true) then
        path = "Interface\\AddOns\\Whisperwell\\Sounds\\" .. path
    end
    return path
end

function ns.PlayFile(path, fallback)
    path = soundPath(path, fallback)
    if not path or type(PlaySoundFile) ~= "function" then
        return
    end
    pcall(PlaySoundFile, path, "Master")
end

function ns.OpenSettings()
    local host = ns.Host()
    if host and host.OpenPlugin then
        host.OpenPlugin("Whisperwell")
    end
end

function ns.AdoptLibrarySounds()
    if not LibStub then return end
    local lsm = LibStub("LibSharedMedia-3.0", true)
    if not (lsm and lsm.List and lsm.Fetch) then return end
    local list = lsm:List("sound")
    if type(list) ~= "table" then return end
    local function adopt(settingKey, fileKey)
        if ns.Setting(settingKey) ~= "custom" then return end
        local file = ns.Setting(fileKey)
        if type(file) ~= "string" or file == "" then return end
        local want = string.lower(string.gsub(file, "/", "\\"))
        local base = string.match(want, "([^\\]+)$") or want
        for i = 1, #list do
            local name = list[i]
            if type(name) == "string" then
                local fetched = lsm:Fetch("sound", name)
                if type(fetched) == "string" then
                    local got = string.lower(string.gsub(fetched, "/", "\\"))
                    local gotBase = string.match(got, "([^\\]+)$") or got
                    if got == want or gotBase == base then
                        ns.SetSetting(settingKey, "lsm:" .. name, true)
                        return
                    end
                end
            end
        end
    end
    adopt("soundIn", "soundInFile")
    adopt("soundOut", "soundOutFile")
end

function ns.FlashTaskbar()
    if ns.Setting("flashTaskbar") == false then
        return
    end
    if type(FlashClientIcon) ~= "function" then
        return
    end
    pcall(FlashClientIcon)
end

function ns.PlayWhisperSound(which)
    local outgoing = which == "out"
    local choice = ns.Setting(outgoing and "soundOut" or "soundIn")
    if type(choice) ~= "string" or choice == "" or choice == "off" then
        return
    end
    if choice == "whisper" then
        local id = SOUNDKIT and SOUNDKIT.TELL_MESSAGE or 3081
        pcall(PlaySound, id, "Master")
        return
    end
    if choice == "click" then
        local id = SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856
        pcall(PlaySound, id, "Master")
        return
    end
    if choice == "custom" then
        local file = ns.Setting(outgoing and "soundOutFile" or "soundInFile")
        if type(file) == "string" and file ~= "" then
            ns.PlayFile(file)
        end
        return
    end
    if string.sub(choice, 1, 4) == "lsm:" and LibStub then
        local lsm = LibStub("LibSharedMedia-3.0", true)
        local fetched = lsm and lsm.Fetch and lsm:Fetch("sound", string.sub(choice, 5))
        if type(fetched) == "string" and fetched ~= "" then
            ns.PlayFile(fetched)
        end
    end
end

local noteFrame

local function noteDialog()
    if noteFrame then
        return noteFrame
    end
    local frame = CreateFrame("Frame", "WhisperwellNote", UIParent)
    frame:SetSize(280, 88)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:Hide()
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 12, -10)
    ns.TrackFont(title, "name")
    title:SetText("Note")
    local edit = CreateFrame("EditBox", nil, frame)
    edit:SetFontObject("GameFontHighlight")
    edit:SetAutoFocus(false)
    edit:SetSize(256, 22)
    edit:SetPoint("TOPLEFT", 12, -32)
    edit:SetMaxLetters(80)
    edit:SetScript("OnEnterPressed", function(self)
        if frame.convo then
            ns.SetNote(frame.convo, self:GetText() or "")
        end
        frame:Hide()
    end)
    edit:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    frame.edit = edit
    frame.title = title
    ns.TrackEdit(edit)
    frame:SetScript("OnShow", function(self)
        if ns.PaintPlate then
            ns.PaintPlate(self)
        end
        if ns.ApplyEditFont then
            ns.ApplyEditFont(self.edit)
        end
        if ns.SkinEdit then
            ns.SkinEdit(self.edit)
        end
        self.edit:SetFocus()
    end)
    noteFrame = frame
    return frame
end

function ns.PromptNote(c)
    if not c or c.bn or c.demo then return end
    local frame = noteDialog()
    frame.convo = c
    frame.edit:SetText(ns.Note(c) or "")
    frame:Show()
end

function ns.OpenMenu(owner, c)
    if not c or not MenuUtil or not MenuUtil.CreateContextMenu then
        if c then
            ns.Pin(c, not c.pinned)
        end
        return
    end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateButton(c.pinned and "Unpin" or "Pin", function()
            ns.Pin(c, not c.pinned)
        end)
        if not c.bn and not c.demo then
            root:CreateButton("Note", function()
                ns.PromptNote(c)
            end)
            root:CreateButton("Invite", function()
                ns.Invite(c)
            end)
            root:CreateButton("Ignore", function()
                ns.Ignore(c)
            end)
        end
        root:CreateButton("Forget", function()
            ns.Forget(c)
        end)
    end)
end

ns.eventFrame = CreateFrame("Frame")
ns.eventFrame:RegisterEvent("ADDON_LOADED")
ns.eventFrame:RegisterEvent("PLAYER_LOGIN")
ns.eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
ns.eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... == addonName then
            ns.InitDB()
        end
        return
    end
    if event == "PLAYER_LOGIN" then
        ns.InitDB()
        if not ns.RequireChat() then
            return
        end
        if ns.InstallSkin then
            ns.InstallSkin()
        end
        if ns.InstallOptions then
            ns.InstallOptions()
        end
        ns.Load()
        ns.AdoptLibrarySounds()
        ns.Listen()
        if ns.Side and ns.Side.Init then
            ns.Side.Init()
        end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        if not ns.ChatReady() then
            return
        end
        if ns.Side and ns.Side.Init then
            ns.Side.Init()
        end
        if ns.Side and ns.Side.Place then
            ns.Side.Place()
        end
        ns.Load()
        ns.SaveAll()
        if ns.Side and ns.Side.Refresh then
            ns.Side.Refresh()
        end
        return
    end
    if ns.OnChatEvent then
        ns.OnChatEvent(event, ...)
    end
end)
