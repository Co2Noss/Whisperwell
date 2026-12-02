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
    sunwell = "ffd86b",
    arcane  = "b48eff",
    fel     = "4ce86b",
    frost   = "6bd4ff",
    ember   = "ff784d",
    void    = "9d6bff",
    rose    = "ff85b3",
}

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

function ns.Peer.Greet(c)
    if not ns.Peer.Enabled() or not c or c.demo or not c.key then
        return false
    end
    if greeted[c.key] then
        return false
    end
    local color, font, mood = myStyle()
    local payload = ns.Peer.Encode("HELLO", PROTO, color, font, mood)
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

-- Lowercase Name-Realm with no spaces. A bare name gets our own realm, so
-- "Zara" from the same realm matches "Zara-Area52".
local function memberKey(name)
    if type(name) ~= "string" or name == "" then return nil end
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
        local ok = ns.SafeCall("Peer.SendAddonMessage", C_ChatInfo.SendAddonMessage, PREFIX, payload, "WHISPER", targetName)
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

local function broadcastGroup(c, payload)
    if not c or not c.group or type(c.members) ~= "table" or type(payload) ~= "string" then
        return 0
    end
    local me = memberKey(myPlayerName())
    local sent = 0
    for k, name in pairs(c.members) do
        if k ~= me and type(name) == "string" and name ~= "" then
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
            local payload = ns.Peer.Encode("GRP_MSG", g.groupId, m.origin, m.seq, m.text)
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
    return sendRaw(targetConvo, payload)
end

function ns.Peer.AcceptGroupInvite(inv)
    if not ns.Peer.Enabled() or type(inv) ~= "table" or not inv.roomId or not inv.secret or inv.secret == "" then
        return nil
    end
    local c = ensureGroupConvo(inv.roomId, inv.roomName)
    c.secret = inv.secret
    if type(inv.members) == "table" then
        for i = 1, #inv.members do
            addMember(c, inv.members[i])
        end
    end
    if inv.from and inv.from ~= "" then
        addMember(c, inv.from)
    end
    addMember(c, myPlayerName())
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
    -- Pipes would be rewritten on the wire, so swap them out first.
    text = string.gsub(text, "[|\r\n]", " ")
    text = string.match(text, "^%s*(.-)%s*$")
    if not text or text == "" then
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
    if #text > avail then
        text = string.sub(text, 1, avail)
    end
    local payload = ns.Peer.Encode("GRP_MSG", c.groupId, me, seq, text)
    if not payload then
        return false
    end
    if not storeMsg(c, me, seq, text, true) then
        return false
    end
    c.last = time()
    broadcastGroup(c, payload)
    if ns.Fire then
        ns.Fire(c.key, "sent")
    end
    return true
end

function ns.Peer.SetTheme(c, themeId)
    if not c or c.demo then return false end
    local id = cleanTheme(themeId)
    c.peerTheme = id ~= "default" and id or nil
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

function ns.Peer.NotifyTyping(c, active)
    if not ns.Peer.Enabled() or ns.Setting("peerTyping") == false then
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
    if not ns.Peer.Enabled() or ns.Setting("peerTyping") == false then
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
        local id = cleanTheme(parts[4])
        g.peerTheme = id ~= "default" and id or nil
        if ns.Fire then
            ns.Fire(g.key, "peer")
        end
        return true
    end
    return false
end

function ns.Peer.OnMessage(channel, sender, payload, bnGameId)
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
        return onGroupMessage(kind, parts, sender)
    end
    local c = findConvoForIncoming(sender, bnGameId)
    if not c then
        return false
    end
    local p = ensurePeer(c.key)
    p.linked = true

    if kind == "HELLO" or kind == "HELLO_ACK" then
        p.ver = parts[3] or PROTO
        p.color = cleanHex(parts[4])
        p.font = cleanFont(parts[5])
        p.mood = cleanMood(parts[6])
        if kind == "HELLO" then
            local color, font, mood = myStyle()
            sendRaw(c, ns.Peer.Encode("HELLO_ACK", PROTO, color, font, mood))
        end
    elseif kind == "STYLE" then
        p.color = cleanHex(parts[3])
        p.font = cleanFont(parts[4])
        p.mood = cleanMood(parts[5])
    elseif kind == "THEME" then
        local id = cleanTheme(parts[3])
        c.peerTheme = id ~= "default" and id or nil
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
            if ns.Fire then
                ns.Fire(c.key, "heard")
            end
            return true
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
    end
    -- Say hello to group members once the game has settled, so anyone who
    -- was offline can catch up with us.
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(8, function()
            ns.Peer.SyncGroups()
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
end
