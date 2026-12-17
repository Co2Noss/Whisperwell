local _, ns = ...

ns.Discovery = ns.Discovery or {}

local PREFIX = "WHISPERWELL"
local DISC_PROTO = "3"
local CHANNEL_NAME = "WhisperwellDiscovery"
local MAX_PAYLOAD = 255
local MAX_NAME = 64
local MAX_VERSION = 16
local MAX_CLASS = 20
local MAX_ZONE = 48
local MAX_LOCALE = 8
local MAX_USERS = 200
local ENTRY_TTL = 900
local JOIN_DELAY = 60
local ANNOUNCE_INTERVAL = 180
local ANNOUNCE_INITIAL_DELAY = 5
local ANNOUNCE_MIN_GAP = 30
local INCOMING_MIN_GAP = 10
local REPLY_MIN_GAP = 30

local VALID_SHARE = {
    everyone = true,
    friends_guild = true,
    nobody = true,
}

ns.Discovery.PREFIX = PREFIX
ns.Discovery.PROTO = DISC_PROTO
ns.Discovery.CHANNEL_NAME = CHANNEL_NAME
ns.Discovery.ENTRY_TTL = ENTRY_TTL
ns.Discovery.MAX_USERS = MAX_USERS

local users = {}
local lastIncomingAt = {}
local lastReplyAt = {}
local lastAnnounceAt = nil
local initialized = false
local joined = false
local announceTicker = nil
local pendingJoinToken = 0
local cleanField

local function safeCall(where, fn, ...)
    if type(fn) ~= "function" then
        return false
    end
    if ns.SafeCall then
        return ns.SafeCall(where, fn, ...)
    end
    return pcall(fn, ...)
end

local function isPlain(v)
    if ns.Plain then
        return ns.Plain(v)
    end
    return v ~= nil
end

local function nowEpoch(override)
    if type(override) == "number" then
        return override
    end
    if type(time) == "function" then
        return time()
    end
    return 0
end

local function nowMono(override)
    if type(override) == "number" then
        return override
    end
    if type(GetTime) == "function" then
        return GetTime()
    end
    return nowEpoch()
end

local function inCombat()
    if ns.Locked and ns.Locked() then
        return true
    end
    if type(InCombatLockdown) == "function" and InCombatLockdown() then
        return true
    end
    return false
end

local function myVersion()
    local v = (ns.Version and ns.Version()) or ns.VERSION or "0.0.0"
    v = tostring(v)
    v = string.gsub(v, "[|\r\n]", "")
    if #v > MAX_VERSION then
        v = string.sub(v, 1, MAX_VERSION)
    end
    return v
end

local function myClassToken()
    if type(UnitClass) ~= "function" then
        return nil
    end
    local ok, _, classToken = pcall(UnitClass, "player")
    if not ok then
        return nil
    end
    return cleanField(classToken, MAX_CLASS)
end

-- WoW client language code from GetLocale (enUS, deDE, zhCN, ...). ASCII only,
-- so it stays safe on the discovery wire next to Name-Realm and zone ids.
local function myLocale()
    if type(GetLocale) ~= "function" then
        return nil
    end
    local ok, loc = pcall(GetLocale)
    if not ok then
        return nil
    end
    return cleanField(loc, MAX_LOCALE)
end

local function myZoneName()
    if type(GetRealZoneText) == "function" then
        local ok, zone = pcall(GetRealZoneText)
        if ok then
            return cleanField(zone, MAX_ZONE)
        end
    end
    return nil
end

-- Stable zone token for the wire. Prefer a numeric map/area id ("#85") so each
-- client can localize. Localized GetRealZoneText strings break ASCII-only payloads
-- (accents) and show the sender's language to everyone else.
local function myZoneId()
    if C_Map and type(C_Map.GetBestMapForUnit) == "function" then
        local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
        if ok and type(id) == "number" and id > 0 then
            return id
        end
    end
    return nil
end

local function zoneNameForId(id)
    if type(id) ~= "number" or id <= 0 then
        return nil
    end
    local forever = ns.IsForever and ns.IsForever()
    if forever and C_Map and type(C_Map.GetAreaInfo) == "function" then
        local ok, name = pcall(C_Map.GetAreaInfo, id)
        if ok and type(name) == "string" and name ~= "" then
            return name
        end
    end
    if C_Map and type(C_Map.GetMapInfo) == "function" then
        local ok, info = pcall(C_Map.GetMapInfo, id)
        if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
            return info.name
        end
    end
    if C_Map and type(C_Map.GetAreaInfo) == "function" then
        local ok, name = pcall(C_Map.GetAreaInfo, id)
        if ok and type(name) == "string" and name ~= "" then
            return name
        end
    end
    if type(GetRealZoneText) == "function" then
        local ok, name = pcall(GetRealZoneText, id)
        if ok and type(name) == "string" and name ~= "" then
            return name
        end
    end
    return nil
end

local function parseZoneField(zoneField)
    if type(zoneField) ~= "string" or zoneField == "" then
        return nil, nil
    end
    local idText = string.match(zoneField, "^#(%d+)$")
    if idText then
        local id = tonumber(idText)
        local name = zoneNameForId(id)
        if name then
            return name, id
        end
        return "#" .. tostring(id), id
    end
    -- Legacy 1.4.1 and earlier: localized zone text from the sender's client.
    return zoneField, nil
end

function ns.Discovery.ResolveZone(zoneField)
    local name = parseZoneField(zoneField)
    return name
end

local function myZoneWire()
    local id = myZoneId()
    if id then
        return "#" .. tostring(id)
    end
    return ""
end

local function myPlayerName()
    local name, realm
    if type(UnitFullName) == "function" then
        local ok, n, r = pcall(UnitFullName, "player")
        if ok then
            name, realm = n, r
        end
    end
    if not isPlain(name) or type(name) ~= "string" or name == "" then
        if type(UnitName) == "function" then
            local ok, n, r = pcall(UnitName, "player")
            if ok then
                name = n
                if not isPlain(realm) or type(realm) ~= "string" or realm == "" then
                    realm = r
                end
            end
        end
    end
    if not isPlain(name) or type(name) ~= "string" or name == "" then
        return nil
    end
    if not isPlain(realm) or type(realm) ~= "string" or realm == "" then
        if type(GetNormalizedRealmName) == "function" then
            local ok, r = pcall(GetNormalizedRealmName)
            if ok and isPlain(r) and type(r) == "string" and r ~= "" then
                realm = r
            end
        end
    end
    if isPlain(realm) and type(realm) == "string" and realm ~= "" then
        return name .. "-" .. realm
    end
    return name
end

local function normalizeKey(name)
    if not isPlain(name) or type(name) ~= "string" or name == "" then
        return nil
    end
    local key = string.lower(name)
    if not string.find(key, "-", 1, true) then
        if type(GetNormalizedRealmName) == "function" then
            local ok, realm = pcall(GetNormalizedRealmName)
            if ok and isPlain(realm) and type(realm) == "string" and realm ~= "" then
                key = key .. "-" .. string.lower(realm)
            end
        end
    end
    key = string.gsub(key, "%s", "")
    if key == "" then
        return nil
    end
    return key
end

cleanField = function(v, maxLen)
    if not isPlain(v) or type(v) ~= "string" then
        return nil
    end
    v = string.gsub(v, "[|\r\n]", "")
    v = string.match(v, "^%s*(.-)%s*$") or ""
    if v == "" then
        return nil
    end
    if maxLen and #v > maxLen then
        v = string.sub(v, 1, maxLen)
    end
    return v
end

local function isAsciiSafe(s)
    if type(s) ~= "string" or s == "" then
        return false
    end
    -- ASCII printable only (space through tilde). WoW is Lua 5.1 and has no %g.
    if string.find(s, "[^\32-\126]") then
        return false
    end
    return true
end

function ns.Discovery.IsEnabled()
    return ns.Setting ~= nil and ns.Setting("discoveryOn") == true
end

function ns.Discovery.ShareMode()
    local mode = ns.Setting and ns.Setting("discoverySharing") or "everyone"
    if type(mode) == "string" and VALID_SHARE[mode] then
        return mode
    end
    return "everyone"
end

local function hideTable(create)
    if type(WhisperwellDB) ~= "table" then
        if not create then
            return nil
        end
        if ns.InitDB then
            ns.InitDB()
        else
            WhisperwellDB = {}
        end
    end
    if type(WhisperwellDB.discoveryHide) ~= "table" then
        if not create then
            return nil
        end
        WhisperwellDB.discoveryHide = {}
    end
    return WhisperwellDB.discoveryHide
end

function ns.Discovery.IsHidden(name)
    local key = normalizeKey(name)
    if not key then
        return false
    end
    local tbl = hideTable(false)
    return tbl ~= nil and tbl[key] == true
end

function ns.Discovery.Hide(name)
    local key = normalizeKey(name)
    if not key then
        return false
    end
    local tbl = hideTable(true)
    tbl[key] = true
    users[key] = nil
    if ns.Fire then
        ns.Fire("discovery")
    end
    return true
end

function ns.Discovery.Unhide(name)
    local key = normalizeKey(name)
    if not key then
        return false
    end
    local tbl = hideTable(false)
    if not tbl or not tbl[key] then
        return false
    end
    tbl[key] = nil
    if ns.Fire then
        ns.Fire("discovery")
    end
    return true
end

local function encode(kind, nameRealm, version, shareMode, classToken, zoneName, locale)
    local cleanName = cleanField(nameRealm, MAX_NAME)
    local cleanVer = cleanField(version, MAX_VERSION)
    if not cleanName or not cleanVer then
        return nil
    end
    local msg
    if kind == "HI" or kind == "R" then
        local mode = (type(shareMode) == "string" and VALID_SHARE[shareMode]) and shareMode or "everyone"
        local cls = cleanField(classToken, MAX_CLASS) or ""
        local zone = cleanField(zoneName, MAX_ZONE) or ""
        local loc = cleanField(locale, MAX_LOCALE) or ""
        -- Locale is optional for older clients: they ignore trailing fields.
        msg = DISC_PROTO .. "|" .. kind .. "|" .. cleanName .. "|" .. cleanVer .. "|" .. mode .. "|" .. cls .. "|" .. zone .. "|" .. loc
    elseif kind == "Q" then
        msg = DISC_PROTO .. "|Q|" .. cleanName .. "|" .. cleanVer
    else
        return nil
    end
    if #msg > MAX_PAYLOAD or not isAsciiSafe(msg) then
        return nil
    end
    return msg
end

function ns.Discovery.EncodeAnnounce()
    local me = myPlayerName()
    if not me then
        return nil
    end
    return encode("HI", me, myVersion(), ns.Discovery.ShareMode(), myClassToken(), myZoneWire(), myLocale())
end

function ns.Discovery.EncodeQuery()
    local me = myPlayerName()
    if not me then
        return nil
    end
    return encode("Q", me, myVersion())
end

function ns.Discovery.EncodeReply()
    local me = myPlayerName()
    if not me then
        return nil
    end
    return encode("R", me, myVersion(), ns.Discovery.ShareMode(), myClassToken(), myZoneWire(), myLocale())
end

function ns.Discovery.Self()
    local me = myPlayerName()
    if not me then
        return nil
    end
    local zoneId = myZoneId()
    local zone = myZoneName() or zoneNameForId(zoneId)
    return {
        name = me,
        version = myVersion(),
        share = ns.Discovery.ShareMode(),
        class = myClassToken(),
        zone = zone,
        zoneId = zoneId,
        locale = myLocale(),
        source = "self",
        lastSeen = nowEpoch(),
    }
end

function ns.Discovery.Decode(payload)
    if not isPlain(payload) or type(payload) ~= "string" or payload == "" or #payload > MAX_PAYLOAD then
        return nil
    end
    if not isAsciiSafe(payload) then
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
    if parts[1] ~= DISC_PROTO then
        return nil
    end
    local kind = parts[2]
    local nameRealm = parts[3]
    local version = parts[4]
    if not nameRealm or nameRealm == "" or #nameRealm > MAX_NAME then
        return nil
    end
    if not version or version == "" or #version > MAX_VERSION then
        return nil
    end
    if kind == "HI" or kind == "R" then
        local shareMode = parts[5]
        if not shareMode or not VALID_SHARE[shareMode] then
            return nil
        end
        local classToken = cleanField(parts[6], MAX_CLASS)
        local zoneName = cleanField(parts[7], MAX_ZONE)
        -- Missing on 1.4.4 and earlier announces; empty string means unknown.
        local locale = cleanField(parts[8], MAX_LOCALE)
        return kind, nameRealm, version, shareMode, classToken, zoneName, locale
    elseif kind == "Q" then
        return kind, nameRealm, version, nil
    end
    return nil
end

local function isFriend(sender)
    local want = normalizeKey(sender)
    if not want then
        return false
    end
    if C_FriendList and type(C_FriendList.GetNumFriends) == "function" and type(C_FriendList.GetFriendInfoByIndex) == "function" then
        local okN, n = pcall(C_FriendList.GetNumFriends)
        if okN and type(n) == "number" then
            for i = 1, n do
                local okI, info = pcall(C_FriendList.GetFriendInfoByIndex, i)
                if okI and type(info) == "table" and info.name then
                    if normalizeKey(info.name) == want then
                        return true
                    end
                end
            end
        end
    end
    return false
end

local function isBNetFriend(sender, bnGameId)
    if bnGameId ~= nil then
        return true
    end
    local want = normalizeKey(sender)
    if not want then
        return false
    end
    if type(BNGetNumFriends) ~= "function" or not C_BattleNet or type(C_BattleNet.GetFriendAccountInfo) ~= "function" then
        return false
    end
    local okN, n = pcall(BNGetNumFriends)
    if not okN or type(n) ~= "number" then
        return false
    end
    for i = 1, n do
        local okI, info = pcall(C_BattleNet.GetFriendAccountInfo, i)
        if okI and type(info) == "table" and type(info.gameAccountInfo) == "table" then
            local g = info.gameAccountInfo
            if type(g.characterName) == "string" and g.characterName ~= "" then
                local full = (type(g.realmName) == "string" and g.realmName ~= "")
                    and (g.characterName .. "-" .. g.realmName)
                    or g.characterName
                if normalizeKey(full) == want then
                    return true
                end
            end
        end
    end
    return false
end

local function isGuildMember(sender)
    local want = normalizeKey(sender)
    if not want then
        return false
    end
    if type(IsInGuild) ~= "function" or not IsInGuild() then
        return false
    end
    if type(GetNumGuildMembers) ~= "function" or type(GetGuildRosterInfo) ~= "function" then
        return false
    end
    local okN, total = pcall(GetNumGuildMembers)
    if not okN or type(total) ~= "number" then
        return false
    end
    for i = 1, total do
        local okG, fullName = pcall(GetGuildRosterInfo, i)
        if okG and type(fullName) == "string" and fullName ~= "" then
            if normalizeKey(fullName) == want then
                return true
            end
        end
    end
    return false
end

local function isFriendOrGuild(sender, bnGameId)
    return isBNetFriend(sender, bnGameId) or isFriend(sender) or isGuildMember(sender)
end

local function sourceForChannel(channel, sender, bnGameId)
    if bnGameId ~= nil then
        return "friend"
    end
    if channel == "GUILD" then
        return "guild"
    end
    if channel == "PARTY" or channel == "RAID" or channel == "INSTANCE_CHAT" then
        return "group"
    end
    if channel == "WHISPER" then
        if isFriend(sender) or isBNetFriend(sender, nil) then
            return "friend"
        end
        if isGuildMember(sender) then
            return "guild"
        end
        return "channel"
    end
    return "channel"
end

local function countUsers()
    local n = 0
    for _ in pairs(users) do
        n = n + 1
    end
    return n
end

local function evictOldest()
    local oldestKey, oldestTime
    for k, entry in pairs(users) do
        local t = entry.lastSeen or 0
        if not oldestTime or t < oldestTime then
            oldestKey = k
            oldestTime = t
        end
    end
    if oldestKey then
        users[oldestKey] = nil
    end
end

function ns.Discovery.Prune(now)
    local cutoff = nowEpoch(now) - ENTRY_TTL
    local removed = 0
    for k, entry in pairs(users) do
        if (entry.lastSeen or 0) < cutoff then
            users[k] = nil
            removed = removed + 1
        end
    end
    return removed
end

local function storeUser(nameRealm, version, shareMode, source, now, classToken, zoneField, kind, locale)
    local key = normalizeKey(nameRealm)
    if not key then
        return false
    end
    local me = normalizeKey(myPlayerName())
    if me and key == me then
        return false
    end
    if ns.Discovery.IsHidden(key) then
        return false
    end
    local ts = nowEpoch(now)
    local mono = nowMono(now)
    local prev = lastIncomingAt[key]
    if prev and (mono - prev) < INCOMING_MIN_GAP then
        return false
    end
    lastIncomingAt[key] = mono

    if not users[key] and countUsers() >= MAX_USERS then
        ns.Discovery.Prune(ts)
        if countUsers() >= MAX_USERS then
            evictOldest()
        end
    end

    local zoneName, zoneId = parseZoneField(zoneField)
    users[key] = {
        name = nameRealm,
        version = version,
        share = shareMode,
        class = classToken,
        zone = zoneName,
        zoneId = zoneId,
        locale = cleanField(locale, MAX_LOCALE),
        lastSeen = ts,
        source = source or "channel",
        kind = (kind == "HI" or kind == "R" or kind == "peer") and kind or nil,
    }
    if ns.Fire then
        ns.Fire("discovery")
    end
    return true
end

local function getChannelId()
    if type(GetChannelName) ~= "function" then
        return nil
    end
    local ok, id = pcall(GetChannelName, CHANNEL_NAME)
    if ok and type(id) == "number" and id > 0 then
        return id
    end
    return nil
end

local function sendChannel(payload)
    if inCombat() or type(payload) ~= "string" or payload == "" or #payload > MAX_PAYLOAD then
        return false
    end
    local chanId = getChannelId()
    if not chanId then
        return false
    end
    if C_ChatInfo and type(C_ChatInfo.SendAddonMessage) == "function" then
        local ok = safeCall("Discovery.SendChannel", C_ChatInfo.SendAddonMessage, PREFIX, payload, "CHANNEL", chanId)
        return ok == true
    end
    return false
end

local function sendDirect(target, payload, bnGameId)
    if inCombat() or type(payload) ~= "string" or payload == "" or #payload > MAX_PAYLOAD then
        return false
    end
    if bnGameId ~= nil then
        if type(BNSendGameData) == "function" then
            local ok = safeCall("Discovery.BNSendGameData", BNSendGameData, bnGameId, PREFIX, payload)
            return ok == true
        end
        return false
    end
    if type(target) ~= "string" or target == "" then
        return false
    end
    if C_ChatInfo and type(C_ChatInfo.SendAddonMessage) == "function" then
        local ok = safeCall("Discovery.SendWhisper", C_ChatInfo.SendAddonMessage, PREFIX, payload, "WHISPER", target)
        return ok == true
    end
    return false
end

local function stopTicker()
    if announceTicker and type(announceTicker.Cancel) == "function" then
        pcall(announceTicker.Cancel, announceTicker)
    end
    announceTicker = nil
end

local function startTicker()
    stopTicker()
    if C_Timer and type(C_Timer.NewTicker) == "function" then
        announceTicker = C_Timer.NewTicker(ANNOUNCE_INTERVAL, function()
            if ns.Discovery.IsEnabled() then
                ns.Discovery.Announce(false)
            else
                stopTicker()
            end
        end)
    end
end

local function joinChannel()
    if not ns.Discovery.IsEnabled() then
        return false
    end
    if type(JoinChannelByName) == "function" then
        safeCall("Discovery.JoinChannel", JoinChannelByName, CHANNEL_NAME)
    end
    joined = true
    return true
end

local function leaveChannel()
    if type(LeaveChannelByName) == "function" then
        safeCall("Discovery.LeaveChannel", LeaveChannelByName, CHANNEL_NAME)
    end
    joined = false
end

function ns.Discovery.EnsureChannel()
    if not ns.Discovery.IsEnabled() then
        return false
    end
    if not getChannelId() then
        joinChannel()
    else
        joined = true
    end
    return getChannelId() ~= nil
end

function ns.Discovery.Announce(force)
    if not ns.Discovery.IsEnabled() then
        return false
    end
    if ns.Discovery.ShareMode() ~= "everyone" then
        return false
    end
    local mono = nowMono()
    if not force and lastAnnounceAt and (mono - lastAnnounceAt) < ANNOUNCE_MIN_GAP then
        return false
    end
    ns.Discovery.EnsureChannel()
    local payload = ns.Discovery.EncodeAnnounce()
    if not payload then
        return false
    end
    if sendChannel(payload) then
        lastAnnounceAt = mono
        return true
    end
    return false
end

function ns.Discovery.Query(target, bnGameId)
    if not ns.Discovery.IsEnabled() then
        return false
    end
    local payload = ns.Discovery.EncodeQuery()
    if not payload then
        return false
    end
    return sendDirect(target, payload, bnGameId)
end

-- Ask whoever is on WhisperwellDiscovery to reply. Channel-only so offline
-- whisper contacts never produce "No player named ..." chat spam.
function ns.Discovery.QueryChannel()
    if not ns.Discovery.IsEnabled() then
        return false
    end
    ns.Discovery.EnsureChannel()
    local payload = ns.Discovery.EncodeQuery()
    if not payload then
        return false
    end
    return sendChannel(payload)
end

-- Peer Link sighting: show linked whispers in Who without waiting on the public channel.
function ns.Discovery.NotePeer(nameRealm, version, classToken, zoneName)
    if not ns.Discovery.IsEnabled() then
        return false
    end
    if type(nameRealm) ~= "string" or nameRealm == "" then
        return false
    end
    local ver = cleanField(version, MAX_VERSION) or "?"
    return storeUser(nameRealm, ver, "everyone", "peer", nil, cleanField(classToken, MAX_CLASS), cleanField(zoneName, MAX_ZONE), "peer")
end

function ns.Discovery.OnMessage(channel, sender, payload, bnGameId)
    if not isPlain(payload) or type(payload) ~= "string" then
        return false
    end
    if string.sub(payload, 1, #DISC_PROTO + 1) ~= (DISC_PROTO .. "|") then
        return false
    end
    if not ns.Discovery.IsEnabled() then
        return true
    end
    if sender ~= nil and not isPlain(sender) then
        return true
    end
    local kind, nameRealm, version, shareMode, classToken, zoneName, locale = ns.Discovery.Decode(payload)
    if not kind then
        return true
    end
    local senderKey = normalizeKey(sender or nameRealm)
    if senderKey and ns.Discovery.IsHidden(senderKey) then
        return true
    end
    if kind == "HI" or kind == "R" then
        local src = sourceForChannel(channel, sender or nameRealm, bnGameId)
        storeUser(nameRealm, version, shareMode, src, nil, classToken, zoneName, kind, locale)
        return true
    elseif kind == "Q" then
        local mode = ns.Discovery.ShareMode()
        if mode == "nobody" then
            return true
        end
        if mode == "friends_guild" and not isFriendOrGuild(sender or nameRealm, bnGameId) then
            return true
        end
        local mono = nowMono()
        if senderKey then
            local prev = lastReplyAt[senderKey]
            if prev and (mono - prev) < REPLY_MIN_GAP then
                return true
            end
            lastReplyAt[senderKey] = mono
        end
        local reply = ns.Discovery.EncodeReply()
        if reply then
            sendDirect(sender or nameRealm, reply, bnGameId)
        end
        return true
    end
    return true
end

function ns.Discovery.SetEnabled(on)
    local enable = on == true
    if ns.SetSetting then
        ns.SetSetting("discoveryOn", enable)
    end
    pendingJoinToken = pendingJoinToken + 1
    if enable then
        joinChannel()
        startTicker()
        if C_Timer and type(C_Timer.After) == "function" then
            local token = pendingJoinToken
            C_Timer.After(ANNOUNCE_INITIAL_DELAY, function()
                if token == pendingJoinToken and ns.Discovery.IsEnabled() then
                    ns.Discovery.Announce(true)
                end
            end)
        else
            ns.Discovery.Announce(true)
        end
    else
        stopTicker()
        leaveChannel()
        users = {}
        lastIncomingAt = {}
        lastReplyAt = {}
        lastAnnounceAt = nil
    end
    if ns.Fire then
        ns.Fire("discovery")
    end
    return enable
end

local function sortUsers(a, b)
    if a.lastSeen ~= b.lastSeen then
        return a.lastSeen > b.lastSeen
    end
    return string.lower(a.name or "") < string.lower(b.name or "")
end

function ns.Discovery.List(now)
    if not ns.Discovery.IsEnabled() then
        return {}
    end
    ns.Discovery.Prune(now)
    local out = {}
    for _, entry in pairs(users) do
        if not ns.Discovery.IsHidden(entry.name) then
            out[#out + 1] = entry
        end
    end
    table.sort(out, sortUsers)
    return out
end

function ns.Discovery.Count(now)
    if not ns.Discovery.IsEnabled() then
        return 0
    end
    ns.Discovery.Prune(now)
    local n = 0
    for _, entry in pairs(users) do
        if not ns.Discovery.IsHidden(entry.name) then
            n = n + 1
        end
    end
    return n
end

function ns.Discovery.Init()
    if initialized then
        return
    end
    initialized = true
    if C_ChatInfo and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function" then
        safeCall("Discovery.RegisterPrefix", C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
    end
    if ns.eventFrame and type(ns.eventFrame.RegisterEvent) == "function" then
        ns.eventFrame:RegisterEvent("CHAT_MSG_ADDON")
        ns.eventFrame:RegisterEvent("BN_CHAT_MSG_ADDON")
    end
    if ns.Discovery.IsEnabled() then
        pendingJoinToken = pendingJoinToken + 1
        local token = pendingJoinToken
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(JOIN_DELAY, function()
                if token == pendingJoinToken and ns.Discovery.IsEnabled() then
                    joinChannel()
                    startTicker()
                    C_Timer.After(ANNOUNCE_INITIAL_DELAY, function()
                        if token == pendingJoinToken and ns.Discovery.IsEnabled() then
                            ns.Discovery.Announce(true)
                        end
                    end)
                end
            end)
        else
            joinChannel()
            ns.Discovery.Announce(true)
        end
    end
end

function ns.Discovery.ResetForTest()
    stopTicker()
    pendingJoinToken = pendingJoinToken + 1
    users = {}
    lastIncomingAt = {}
    lastReplyAt = {}
    lastAnnounceAt = nil
    initialized = false
    joined = false
end
