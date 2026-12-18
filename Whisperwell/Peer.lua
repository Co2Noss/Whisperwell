local _, ns = ...

ns.Peer = {}

local PREFIX = "WHISPERWELL"
local PROTO = "1"
local MAX_PAYLOAD = 255
local MAX_MOOD = 24
local MAX_GROUP_MEMBERS = 10
local MAX_GROUP_NAME = 28
local GROUP_KEEP_SEC = 7 * 24 * 60 * 60
local GROUP_MAX_MSGS = 200
local HAVE_BUDGET = 170
local OUTBOX_BATCH = 2
local OUTBOX_EVERY = 0.5
local TYPING_THROTTLE = 2.5
local TYPING_TIMEOUT = 4.0
local NUDGE_COOLDOWN = 30.0

ns.Peer.PREFIX = PREFIX
ns.Peer.PROTO = PROTO

ns.Peer.THEME_ORDER = {
    "default", "sunwell", "arcane", "fel", "frost", "ember", "void", "rose",
}

ns.Peer.THEMES = {
    default = nil,
    sunwell = "ffcf33",
    arcane  = "c066ff",
    fel     = "2eff5b",
    frost   = "28d8ff",
    ember   = "ff551a",
    void    = "6e2bff",
    rose    = "ff3d8b",
}

ns.Peer.FONT_ORDER = { "", "blizzard", "chat", "skurri", "morpheus" }

ns.Peer.FONTS = {
    blizzard = "Fonts\\FRIZQT__.TTF",
    chat     = "Fonts\\ARIALN.TTF",
    skurri   = "Fonts\\skurri.ttf",
    morpheus = "Fonts\\MORPHEUS.TTF",
}

ns.Peer.QUICK_REACTIONS = { "smile", "laugh", "heart", "thumbsup", "cry", "fire" }

local VALID_EMOJI = {
    smile = true, grin = true, laugh = true, wink = true, heart = true,
    broken = true, sad = true, cry = true, angry = true, tongue = true,
    surprise = true, neutral = true, thumbsup = true, thumbsdown = true,
    fire = true, skull = true, party = true, eyes = true, think = true,
    cool = true, clap = true, wave = true, pray = true, check = true,
}

local peers = {}
local greeted = {}
local lastTypingSent = {}
local lastTypingState = {}
local lastReadSent = {}
local lastNudgeSent = {}
local initialized = false
local seqCounter = 0

function ns.Peer.NextSeq()
    seqCounter = seqCounter + 1
    return seqCounter
end

function ns.Peer.Enabled()
    return ns.Setting and ns.Setting("peerLink") ~= false
end

local function cleanHex(v)
    if type(v) ~= "string" then return "" end
    v = string.gsub(v, "^#", "")
    if string.match(v, "^%x%x%x%x%x%x$") then
        return string.lower(v)
    end
    return ""
end

local function cleanFont(v)
    if type(v) ~= "string" then return "" end
    if ns.Peer.FONTS[v] then
        return v
    end
    return ""
end

local function cleanMood(v)
    if type(v) ~= "string" then return "" end
    v = string.gsub(v, "[|\r\n]", " ")
    v = string.match(v, "^%s*(.-)%s*$") or ""
    if #v > MAX_MOOD then
        v = string.sub(v, 1, MAX_MOOD)
    end
    return v
end

local function cleanTheme(v)
    if type(v) ~= "string" or v == "" then return "default" end
    if v == "default" or ns.Peer.THEMES[v] then
        return v
    end
    local hex = cleanHex(v)
    if hex ~= "" then
        return hex
    end
    return "default"
end

local function cleanEmoji(v)
    if type(v) == "string" and VALID_EMOJI[v] then
        return v
    end
    return nil
end

local function hexToRgb(hex)
    if type(hex) ~= "string" or not string.match(hex, "^%x%x%x%x%x%x$") then
        return nil
    end
    local r = tonumber(string.sub(hex, 1, 2), 16) / 255
    local g = tonumber(string.sub(hex, 3, 4), 16) / 255
    local b = tonumber(string.sub(hex, 5, 6), 16) / 255
    return r, g, b
end

function ns.Peer.CleanHex(v) return cleanHex(v) end
function ns.Peer.CleanMood(v) return cleanMood(v) end

function ns.Peer.ThemeColor(c)
    if not c or not c.peerTheme or c.peerTheme == "default" then
        return nil
    end
    local hex = ns.Peer.THEMES[c.peerTheme] or cleanHex(c.peerTheme)
    if hex == "" then
        return nil
    end
    return hexToRgb(hex)
end

function ns.Peer.Encode(kind, ...)
    local parts = { PROTO, tostring(kind or "") }
    local n = select("#", ...)
    for i = 1, n do
        local v = tostring(select(i, ...) or "")
        v = string.gsub(v, "[|\r\n]", " ")
        parts[#parts + 1] = v
    end
    local msg = table.concat(parts, "|")
    if #msg > MAX_PAYLOAD then
        return nil
    end
    return msg
end

function ns.Peer.Decode(payload)
    if not ns.Plain(payload) or type(payload) ~= "string" or payload == "" or #payload > MAX_PAYLOAD then
        return nil
    end
    local parts = {}
    local start = 1
    while true do
        local sep = string.find(payload, "|", start, true)
        if not sep then
            parts[#parts + 1] = string.sub(payload, start)
            break
        end
        parts[#parts + 1] = string.sub(payload, start, sep - 1)
        start = sep + 1
    end
    if parts[1] ~= PROTO or not parts[2] or parts[2] == "" then
        return nil
    end
    return parts[2], parts
end

local function myStyle()
    local color = cleanHex(ns.Setting and ns.Setting("peerColor") or "")
    local font = cleanFont(ns.Setting and ns.Setting("peerFont") or "")
    local mood = cleanMood(ns.Setting and ns.Setting("peerMood") or "")
    return color, font, mood
end

local function sendRaw(c, payload)
    if not ns.Peer.Enabled() or not c or c.demo or type(payload) ~= "string" then
        return false
    end
    if #payload == 0 or #payload > MAX_PAYLOAD then
        return false
    end
    if (ns.Locked and ns.Locked()) or (InCombatLockdown and InCombatLockdown()) then
        return false
    end
    if c.bn then
        local gameId = ns.GameAccountId and ns.GameAccountId(c.bn)
        if not gameId or type(BNSendGameData) ~= "function" then
            return false
        end
        local ok = ns.SafeCall("Peer.BNSendGameData", BNSendGameData, gameId, PREFIX, payload)
        return ok == true
    end
    if type(c.name) ~= "string" or c.name == "" then
        return false
    end
    if C_ChatInfo and type(C_ChatInfo.SendAddonMessage) == "function" then
        local ok = ns.SafeCall("Peer.SendAddonMessage", C_ChatInfo.SendAddonMessage, PREFIX, payload, "WHISPER", c.name)
        return ok == true
    end
    return false
end

local function ensurePeer(key)
    local p = peers[key]
    if not p then
        p = { linked = false }
        peers[key] = p
    end
    return p
end

function ns.Peer.IsLinked(c)
    if not ns.Peer.Enabled() or not c or c.demo or not c.key then
        return false
    end
    local p = peers[c.key]
    return p ~= nil and p.linked == true
end

function ns.Peer.Info(c)
    if not c or not c.key then return nil end
    local p = peers[c.key]
    if p and p.linked then
        return p
    end
    return nil
end

function ns.Peer.IsTyping(c)
    local p = ns.Peer.Info(c)
    if not p or not p.typing then
        return false
    end
    if type(p.typingUntil) == "number" and GetTime() > p.typingUntil then
        p.typing = false
        return false
    end
    return true
end

local LOCAL_CAPS = "Q"

local KNOWN_KINDS = {
    HELLO = true,
    HELLO_ACK = true,
    STYLE = true,
    THEME = true,
    TYPING = true,
    READ = true,
    REACT = true,
    STAMP = true,
    NUDGE = true,
    QUOTE = true,
    LONG = true,
}

function ns.Peer.HasCap(c, cap)
    if not c or not c.key or type(cap) ~= "string" or cap == "" then
        return false
    end
    local p = peers[c.key]
    if not p or not p.linked or type(p.caps) ~= "string" then
        return false
    end
    return string.find(p.caps, cap, 1, true) ~= nil
end

function ns.Peer.ConsumePendingQuote(c)
    if not c or not c.key then return nil end
    local p = peers[c.key]
    if not p or not p.pendingQuote then return nil end
    local q = p.pendingQuote
    p.pendingQuote = nil
    if q.at and (GetTime() - q.at) > 15 then
        return nil
    end
    return { seq = q.seq, text = q.text }
end

function ns.Peer.Greet(c)
    if not ns.Peer.Enabled() or not c or c.demo or not c.key then
        return false
    end
    if greeted[c.key] then
        return false
    end
    local color, font, mood = "", "", ""
    if ns.Setting("privacyShareStyle") ~= false then
        color, font, mood = myStyle()
    end
    local payload = ns.Peer.Encode("HELLO", PROTO, color, font, mood, LOCAL_CAPS)
    if payload and sendRaw(c, payload) then
        greeted[c.key] = true
        return true
    end
    return false
end

function ns.Peer.BroadcastStyle()
    if not ns.Peer.Enabled() then
        return 0
    end
    if ns.Setting("privacyShareStyle") == false then
        return 0
    end
    local color, font, mood = myStyle()
    local payload = ns.Peer.Encode("STYLE", color, font, mood)
    if not payload then return 0 end
    local sent = 0
    for key, p in pairs(peers) do
        if p.linked then
            local c = ns.Get and ns.Get(key)
            if c and sendRaw(c, payload) then
                sent = sent + 1
            end
        end
    end
    return sent
end

local function cleanGroupName(v)
    if type(v) ~= "string" then return "Whisperwell Group" end
    v = string.gsub(v, "[|\r\n]", " ")
    v = string.match(v, "^%s*(.-)%s*$") or ""
    if v == "" then return "Whisperwell Group" end
    if #v > MAX_GROUP_NAME then
        v = string.sub(v, 1, MAX_GROUP_NAME)
    end
    return v
end

local function myPlayerName()
    -- Prefer PlayerKey so Forever stays First-Last and retail stays Name-Realm.
    if ns.PlayerKey then
        local key = ns.PlayerKey()
        if type(key) == "string" and key ~= "" then
            return key
        end
    end
    if type(UnitName) == "function" then
        local name, realm = UnitName("player")
        if name and name ~= "" then
            if realm and realm ~= "" then
                return name .. "-" .. realm
            end
            if type(GetNormalizedRealmName) == "function" then
                local r = GetNormalizedRealmName()
                if r and r ~= "" then
                    return name .. "-" .. r
                end
            end
            return name
        end
    end
    return "You"
end

-- Lowercase Name-Realm (retail) or First-Last (Forever). ToonKey folds
-- "First Last" and "First-Last" together so group membership matches both.
local function memberKey(name)
    if type(name) ~= "string" or name == "" then return nil end
    if ns.ToonKey then
        local tk = ns.ToonKey(name)
        if type(tk) == "string" and tk ~= "" then
            return string.lower(tk)
        end
    end
    local key = string.lower(name)
    if not string.find(key, "-", 1, true) then
        local realm = type(GetNormalizedRealmName) == "function" and GetNormalizedRealmName() or nil
        if realm and realm ~= "" then
            key = key .. "-" .. string.lower(realm)
        end
    end
    key = string.gsub(key, "%s", "")
    return key
end

local function whisperTarget(name)
    if type(name) ~= "string" or name == "" then
        return name
    end
    -- Forever whisper targets need the spaced First Last form.
    if ns.IsForever and ns.IsForever() and ns.FriendName then
        local display = ns.FriendName({ name = name })
        if type(display) == "string" and display ~= "" then
            return display
        end
    end
    return name
end

local function sendToMember(targetName, payload)
    if not ns.Peer.Enabled() or type(targetName) ~= "string" or targetName == "" or type(payload) ~= "string" then
        return false
    end
    if #payload == 0 or #payload > MAX_PAYLOAD then
        return false
    end
    if (ns.Locked and ns.Locked()) or (InCombatLockdown and InCombatLockdown()) then
        return false
    end
    if C_ChatInfo and type(C_ChatInfo.SendAddonMessage) == "function" then
        local ok = ns.SafeCall("Peer.SendAddonMessage", C_ChatInfo.SendAddonMessage, PREFIX, payload, "WHISPER", whisperTarget(targetName))
        return ok == true
    end
    return false
end

-- Outgoing group traffic goes through a small queue so a sync burst does not
-- trip WoW's addon message throttle. Without timers (tests) it sends at once.
local outbox = {}
local outboxScheduled = false

local function drainOutbox()
    outboxScheduled = false
    if #outbox == 0 then
        return
    end
    if (ns.Locked and ns.Locked()) or (InCombatLockdown and InCombatLockdown()) then
        outboxScheduled = true
        C_Timer.After(2, drainOutbox)
        return
    end
    local sent = 0
    while #outbox > 0 and sent < OUTBOX_BATCH do
        local item = table.remove(outbox, 1)
        sendToMember(item.to, item.payload)
        sent = sent + 1
    end
    if #outbox > 0 then
        outboxScheduled = true
        C_Timer.After(OUTBOX_EVERY, drainOutbox)
    end
end

local function queueSend(to, payload)
    if type(to) ~= "string" or to == "" or type(payload) ~= "string" then
        return
    end
    if not (C_Timer and type(C_Timer.After) == "function") then
        sendToMember(to, payload)
        return
    end
    outbox[#outbox + 1] = { to = to, payload = payload }
    if not outboxScheduled then
        outboxScheduled = true
        C_Timer.After(0.1, drainOutbox)
    end
end

local bnetCache = nil

local function invalidateBNetCache()
    bnetCache = nil
end

ns.Peer.InvalidateBNetCache = invalidateBNetCache

local function bnetFriendCount()
    if type(BNGetNumFriends) ~= "function" then return 0 end
    local ok, total = pcall(BNGetNumFriends)
    if ok and type(total) == "number" then return total end
    return 0
end

local function bnetCharFull(game)
    if type(game) ~= "table" or type(game.characterName) ~= "string" or game.characterName == "" then
        return nil
    end
    if type(game.realmName) == "string" and game.realmName ~= "" then
        return game.characterName .. "-" .. game.realmName
    end
    return game.characterName
end

local function getBNetCache()
    if bnetCache then
        return bnetCache
    end
    if not C_BattleNet or type(C_BattleNet.GetFriendAccountInfo) ~= "function" then
        return { byTag = {}, byChar = {}, byGameId = {} }
    end
    local byTag = {}
    local byChar = {}
    local byGameId = {}
    local n = bnetFriendCount()
    for i = 1, n do
        local ok, info = pcall(C_BattleNet.GetFriendAccountInfo, i)
        if ok and type(info) == "table" then
            local btag = type(info.battleTag) == "string" and info.battleTag ~= "" and info.battleTag or nil
            local game = info.gameAccountInfo
            if type(game) == "table" then
                local full = bnetCharFull(game)
                if btag and full then
                    local ck = memberKey(full)
                    if ck then
                        byChar[ck] = btag
                    end
                end
                if game.gameAccountID then
                    byGameId[game.gameAccountID] = { btag = btag, charFull = full }
                end
                if btag and game.isOnline and game.gameAccountID and game.clientProgram == "WoW" then
                    if not byTag[btag] then
                        byTag[btag] = { gameId = game.gameAccountID, charFull = full }
                    end
                end
            end
            if btag and not byTag[btag]
                and type(C_BattleNet.GetFriendNumGameAccounts) == "function"
                and type(C_BattleNet.GetFriendGameAccountInfo) == "function" then
                local okN, gn = pcall(C_BattleNet.GetFriendNumGameAccounts, i)
                if okN and type(gn) == "number" then
                    for j = 1, gn do
                        local okG, gInfo = pcall(C_BattleNet.GetFriendGameAccountInfo, i, j)
                        if okG and type(gInfo) == "table" then
                            local gFull = bnetCharFull(gInfo)
                            if gInfo.gameAccountID and not byGameId[gInfo.gameAccountID] then
                                byGameId[gInfo.gameAccountID] = { btag = btag, charFull = gFull }
                            end
                            if gInfo.isOnline and gInfo.gameAccountID and gInfo.clientProgram == "WoW" and not byTag[btag] then
                                byTag[btag] = { gameId = gInfo.gameAccountID, charFull = gFull }
                            end
                        end
                    end
                end
            end
        end
    end
    bnetCache = { byTag = byTag, byChar = byChar, byGameId = byGameId }
    return bnetCache
end

local function bnetGameAccountForTag(btag)
    if type(btag) ~= "string" or btag == "" then
        return nil, nil
    end
    local entry = getBNetCache().byTag[btag]
    if entry then
        return entry.gameId, entry.charFull
    end
    return nil, nil
end

local function bnetTagForChar(charName)
    local want = memberKey(charName)
    if not want then
        return nil
    end
    return getBNetCache().byChar[want]
end

local function bnetInfoForGameId(gameId)
    if not gameId then return nil, nil end
    local cached = getBNetCache().byGameId[gameId]
    if cached and cached.btag then
        return cached.btag, cached.charFull
    end
    local charFull = cached and cached.charFull or nil
    if C_BattleNet and type(C_BattleNet.GetGameAccountInfoByID) == "function" then
        local ok, game = pcall(C_BattleNet.GetGameAccountInfoByID, gameId)
        if ok and type(game) == "table" then
            charFull = charFull or bnetCharFull(game)
            if game.playerGuid and type(C_BattleNet.GetAccountInfoByGUID) == "function" then
                local okA, acc = pcall(C_BattleNet.GetAccountInfoByGUID, game.playerGuid)
                if okA and type(acc) == "table" and type(acc.battleTag) == "string" and acc.battleTag ~= "" then
                    return acc.battleTag, charFull
                end
            end
        end
    end
    return nil, charFull
end

local function sendToBNetGame(gameId, payload)
    if not ns.Peer.Enabled() or not gameId or type(payload) ~= "string" then
        return false
    end
    if #payload == 0 or #payload > MAX_PAYLOAD then
        return false
    end
    if (ns.Locked and ns.Locked()) or (InCombatLockdown and InCombatLockdown()) then
        return false
    end
    if type(BNSendGameData) == "function" then
        local ok = ns.SafeCall("Peer.BNSendGameData", BNSendGameData, gameId, PREFIX, payload)
        return ok == true
    end
    return false
end

local function broadcastGroup(c, payload)
    if not c or not c.group or type(c.members) ~= "table" or type(payload) ~= "string" then
        return 0
    end
    local me = memberKey(myPlayerName())
    local sent = 0
    local reached = {}
    if type(c.btags) == "table" then
        for btag in pairs(c.btags) do
            local gameId, curChar = bnetGameAccountForTag(btag)
            if gameId then
                if sendToBNetGame(gameId, payload) then
                    sent = sent + 1
                    local ck = curChar and memberKey(curChar)
                    if ck then
                        reached[ck] = true
                    end
                end
            end
        end
    end
    for k, name in pairs(c.members) do
        if k ~= me and not reached[k] and type(name) == "string" and name ~= "" then
            local btag = bnetTagForChar(name)
            if btag then
                if type(c.btags) ~= "table" then c.btags = {} end
                c.btags[btag] = true
            end
            queueSend(name, payload)
            sent = sent + 1
        end
    end
    return sent
end

-- Group state. A room keeps every message it has seen in msgs, which is also
-- the store that gets passed on to members who were offline. For each origin,
-- prefix[origin] is the highest sequence number such that every number up to
-- it has arrived. extra holds numbers that arrived above that point.
local function ensureGroupTables(g)
    if type(g.members) ~= "table" then g.members = {} end
    if type(g.btags) ~= "table" then g.btags = {} end
    if type(g.names) ~= "table" then g.names = {} end
    if type(g.prefix) ~= "table" then g.prefix = {} end
    if type(g.extra) ~= "table" then g.extra = {} end
    if type(g.msgs) ~= "table" then g.msgs = {} end
end

local function groupRoom(roomId)
    if roomId == nil or not ns.convos then
        return nil
    end
    local g = ns.convos["grp:" .. tostring(roomId)]
    if type(g) == "table" and g.group then
        ensureGroupTables(g)
        return g
    end
    return nil
end

local function authed(g, secret)
    return type(secret) == "string" and secret ~= "" and secret == g.secret
end

local function isMemberOf(g, sender)
    local k = memberKey(sender)
    return k ~= nil and g.members[k] ~= nil
end

local function addMember(g, name)
    local k = memberKey(name)
    if k then
        g.members[k] = name
        g.names[k] = name
    end
    return k
end

local function hasMsg(g, origin, seq)
    local pre = g.prefix[origin] or 0
    if seq <= pre then
        return true
    end
    local ex = g.extra[origin]
    return ex ~= nil and ex[seq] == true
end

local function pruneRoom(g)
    local cutoff = time() - GROUP_KEEP_SEC
    local kept = {}
    for i = 1, #g.msgs do
        local m = g.msgs[i]
        if (m.t or 0) >= cutoff then
            kept[#kept + 1] = m
        end
    end
    local first = math.max(1, #kept - GROUP_MAX_MSGS + 1)
    local out = {}
    for i = first, #kept do
        out[#out + 1] = kept[i]
    end
    g.msgs = out
end

-- Stores a message if it is new. Returns true only for new messages.
local function storeMsg(g, origin, seq, text, me)
    local ok = memberKey(origin)
    if not ok or type(seq) ~= "number" or seq < 1 or type(text) ~= "string" or text == "" then
        return false
    end
    if hasMsg(g, ok, seq) then
        return false
    end
    local ex = g.extra[ok] or {}
    g.extra[ok] = ex
    ex[seq] = true
    local pre = g.prefix[ok] or 0
    while ex[pre + 1] do
        pre = pre + 1
        ex[pre] = nil
    end
    g.prefix[ok] = pre
    g.names[ok] = g.names[ok] or origin
    g.msgs[#g.msgs + 1] = {
        me = me == true,
        ok = ok,
        origin = origin,
        sender = origin,
        text = text,
        t = time(),
        seq = seq,
    }
    if ns.BumpRev then ns.BumpRev(g) end
    pruneRoom(g)
    return true
end

local function groupKeys(g)
    local keys, seen = {}, {}
    for k in pairs(g.names) do
        if not seen[k] then
            seen[k] = true
            keys[#keys + 1] = k
        end
    end
    for k in pairs(g.prefix) do
        if not seen[k] then
            seen[k] = true
            keys[#keys + 1] = k
        end
    end
    table.sort(keys)
    return keys
end

-- Sends our vector: for each known origin, "Name=highest contiguous seq".
-- Chunks are marked m (more) or l (last), so the receiver answers only once.
local function sendHave(g, to, flag)
    local chunks, chunk, used = {}, {}, 0
    local keys = groupKeys(g)
    for i = 1, #keys do
        local k = keys[i]
        local entry = (g.names[k] or k) .. "=" .. tostring(g.prefix[k] or 0)
        if used > 0 and used + #entry + 1 > HAVE_BUDGET then
            chunks[#chunks + 1] = table.concat(chunk, ";")
            chunk, used = {}, 0
        end
        chunk[#chunk + 1] = entry
        used = used + #entry + 1
    end
    if #chunk > 0 then
        chunks[#chunks + 1] = table.concat(chunk, ";")
    end
    for i = 1, #chunks do
        local part = (i == #chunks) and "l" or "m"
        local payload = ns.Peer.Encode("GRP_HAVE", g.groupId, g.secret or "", flag, part, chunks[i])
        if payload then
            queueSend(to, payload)
        end
    end
end

local function parseHave(text)
    local out = {}
    if type(text) ~= "string" then
        return out
    end
    for entry in string.gmatch(text, "[^;]+") do
        local name, n = string.match(entry, "^(.-)=(%d+)$")
        local k = name and memberKey(name)
        if k then
            out[#out + 1] = { k = k, name = name, n = tonumber(n) or 0 }
        end
    end
    return out
end

-- Sends a peer every stored message their vector does not cover. An origin
-- missing from their vector counts as zero, so they get all of it.
local function pushMissing(g, to, entries)
    local have = {}
    for i = 1, #entries do
        have[entries[i].k] = entries[i].n
    end
    for j = 1, #g.msgs do
        local m = g.msgs[j]
        if m.seq > (have[m.ok] or 0) then
            local wireText = ns.StripLinks and ns.StripLinks(m.text) or m.text
            local overhead = #("1|GRP_MSG|" .. g.groupId .. "|" .. tostring(m.origin or "") .. "|" .. tostring(m.seq) .. "|")
            local avail = MAX_PAYLOAD - overhead
            if type(wireText) == "string" and avail >= 1 and #wireText > avail then
                wireText = string.sub(wireText, 1, avail)
            end
            local payload = ns.Peer.Encode("GRP_MSG", g.groupId, m.origin, m.seq, wireText)
            if payload then
                queueSend(to, payload)
            end
        end
    end
end

function ns.Peer.MemberCount(c)
    if not c or not c.group or type(c.members) ~= "table" then
        return 0
    end
    local n = 0
    for _ in pairs(c.members) do
        n = n + 1
    end
    return n
end

local function byName(a, b)
    return string.lower(tostring(a.name or "")) < string.lower(tostring(b.name or ""))
end

function ns.Peer.Groups()
    local out = {}
    if ns.convos then
        for _, c in pairs(ns.convos) do
            if type(c) == "table" and c.group then
                out[#out + 1] = c
            end
        end
    end
    table.sort(out, byName)
    return out
end

function ns.Peer.LinkedPeers()
    local out = {}
    if ns.convos then
        for _, c in pairs(ns.convos) do
            if type(c) == "table" and not c.group and not c.demo and ns.Peer.IsLinked(c) then
                out[#out + 1] = c
            end
        end
    end
    table.sort(out, byName)
    return out
end

local function ensureGroupConvo(roomId, roomName)
    local key = "grp:" .. tostring(roomId)
    local c = ns.convos and ns.convos[key]
    if c then
        if roomName and roomName ~= "" then
            c.name = cleanGroupName(roomName)
        end
        ensureGroupTables(c)
        return c
    end
    c = {
        key = key,
        group = true,
        groupId = tostring(roomId),
        name = cleanGroupName(roomName),
        members = {},
        names = {},
        prefix = {},
        extra = {},
        msgs = {},
        unread = 0,
        last = time(),
        pinned = false,
    }
    if ns.convos then
        ns.convos[key] = c
    end
    if ns.Save then
        ns.Save(c)
    end
    return c
end

-- Member names joined by commas, as many as fit in the byte budget.
local function groupCsv(c, budget)
    local names, used = {}, 0
    for _, name in pairs(c.members) do
        if type(name) == "string" and name ~= "" then
            local clean = string.gsub(name, "[,|\r\n]", "")
            if used + #clean + 1 <= budget then
                names[#names + 1] = clean
                used = used + #clean + 1
            end
        end
    end
    return table.concat(names, ",")
end

function ns.Peer.CreateGroup(name, initialPeer)
    if not ns.Peer.Enabled() then
        return nil
    end
    local roomId = tostring(time()) .. "_" .. tostring(ns.Peer.NextSeq())
    local c = ensureGroupConvo(roomId, name)
    -- The secret proves membership. Only people who were invited get it.
    c.secret = tostring(math.random(100000000, 999999999))
    addMember(c, myPlayerName())
    if initialPeer and ns.Peer.IsLinked(initialPeer) then
        ns.Peer.InviteToGroup(c, initialPeer)
    end
    ns.seq = (ns.seq or 0) + 1
    c.at = ns.seq
    if ns.Fire then
        ns.Fire(c.key, "group")
    end
    return c
end

function ns.Peer.InviteToGroup(c, targetConvo)
    if not ns.Peer.Enabled() or not c or not c.group or not targetConvo or targetConvo.demo or targetConvo.group then
        return false
    end
    if not ns.Peer.IsLinked(targetConvo) then
        return false
    end
    if ns.Peer.MemberCount(c) >= MAX_GROUP_MEMBERS then
        return false
    end
    local head = "1|GRP_INV|" .. c.groupId .. "|" .. c.name .. "|" .. (c.secret or "") .. "|"
    local budget = MAX_PAYLOAD - #head
    if budget < 1 then
        return false
    end
    local payload = ns.Peer.Encode("GRP_INV", c.groupId, c.name, c.secret or "", groupCsv(c, budget))
    if not payload then
        return false
    end
    if targetConvo.bn and type(targetConvo.tag) == "string" and targetConvo.tag ~= "" then
        if type(c.btags) ~= "table" then c.btags = {} end
        c.btags[targetConvo.tag] = true
    elseif targetConvo.name then
        local btag = bnetTagForChar(targetConvo.name)
        if btag then
            if type(c.btags) ~= "table" then c.btags = {} end
            c.btags[btag] = true
        end
    end
    return sendRaw(targetConvo, payload)
end

function ns.Peer.AcceptGroupInvite(inv)
    if not ns.Peer.Enabled() or type(inv) ~= "table" or not inv.roomId or not inv.secret or inv.secret == "" then
        return nil
    end
    local c = ensureGroupConvo(inv.roomId, inv.roomName)
    c.secret = inv.secret
    c.closed = nil
    if type(inv.members) == "table" then
        for i = 1, #inv.members do
            addMember(c, inv.members[i])
        end
    end
    if inv.from and inv.from ~= "" then
        addMember(c, inv.from)
    end
    addMember(c, myPlayerName())
    ns.seq = (ns.seq or 0) + 1
    c.at = ns.seq
    -- Hello to every member who is online. Each one answers with what it has,
    -- and the room catches up from there.
    local payload = ns.Peer.Encode("GRP_HELLO", c.groupId, c.secret)
    if payload then
        broadcastGroup(c, payload)
    end
    if ns.Fire then
        ns.Fire(c.key, "group")
    end
    return c
end

-- Hello to every member of every group. Runs at login, so members who were
-- offline catch up, and so do we.
function ns.Peer.SyncGroups()
    if not ns.Peer.Enabled() then
        return 0
    end
    local sent = 0
    local groups = ns.Peer.Groups()
    for i = 1, #groups do
        local g = groups[i]
        if g.secret and g.secret ~= "" then
            local payload = ns.Peer.Encode("GRP_HELLO", g.groupId, g.secret)
            if payload then
                sent = sent + broadcastGroup(g, payload)
            end
        end
    end
    return sent
end

function ns.Peer.DeclineGroupInvite(inv)
    if type(inv) ~= "table" then
        return false
    end
    inv.declined = true
    return true
end

function ns.Peer.LeaveGroup(c)
    if not c or not c.group then
        return false
    end
    local payload = ns.Peer.Encode("GRP_LEAVE", c.groupId)
    if payload then
        broadcastGroup(c, payload)
    end
    if ns.Forget then
        ns.Forget(c)
    end
    return true
end

function ns.Peer.SendGroupMessage(c, text)
    if not ns.Peer.Enabled() or not c or not c.group or type(text) ~= "string" then
        return false
    end
    ensureGroupTables(c)
    -- Keep valid game hyperlinks for local sender display, but strip them to
    -- plain display text for the pipe-delimited addon wire format.
    local displayText = string.gsub(text, "[\r\n]", " ")
    displayText = string.match(displayText, "^%s*(.-)%s*$")
    local wireText = ns.StripLinks and ns.StripLinks(displayText) or displayText
    wireText = string.gsub(wireText, "[|\r\n]", " ")
    wireText = string.match(wireText, "^%s*(.-)%s*$")
    if not wireText or wireText == "" then
        return false
    end
    local me = myPlayerName()
    local mk = memberKey(me)
    if not mk then
        return false
    end
    local seq = (c.prefix[mk] or 0) + 1
    -- Trim so the relayed copy still fits in one addon message.
    local overhead = #("1|GRP_MSG|" .. c.groupId .. "|" .. me .. "|" .. tostring(seq) .. "|")
    local avail = MAX_PAYLOAD - overhead
    if avail < 1 then
        return false
    end
    if #wireText > avail then
        wireText = string.sub(wireText, 1, avail)
    end
    local payload = ns.Peer.Encode("GRP_MSG", c.groupId, me, seq, wireText)
    if not payload then
        return false
    end
    if not storeMsg(c, me, seq, displayText, true) then
        return false
    end
    c.last = time()
    broadcastGroup(c, payload)
    if ns.Fire then
        ns.Fire(c.key, "sent")
    end
    return true
end

-- Group name and icon. Any member can change either one. Each change carries
-- a stamp, and the newest stamp wins when members compare notes.
ns.Peer.MaxGroupName = MAX_GROUP_NAME

local RAID_ICON_PATH = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
local ICON_CLASSES = {
    "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN",
    "MAGE", "WARLOCK", "MONK", "DRUID", "DEMONHUNTER", "EVOKER",
}
-- Alchemy, Blacksmithing, Engineering, Herbalism, Mining, Tailoring.
local ICON_PROFESSIONS = { 2259, 2018, 4036, 2366, 2575, 3908 }

-- Keys: "r1".."r8" raid markers, "k:CLASS" class icons, "p:spellId" profession icons.
local ICON_SECTIONS = {
    { keys = {} },
    { keys = {} },
    { keys = {} },
}
local ICON_VALID = {}
for i = 1, 8 do
    ICON_SECTIONS[1].keys[i] = "r" .. i
end
for i = 1, #ICON_CLASSES do
    ICON_SECTIONS[2].keys[i] = "k:" .. ICON_CLASSES[i]
end
for i = 1, #ICON_PROFESSIONS do
    ICON_SECTIONS[3].keys[i] = "p:" .. ICON_PROFESSIONS[i]
end
for s = 1, #ICON_SECTIONS do
    local keys = ICON_SECTIONS[s].keys
    for k = 1, #keys do
        ICON_VALID[keys[k]] = true
    end
end
ns.Peer.ICON_SECTIONS = ICON_SECTIONS

local function spellName(id)
    if C_Spell and type(C_Spell.GetSpellName) == "function" then
        local ok, name = pcall(C_Spell.GetSpellName, id)
        if ok and type(name) == "string" and name ~= "" then
            return name
        end
    end
    if type(GetSpellInfo) == "function" then
        local ok, info = pcall(GetSpellInfo, id)
        if ok then
            if type(info) == "table" then
                info = info.name
            end
            if type(info) == "string" and info ~= "" then
                return info
            end
        end
    end
    return nil
end

local function spellTexture(id)
    if C_Spell and type(C_Spell.GetSpellTexture) == "function" then
        local ok, tex = pcall(C_Spell.GetSpellTexture, id)
        if ok and tex then
            return tex
        end
    end
    if type(GetSpellTexture) == "function" then
        local ok, tex = pcall(GetSpellTexture, id)
        if ok and tex then
            return tex
        end
    end
    return nil
end

function ns.Peer.ValidGroupIcon(key)
    if type(key) == "string" and ICON_VALID[key] then
        return key
    end
    return nil
end

function ns.Peer.GroupIconLabel(key)
    if type(key) ~= "string" then return "" end
    local n = string.match(key, "^r(%d)$")
    if n then
        return _G["RAID_TARGET_" .. n] or n
    end
    local class = string.match(key, "^k:(%u+)$")
    if class then
        local male = _G.LOCALIZED_CLASS_NAMES_MALE
        return (male and male[class]) or class
    end
    local sid = tonumber(string.match(key, "^p:(%d+)$"))
    if sid then
        return spellName(sid) or tostring(sid)
    end
    return key
end

-- Paints a group icon onto a texture. Returns true when something was shown.
function ns.ApplyGroupIcon(tex, key)
    if not tex or type(key) ~= "string" then
        return false
    end
    local n = tonumber(string.match(key, "^r(%d)$"))
    if n and n >= 1 and n <= 8 then
        local i = n - 1
        local col, row = i % 4, math.floor(i / 4)
        tex:SetTexture(RAID_ICON_PATH)
        tex:SetTexCoord(col * 0.25, (col + 1) * 0.25, row * 0.25, (row + 1) * 0.25)
        tex:Show()
        return true
    end
    local class = string.match(key, "^k:(%u+)$")
    if class then
        return ns.ApplyClassIcon(tex, class)
    end
    local sid = tonumber(string.match(key, "^p:(%d+)$"))
    if sid then
        local path = spellTexture(sid)
        if path then
            tex:SetTexture(path)
            tex:SetTexCoord(0, 1, 0, 1)
            tex:Show()
            return true
        end
    end
    return false
end

-- Stamps are whole seconds, pushed forward so a change always beats the one
-- it replaces, even when two changes land in the same second.
local function nextStamp(prev)
    local now = time()
    local last = tonumber(prev) or 0
    if now > last then
        return now
    end
    return last + 1
end

-- Tell one member the current name and icon. Sent in reply to their hello,
-- so someone who was offline catches up when they log in.
local function sendGroupState(g, to)
    if g.nameAt and g.name then
        local p = ns.Peer.Encode("GRP_NAME", g.groupId, g.name, g.nameAt)
        if p then
            queueSend(to, p)
        end
    end
    if g.iconAt then
        local p = ns.Peer.Encode("GRP_ICON", g.groupId, g.groupIcon or "", g.iconAt)
        if p then
            queueSend(to, p)
        end
    end
end

function ns.Peer.RenameGroup(c, name)
    if not c or not c.group or c.demo then return false end
    local trimmed = string.match(type(name) == "string" and name or "", "^%s*(.-)%s*$") or ""
    if trimmed == "" then return false end
    local clean = cleanGroupName(trimmed)
    c.name = clean
    c.nameAt = nextStamp(c.nameAt)
    local payload = ns.Peer.Encode("GRP_NAME", c.groupId, clean, c.nameAt)
    if payload then
        broadcastGroup(c, payload)
    end
    if ns.Fire then
        ns.Fire(c.key, "group")
    end
    return true
end

-- Pass nil to clear the icon.
function ns.Peer.SetGroupIcon(c, key)
    if not c or not c.group or c.demo then return false end
    local id = ns.Peer.ValidGroupIcon(key)
    if key ~= nil and not id then return false end
    c.groupIcon = id
    c.iconAt = nextStamp(c.iconAt)
    local payload = ns.Peer.Encode("GRP_ICON", c.groupId, id or "", c.iconAt)
    if payload then
        broadcastGroup(c, payload)
    end
    if ns.Fire then
        ns.Fire(c.key, "group")
    end
    return true
end

local function themeLabel(id)
    local clean = cleanTheme(id)
    if clean == "default" or ns.Peer.THEMES[clean] then
        local cap = string.upper(string.sub(clean, 1, 1)) .. string.sub(clean, 2)
        return ns.L(cap)
    end
    return "#" .. clean
end

local function appendThemeNotice(c, who, fromId, toId)
    if not c or fromId == toId then return end
    if type(c.msgs) ~= "table" then
        c.msgs = {}
    end
    local actor = (type(who) == "string" and who ~= "") and who or ns.L("You")
    local text = string.format(
        ns.L("%s changed the room theme from %s to %s."),
        actor,
        themeLabel(fromId),
        themeLabel(toId)
    )
    c.msgs[#c.msgs + 1] = { t = time(), notice = true, text = text }
    if ns.BumpRev then ns.BumpRev(c) end
end

function ns.Peer.SetTheme(c, themeId)
    if not c or c.demo then return false end
    local prev = c.peerTheme or "default"
    local id = cleanTheme(themeId)
    c.peerTheme = id ~= "default" and id or nil
    if prev ~= id then
        appendThemeNotice(c, ns.L("You"), prev, id)
    end
    if c.group then
        local payload = ns.Peer.Encode("GRP_THEME", c.groupId, id)
        if payload then
            broadcastGroup(c, payload)
        end
    elseif ns.Peer.IsLinked(c) then
        local payload = ns.Peer.Encode("THEME", id)
        if payload then
            sendRaw(c, payload)
        end
    end
    if ns.Fire then
        ns.Fire(c.key, "peer")
    end
    return true
end

function ns.Peer.SetChatFont(c, fontId)
    if not c or c.demo then return false end
    local id = cleanFont(fontId)
    c.myFont = id ~= "" and id or nil
    if c.group then
        local payload = ns.Peer.Encode("GRP_FONT", c.groupId, id)
        if payload then
            broadcastGroup(c, payload)
        end
    elseif ns.Peer.IsLinked(c) then
        local color, globalFont, mood = myStyle()
        local useFont = c.myFont or globalFont
        local payload = ns.Peer.Encode("STYLE", color, useFont, mood)
        if payload then
            sendRaw(c, payload)
        end
    end
    if ns.Fire then
        ns.Fire(c.key, "peer")
    end
    return true
end

function ns.Peer.NotifyTyping(c, active)
    if not ns.Peer.Enabled() or ns.Setting("peerTyping") == false or ns.Setting("privacySendTyping") == false then
        return false
    end
    if not ns.Peer.IsLinked(c) then
        return false
    end
    local now = GetTime()
    local flag = active and true or false
    if flag then
        if lastTypingState[c.key] and (now - (lastTypingSent[c.key] or 0)) < TYPING_THROTTLE then
            return false
        end
        lastTypingSent[c.key] = now
        lastTypingState[c.key] = true
        return sendRaw(c, ns.Peer.Encode("TYPING", "1"))
    else
        if not lastTypingState[c.key] then
            return false
        end
        lastTypingState[c.key] = false
        return sendRaw(c, ns.Peer.Encode("TYPING", "0"))
    end
end

function ns.Peer.NotifyRead(c)
    if not ns.Peer.Enabled() or ns.Setting("peerTyping") == false or ns.Setting("privacySendSeen") == false then
        return false
    end
    if not ns.Peer.IsLinked(c) or type(c.msgs) ~= "table" then
        return false
    end
    local lastSeq = 0
    for i = #c.msgs, 1, -1 do
        local m = c.msgs[i]
        if m and not m.me and type(m.seq) == "number" then
            lastSeq = m.seq
            break
        end
    end
    if lastSeq <= 0 or lastSeq <= (lastReadSent[c.key] or 0) then
        return false
    end
    lastReadSent[c.key] = lastSeq
    return sendRaw(c, ns.Peer.Encode("READ", tostring(lastSeq)))
end

local function findMsgBySeq(c, seq)
    if not c or type(c.msgs) ~= "table" or type(seq) ~= "number" then
        return nil
    end
    for i = #c.msgs, 1, -1 do
        if c.msgs[i] and c.msgs[i].seq == seq then
            return c.msgs[i]
        end
    end
    return nil
end

function ns.Peer.SendQuote(c, seq, excerpt)
    if not ns.Peer.Enabled() or not c or not ns.Peer.HasCap(c, "Q") then
        return false
    end
    local numSeq = tonumber(seq) or 0
    local clean = tostring(excerpt or "")
    clean = string.gsub(clean, "[|\r\n]", " ")
    clean = string.match(clean, "^%s*(.-)%s*$") or ""
    local prefix = PROTO .. "|QUOTE|" .. tostring(numSeq) .. "|"
    local maxLen = MAX_PAYLOAD - #prefix
    if maxLen < 1 then return false end
    if #clean > maxLen then
        clean = string.sub(clean, 1, maxLen)
    end
    return sendRaw(c, prefix .. clean)
end

function ns.Peer.ToggleReaction(c, seq, emojiKey)
    local emoji = cleanEmoji(emojiKey)
    if not c or not emoji or type(seq) ~= "number" then
        return false
    end
    local msg = findMsgBySeq(c, seq)
    if not msg then
        return false
    end
    if type(msg.reactions) ~= "table" then
        msg.reactions = {}
    end
    local entry = msg.reactions[emoji]
    if type(entry) ~= "table" then
        entry = {}
        msg.reactions[emoji] = entry
    end
    entry.me = not entry.me
    if not entry.me and not entry.peer then
        msg.reactions[emoji] = nil
    end
    if ns.BumpRev then ns.BumpRev(c) end
    if ns.Peer.IsLinked(c) then
        sendRaw(c, ns.Peer.Encode("REACT", tostring(seq), emoji))
    end
    if ns.Fire then
        ns.Fire(c.key, "peer")
    end
    return true
end

function ns.Peer.SendStamp(c, emojiKey)
    local emoji = cleanEmoji(emojiKey)
    if not ns.Peer.IsLinked(c) or not emoji then
        return false
    end
    local payload = ns.Peer.Encode("STAMP", emoji)
    if not payload or not sendRaw(c, payload) then
        return false
    end
    if type(c.msgs) ~= "table" then
        c.msgs = {}
    end
    c.msgs[#c.msgs + 1] = {
        me = true,
        stamp = emoji,
        text = ":" .. emoji .. ":",
        t = time(),
        seq = ns.Peer.NextSeq(),
    }
    if ns.BumpRev then ns.BumpRev(c) end
    if ns.Fire then
        ns.Fire(c.key, "sent")
    end
    return true
end

function ns.Peer.Nudge(c)
    if not ns.Peer.IsLinked(c) then
        return false
    end
    local now = GetTime()
    local prev = lastNudgeSent[c.key]
    if prev and (now - prev) < NUDGE_COOLDOWN then
        return false
    end
    lastNudgeSent[c.key] = now
    return sendRaw(c, ns.Peer.Encode("NUDGE"))
end

local function findConvoForIncoming(sender, bnGameId)
    if type(ns.convos) ~= "table" then
        return nil
    end
    if bnGameId then
        for _, c in pairs(ns.convos) do
            if c.bn and ns.GameAccountId and ns.GameAccountId(c.bn) == bnGameId then
                return c
            end
        end
        return nil
    end
    if type(sender) ~= "string" or sender == "" then
        return nil
    end
    local target = string.lower(sender)
    for _, c in pairs(ns.convos) do
        if not c.bn and not c.demo and type(c.name) == "string" then
            if string.lower(c.name) == target then
                return c
            end
            local short = string.match(c.name, "^([^%-]+)")
            local senderShort = string.match(sender, "^([^%-]+)")
            if short and senderShort and string.lower(short) == string.lower(senderShort) then
                return c
            end
        end
    end
    return nil
end

-- Group traffic. This runs before the convo lookup, so members do not need a
-- whisper conversation with you. Control messages carry the room secret.
-- Message and leave messages only count from someone already in the room.
local function onGroupMessage(kind, parts, sender)
    if type(sender) ~= "string" or sender == "" then
        return false
    end

    if kind == "GRP_INV" then
        local invMode = ns.Setting and ns.Setting("privacyGroupInvites") or "everyone"
        if invMode == "off" then
            return true
        end
        if invMode == "friends" then
            local senderKey = (ns.ToonKey and ns.ToonKey(sender)) or sender
            local senderConvo = (ns.Get and senderKey and ns.Get(senderKey))
                or (ns.Get and ns.Get(sender))
            local allowed = false
            if senderConvo and (senderConvo.bn or (ns.IsFriend and ns.IsFriend(senderConvo)) or (ns.IsTrusted and ns.IsTrusted(senderConvo))) then
                allowed = true
            elseif ns.IsFriend and ns.IsFriend({ name = senderKey or sender }) then
                allowed = true
            elseif ns.IsTrusted and ns.IsTrusted({ name = senderKey or sender, key = senderKey or sender }) then
                allowed = true
            end
            if not allowed then
                return true
            end
        end
        local roomId = parts[3]
        local roomName = cleanGroupName(parts[4] or "")
        local secret = parts[5] or ""
        local csv = parts[6] or ""
        if not roomId or roomId == "" or secret == "" then
            return false
        end
        local members = {}
        for name in string.gmatch(csv, "[^,]+") do
            name = string.match(name, "^%s*(.-)%s*$")
            if name and name ~= "" then
                members[#members + 1] = name
            end
        end
        local inv = {
            roomId = roomId,
            roomName = roomName,
            secret = secret,
            from = sender,
            members = members,
        }
        if ns.ShowGroupInvite then
            ns.ShowGroupInvite(inv)
        end
        return true
    end

    local g = groupRoom(parts[3])
    if not g then
        return false
    end

    if kind == "GRP_HELLO" then
        if not authed(g, parts[4]) then
            return false
        end
        addMember(g, sender)
        sendHave(g, sender, "1")
        sendGroupState(g, sender)
        return true
    elseif kind == "GRP_HAVE" then
        if not authed(g, parts[4]) then
            return false
        end
        addMember(g, sender)
        local entries = parseHave(parts[7])
        for i = 1, #entries do
            if not g.names[entries[i].k] then
                g.names[entries[i].k] = entries[i].name
            end
        end
        pushMissing(g, sender, entries)
        -- Answer once, after the last chunk of a hello reply.
        if parts[5] == "1" and parts[6] == "l" then
            sendHave(g, sender, "0")
        end
        return true
    elseif kind == "GRP_MSG" then
        if not isMemberOf(g, sender) then
            return false
        end
        local origin = parts[4]
        local k = memberKey(origin)
        if not k then
            return false
        end
        if g.members[k] == nil then
            addMember(g, origin)
        end
        if storeMsg(g, origin, tonumber(parts[5]), parts[6], false) then
            g.unread = (g.unread or 0) + 1
            g.last = time()
            if ns.PlaySound then
                ns.PlaySound("in")
            end
            if ns.Fire then
                ns.Fire(g.key, "heard")
            end
        end
        return true
    elseif kind == "GRP_LEAVE" then
        if not isMemberOf(g, sender) then
            return false
        end
        g.members[memberKey(sender)] = nil
        if ns.Fire then
            ns.Fire(g.key, "group")
        end
        return true
    elseif kind == "GRP_THEME" then
        if not isMemberOf(g, sender) then
            return false
        end
        local prev = g.peerTheme or "default"
        local id = cleanTheme(parts[4])
        g.peerTheme = id ~= "default" and id or nil
        if prev ~= id then
            local who = ns.DisplayName and ns.DisplayName({ name = sender }) or sender
            appendThemeNotice(g, who, prev, id)
        end
        if ns.Fire then
            ns.Fire(g.key, "peer")
        end
        return true
    elseif kind == "GRP_FONT" then
        if not isMemberOf(g, sender) then
            return true
        end
        local fid = cleanFont(parts[4])
        g.groupFont = fid ~= "" and fid or nil
        if ns.Fire then
            ns.Fire(g.key, "peer")
        end
        return true
    elseif kind == "GRP_NAME" then
        if not isMemberOf(g, sender) then
            return false
        end
        local stamp = tonumber(parts[5]) or 0
        if stamp < (g.nameAt or 0) then
            return false
        end
        g.name = cleanGroupName(parts[4] or "")
        g.nameAt = stamp
        if ns.Fire then
            ns.Fire(g.key, "group")
        end
        return true
    elseif kind == "GRP_ICON" then
        if not isMemberOf(g, sender) then
            return false
        end
        local stamp = tonumber(parts[5]) or 0
        if stamp < (g.iconAt or 0) then
            return false
        end
        g.groupIcon = ns.Peer.ValidGroupIcon(parts[4])
        g.iconAt = stamp
        if ns.Fire then
            ns.Fire(g.key, "group")
        end
        return true
    end
    return false
end

-- Update check (guild channel only). Its messages use protocol "2", which
-- builds before 1.3.1 drop at Decode, so they never count as peer traffic.
-- VQ asks the guild for versions; VER answers it. A build that hears a newer
-- version tells its own user once per session.
local VER_PROTO = "2"
local VER_REPLY_GAP = 60
local lastVerReplyAt = nil
local verNoticeShown = false

local function myVersion()
    return (ns.Version and ns.Version()) or ns.VERSION
end

local function sendGuild(payload)
    if not (IsInGuild and IsInGuild()) then
        return false
    end
    if C_ChatInfo and type(C_ChatInfo.SendAddonMessage) == "function" then
        return ns.SafeCall("Peer.SendVersion", C_ChatInfo.SendAddonMessage, PREFIX, payload, "GUILD") and true or false
    end
    return false
end

function ns.Peer.AnnounceVersion()
    if InCombatLockdown and InCombatLockdown() then
        return false
    end
    return sendGuild(VER_PROTO .. "|VQ|" .. myVersion())
end

local function replyVersion()
    local now = GetTime and GetTime() or 0
    if lastVerReplyAt and now - lastVerReplyAt < VER_REPLY_GAP then
        return
    end
    lastVerReplyAt = now
    sendGuild(VER_PROTO .. "|VER|" .. myVersion())
end

local function noticeNewer(newer)
    if verNoticeShown or not ns.Print then
        return
    end
    verNoticeShown = true
    ns.Print(ns.Lf("Whisperwell %1$s is out. You are on %2$s. Update from CurseForge or GitHub to get the latest fixes.", newer, myVersion()))
end

-- Returns true when the payload was an update-check message.
function ns.Peer.OnVersion(channel, payload)
    if channel ~= "GUILD" or type(payload) ~= "string" or not ns.Plain(payload) then
        return false
    end
    local kind, v = string.match(payload, "^2|(%u+)|(%d+%.%d+%.%d+)$")
    if not kind or not v or #v > 12 or not ns.VersionNewer then
        return false
    end
    local mine = myVersion()
    if ns.VersionNewer(v, mine) then
        noticeNewer(v)
    elseif ns.VersionNewer(mine, v) and kind == "VQ" then
        replyVersion()
    end
    return true
end

function ns.Peer.OnMessage(channel, sender, payload, bnGameId)
    if ns.Plain(payload) and type(payload) == "string" and string.sub(payload, 1, 2) == "3|" then
        if ns.Discovery and ns.Discovery.OnMessage then
            return ns.Discovery.OnMessage(channel, sender, payload, bnGameId)
        end
        return false
    end
    if channel == "GUILD" and ns.Peer.OnVersion(channel, payload) then
        return true
    end
    if not ns.Peer.Enabled() then
        return false
    end
    if not ns.Plain(payload) then
        return false
    end
    if sender ~= nil and not ns.Plain(sender) then
        return false
    end
    local kind, parts = ns.Peer.Decode(payload)
    if not kind then
        return false
    end
    if string.sub(kind, 1, 4) == "GRP_" then
        local grpSender = sender
        local senderTag
        if bnGameId then
            local btag, charFull = bnetInfoForGameId(bnGameId)
            senderTag = btag
            if charFull and charFull ~= "" then
                grpSender = charFull
            elseif btag and btag ~= "" then
                grpSender = btag
            end
        end
        if senderTag and parts[3] then
            local g = groupRoom(parts[3])
            if g and type(g.btags) == "table" and g.btags[senderTag] and grpSender then
                addMember(g, grpSender)
            end
        end
        return onGroupMessage(kind, parts, grpSender)
    end
    if not KNOWN_KINDS[kind] then
        return false
    end
    local c = findConvoForIncoming(sender, bnGameId)
    if not c then
        return false
    end
    local p = ensurePeer(c.key)
    local wasLinked = p.linked == true
    p.linked = true
    if not wasLinked and ns.MaybePeerUnlockToast then
        ns.MaybePeerUnlockToast()
    end

    if kind == "HELLO" or kind == "HELLO_ACK" then
        p.ver = parts[3] or PROTO
        p.color = cleanHex(parts[4])
        p.font = cleanFont(parts[5])
        p.mood = cleanMood(parts[6])
        p.caps = type(parts[7]) == "string" and parts[7] or ""
        if kind == "HELLO" then
            local color, font, mood = "", "", ""
            if ns.Setting("privacyShareStyle") ~= false then
                color, font, mood = myStyle()
            end
            sendRaw(c, ns.Peer.Encode("HELLO_ACK", PROTO, color, font, mood, LOCAL_CAPS))
        end
        if ns.Discovery and ns.Discovery.NotePeer and c and not c.bn then
            local zone
            if ns.Presence and ns.Presence.Info then
                local info = ns.Presence.Info(c)
                zone = info and info.zone or nil
            end
            ns.Discovery.NotePeer(c.name or sender, nil, c.class, zone)
        end
    elseif kind == "STYLE" then
        p.color = cleanHex(parts[3])
        p.font = cleanFont(parts[4])
        p.mood = cleanMood(parts[5])
    elseif kind == "THEME" then
        local prev = c.peerTheme or "default"
        local id = cleanTheme(parts[3])
        c.peerTheme = id ~= "default" and id or nil
        if prev ~= id then
            local who = ns.DisplayName and ns.DisplayName(c) or sender
            appendThemeNotice(c, who, prev, id)
        end
    elseif kind == "TYPING" then
        if ns.Setting("peerTyping") ~= false then
            local on = parts[3] == "1"
            p.typing = on
            p.typingUntil = on and (GetTime() + TYPING_TIMEOUT) or 0
            if on and C_Timer and C_Timer.After then
                local key = c.key
                C_Timer.After(TYPING_TIMEOUT + 0.2, function()
                    local cur = peers[key]
                    if cur and cur.typing and GetTime() >= (cur.typingUntil or 0) then
                        cur.typing = false
                        if ns.Fire then ns.Fire(key, "peer") end
                    end
                end)
            end
        end
    elseif kind == "READ" then
        if ns.Setting("peerTyping") ~= false then
            local seq = tonumber(parts[3])
            if seq and seq > (p.seenSeq or 0) then
                p.seenSeq = seq
            end
        end
    elseif kind == "REACT" then
        local seq = tonumber(parts[3])
        local emoji = cleanEmoji(parts[4])
        local msg = seq and emoji and findMsgBySeq(c, seq)
        if msg then
            if type(msg.reactions) ~= "table" then
                msg.reactions = {}
            end
            local entry = msg.reactions[emoji]
            if type(entry) ~= "table" then
                entry = {}
                msg.reactions[emoji] = entry
            end
            entry.peer = not entry.peer
            if not entry.me and not entry.peer then
                msg.reactions[emoji] = nil
            end
            if ns.BumpRev then ns.BumpRev(c) end
        end
    elseif kind == "STAMP" then
        local emoji = cleanEmoji(parts[3])
        if emoji then
            if type(c.msgs) ~= "table" then
                c.msgs = {}
            end
            c.msgs[#c.msgs + 1] = {
                me = false,
                stamp = emoji,
                text = ":" .. emoji .. ":",
                t = time(),
                seq = ns.Peer.NextSeq(),
            }
            if ns.BumpRev then ns.BumpRev(c) end
            if ns.Fire then
                ns.Fire(c.key, "heard")
            end
            return true
        end
    elseif kind == "QUOTE" then
        local seq = tonumber(parts[3]) or 0
        local excerpt = parts[4] or ""
        if excerpt ~= "" then
            p.pendingQuote = {
                seq = seq,
                text = excerpt,
                at = GetTime(),
            }
        end
    elseif kind == "NUDGE" then
        if ns.Setting("peerNudge") ~= false then
            local now = GetTime()
            if not p.lastNudge or (now - p.lastNudge) >= NUDGE_COOLDOWN then
                p.lastNudge = now
                if ns.PlaySound then
                    ns.PlaySound("in")
                end
                if type(FlashClientIcon) == "function" then
                    pcall(FlashClientIcon)
                end
            end
        end
    else
        return false
    end

    if ns.Fire then
        ns.Fire(c.key, "peer")
    end
    return true
end

local prefixState = "not called"

function ns.Peer.Init()
    if initialized then
        return
    end
    initialized = true
    if C_ChatInfo and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function" then
        local ok, registered = ns.SafeCall("Peer.RegisterPrefix", C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
        prefixState = ok and tostring(registered) or "error"
    else
        prefixState = "unavailable"
    end
    if ns.eventFrame then
        ns.eventFrame:RegisterEvent("CHAT_MSG_ADDON")
        ns.eventFrame:RegisterEvent("BN_CHAT_MSG_ADDON")
        ns.eventFrame:RegisterEvent("BN_FRIEND_INFO_CHANGED")
        ns.eventFrame:RegisterEvent("BN_FRIEND_ACCOUNT_ONLINE")
        ns.eventFrame:RegisterEvent("BN_FRIEND_ACCOUNT_OFFLINE")
    end
    -- Say hello to group members once the game has settled, so anyone who
    -- was offline can catch up with us.
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(8, function()
            ns.Peer.SyncGroups()
        end)
        -- Ask the guild for versions once the game has settled.
        C_Timer.After(20, function()
            ns.Peer.AnnounceVersion()
        end)
    end
end

-- Debug snapshot: linked and known peer counts, prefix state, and active groups.
function ns.Peer.Summary()
    local linked, known = 0, 0
    for _, p in pairs(peers) do
        known = known + 1
        if p.linked then
            linked = linked + 1
        end
    end
    local groups = ns.Peer.Groups and #ns.Peer.Groups() or 0
    return linked, known, prefixState, groups
end

function ns.Peer.ResetForTest()
    peers = {}
    greeted = {}
    lastTypingSent = {}
    lastTypingState = {}
    lastReadSent = {}
    lastNudgeSent = {}
    invalidateBNetCache()
end
