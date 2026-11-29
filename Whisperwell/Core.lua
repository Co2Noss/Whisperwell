local addonName, ns = ...

ns.ADDON = addonName
ns.AWAY_GAP = 900
ns.DEFAULTS = {
    side = "right",
    cardWidth = 280,
    cardHeight = 220,
    preview = true,
    maxTiles = 6,
    maxConvos = 30,
    maxLines = 80,
    awayOn = false,
    awayText = "I'm away right now. I'll get back to you soon.",
    look = "match",
    font = "__global",
    messageSize = 12,
    nameSize = 14,
    outline = "__global",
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

function ns.Bucket()
    local guid = ns.PlayerGUID()
    if not guid then return nil end
    local chars = WhisperwellDB.chars
    local bucket = chars[guid]
    if type(bucket) ~= "table" then
        bucket = {}
        chars[guid] = bucket
    end
    if type(bucket.convos) ~= "table" then
        bucket.convos = {}
    end
    return bucket
end

function ns.Save(c)
    if not c or c.bn then return end
    local bucket = ns.Bucket()
    if not bucket then return end
    bucket.convos[c.key] = c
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
    if not c or c.bn then return end
    ns.InitDB()
    if type(text) ~= "string" or text == "" then
        WhisperwellDB.notes[c.name] = nil
    else
        WhisperwellDB.notes[c.name] = text
    end
    ns.Fire(c.key, "note")
end

function ns.DisplayName(c)
    if not c then return "" end
    if c.bn then
        return c.tag or "Battle.net"
    end
    if type(Ambiguate) == "function" and type(c.name) == "string" then
        return Ambiguate(c.name, "short")
    end
    return c.name or ""
end

function ns.ClassColor(class)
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
    for i = #list, keep + 1, -1 do
        if not list[i].pinned then
            ns.Forget(list[i], true)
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
    ns.Fire(c.key, me and "sent" or "heard")
end

function ns.Load()
    local bucket = ns.Bucket()
    if not bucket then return end
    local list = {}
    for key, c in pairs(bucket.convos) do
        if type(c) == "table" and type(c.msgs) == "table" and #c.msgs > 0 and type(c.name) == "string" then
            if string.find(c.name, " ", 1, true) and not string.find(c.name, "-", 1, true) then
                bucket.convos[key] = nil
            else
                c.key = key
                c.bn = nil
                ns.convos[key] = c
                list[#list + 1] = c
            end
        else
            bucket.convos[key] = nil
        end
    end
    table.sort(list, function(a, b)
        return (a.at or 0) < (b.at or 0)
    end)
    for i = 1, #list do
        ns.seq = ns.seq + 1
        list[i].at = ns.seq
    end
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
    end
    ns.OnChatEvent = heard
end

function ns.Invite(c)
    if not c or c.bn or type(c.name) ~= "string" then
        return
    end
    if C_PartyInfo and C_PartyInfo.InviteUnit then
        C_PartyInfo.InviteUnit(c.name)
    end
end

function ns.Ignore(c)
    if not c or c.bn or type(c.name) ~= "string" then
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
        GameTooltip:AddLine(prefix .. last.text, 1, 1, 1, true)
    end
    GameTooltip:AddLine("Click to open. Right-click for more.", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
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
    local title = frame:CreateFontString(nil, "OVERLAY")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText("Note")
    local edit = CreateFrame("EditBox", nil, frame)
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
    frame:SetScript("OnShow", function(self)
    if ns.PaintPlate then
        ns.PaintPlate(self)
    end
        if ns.ApplyEditFont then
            ns.ApplyEditFont(self.edit)
        end
        if ns.TrackFont then
            ns.TrackFont(self.title, "name")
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
    if not c or c.bn then return end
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
        if not c.bn then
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
        return
    end
    if ns.OnChatEvent then
        ns.OnChatEvent(event, ...)
    end
end)
