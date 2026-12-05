local _, ns = ...

ns.Presence = ns.Presence or {}

local byName = {}
local byBNet = {}
local eventFrame = nil
local initialized = false

local EVENTS = {
    "FRIENDLIST_UPDATE",
    "BN_FRIEND_INFO_CHANGED",
    "BN_FRIEND_ACCOUNT_ONLINE",
    "BN_FRIEND_ACCOUNT_OFFLINE",
    "GUILD_ROSTER_UPDATE",
}

local STATUS_COLORS = {
    online  = { 0.25, 0.85, 0.35 },
    afk     = { 0.95, 0.72, 0.18 },
    dnd     = { 0.90, 0.28, 0.28 },
    offline = { 0.50, 0.50, 0.50 },
}

local function isPlain(v)
    if ns.Plain then
        return ns.Plain(v)
    end
    if v == nil then return false end
    if type(issecretvalue) == "function" and issecretvalue(v) then
        return false
    end
    return true
end

local function plainStr(v)
    if not isPlain(v) or type(v) ~= "string" then
        return nil
    end
    return v
end

local function plainBool(v)
    if not isPlain(v) then
        return false
    end
    return v and true or false
end

local function plainNum(v)
    if not isPlain(v) or type(v) ~= "number" then
        return nil
    end
    return v
end

local function nameKeys(name)
    local s = plainStr(name)
    if not s or s == "" then
        return nil, nil
    end
    local full = nil
    if type(ns.ToonKey) == "function" then
        local ok, tk = pcall(ns.ToonKey, s)
        if ok and plainStr(tk) and tk ~= "" then
            full = string.lower(tk)
        end
    end
    local lower = string.lower(s)
    local base = string.match(lower, "^([^%-]+)%-") or lower
    return full or lower, base
end

local function entryChanged(a, b)
    if a == nil and b == nil then return false end
    if a == nil or b == nil then return true end
    return a.online ~= b.online
        or a.status ~= b.status
        or a.zone ~= b.zone
        or a.source ~= b.source
end

local function isWatched(key)
    if not key then return false end
    if type(WhisperwellDB) == "table" and type(WhisperwellDB.alerts) == "table" then
        if WhisperwellDB.alerts[key] then
            return true
        end
    end
    if type(ns.Setting) == "function" then
        local alerts = ns.Setting("alerts")
        if type(alerts) == "table" and alerts[key] then
            return true
        end
    end
    return false
end

local function scanCharFriends(outName)
    if type(C_FriendList) ~= "table"
        or type(C_FriendList.GetNumFriends) ~= "function"
        or type(C_FriendList.GetFriendInfoByIndex) ~= "function" then
        return
    end
    local okN, total = pcall(C_FriendList.GetNumFriends)
    total = okN and plainNum(total) or 0
    for i = 1, total do
        local ok, info = pcall(C_FriendList.GetFriendInfoByIndex, i)
        if ok and isPlain(info) and type(info) == "table" then
            local fullKey, baseKey = nameKeys(info.name)
            if fullKey then
                local online = plainBool(info.connected)
                local status = "offline"
                if online then
                    if plainBool(info.dnd) then
                        status = "dnd"
                    elseif plainBool(info.afk) then
                        status = "afk"
                    else
                        status = "online"
                    end
                end
                local zone = online and (plainStr(info.area) or "") or ""
                local entry = {
                    online = online,
                    status = status,
                    zone = zone,
                    source = "friend",
                }
                outName[fullKey] = entry
                if baseKey and not outName[baseKey] then
                    outName[baseKey] = entry
                end
            end
        end
    end
end

local function scanBNetFriends(outBNet, outName)
    if type(BNGetNumFriends) ~= "function"
        or type(C_BattleNet) ~= "table"
        or type(C_BattleNet.GetFriendAccountInfo) ~= "function" then
        return
    end
    local okN, total = pcall(BNGetNumFriends)
    total = okN and plainNum(total) or 0
    for i = 1, total do
        local ok, info = pcall(C_BattleNet.GetFriendAccountInfo, i)
        if ok and isPlain(info) and type(info) == "table" then
            local bnetID = plainNum(info.bnetAccountID)
            if bnetID then
                local game = isPlain(info.gameAccountInfo) and type(info.gameAccountInfo) == "table" and info.gameAccountInfo or nil
                local online = game ~= nil and plainBool(game.isOnline)
                local status = "offline"
                if online then
                    if plainBool(info.isDND) or (game and plainBool(game.isGameBusy)) then
                        status = "dnd"
                    elseif plainBool(info.isAFK) or (game and plainBool(game.isGameAFK)) then
                        status = "afk"
                    else
                        status = "online"
                    end
                end
                local zone = ""
                if online and game then
                    zone = plainStr(game.areaName) or ""
                end
                local entry = {
                    online = online,
                    status = status,
                    zone = zone,
                    source = "bnet",
                }
                outBNet[bnetID] = entry
                if game then
                    local charName = plainStr(game.characterName)
                    if charName and charName ~= "" then
                        local realmName = plainStr(game.realmName)
                        local raw = (realmName and realmName ~= "") and (charName .. "-" .. realmName) or charName
                        local fullKey, baseKey = nameKeys(raw)
                        if fullKey and not outName[fullKey] then
                            outName[fullKey] = entry
                        end
                        if baseKey and not outName[baseKey] then
                            outName[baseKey] = entry
                        end
                    end
                end
            end
        end
    end
end

local function scanGuildRoster(outName)
    if type(GetNumGuildMembers) ~= "function"
        or type(GetGuildRosterInfo) ~= "function" then
        return
    end
    local okN, total = pcall(GetNumGuildMembers)
    total = okN and plainNum(total) or 0
    for i = 1, total do
        local ok, name, _, _, _, _, zone, _, _, online, statusVal = pcall(GetGuildRosterInfo, i)
        if ok then
            local fullKey, baseKey = nameKeys(name)
            if fullKey and not outName[fullKey] then
                local isOnline = plainBool(online)
                local status = "offline"
                if isOnline then
                    if isPlain(statusVal) then
                        if statusVal == 2 or statusVal == "<DND>" then
                            status = "dnd"
                        elseif statusVal == 1 or statusVal == "<AFK>" then
                            status = "afk"
                        else
                            status = "online"
                        end
                    else
                        status = "online"
                    end
                end
                local entry = {
                    online = isOnline,
                    status = status,
                    zone = isOnline and (plainStr(zone) or "") or "",
                    source = "guild",
                }
                outName[fullKey] = entry
                if baseKey and not outName[baseKey] then
                    outName[baseKey] = entry
                end
            end
        end
    end
end

local function notifyAlerts(prevBNet, nextBNet, prevName, nextName)
    local onAlert = ns.Presence.OnAlert
    if type(onAlert) ~= "function" then
        return
    end
    for id, info in pairs(nextBNet) do
        local prev = prevBNet[id]
        if prev and (prev.online ~= info.online or prev.zone ~= info.zone) then
            local alertKey = "bn:" .. tostring(id)
            if isWatched(alertKey) or isWatched(id) then
                if type(ns.SafeCall) == "function" then
                    ns.SafeCall("Presence.OnAlert", onAlert, alertKey, info, prev)
                else
                    pcall(onAlert, alertKey, info, prev)
                end
            end
        end
    end
    for key, info in pairs(nextName) do
        local prev = prevName[key]
        if prev and (prev.online ~= info.online or prev.zone ~= info.zone) then
            if isWatched(key) then
                if type(ns.SafeCall) == "function" then
                    ns.SafeCall("Presence.OnAlert", onAlert, key, info, prev)
                else
                    pcall(onAlert, key, info, prev)
                end
            end
        end
    end
end

function ns.Presence.Refresh()
    local prevName = byName
    local prevBNet = byBNet
    local nextName = {}
    local nextBNet = {}

    scanCharFriends(nextName)
    scanBNetFriends(nextBNet, nextName)
    scanGuildRoster(nextName)

    local changed = false
    for k, v in pairs(nextBNet) do
        if entryChanged(prevBNet[k], v) then
            changed = true
            break
        end
    end
    if not changed then
        for k in pairs(prevBNet) do
            if nextBNet[k] == nil then
                changed = true
                break
            end
        end
    end
    if not changed then
        for k, v in pairs(nextName) do
            if entryChanged(prevName[k], v) then
                changed = true
                break
            end
        end
    end
    if not changed then
        for k in pairs(prevName) do
            if nextName[k] == nil then
                changed = true
                break
            end
        end
    end

    byName = nextName
    byBNet = nextBNet

    if changed then
        notifyAlerts(prevBNet, nextBNet, prevName, nextName)
        if type(ns.Fire) == "function" then
            ns.Fire(nil, "presence")
        end
    end

    return changed
end

function ns.Presence.Get(c)
    if type(c) ~= "table" then
        return nil
    end

    local bnetID = plainNum(c.bn) or plainNum(c.bnetIDAccount)
    if not bnetID then
        local keyStr = plainStr(c.key)
        if keyStr then
            local idStr = string.match(keyStr, "^bn:(%d+)$")
            if idStr then
                bnetID = tonumber(idStr)
            end
        end
    end
    if bnetID and byBNet[bnetID] then
        return byBNet[bnetID]
    end

    local candidates = { c.key, c.name, c.target }
    for i = 1, #candidates do
        local fullKey, baseKey = nameKeys(candidates[i])
        if fullKey and byName[fullKey] then
            return byName[fullKey]
        end
        if baseKey and byName[baseKey] then
            return byName[baseKey]
        end
    end

    return nil
end

function ns.Presence.StatusColor(status)
    local col = STATUS_COLORS[status] or STATUS_COLORS.offline
    return col[1], col[2], col[3]
end

function ns.Presence.Init()
    if initialized then
        return
    end
    initialized = true

    if type(CreateFrame) == "function" then
        eventFrame = CreateFrame("Frame")
        for i = 1, #EVENTS do
            pcall(eventFrame.RegisterEvent, eventFrame, EVENTS[i])
        end
        eventFrame:SetScript("OnEvent", function()
            ns.Presence.Refresh()
        end)
    end

    ns.Presence.Refresh()
end
