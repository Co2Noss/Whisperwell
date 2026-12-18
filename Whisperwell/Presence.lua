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

-- Reuse prior entry tables when fields match so unchanged scans allocate almost nothing.
local function takeEntry(prev, online, status, zone, source)
    if prev
        and prev.online == online
        and prev.status == status
        and prev.zone == zone
        and prev.source == source then
        return prev
    end
    return {
        online = online,
        status = status,
        zone = zone,
        source = source,
    }
end

local function clearMap(t)
    for k in pairs(t) do
        t[k] = nil
    end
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

local function scanCharFriends(outName, prevName)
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
                local entry = takeEntry(prevName and prevName[fullKey], online, status, zone, "friend")
                outName[fullKey] = entry
                if baseKey and not outName[baseKey] then
                    outName[baseKey] = entry
                end
            end
        end
    end
end

local function scanBNetFriends(outBNet, outName, prevBNet)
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
                local entry = takeEntry(prevBNet and prevBNet[bnetID], online, status, zone, "bnet")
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

local function scanGuildRoster(outName, prevName)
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
                local entry = takeEntry(
                    prevName and prevName[fullKey],
                    isOnline,
                    status,
                    isOnline and (plainStr(zone) or "") or "",
                    "guild"
                )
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

-- Micro-menu hover spam fires BN_FRIEND_* dozens of times per second.
-- Coalesce into one roster scan, reuse entry tables, keep maps when unchanged.
local REFRESH_DEBOUNCE = 0.75
local refreshPending = false
local scratchName = {}
local scratchBNet = {}

local function scheduleRefresh()
    if refreshPending then
        return
    end
    refreshPending = true
    local function run()
        refreshPending = false
        ns.Presence.Refresh()
    end
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(REFRESH_DEBOUNCE, run)
    else
        run()
    end
end

function ns.Presence.Refresh()
    local prevName = byName
    local prevBNet = byBNet
    clearMap(scratchName)
    clearMap(scratchBNet)

    scanCharFriends(scratchName, prevName)
    scanBNetFriends(scratchBNet, scratchName, prevBNet)
    scanGuildRoster(scratchName, prevName)

    local changed = false
    for k, v in pairs(scratchBNet) do
        if entryChanged(prevBNet[k], v) then
            changed = true
            break
        end
    end
    if not changed then
        for k in pairs(prevBNet) do
            if scratchBNet[k] == nil then
                changed = true
                break
            end
        end
    end
    if not changed then
        for k, v in pairs(scratchName) do
            if entryChanged(prevName[k], v) then
                changed = true
                break
            end
        end
    end
    if not changed then
        for k in pairs(prevName) do
            if scratchName[k] == nil then
                changed = true
                break
            end
        end
    end

    if not changed then
        -- Live maps untouched; scratch cleared next pass. Reused entries stay alive via byName/byBNet.
        return false
    end

    byName = scratchName
    byBNet = scratchBNet
    scratchName = prevName
    scratchBNet = prevBNet

    notifyAlerts(prevBNet, byBNet, prevName, byName)
    if type(ns.Fire) == "function" then
        ns.Fire(nil, "presence")
    end

    return true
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

-- Online character friends for the empty-hub strip (name, class, status).
function ns.Presence.ListOnlineFriends(limit)
    limit = tonumber(limit) or 8
    if limit < 1 then
        limit = 1
    end
    local out = {}
    if type(C_FriendList) ~= "table"
        or type(C_FriendList.GetNumFriends) ~= "function"
        or type(C_FriendList.GetFriendInfoByIndex) ~= "function" then
        return out
    end
    local okN, total = pcall(C_FriendList.GetNumFriends)
    total = okN and plainNum(total) or 0
    for i = 1, total do
        if #out >= limit then
            break
        end
        local ok, info = pcall(C_FriendList.GetFriendInfoByIndex, i)
        if ok and isPlain(info) and type(info) == "table" and plainBool(info.connected) then
            local name = plainStr(info.name)
            if name and name ~= "" then
                local status = "online"
                if plainBool(info.dnd) then
                    status = "dnd"
                elseif plainBool(info.afk) then
                    status = "afk"
                end
                local class = plainStr(info.className) or plainStr(info.classFileName) or plainStr(info.class)
                if class then
                    class = string.upper(class)
                    class = string.gsub(class, "%s+", "")
                end
                out[#out + 1] = {
                    name = name,
                    class = class,
                    status = status,
                    zone = plainStr(info.area) or "",
                }
            end
        end
    end
    return out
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
            scheduleRefresh()
        end)
    end

    ns.Presence.Refresh()
end
