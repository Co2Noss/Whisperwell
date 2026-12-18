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
    stripOverflow = "wrap",
    maxConvos = 30,
    maxLines = 80,
    awayOn = false,
    awayText = "I'm away right now. I'll get back to you soon.",
    peerMood = "",
    look = "match",
    msgColorIn = "",
    msgColorOut = "",
    nameSep = "space",
    mergeWhispers = false,
    fade = false,
    theme = "AUTO",
    font = "__global",
    messageSize = 12,
    nameSize = 14,
    singleEmojiSize = 28,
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
    dragAnywhere = false,
    autocomplete = true,
    quickRepliesOn = true,
    windowScale = 100,
    soundChannel = "Master",
    autoOpen = false,
    showMinimap = true,
    showStrip = true,
    showGear = true,
    minimapAngle = 45,
    privacySendTyping = true,
    privacySendSeen = true,
    privacyShareStyle = true,
    privacyGroupInvites = "everyone",
    requestsOn = false,
    discoveryOn = true,
    discoverySharing = "everyone",
    whoReopenAfterCombat = true,
}

ns.convos = {}

-- Native WoW Key Bindings menu labels and handler (Bindings.xml).
BINDING_HEADER_WHISPERWELL = "Whisperwell"
BINDING_NAME_WHISPERWELL_TOGGLE = "Toggle Whisperwell"
function WhisperwellToggle()
    if ns.Hub and ns.Hub.Toggle then
        ns.Hub.Toggle()
    end
end

function ns.GetDraft(key)
    if type(key) ~= "string" or key == "" or type(WhisperwellDB) ~= "table" then
        return ""
    end
    local drafts = WhisperwellDB.drafts
    if type(drafts) ~= "table" then
        return ""
    end
    local v = drafts[key]
    return type(v) == "string" and v or ""
end

function ns.SetDraft(key, text)
    if type(key) ~= "string" or key == "" or type(WhisperwellDB) ~= "table" then
        return
    end
    if type(WhisperwellDB.drafts) ~= "table" then
        WhisperwellDB.drafts = {}
    end
    if type(text) == "string" and text ~= "" then
        WhisperwellDB.drafts[key] = text
    else
        WhisperwellDB.drafts[key] = nil
    end
end

local DEFAULT_QUICK_REPLIES = {
    "On my way!",
    "One sec!",
    "In a key, brb",
    "Inv please",
    "Thanks for the group!",
}

function ns.QuickReplies()
    if type(WhisperwellDB) == "table" and type(WhisperwellDB.quickReplies) == "table" and #WhisperwellDB.quickReplies > 0 then
        return WhisperwellDB.quickReplies
    end
    local copy = {}
    for i = 1, #DEFAULT_QUICK_REPLIES do
        copy[i] = DEFAULT_QUICK_REPLIES[i]
    end
    if type(WhisperwellDB) == "table" then
        WhisperwellDB.quickReplies = copy
    end
    return copy
end

function ns.SetQuickReplies(list)
    if type(WhisperwellDB) ~= "table" or type(list) ~= "table" then
        return
    end
    local out = {}
    for i = 1, #list do
        local s = type(list[i]) == "string" and string.match(list[i], "^%s*(.-)%s*$") or ""
        if s ~= "" then
            out[#out + 1] = s
            if #out >= 10 then break end
        end
    end
    WhisperwellDB.quickReplies = out
end

function ns.DefaultQuickReplies()
    local copy = {}
    for i = 1, #DEFAULT_QUICK_REPLIES do
        copy[i] = DEFAULT_QUICK_REPLIES[i]
    end
    return copy
end

-- One-shot player prompts / toasts (account-wide, not Settings toggles).
function ns.PlayerFlag(key)
    if type(key) ~= "string" or key == "" then
        return nil
    end
    ns.InitDB()
    local flags = WhisperwellDB.flags
    if type(flags) ~= "table" then
        return nil
    end
    return flags[key]
end

function ns.SetPlayerFlag(key, value)
    if type(key) ~= "string" or key == "" then
        return
    end
    ns.InitDB()
    if type(WhisperwellDB.flags) ~= "table" then
        WhisperwellDB.flags = {}
    end
    WhisperwellDB.flags[key] = value
end

-- Plain-language /ww help lines (testable without UI).
function ns.SlashHelpLines()
    return {
        "/ww — open or close the whisper window",
        "/ww help — list these commands",
        "/ww options (or /ww config) — open Whisperwell settings",
        "/ww who — open Who (other Whisperwell players)",
        "/ww history — browse and export saved whispers",
        "/ww group <name> — start a Whisperwell group chat",
        "/ww demo — play a few fake whispers to try the strip",
        "/ww demo clear — remove those fake conversations",
        "/ww tutorial — replay the welcome tour",
        "/ww tutorial reset — show the tour again next time",
        "/ww away your message — set an away reply and turn it on",
        "/ww away — turn that reply on or off",
        "/ww debug — copyable diagnostics for bug reports",
    }
end

function ns.PrintSlashHelp()
    local lines = ns.SlashHelpLines()
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cff0cd29fWhisperwell:|r " .. ns.L("Commands"))
        for i = 1, #lines do
            DEFAULT_CHAT_FRAME:AddMessage("|cff9ad4c6" .. ns.L(lines[i]) .. "|r")
        end
    else
        ns.Print("Commands")
        for i = 1, #lines do
            print("|cff9ad4c6" .. ns.L(lines[i]) .. "|r")
        end
    end
end

-- Left-list empty copy: only used when a search has no matches.
-- A truly empty inbox stays blank; start actions live on the right pane.
function ns.HubEmptyCopy(hasSearch)
    if hasSearch then
        return ns.L("Nothing matches that search.")
    end
    return ""
end

function ns.ThreadEmptyCopy()
    return ns.L("Pick a conversation, or start a new whisper below.")
end

function ns.HistoryEmptyCopy(hasSearch)
    if hasSearch then
        return ns.L("Nothing matches that search.")
    end
    return ns.L("No saved history yet. Whispers you keep will show up here.")
end

-- Who empty: Discovery off vs waiting vs everyone hidden.
function ns.WhoEmptyCopy()
    if not (ns.Discovery and ns.Discovery.IsEnabled and ns.Discovery.IsEnabled()) then
        return ns.L("User Discovery is off. Turn it on in Privacy to meet other Whisperwell players.")
    end
    local hidden = 0
    if type(WhisperwellDB) == "table" and type(WhisperwellDB.discoveryHide) == "table" then
        for _ in pairs(WhisperwellDB.discoveryHide) do
            hidden = hidden + 1
        end
    end
    local raw = 0
    if ns.Discovery.Count then
        -- Count visible; if zero with hides, explain.
        raw = ns.Discovery.Count() or 0
    end
    if raw == 0 and hidden > 0 then
        return ns.L("Everyone nearby is on your hide list. Clear hidden users in Privacy if you want them back.")
    end
    return ns.L("Waiting for other Whisperwell players on this realm...")
end

function ns.MaybePeerUnlockToast()
    if ns.PlayerFlag("peerUnlockToastSeen") then
        return false
    end
    ns.SetPlayerFlag("peerUnlockToastSeen", true)
    ns.Print("Peer Link unlocked — typing, themes, and reactions are live in this chat.")
    return true
end

function ns.MaybeWhatsNewNotice()
    local ver = (ns.Version and ns.Version()) or ns.VERSION
    if type(ver) ~= "string" or ver == "" then
        return false
    end
    if ns.PlayerFlag("seenWhatsNew") == ver then
        return false
    end
    local entry = ns.CHANGES and ns.CHANGES[1]
    if not entry or entry.version ~= ver then
        return false
    end
    local titles = {}
    local feats = entry.features
    if type(feats) == "table" then
        for i = 1, math.min(3, #feats) do
            if type(feats[i]) == "table" and type(feats[i].title) == "string" and feats[i].title ~= "" then
                titles[#titles + 1] = feats[i].title
            end
        end
    end
    if #titles == 0 then
        return false
    end
    ns.SetPlayerFlag("seenWhatsNew", ver)
    local joined = table.concat(titles, ", ")
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cff0cd29fWhisperwell " .. ver .. ":|r " .. joined .. " — " .. ns.L("/ww options"))
    end
    return true
end

local optInPromptFrame

local function ensureOptInPrompt()
    if optInPromptFrame then
        return optInPromptFrame
    end
    local frame = CreateFrame("Frame", "WhisperwellOptInPrompt", UIParent)
    frame:SetSize(360, 120)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:EnableMouse(true)
    frame:Hide()
    if ns.RegisterPlate then
        ns.RegisterPlate(frame)
    end
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetPoint("TOPRIGHT", -14, -12)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(true)
    if ns.TrackFont then ns.TrackFont(title, "name") end
    frame.title = title
    local body = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    body:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    body:SetPoint("TOPRIGHT", -14, -8)
    body:SetJustifyH("LEFT")
    body:SetWordWrap(true)
    if ns.TrackFont then ns.TrackFont(body, "message") end
    frame.body = body
    local function makeBtn(label, x)
        local b = CreateFrame("Button", nil, frame)
        b:SetSize(100, 22)
        b:SetPoint("BOTTOMLEFT", x, 12)
        local bg = b:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.18, 0.20, 0.22, 0.95)
        local t = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        t:SetPoint("CENTER")
        t:SetText(label)
        if ns.TrackFont then ns.TrackFont(t, "message") end
        if ns.TrackButton then ns.TrackButton(b) end
        return b
    end
    frame.yesBtn = makeBtn(ns.L("Turn on"), 14)
    frame.noBtn = makeBtn(ns.L("Not now"), 124)
    frame:SetScript("OnShow", function(self)
        if ns.PaintPlate then ns.PaintPlate(self) end
    end)
    optInPromptFrame = frame
    return frame
end

function ns.ShowOptInPrompt(kind)
    if InCombatLockdown and InCombatLockdown() then
        return false
    end
    if kind == "merge" then
        if ns.PlayerFlag("promptMergeDismissed") or ns.Setting("mergeWhispers") == true then
            return false
        end
    elseif kind == "requests" then
        if ns.PlayerFlag("promptRequestsDismissed") or ns.Setting("requestsOn") == true then
            return false
        end
    else
        return false
    end
    local frame = ensureOptInPrompt()
    if frame:IsShown() then
        return false
    end
    frame.kind = kind
    if kind == "merge" then
        frame.title:SetText(ns.L("Combine friend whispers?"))
        frame.body:SetText(ns.L("This friend whispered on Battle.net and as a character. Put both in one thread?"))
    else
        frame.title:SetText(ns.L("Stranger Requests?"))
        frame.body:SetText(ns.L("Whispers from people you don't know can land in a Requests list instead of your main inbox."))
    end
    frame.yesBtn:SetScript("OnClick", function()
        if frame.kind == "merge" then
            ns.SetSetting("mergeWhispers", true)
            ns.SetPlayerFlag("promptMergeDismissed", true)
        else
            ns.SetSetting("requestsOn", true)
            ns.SetPlayerFlag("promptRequestsDismissed", true)
        end
        frame:Hide()
    end)
    frame.noBtn:SetScript("OnClick", function()
        if frame.kind == "merge" then
            ns.SetPlayerFlag("promptMergeDismissed", true)
        else
            ns.SetPlayerFlag("promptRequestsDismissed", true)
        end
        frame:Hide()
    end)
    if ns.PaintPlate then ns.PaintPlate(frame) end
    frame:Show()
    return true
end

function ns.MaybePromptMergeWhispers(c)
    if not c or ns.MergeWhispers() or ns.PlayerFlag("promptMergeDismissed") then
        return false
    end
    -- Character side of a known Battle.net friend, or BNet with a linked character thread.
    if c.bn then
        local chars = ns.LinkedChars and ns.LinkedChars(c.bn) or {}
        if #chars == 0 then
            return false
        end
        for i = 1, #chars do
            if chars[i] and ns.convos[chars[i].key] then
                return ns.ShowOptInPrompt("merge")
            end
        end
        return false
    end
    local map = WhisperwellDB and WhisperwellDB.bnetChars
    local key = c.key
    if type(map) ~= "table" or type(key) ~= "string" then
        return false
    end
    local bnId = map[key] or map[string.lower(key)]
    if not bnId then
        return false
    end
    local bnKey = "bn:" .. tostring(bnId)
    if ns.convos[bnKey] then
        return ns.ShowOptInPrompt("merge")
    end
    return false
end

function ns.MaybePromptRequests(c)
    if not c or c.bn or c.demo or c.request then
        return false
    end
    if ns.Setting("requestsOn") == true or ns.PlayerFlag("promptRequestsDismissed") then
        return false
    end
    if c.bn or (ns.IsTrusted and ns.IsTrusted(c)) or (ns.IsFriend and ns.IsFriend(c)) then
        return false
    end
    return ns.ShowOptInPrompt("requests")
end

-- Splits a long message into chunks <= limit bytes (max 4), preferring word
-- boundaries and never splitting inside a WoW |H...|h...|h hyperlink.
function ns.SplitMessage(text, limit)
    limit = tonumber(limit) or 255
    if type(text) ~= "string" or text == "" then
        return {}
    end
    if #text <= limit then
        return { text }
    end
    -- Tokenize into hyperlinks (atomic) and plain text segments.
    local tokens = {}
    local pos = 1
    while pos <= #text do
        local s1, e1 = string.find(text, "|c%x%x%x%x%x%x%x%x|H.-|h.-|h|r", pos)
        local s2, e2 = string.find(text, "|cn[%w_]+:|H.-|h.-|h|r", pos)
        local s, e
        if s1 and (not s2 or s1 <= s2) then
            s, e = s1, e1
        elseif s2 then
            s, e = s2, e2
        else
            s, e = string.find(text, "|H.-|h.-|h", pos)
        end
        if s then
            if s > pos then
                tokens[#tokens + 1] = { text = string.sub(text, pos, s - 1), link = false }
            end
            tokens[#tokens + 1] = { text = string.sub(text, s, e), link = true }
            pos = e + 1
        else
            tokens[#tokens + 1] = { text = string.sub(text, pos), link = false }
            break
        end
    end
    local parts = {}
    local cur = ""
    local function flush()
        local trimmed = string.match(cur, "^%s*(.-)%s*$")
        if trimmed and trimmed ~= "" then
            parts[#parts + 1] = trimmed
        end
        cur = ""
    end
    for i = 1, #tokens do
        local tok = tokens[i]
        if tok.link then
            if #cur + #tok.text > limit and cur ~= "" then
                flush()
                if #parts >= 4 then break end
            end
            cur = cur .. tok.text
        else
            local seg = tok.text
            while #seg > 0 and #parts < 4 do
                local room = limit - #cur
                if #seg <= room then
                    cur = cur .. seg
                    seg = ""
                elseif room <= 0 then
                    flush()
                else
                    local cut = room
                    local spaceAt = string.match(string.sub(seg, 1, room), "^.*()%s+")
                    if spaceAt and spaceAt > 1 then
                        cut = spaceAt - 1
                    elseif cur ~= "" then
                        flush()
                        cut = 0
                    end
                    if cut > 0 then
                        cur = cur .. string.sub(seg, 1, cut)
                        seg = string.gsub(string.sub(seg, cut + 1), "^%s+", "")
                        flush()
                    end
                end
            end
        end
    end
    if cur ~= "" and #parts < 4 then
        flush()
    end
    return parts
end
ns.listeners = {}
ns.seq = 0
ns.awaySent = {}

function ns.Plain(v)
    if v == nil then return false end
    if type(issecretvalue) == "function" and issecretvalue(v) then return false end
    return true
end

-- WoW Forever reports interface 16001 (range 16000-19999).
-- Retail Midnight is 12xxxx: live 12.1.7 is 120107, and 12.2 is 120200.
-- Same test Ellesmere uses. Not WOW_PROJECT_ID.
function ns.IsForever()
    local iface = select(4, GetBuildInfo())
    return type(iface) == "number" and iface >= 16000 and iface < 20000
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

local chatNotice

local function tintNoticeText(frame)
    local palette = ns.palettes and ns.palettes.ELLESMERE
    if not palette then
        return
    end
    local text = palette.text
    if type(frame.title) == "table" and frame.title.SetTextColor then
        frame.title:SetTextColor(text[1], text[2], text[3], text[4] or 1)
    end
    if type(frame.body) == "table" and frame.body.SetTextColor then
        frame.body:SetTextColor(text[1], text[2], text[3], text[4] or 1)
    end
    local accent = palette.accent
    if type(frame.close) == "table" and type(frame.close.label) == "table" and frame.close.label.SetTextColor then
        frame.close.label:SetTextColor(accent[1], accent[2], accent[3], accent[4] or 1)
    end
end

local function refreshChatNotice(frame)
    frame.body:SetText(ns.L("Enable EllesmereUI Chat in the suite, or install the standalone EllesmereUI Chat addon."))
    frame.close.label:SetText(ns.L("Close"))
    tintNoticeText(frame)
    if ns.PaintEllesmere then
        ns.PaintEllesmere(frame)
        ns.PaintEllesmere(frame.close)
    end
end

local function chatNoticeFrame()
    if chatNotice then
        return chatNotice
    end
    local frame = CreateFrame("Frame", "WhisperwellChatNotice", UIParent)
    frame:SetSize(280, 148)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:EnableMouse(true)
    if frame.SetClampedToScreen then
        frame:SetClampedToScreen(true)
    end
    frame:Hide()

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("Whisperwell")
    if ns.TrackFont then
        ns.TrackFont(title, "name")
    end
    frame.title = title

    local body = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    body:SetPoint("TOPLEFT", 14, -36)
    body:SetPoint("BOTTOMRIGHT", -14, 40)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    if body.SetWordWrap then
        body:SetWordWrap(true)
    end
    if ns.TrackFont then
        ns.TrackFont(body, "message")
    end
    frame.body = body

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(72, 22)
    close:SetPoint("BOTTOMRIGHT", -12, 10)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    closeLabel:SetPoint("CENTER")
    close.label = closeLabel
    if ns.TrackFont then
        ns.TrackFont(closeLabel, "message")
    end
    close:SetScript("OnClick", function()
        frame:Hide()
    end)
    frame.close = close

    if frame.SetPropagateKeyboardInput then
        frame:EnableKeyboard(true)
        frame:SetScript("OnKeyDown", function(self, key)
            if key == "ESCAPE" then
                ns.SetPropagate(self, false)
                self:Hide()
            else
                ns.SetPropagate(self, true)
            end
        end)
    end

    frame:SetScript("OnShow", refreshChatNotice)
    chatNotice = frame
    return frame
end

function ns.ShowChatNotice()
    local frame = chatNoticeFrame()
    refreshChatNotice(frame)
    frame:Show()
end

function ns.RequireChat()
    if ns.ChatReady() then
        return true
    end
    ns.ShowChatNotice()
    return false
end

ns.debugErrors = {}

function ns.RecordError(where, msg)
    if #ns.debugErrors < 20 then
        ns.debugErrors[#ns.debugErrors + 1] = tostring(where or "call") .. ": " .. tostring(msg)
    end
end

local function cleanErrorText(s)
    s = tostring(s or "")
    s = s:gsub("[\r\n]+", " ")
    s = s:gsub("%s+", " ")
    return s:match("^%s*(.-)%s*$") or ""
end

function ns.RecordLuaError(err, stack)
    local msg = cleanErrorText(err)
    if stack == nil and type(debugstack) == "function" then
        stack = debugstack(3)
    end
    local stackStr = tostring(stack or "")
    local hasInMsg = string.find(msg:lower(), "whisperwell", 1, true) ~= nil
    local hasInStack = string.find(stackStr:lower(), "whisperwell", 1, true) ~= nil
    if not hasInMsg and not hasInStack then
        return false
    end

    local summary = msg ~= "" and msg or "unknown lua error"
    local file, line = stackStr:match("[Ww]hisperwell[/\\]([^:\"%]]+%.lua)[\"%]]*:(%d+)")
    if file and line then
        local loc = file .. ":" .. line
        if not string.find(summary, loc, 1, true) then
            summary = summary .. " @ Whisperwell/" .. loc
        end
    end
    if #summary > 200 then
        summary = summary:sub(1, 197) .. "..."
    end

    local entry = "lua: " .. summary
    for i = 1, #ns.debugErrors do
        if ns.debugErrors[i] == entry then
            return false
        end
    end
    ns.RecordError("lua", summary)
    return true
end

local luaErrorHooked = false
local bugGrabberHooked = false
local bugGrabberOwner = {}

local function installLuaErrorHooks()
    if not luaErrorHooked and type(hooksecurefunc) == "function" and type(_G.CallErrorHandler) == "function" then
        luaErrorHooked = true
        hooksecurefunc("CallErrorHandler", function(err)
            ns.RecordLuaError(err)
        end)
    end
    if not bugGrabberHooked and type(_G.BugGrabber) == "table" and type(_G.BugGrabber.RegisterCallback) == "function" then
        bugGrabberHooked = true
        pcall(_G.BugGrabber.RegisterCallback, bugGrabberOwner, "BugGrabber_BugGrabbed", function(_, errObj)
            if type(errObj) == "table" then
                ns.RecordLuaError(errObj.message, errObj.stack)
            else
                ns.RecordLuaError(errObj)
            end
        end)
    end
end

installLuaErrorHooks()

function ns.SafeCall(where, fn, ...)
    local ok, a, b, c = pcall(fn, ...)
    if ok then
        return true, a, b, c
    end
    ns.RecordError(where, a)
    return false, a
end

-- SetPropagateKeyboardInput is protected; never call it during combat lockdown.
function ns.SetPropagate(frame, allow)
    if not frame or type(frame.SetPropagateKeyboardInput) ~= "function" then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        return
    end
    frame:SetPropagateKeyboardInput(allow and true or false)
end

local function hostName()
    for i = 1, #HOST_NAMES do
        local name = HOST_NAMES[i]
        local host = _G[name]
        if type(host) == "table" and type(host.RegisterPlugin) == "function" then
            return name
        end
    end
    return "none"
end

local function convoCount()
    local n = 0
    for _ in pairs(ns.convos or {}) do
        n = n + 1
    end
    return n
end

local function trustedCount()
    local n = 0
    if WhisperwellDB and type(WhisperwellDB.trusted) == "table" then
        for _, v in pairs(WhisperwellDB.trusted) do
            if v then
                n = n + 1
            end
        end
    end
    return n
end

local function peerLine()
    local linked, known, prefix, groups = 0, 0, "?", 0
    if ns.Peer and ns.Peer.Summary then
        linked, known, prefix, groups = ns.Peer.Summary()
    end
    local font = ns.Setting("peerFont")
    if font == nil or font == "" then
        font = "off"
    end
    return "Peer Link: on=" .. tostring(ns.Peer and ns.Peer.Enabled and ns.Peer.Enabled() or false)
        .. " linked=" .. tostring(linked) .. " known=" .. tostring(known)
        .. " groups=" .. tostring(groups or 0) .. " prefix=" .. tostring(prefix)
        .. " typing=" .. tostring(ns.Setting("peerTyping") ~= false)
        .. " nudge=" .. tostring(ns.Setting("peerNudge") ~= false)
        .. " applyFont=" .. tostring(ns.Setting("peerApplyFont") ~= false)
        .. " font=" .. tostring(font)
end

function ns.DebugReport()
    local version = ns.Version()
    local build, _, _, iface = GetBuildInfo()
    local clientLocale = "?"
    if type(GetLocale) == "function" then
        local okLoc, loc = pcall(GetLocale)
        if okLoc and type(loc) == "string" and loc ~= "" then
            clientLocale = loc
        end
    end
    local lines = {
        "Whisperwell " .. tostring(version) .. " | WoW " .. tostring(build or "?") .. " (" .. tostring(iface or "?") .. ") | Forever=" .. tostring(ns.IsForever and ns.IsForever() or false) .. " | Locale=" .. clientLocale,
        "AddOns: EllesmereUI=" .. tostring(addonOn("EllesmereUI")) .. " EllesmereUIChat=" .. tostring(addonOn("EllesmereUIChat")) .. " EUIStandaloneChat=" .. tostring(addonOn("EUIStandaloneChat")),
        "Host=" .. hostName() .. " ChatReady=" .. tostring(ns.ChatReady()) .. " ChatFrame1=" .. tostring(ChatFrame1 ~= nil),
        "Init: skin=" .. tostring(ns.skinInstalled and true or false) .. " options=" .. tostring(ns.optionsInstalled and true or false) .. " unlock=" .. tostring(ns.stripUnlock and true or false),
        "Look: theme=" .. tostring(ns.CurrentTheme and ns.CurrentTheme() or "?") .. " look=" .. tostring(ns.Setting("look")) .. " mode=" .. tostring(ns.Setting("mode")) .. " fade=" .. tostring(ns.Setting("fade") and true or false),
        "Convos=" .. tostring(convoCount()) .. " Errors=" .. tostring(#ns.debugErrors),
        "Chat queue: waiting=" .. tostring(ns.pendingChat and #ns.pendingChat or 0) .. " dropped=" .. tostring(ns.pendingDropped or 0) .. " locked=" .. tostring(ns.Locked()),
        peerLine(),
        "Trusted contacts: " .. tostring(trustedCount()) .. " | Blocks: " .. tostring(ns.ListBlocks and #ns.ListBlocks() or 0) .. " | History: " .. tostring(ns.History and ns.History.Open and "ready" or "missing"),
        "Notice: strip=" .. (ns.Setting("stripPoint") and "saved" or "default") .. " preview=" .. (ns.Setting("previewPoint") and "saved" or "default"),
    }
    for i = 1, #ns.debugErrors do
        lines[#lines + 1] = "  " .. ns.debugErrors[i]
    end
    return table.concat(lines, "\n")
end

local debugFrame

local function debugDialog()
    if debugFrame then
        return debugFrame
    end
    local frame = CreateFrame("Frame", "WhisperwellDebug", UIParent)
    frame:SetSize(440, 300)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:EnableMouse(true)
    if frame.SetClampedToScreen then
        frame:SetClampedToScreen(true)
    end
    frame:Hide()

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("Whisperwell Debug")
    if ns.TrackFont then
        ns.TrackFont(title, "name")
    end
    frame.title = title

    -- Scrolls, so the same window can hold a long conversation for copying.
    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, -36)
    scroll:SetPoint("BOTTOMRIGHT", -34, 42)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetFontObject("GameFontHighlightSmall")
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetWidth(380)
    edit:SetHeight(200)
    edit:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    scroll:SetScrollChild(edit)
    frame.scroll = scroll
    frame.edit = edit

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("BOTTOMLEFT", 14, 16)
    hint:SetPoint("RIGHT", frame, "RIGHT", -92, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(false)
    if ns.TrackFont then
        ns.TrackFont(hint, "message")
    end
    hint:Hide()
    frame.hint = hint

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(72, 22)
    close:SetPoint("BOTTOMRIGHT", -12, 10)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    closeLabel:SetPoint("CENTER")
    close.label = closeLabel
    if ns.TrackFont then
        ns.TrackFont(closeLabel, "message")
    end
    close:SetScript("OnClick", function()
        frame:Hide()
    end)
    frame.close = close

    if frame.SetPropagateKeyboardInput then
        frame:EnableKeyboard(true)
        frame:SetScript("OnKeyDown", function(self, key)
            if key == "ESCAPE" then
                ns.SetPropagate(self, false)
                self:Hide()
            else
                ns.SetPropagate(self, true)
            end
        end)
    end

    debugFrame = frame
    return frame
end

-- Shows text in the shared text window, selected so Ctrl+C copies it at once.
local function showText(text, titleText, hintText)
    local frame = debugDialog()
    frame.title:SetText(titleText)
    frame.close.label:SetText(ns.L("Close"))
    tintNoticeText(frame)
    if ns.PaintEllesmere then
        ns.PaintEllesmere(frame)
        ns.PaintEllesmere(frame.close)
    end
    frame.hint:SetText(hintText or "")
    frame.hint:SetShown(hintText ~= nil)
    -- Rough row count so the box is tall enough to scroll through every line.
    local rows = 0
    for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
        rows = rows + math.max(1, math.ceil(#line / 58))
    end
    frame.edit:SetHeight(rows * 14 + 16)
    frame.edit:SetText(text)
    frame.scroll:SetVerticalScroll(0)
    frame:Show()
    frame.edit:SetFocus()
    if frame.edit.HighlightText then
        frame.edit:HighlightText()
    end
end

function ns.ShowDebug()
    showText(ns.DebugReport(), "Whisperwell Debug", nil)
end

-- Drops chat colour codes and link wrappers so the copied text is plain.
local function plainText(text)
    text = tostring(text or "")
    text = string.gsub(text, "|H.-|h(.-)|h", "%1")
    text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    text = string.gsub(text, "|r", "")
    return text
end

-- Opens the whole conversation as plain text. Ctrl+A/Ctrl+C copies it all; dragging over one line copies that line.
function ns.CopyConversation(c)
    local shown = c and ns.ShownLines and ns.ShownLines(c) or nil
    if not c or c.demo or type(shown) ~= "table" or #shown == 0 then
        return false
    end
    local who = ns.DisplayName(c)
    local lines = {}
    for i = 1, #shown do
        local line = shown[i].line
        local owner = shown[i].owner or c
        local name = line.me and ns.L("You") or ns.DisplayName(owner)
        local stamp = type(line.t) == "number" and (date("%Y-%m-%d %H:%M", line.t) .. " ") or ""
        lines[#lines + 1] = stamp .. name .. ": " .. plainText(line.text)
    end
    showText(table.concat(lines, "\n"), ns.L("Copy conversation"),
        ns.L("Ctrl+A copies all. Drag over one line to copy just that line."))
    return true
end

local linkFrame

local function linkDialog()
    if linkFrame then
        return linkFrame
    end
    local frame = CreateFrame("Frame", "WhisperwellLink", UIParent)
    frame:SetSize(420, 190)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:EnableMouse(true)
    if frame.SetClampedToScreen then
        frame:SetClampedToScreen(true)
    end
    frame:Hide()

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 14, -12)
    if ns.TrackFont then
        ns.TrackFont(title, "name")
    end
    frame.title = title

    -- Three lines of warning; the address box sits below them.
    local warn = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    warn:SetPoint("TOPLEFT", 14, -40)
    warn:SetPoint("RIGHT", frame, "RIGHT", -14, 0)
    warn:SetHeight(52)
    warn:SetJustifyH("LEFT")
    warn:SetJustifyV("TOP")
    warn:SetWordWrap(true)
    if ns.TrackFont then
        ns.TrackFont(warn, "message")
    end
    frame.warn = warn

    local edit = CreateFrame("EditBox", nil, frame)
    edit:SetFontObject("GameFontHighlight")
    edit:SetAutoFocus(false)
    edit:SetHeight(24)
    edit:SetPoint("TOPLEFT", 14, -100)
    edit:SetPoint("RIGHT", frame, "RIGHT", -14, 0)
    edit:SetMaxLetters(512)
    edit:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    if ns.TrackEdit then
        ns.TrackEdit(edit)
    end
    frame.edit = edit

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(72, 22)
    close:SetPoint("BOTTOMRIGHT", -12, 10)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    closeLabel:SetPoint("CENTER")
    close.label = closeLabel
    if ns.TrackFont then
        ns.TrackFont(closeLabel, "message")
    end
    close:SetScript("OnClick", function()
        frame:Hide()
    end)
    frame.close = close

    frame:EnableKeyboard(true)
    frame:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" then
            ns.SetPropagate(self, false)
            self:Hide()
        else
            ns.SetPropagate(self, true)
        end
    end)

    linkFrame = frame
    return frame
end

-- Opens a link in the copy dialog, with the address selected so Ctrl+C copies it.
-- WoW cannot open a web page, so the player pastes the address into a browser.
function ns.ShowLink(url, trusted)
    if type(url) ~= "string" or url == "" then
        return false
    end
    local frame = linkDialog()
    frame.title:SetText(ns.L("Link"))
    frame.close.label:SetText(ns.L("Close"))
    local warning = ns.L("Ctrl+C copies this link. Links can lead to scam or phishing pages. Check the address before you open it in a browser.")
    if not trusted then
        warning = ns.L("This person is not on your friends list. Be extra careful with this link.") .. " " .. warning
    end
    frame.warn:SetText(warning)
    tintNoticeText(frame)
    if ns.PaintEllesmere then
        ns.PaintEllesmere(frame)
        ns.PaintEllesmere(frame.close)
    end
    frame.edit:SetText(url)
    frame:Show()
    frame.edit:SetFocus()
    frame.edit:HighlightText()
    return true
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
    if type(WhisperwellDB.trusted) ~= "table" then
        WhisperwellDB.trusted = {}
    end
    if type(WhisperwellDB.chars) ~= "table" then
        WhisperwellDB.chars = {}
    end
    if type(WhisperwellDB.muted) ~= "table" then
        WhisperwellDB.muted = {}
    end
    if type(WhisperwellDB.nicknames) ~= "table" then
        WhisperwellDB.nicknames = {}
    end
    if type(WhisperwellDB.alerts) ~= "table" then
        WhisperwellDB.alerts = {}
    end
    if type(WhisperwellDB.blocks) ~= "table" then
        WhisperwellDB.blocks = {}
    end
    if type(WhisperwellDB.discoveryHide) ~= "table" then
        WhisperwellDB.discoveryHide = {}
    end
    if type(WhisperwellDB.bnetChars) ~= "table" then
        WhisperwellDB.bnetChars = {}
    end
    if type(WhisperwellDB.flags) ~= "table" then
        WhisperwellDB.flags = {}
    end
    if type(WhisperwellDB.tutorials) ~= "table" then
        WhisperwellDB.tutorials = {}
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

-- Text placed between a speaker name and the message.
-- Space keeps the current thread look. The other ids are the Appearance choices.
local NAME_SEP = {
    space = " ",
    colon = ": ",
    pipe = " | ",
    dash = " - ",
    dot = " \194\183 ",
    angle = " > ",
    chevron = " \194\187 ",
    tilde = " ~ ",
    colon2 = " :: ",
}

function ns.NameSep()
    local id = ns.Setting("nameSep")
    if type(id) ~= "string" or not NAME_SEP[id] then
        return "space"
    end
    return id
end

function ns.NameSepText()
    return NAME_SEP[ns.NameSep()]
end

function ns.NameJoin(who, body)
    who = who or ""
    body = body or ""
    if who == "" then
        return body
    end
    return who .. ns.NameSepText() .. body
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

-- Retail: Name-Realm. A space in the base name is not a character.
-- Forever: First-Last. The surname is not a realm, so it is not run through RealmToken.
-- "First Last" is the same character as First-Last. A missing surname is nil.
function ns.ToonKey(name)
    if not ns.Plain(name) or type(name) ~= "string" or name == "" then
        return nil
    end
    if ns.IsForever() then
        local trimmed = string.match(name, "^%s*(.-)%s*$")
        if type(trimmed) ~= "string" or trimmed == "" then
            return nil
        end
        local first, last = string.match(trimmed, "^([^%-]+)%-(.+)$")
        if first and last and first ~= "" and last ~= "" then
            return first .. "-" .. last
        end
        first, last = string.match(trimmed, "^(%S+)%s+(%S+)$")
        if first and last and first ~= "" and last ~= "" then
            return first .. "-" .. last
        end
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

-- Name-Realm on retail, First-Last on Forever. Same shape WIM uses for a history slot.
-- A secret unit id cannot be a saved key, so the name is preferred.
-- Forever does not invent a surname from GetRealmName().
function ns.PlayerKey()
    local name, realm
    if type(UnitFullName) == "function" then
        name, realm = UnitFullName("player")
    end
    if not ns.Plain(name) or type(name) ~= "string" or name == "" then
        local unitName, unitRealm = UnitName("player")
        name = unitName
        if not ns.Plain(realm) or type(realm) ~= "string" or realm == "" then
            realm = unitRealm
        end
    end
    if not ns.Plain(name) or type(name) ~= "string" or name == "" then
        return ns.PlayerGUID()
    end
    if not ns.Plain(realm) or type(realm) ~= "string" or realm == "" then
        realm = nil
    end
    if ns.IsForever() then
        if not realm then
            return nil
        end
        return ns.ToonKey(name .. "-" .. realm)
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

function ns.GroupsBucket()
    if type(WhisperwellDB) ~= "table" then
        return nil
    end
    if type(WhisperwellDB.groups) ~= "table" then
        WhisperwellDB.groups = {}
    end
    return WhisperwellDB.groups
end

function ns.Save(c)
    if not c or c.demo then return end
    if c.group then
        local groups = ns.GroupsBucket()
        if groups then
            groups[c.key] = c
        end
        return
    end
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

function ns.MergeWhispers()
    return ns.Setting("mergeWhispers") == true
end

local function mapCharKey(name)
    local key = ns.ToonKey(name)
    if not key then
        return nil
    end
    return string.lower(key)
end

-- Remember which character a Battle.net friend is playing. Old characters stay mapped
-- so a later whisper from that character still lands in the same friend thread.
local lastBNetCharScan = 0
function ns.RememberBNetChars()
    if not ns.MergeWhispers() then
        return
    end
    if type(BNGetNumFriends) ~= "function" or not C_BattleNet or type(C_BattleNet.GetFriendAccountInfo) ~= "function" then
        return
    end
    -- ns.List() used to scan the full BNet roster on every Hub/Side refresh.
    -- Skip only when GetTime has actually advanced (frozen clocks in tests still rescan).
    local now = (type(GetTime) == "function" and GetTime()) or 0
    if now > 0 and lastBNetCharScan > 0 and now ~= lastBNetCharScan and (now - lastBNetCharScan) < 30 then
        return
    end
    lastBNetCharScan = now
    ns.InitDB()
    local okN, total = pcall(BNGetNumFriends)
    if not okN or type(total) ~= "number" then
        return
    end
    for i = 1, total do
        local ok, info = pcall(C_BattleNet.GetFriendAccountInfo, i)
        if ok and type(info) == "table" then
            local id = info.bnetAccountID
            local game = info.gameAccountInfo
            if type(id) == "number" and id > 0 and type(game) == "table" and type(game.characterName) == "string" and game.characterName ~= "" then
                local full = game.characterName
                if type(game.realmName) == "string" and game.realmName ~= "" then
                    full = game.characterName .. "-" .. game.realmName
                end
                local mk = mapCharKey(full)
                if mk then
                    WhisperwellDB.bnetChars[mk] = id
                end
            end
        end
    end
end

function ns.BNetIdForKey(key)
    if not ns.MergeWhispers() or type(key) ~= "string" or key == "" then
        return nil
    end
    local bnId = string.match(key, "^bn:(%d+)$")
    if bnId then
        return tonumber(bnId)
    end
    local map = WhisperwellDB and WhisperwellDB.bnetChars
    local id = type(map) == "table" and map[string.lower(key)] or nil
    if type(id) == "number" and id > 0 then
        return id
    end
    return nil
end

function ns.ViewKey(key)
    local id = ns.BNetIdForKey(key)
    if id and type(key) == "string" and string.sub(key, 1, 3) ~= "bn:" then
        return "bn:" .. id
    end
    return key
end

function ns.LinkedChars(bnId)
    local out = {}
    if not ns.MergeWhispers() or type(bnId) ~= "number" then
        return out
    end
    for key, c in pairs(ns.convos) do
        if type(c) == "table" and not c.bn and not c.group and not c.demo and ns.BNetIdForKey(key) == bnId then
            out[#out + 1] = c
        end
    end
    return out
end

function ns.List()
    ns.RememberBNetChars()
    local out = {}
    for _, c in pairs(ns.convos) do
        local hidden = false
        if ns.MergeWhispers() and not c.bn and not c.group and not c.demo then
            local view = ns.ViewKey(c.key)
            if view and view ~= c.key then
                hidden = true
                if ns.EnsureMerged then
                    ns.EnsureMerged(c.key)
                end
            end
        end
        local shown = ns.ShownCount and ns.ShownCount(c) or (type(c.msgs) == "table" and #c.msgs or 0)
        if not hidden and not c.closed and (c.group or shown > 0) then
            out[#out + 1] = c
        end
    end
    table.sort(out, function(a, b)
        local ap = a.pinned == true or (ns.ShownPinned and ns.ShownPinned(a))
        local bp = b.pinned == true or (ns.ShownPinned and ns.ShownPinned(b))
        if ap ~= bp then
            return ap
        end
        local aa = ns.ShownAt and ns.ShownAt(a) or (a.at or 0)
        local bb = ns.ShownAt and ns.ShownAt(b) or (b.at or 0)
        return aa > bb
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

local function contactKey(keyOrConvo)
    local raw
    if type(keyOrConvo) == "table" then
        if keyOrConvo.demo then return nil end
        raw = keyOrConvo.key or (keyOrConvo.bn and ("bn:" .. tostring(keyOrConvo.bn))) or keyOrConvo.name
    elseif type(keyOrConvo) == "string" then
        raw = keyOrConvo
    end
    if type(raw) ~= "string" or raw == "" then
        return nil
    end
    if string.sub(raw, 1, 3) == "bn:" then
        return raw
    end
    local tk = ns.ToonKey(raw) or raw
    return string.lower(tk)
end

function ns.IsMuted(c)
    local key = contactKey(c)
    local muted = WhisperwellDB and WhisperwellDB.muted
    if key ~= nil and type(muted) == "table" and muted[key] == true then
        return true
    end
    if ns.MergeWhispers() and type(c) == "table" and c.key then
        local view = ns.ViewKey(c.key)
        if view and view ~= key and type(muted) == "table" and muted[view] == true then
            return true
        end
    end
    return false
end

function ns.SetMuted(c, on)
    local key = contactKey(c)
    if not key then return end
    ns.InitDB()
    if on then
        WhisperwellDB.muted[key] = true
    else
        WhisperwellDB.muted[key] = nil
    end
    ns.Fire(type(c) == "table" and c.key or key, "convo")
end

function ns.Nickname(c)
    local key = contactKey(c)
    local nicks = WhisperwellDB and WhisperwellDB.nicknames
    local v = key and type(nicks) == "table" and nicks[key] or nil
    if type(v) == "string" and v ~= "" then
        return v
    end
    return nil
end

function ns.SetNickname(c, text)
    local key = contactKey(c)
    if not key then return end
    ns.InitDB()
    if type(text) == "string" then
        text = string.match(text, "^%s*(.-)%s*$") or ""
    else
        text = ""
    end
    if text == "" then
        WhisperwellDB.nicknames[key] = nil
    else
        WhisperwellDB.nicknames[key] = text
    end
    ns.Fire(type(c) == "table" and c.key or key, "convo")
end

function ns.HasAlert(c)
    local key = contactKey(c)
    local alerts = WhisperwellDB and WhisperwellDB.alerts
    return key ~= nil and type(alerts) == "table" and alerts[key] == true
end

function ns.SetAlert(c, on)
    local key = contactKey(c)
    if not key then return end
    ns.InitDB()
    if on then
        WhisperwellDB.alerts[key] = true
    else
        WhisperwellDB.alerts[key] = nil
    end
    ns.Fire(type(c) == "table" and c.key or key, "convo")
end

function ns.IsBlocked(keyOrConvo)
    local key = contactKey(keyOrConvo)
    if not key then return false end
    local blocks = WhisperwellDB and WhisperwellDB.blocks
    if type(blocks) ~= "table" then return false end
    local entry = blocks[key]
    local blockKey = key
    if type(entry) == "table" then
        local untilAt = tonumber(entry.untilAt) or 0
        if untilAt > 0 and untilAt <= time() then
            blocks[key] = nil
            entry = nil
        end
    end
    if type(entry) ~= "table" and ns.MergeWhispers() then
        local raw = type(keyOrConvo) == "table" and keyOrConvo.key or keyOrConvo
        local view = type(raw) == "string" and ns.ViewKey(raw) or nil
        if view and view ~= key then
            entry = blocks[view]
            blockKey = view
        end
    end
    if type(entry) ~= "table" then return false end
    local untilAt = tonumber(entry.untilAt) or 0
    if untilAt > 0 and untilAt <= time() then
        blocks[blockKey] = nil
        return false
    end
    return true
end

function ns.Block(keyOrConvo, durationSec, note)
    local key = contactKey(keyOrConvo)
    if not key then return false end
    ns.InitDB()
    local now = time()
    local dur = tonumber(durationSec) or 0
    local untilAt = dur > 0 and (now + dur) or 0
    local label = type(keyOrConvo) == "table" and ns.RealName(keyOrConvo) or tostring(keyOrConvo)
    WhisperwellDB.blocks[key] = {
        key = key,
        name = label,
        at = now,
        untilAt = untilAt,
        note = type(note) == "string" and note ~= "" and note or nil,
    }
    if ns.MergeWhispers() and type(keyOrConvo) == "table" and keyOrConvo.bn then
        local chars = ns.LinkedChars(keyOrConvo.bn)
        for i = 1, #chars do
            local ck = contactKey(chars[i])
            if ck then
                WhisperwellDB.blocks[ck] = {
                    key = ck,
                    name = ns.RealName(chars[i]),
                    at = now,
                    untilAt = untilAt,
                    note = type(note) == "string" and note ~= "" and note or nil,
                }
            end
        end
    end
    ns.Fire(type(keyOrConvo) == "table" and keyOrConvo.key or key, "blocks")
    return true
end

function ns.Unblock(keyOrConvo)
    local key = contactKey(keyOrConvo)
    if not key then return false end
    local blocks = WhisperwellDB and WhisperwellDB.blocks
    if type(blocks) ~= "table" or not blocks[key] then
        return false
    end
    blocks[key] = nil
    ns.Fire(key, "blocks")
    return true
end

function ns.ListBlocks()
    local blocks = WhisperwellDB and WhisperwellDB.blocks
    if type(blocks) ~= "table" then return {} end
    local now = time()
    local out = {}
    for k, entry in pairs(blocks) do
        if type(entry) == "table" then
            local untilAt = tonumber(entry.untilAt) or 0
            if untilAt > 0 and untilAt <= now then
                blocks[k] = nil
            else
                out[#out + 1] = {
                    key = k,
                    name = entry.name or k,
                    at = entry.at or 0,
                    untilAt = untilAt,
                    note = entry.note,
                }
            end
        end
    end
    table.sort(out, function(a, b)
        return (a.at or 0) > (b.at or 0)
    end)
    return out
end

function ns.AcceptRequest(c)
    if not c or c.demo then return end
    ns.Trust(c, true)
    c.request = nil
    ns.Save(c)
    ns.Fire(c.key, "convo")
end

function ns.ShortName(c, limit)
    -- Stored key is Name-Realm or First-Last, so the text before the hyphen is the first name.
    local full
    if c and not c.bn and type(c.name) == "string" and c.name ~= "" then
        full = c.name
    else
        full = ns.DisplayName(c)
    end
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

-- WoW's fonts have no emoji plane, so a unicode glyph never draws.
-- The images are Noto Emoji (Apache-2.0), png/128 from
-- https://github.com/googlefonts/noto-emoji tag v2.038.
-- See Media/Emoji/LICENSE. The whisper stores the token.
-- Picker order. Each entry is file, token.
ns.Emoji = {
    { "smile", ":)" },
    { "grin", ":D" },
    { "laugh", "xD" },
    { "joy", ":joy:" },
    { "rofl", ":rofl:" },
    { "wink", ";)" },
    { "tongue", ":P" },
    { "heart_eyes", ":heart_eyes:" },
    { "sunglasses", ":sunglasses:" },
    { "halo", ":halo:" },
    { "pleading", ":pleading:" },
    { "partying", ":partying:" },
    { "neutral", ":|" },
    { "sad", ":(" },
    { "cry", ":'(" },
    { "sob", ":sob:" },
    { "surprise", ":O" },
    { "grimace", ":grimace:" },
    { "flushed", ":flushed:" },
    { "thinking", ":thinking:" },
    { "eyeroll", ":eyeroll:" },
    { "angry", ":angry:" },
    { "thumbsup", ":thumbsup:" },
    { "thumbsdown", ":thumbsdown:" },
    { "wave", ":wave:" },
    { "pray", ":pray:" },
    { "muscle", ":muscle:" },
    { "eyes", ":eyes:" },
    { "heart", "<3" },
    { "broken", "</3" },
    { "fire", ":fire:" },
    { "tada", ":tada:" },
    { "hundred", ":100:" },
    { "sparkles", ":sparkles:" },
    { "star", ":star:" },
    { "check", ":check:" },
}

-- Longer tokens come first, so :heart_eyes: is not cut by :).
local EMOTES = {
    { ":sunglasses:", "sunglasses" },
    { ":thumbsdown:", "thumbsdown" },
    { ":heart_eyes:", "heart_eyes" },
    { ":thumbsup:", "thumbsup" },
    { ":sparkles:", "sparkles" },
    { ":partying:", "partying" },
    { ":pleading:", "pleading" },
    { ":thinking:", "thinking" },
    { ":eyeroll:", "eyeroll" },
    { ":grimace:", "grimace" },
    { ":flushed:", "flushed" },
    { ":muscle:", "muscle" },
    { ":angry:", "angry" },
    { ":check:", "check" },
    { ":wave:", "wave" },
    { ":pray:", "pray" },
    { ":halo:", "halo" },
    { ":fire:", "fire" },
    { ":star:", "star" },
    { ":eyes:", "eyes" },
    { ":joy:", "joy" },
    { ":rofl:", "rofl" },
    { ":sob:", "sob" },
    { ":tada:", "tada" },
    { ":100:", "hundred" },
    { ":'(", "cry" },
    { ":-)", "smile" },
    { ":-(", "sad" },
    { ";-)", "wink" },
    { ":-D", "grin" },
    { ":-P", "tongue" },
    { ":-p", "tongue" },
    { "</3", "broken" },
    { ":)", "smile" },
    { ":(", "sad" },
    { ";)", "wink" },
    { ":D", "grin" },
    { ":P", "tongue" },
    { ":p", "tongue" },
    { ":O", "surprise" },
    { ":o", "surprise" },
    { "xD", "laugh" },
    { "XD", "laugh" },
    { "<3", "heart" },
    -- Text is escaped first, so a typed ":|" arrives as ":||".
    { ":||", "neutral" },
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

local function emojiTexture(name)
    local size = 16
    if ns.Setting then
        local configured = ns.Setting("messageSize")
        if type(configured) == "number" and configured >= 8 then
            size = configured + 4
        end
    end
    return "|TInterface\\AddOns\\Whisperwell\\Media\\Emoji\\" .. name .. ".tga:" .. size .. "|t"
end

-- Doubles every pipe so text from other players cannot carry WoW codes
-- (fake item links, textures, or colour codes). Emoticons and links add their own.
function ns.EscapePipes(text)
    return (string.gsub(text, "|", "||"))
end

-- Allowlist of standard WoW game hyperlink types that may be preserved in
-- chat lines when wrapped in a valid color escape (|cAARRGGBB or |cnName:).
local SAFE_LINK_TYPES = {
    item = true,
    spell = true,
    enchant = true,
    quest = true,
    achievement = true,
    talent = true,
    pvptal = true,
    trade = true,
    currency = true,
    battlepet = true,
    battlePetAbil = true,
    keystone = true,
    mythicPlus = true,
    journal = true,
    transmogappearance = true,
    transmogillusion = true,
    transmogset = true,
    mount = true,
    outfit = true,
    conduit = true,
    mawpower = true,
    azessence = true,
    apower = true,
    garrfollower = true,
    garrmission = true,
    garrfollowerability = true,
    instancelock = true,
    clubTicket = true,
    worldmap = true,
    warbandScene = true,
    perksActivity = true,
    housing = true,
}

-- Returns true when a ScrollingMessageFrame hyperlink data string
-- (e.g. "item:245769:...") has a safe game link type and non-empty payload.
function ns.IsGameLink(link)
    if type(link) ~= "string" then
        return false
    end
    local linkType, payload = string.match(link, "^([%a%d_]+):([^|\r\n]+)$")
    return linkType ~= nil and SAFE_LINK_TYPES[linkType] == true and payload ~= ""
end

-- Finds the next valid colored WoW game hyperlink at or after pos.
-- Returns startPos, endPos, label (raw text between |h and |h|r) or nil.
local function findGameLink(text, pos)
    local search = pos or 1
    while search <= #text do
        local cStart = string.find(text, "|c", search, true)
        if not cStart then
            return nil
        end
        local hStart, hEnd, linkType, payload = string.find(
            text, "^|c%x%x%x%x%x%x%x%x|H([%a%d_]+):([^|\r\n]+)|h", cStart
        )
        if not hStart then
            hStart, hEnd, linkType, payload = string.find(
                text, "^|cn[%w_]+:|H([%a%d_]+):([^|\r\n]+)|h", cStart
            )
        end
        if hStart and SAFE_LINK_TYPES[linkType] and payload ~= "" then
            local closeStart, closeEnd = string.find(text, "|h|r", hEnd + 1, true)
            if closeStart then
                local label = string.sub(text, hEnd + 1, closeStart - 1)
                if label ~= "" and not string.find(label, "[\r\n]") then
                    -- Allow only plain text and WoW atlas icons (e.g. crafted quality) inside the label.
                    local stripped = string.gsub(label, "|A:[%w%-%_%.:]+|a", "")
                    if not string.find(stripped, "|", 1, true) then
                        return cStart, closeEnd, label
                    end
                end
            end
        end
        search = cStart + 2
    end
    return nil
end

-- Battle.net whispers deliver game links without the color wrapper character
-- whispers include: |Hitem:...|h[Name]|h instead of |cffffffff|Hitem:...|h[Name]|h|r.
-- True when this |H is already the payload of a colored link our renderer keeps.
local function coloredLinkOwns(text, hStart)
    if hStart >= 11 then
        local pre = string.sub(text, hStart - 10, hStart - 1)
        if string.match(pre, "^|c%x%x%x%x%x%x%x%x$") then
            return true
        end
    end
    if hStart > 4 then
        local head = string.sub(text, 1, hStart - 1)
        if string.match(head, "|cn[%w_]+:$") then
            return true
        end
    end
    return false
end

-- Next bare allowlisted game link at or after pos.
-- Returns start, end, and the |H...|h label |h span, or nil.
local function findBareGameLink(text, pos)
    local search = pos or 1
    while search <= #text do
        local hStart, hEnd, linkType, payload = string.find(
            text, "|H([%a%d_]+):([^|\r\n]+)|h", search
        )
        if not hStart then
            return nil
        end
        if not coloredLinkOwns(text, hStart) and SAFE_LINK_TYPES[linkType] and payload ~= "" then
            local closeStart, closeEnd = string.find(text, "|h", hEnd + 1, true)
            if closeStart then
                local label = string.sub(text, hEnd + 1, closeStart - 1)
                if label ~= "" and not string.find(label, "[\r\n]") then
                    local stripped = string.gsub(label, "|A:[%w%-%_%.:]+|a", "")
                    if not string.find(stripped, "|", 1, true) then
                        if string.sub(text, closeEnd + 1, closeEnd + 2) == "|r" then
                            closeEnd = closeEnd + 2
                        end
                        return hStart, closeEnd, string.sub(text, hStart, closeStart + 1)
                    end
                end
            end
        end
        search = hStart + 2
    end
    return nil
end

local pendingItemColor = {}

local function itemInfoFn()
    if C_Item and type(C_Item.GetItemInfo) == "function" then
        return C_Item.GetItemInfo
    end
    if type(GetItemInfo) == "function" then
        return GetItemInfo
    end
    return nil
end

local function requestItemColor(itemId)
    if pendingItemColor[itemId] then
        return
    end
    pendingItemColor[itemId] = true
    if C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
        pcall(C_Item.RequestLoadItemDataByID, itemId)
    end
end

-- Modern item links use |cnIQn: so the quality color follows the player's overrides.
local function itemColorPrefix(payload)
    local itemId = tonumber(string.match(payload or "", "^(%d+)"))
    local info = itemInfoFn()
    if not itemId or not info then
        return "|cffffffff"
    end
    local ok, _, _, quality = pcall(info, itemId)
    if ok and ns.Plain(quality) and type(quality) == "number" and quality >= 0 and quality <= 8 and quality == math.floor(quality) then
        return "|cnIQ" .. tostring(quality) .. ":"
    end
    requestItemColor(itemId)
    return "|cffffffff"
end

local function hexByte(n)
    n = math.floor((tonumber(n) or 0) * 255 + 0.5)
    if n < 0 then
        n = 0
    elseif n > 255 then
        n = 255
    end
    return string.format("%02x", n)
end

local function questColorPrefix(payload)
    local level = tonumber(string.match(payload or "", "^%d+:(%-?%d+)"))
    if level and level >= 0 and type(GetQuestDifficultyColor) == "function" then
        local ok, col = pcall(GetQuestDifficultyColor, level)
        if ok and type(col) == "table" and ns.Plain(col.r) and ns.Plain(col.g) and ns.Plain(col.b) then
            return "|cff" .. hexByte(col.r) .. hexByte(col.g) .. hexByte(col.b)
        end
    end
    return "|cffffff00"
end

local LINK_COLOR = {
    spell = "|cff71d5ff",
    enchant = "|cffffd000",
    trade = "|cffffd000",
    achievement = "|cffffff00",
    currency = "|cffffffff",
    battlepet = "|cffffd200",
}

local function bareLinkColor(linkType, payload)
    if linkType == "item" then
        return itemColorPrefix(payload)
    end
    if linkType == "quest" then
        return questColorPrefix(payload)
    end
    return LINK_COLOR[linkType] or "|cffffffff"
end

-- A Battle.net item link may already be stored as white from an earlier pass.
-- Once the item is cached, swap that white wrapper for the quality color.
local function recolorWhiteItem(linkText)
    local payload = string.match(linkText, "^|cffffffff|Hitem:([^|\r\n]+)|h")
    if not payload then
        return linkText
    end
    local color = itemColorPrefix(payload)
    if color == "|cffffffff" then
        return linkText
    end
    return color .. string.sub(linkText, 11)
end

-- Wraps bare Battle.net game links in the colored form RenderLine keeps clickable.
-- Colored links and unsafe markup are left unchanged.
function ns.ColorBareLinks(text)
    if type(text) ~= "string" or text == "" then
        return text or ""
    end
    local out, pos = {}, 1
    while pos <= #text do
        local cs, ce = findGameLink(text, pos)
        local bs, be, bare = findBareGameLink(text, pos)
        if cs and (not bs or cs <= bs) then
            if cs > pos then
                out[#out + 1] = string.sub(text, pos, cs - 1)
            end
            out[#out + 1] = recolorWhiteItem(string.sub(text, cs, ce))
            pos = ce + 1
        elseif bs then
            if bs > pos then
                out[#out + 1] = string.sub(text, pos, bs - 1)
            end
            local linkType, payload = string.match(bare, "^|H([%a%d_]+):([^|\r\n]+)|h")
            out[#out + 1] = bareLinkColor(linkType, payload) .. bare .. "|r"
            pos = be + 1
        else
            out[#out + 1] = string.sub(text, pos)
            break
        end
    end
    return table.concat(out)
end

-- Replaces valid WoW game hyperlinks with their plain display text (e.g.
-- "[Aln'hara Lantern]") for transports that cannot carry pipe escapes.
function ns.StripLinks(text)
    if type(text) ~= "string" or text == "" then
        return text or ""
    end
    local out, pos = {}, 1
    while pos <= #text do
        local s, e, label = findGameLink(text, pos)
        if not s then
            out[#out + 1] = string.sub(text, pos)
            break
        end
        if s > pos then
            out[#out + 1] = string.sub(text, pos, s - 1)
        end
        local clean = string.gsub(label, "|A:[%w%-%_%.:]+|a", "")
        clean = string.gsub(clean, "%s+([%)%]])", "%1")
        out[#out + 1] = clean
        pos = e + 1
    end
    return table.concat(out)
end

local function emotePlain(text)
    if type(text) ~= "string" or text == "" then
        return text or ""
    end
    local out = ns.EscapePipes(text)
    for i = 1, #EMOTES do
        local token = EMOTES[i][1]
        local glyph = emojiTexture(EMOTES[i][2])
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

function ns.Emote(text, bareLinks)
    if bareLinks then
        text = ns.ColorBareLinks(text)
    end
    if type(text) ~= "string" or text == "" then
        return text or ""
    end
    local out, pos = {}, 1
    while pos <= #text do
        local s, e = findGameLink(text, pos)
        if not s then
            out[#out + 1] = emotePlain(string.sub(text, pos))
            break
        end
        if s > pos then
            out[#out + 1] = emotePlain(string.sub(text, pos, s - 1))
        end
        out[#out + 1] = string.sub(text, s, e)
        pos = e + 1
    end
    return table.concat(out)
end

-- Links. A web address in a whisper becomes a link that opens the copy dialog.
-- Friends' links are blue, everyone else's are amber.
local LINK_PREFIX = "whisperwell:url:"
local LINK_MAX = 200

-- The address behind one of our links, or nil for any other link.
function ns.LinkUrl(link)
    if type(link) ~= "string" or string.sub(link, 1, #LINK_PREFIX) ~= LINK_PREFIX then
        return nil
    end
    local url = string.sub(link, #LINK_PREFIX + 1)
    if url == "" then
        return nil
    end
    return url
end

-- Trusted contacts are kept across characters, like notes. A character is keyed
-- by Name-Realm; a Battle.net contact by its battle tag.
function ns.TrustKey(c)
    if not c or c.demo then
        return nil
    end
    if c.bn then
        return type(c.tag) == "string" and c.tag ~= "" and ("bn:" .. c.tag) or nil
    end
    return type(c.name) == "string" and c.name ~= "" and c.name or nil
end

function ns.IsTrusted(c)
    local key = ns.TrustKey(c)
    local list = WhisperwellDB and WhisperwellDB.trusted
    return key ~= nil and type(list) == "table" and list[key] == true
end

function ns.SetTrusted(c, on)
    local key = ns.TrustKey(c)
    if not key then
        return
    end
    ns.InitDB()
    if on then
        WhisperwellDB.trusted[key] = true
    else
        WhisperwellDB.trusted[key] = nil
    end
    ns.Fire(c.key, "trust")
end
ns.Trust = ns.SetTrusted

-- True when links from this sender need no warning: a trusted contact, or a
-- character on your friends list.
function ns.IsTrustedPeer(c)
    if not c or c.demo then
        return false
    end
    if ns.IsTrusted(c) then
        return true
    end
    return not c.bn and ns.IsFriend(c) == true
end

local function linkOne(raw, trusted)
    -- Punctuation at the end of a sentence is not part of the address.
    local core = string.gsub(raw, "[%.,;:!%?%)%]'\"]+$", "")
    local tail = string.sub(raw, #core + 1)
    if #core < 4 or #core > LINK_MAX then
        return raw
    end
    local color = trusted and "ff7fbfff" or "ffffb347"
    return "|H" .. LINK_PREFIX .. core .. "|h|c" .. color .. core .. "|r|h" .. tail
end

-- Wraps http(s):// and www. addresses in link codes. Input must not have pipes
-- in it other than the ones ns.Emote added, so the address stops at any pipe.
function ns.LinkifyText(text, trusted)
    if type(text) ~= "string" then
        return ""
    end
    local out, pos = {}, 1
    while true do
        local s1, e1 = string.find(text, "https?://[^%s|]+", pos)
        local s2, e2 = string.find(text, "www%.[^%s|]+", pos)
        local s, e
        if s1 and (not s2 or s1 <= s2) then
            s, e = s1, e1
        elseif s2 then
            s, e = s2, e2
        else
            break
        end
        out[#out + 1] = string.sub(text, pos, s - 1)
        out[#out + 1] = linkOne(string.sub(text, s, e), trusted)
        pos = e + 1
    end
    out[#out + 1] = string.sub(text, pos)
    return table.concat(out)
end

-- If trimmed text is a single known emoji token (shortcode or emoticon) with
-- no other text, returns its emoji file name; otherwise returns nil.
local function singleEmoji(text)
    if type(text) ~= "string" then
        return nil
    end
    local trimmed = string.match(text, "^%s*(.-)%s*$")
    if trimmed == "" then
        return nil
    end
    local escaped = ns.EscapePipes(trimmed)
    for i = 1, #EMOTES do
        if escaped == EMOTES[i][1] then
            return EMOTES[i][2]
        end
    end
    return nil
end

function ns.SingleEmojiSize()
    local sz = tonumber(ns.Setting("singleEmojiSize")) or 28
    if sz < 16 then
        sz = 16
    elseif sz > 48 then
        sz = 48
    end
    return sz
end

-- What a chat line shows: valid game hyperlinks preserved, plain segments get emoticons and URL links.
function ns.RenderLine(text, trusted, bareLinks)
    if bareLinks then
        text = ns.ColorBareLinks(text)
    end
    if type(text) ~= "string" then
        return ""
    end
    local solo = singleEmoji(text)
    if solo then
        local sz = ns.SingleEmojiSize()
        return "|TInterface\\AddOns\\Whisperwell\\Media\\Emoji\\" .. solo .. ".tga:" .. sz .. ":" .. sz .. "|t"
    end
    local out, pos = {}, 1
    while pos <= #text do
        local s, e = findGameLink(text, pos)
        if not s then
            out[#out + 1] = ns.LinkifyText(emotePlain(string.sub(text, pos)), trusted)
            break
        end
        if s > pos then
            out[#out + 1] = ns.LinkifyText(emotePlain(string.sub(text, pos, s - 1)), trusted)
        end
        out[#out + 1] = string.sub(text, s, e)
        pos = e + 1
    end
    return table.concat(out)
end

function ns.RealName(c)
    if not c then return "" end
    if c.bn then
        return c.tag or "Battle.net"
    end
    local name = c.name
    if type(name) ~= "string" or name == "" then
        return ""
    end
    -- Group names are free text, so show them as typed (no Name-Realm split).
    if c.group then
        return name
    end
    if ns.IsForever() then
        local first, last = string.match(name, "^([^%-]+)%-(.+)$")
        if first and last and last ~= "" then
            return first .. " " .. last
        end
        return name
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

function ns.DisplayName(c)
    if not c then return "" end
    if not c.group and not c.demo then
        local nick = ns.Nickname and ns.Nickname(c)
        if nick then
            return nick
        end
    end
    return ns.RealName(c)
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

-- Icon for a conversation: the group's chosen icon, otherwise the class icon.
function ns.ConvoIcon(tex, c)
    if c and c.group and c.groupIcon then
        return ns.ApplyGroupIcon(tex, c.groupIcon)
    end
    return ns.ApplyClassIcon(tex, c and c.class)
end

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
    local view = ns.ViewKey and ns.ViewKey(key) or key
    if ns.Hub and ns.Hub.Showing and (ns.Hub.Showing(key) or (view and ns.Hub.Showing(view))) then
        return true
    end
    if ns.Side and ns.Side.Showing and (ns.Side.Showing(key) or (view and ns.Side.Showing(view))) then
        return true
    end
    return false
end

function ns.OpenConversation(c)
    local key = type(c) == "table" and c.key or c
    key = ns.OpenKey and ns.OpenKey(key) or key
    local convo = key and ns.Get(key)
    if not convo then
        return false
    end
    convo.closed = nil
    if ns.Hub and ns.Hub.Focus then
        ns.Hub.Focus(key)
        return true
    end
    return false
end

function ns.CloseConvo(c, quiet)
    if not c then return end
    c.closed = true
    c.unread = 0
    if ns.MergeWhispers() and c.bn then
        local chars = ns.LinkedChars(c.bn)
        for i = 1, #chars do
            chars[i].closed = true
            chars[i].unread = 0
            ns.Save(chars[i])
        end
    end
    if not quiet then
        ns.Fire(c.key, "forget")
    end
end

function ns.Forget(c, quiet)
    if not c then return end
    if ns.MergeWhispers() and c.bn then
        local chars = ns.LinkedChars(c.bn)
        for i = 1, #chars do
            ns.Forget(chars[i], true)
        end
    end
    ns.convos[c.key] = nil
    if c.group then
        local groups = ns.GroupsBucket()
        if groups then
            groups[c.key] = nil
        end
    end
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
    { name = "Liriel-Area52", class = "MAGE", text = "got room for a +10? need lust :)" },
    { name = "Thorn-Stormrage", class = "DRUID", text = "can you craft max rank bracers? :D" },
    { name = "Vesper-MoonGuard", class = "WARLOCK", text = "summon pls, still at the bank :O" },
    { name = "Kael-Silvermoon", class = "PALADIN", text = "raid starts in 10, inv when ready <3" },
    { name = "Liriel-Area52", class = "MAGE", text = "omw, just grabbing flasks :(" },
    { name = "Vesper-MoonGuard", class = "WARLOCK", text = ":'( ;) :P xD </3 :|" },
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

-- Optional maxLines limits how many demo messages play (tutorial uses 2).
function ns.PlayDemo(maxLines)
    ns.ClearDemo()
    local gen = demoGen
    local last = #DEMO_LINES
    if type(maxLines) == "number" and maxLines > 0 then
        last = math.min(maxLines, #DEMO_LINES)
    end
    local function step(i)
        if gen ~= demoGen then
            return
        end
        if i > last then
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
        if i < last then
            C_Timer.After(1.5, function()
                step(i + 1)
            end)
        end
    end
    ns.Print("Demo whispers are arriving beside the chat. Nothing is saved or sent.")
    step(1)
end

function ns.Pin(c, on)
    if not c then return end
    c.pinned = on and true or nil
    ns.Save(c)
    if ns.MergeWhispers() and c.bn then
        local chars = ns.LinkedChars(c.bn)
        for i = 1, #chars do
            chars[i].pinned = on and true or nil
            ns.Save(chars[i])
        end
    end
    ns.Fire(c.key, "pin")
end

function ns.Read(c)
    local changed = false
    if c and (c.unread or 0) > 0 then
        c.unread = 0
        ns.Save(c)
        changed = true
    end
    if c and ns.MergeWhispers() and c.bn then
        local chars = ns.LinkedChars(c.bn)
        for i = 1, #chars do
            if (chars[i].unread or 0) > 0 then
                chars[i].unread = 0
                ns.Save(chars[i])
                changed = true
            end
        end
    end
    if changed then
        ns.Fire(c.key, "read")
    end
    local peer = ns.PeerTarget and ns.PeerTarget(c) or c
    if peer and ns.Peer and ns.Peer.NotifyRead then
        ns.Peer.NotifyRead(peer)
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

-- Open or create a character conversation from a Name-Realm / First-Last key.
function ns.EnsureCharacter(name, classToken)
    if type(name) ~= "string" or name == "" then
        return nil
    end
    if string.sub(name, 1, 3) == "bn:" then
        return nil
    end
    local key = ns.ToonKey(name)
    if not key then
        return nil
    end
    local c = make(key, key, nil)
    c.closed = nil
    if type(classToken) == "string" and classToken ~= "" then
        c.class = classToken
    end
    return c
end

function ns.BumpRev(c)
    if c then
        c.msgRev = (c.msgRev or 0) + 1
    end
end

local noteReplyRoute

function ns.Add(c, text, me)
    c.closed = nil
    if ns.MergeWhispers() and not c.bn and not c.group then
        local viewKey = ns.EnsureMerged(c.key)
        local view = viewKey and ns.convos[viewKey]
        if view and view ~= c then
            view.closed = nil
        end
    end
    ns.seq = ns.seq + 1
    c.at = ns.seq
    local pendingQuote = nil
    if not me and ns.Peer and ns.Peer.ConsumePendingQuote then
        pendingQuote = ns.Peer.ConsumePendingQuote(c)
    end
    c.msgs[#c.msgs + 1] = {
        t = time(),
        me = me and true or nil,
        text = text,
        seq = ns.Peer and ns.Peer.NextSeq() or nil,
        quote = pendingQuote,
    }
    ns.BumpRev(c)
    if ns.Peer and ns.Peer.Greet then
        ns.Peer.Greet(c)
    end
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
        local muted = not me and ns.IsMuted(c)
        if not muted then
            ns.PlayWhisperSound(me and "out" or "in")
            if not me then
                ns.FlashTaskbar()
            end
        end
    end
    local viewKey = ns.ViewKey and ns.ViewKey(c.key) or c.key
    if viewKey and viewKey ~= c.key then
        local view = ns.convos[viewKey]
        if view then
            view.at = c.at
            ns.BumpRev(view)
        end
        noteReplyRoute(c, true, c.key)
    elseif c.bn then
        noteReplyRoute(c, false)
    end
    ns.Fire(c.key, me and "sent" or "heard")
    if viewKey and viewKey ~= c.key then
        ns.Fire(viewKey, me and "sent" or "heard")
    end
    local openKey = viewKey or c.key
    if me and not c.demo and ns.Setting("popOnSend") ~= false and not ns.IsOpen(c.key) and not InCombatLockdown() then
        if ns.Hub and ns.Hub.Focus then
            ns.Hub.Focus(openKey)
        end
    elseif not me and not c.demo and ns.Setting("autoOpen") == true and not ns.IsOpen(c.key) and not InCombatLockdown() then
        if ns.Hub and ns.Hub.Focus then
            ns.Hub.Focus(openKey)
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
    local groups = ns.GroupsBucket()
    if groups then
        for key, c in pairs(groups) do
            if type(c) == "table" and c.group and not ns.convos[key] then
                c.key = key
                c.demo = nil
                if type(c.msgs) ~= "table" then c.msgs = {} end
                if type(c.members) ~= "table" then c.members = {} end
                if type(c.btags) ~= "table" then c.btags = {} end
                for i = 1, #c.msgs do
                    local line = c.msgs[i]
                    if type(line) == "table" then
                        line.hist = true
                    end
                end
                ns.convos[key] = c
                list[#list + 1] = c
            end
        end
    end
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

function ns.EnsureMerged(key)
    if not ns.MergeWhispers() or type(key) ~= "string" then
        return key
    end
    ns.RememberBNetChars()
    local view = ns.ViewKey(key)
    if type(view) ~= "string" or string.sub(view, 1, 3) ~= "bn:" then
        return key
    end
    local id = tonumber(string.match(view, "^bn:(%d+)$"))
    if not id then
        return key
    end
    local c = ns.convos[view]
    if not c then
        local tag = battleTag(id)
        c = { key = view, name = tag or "Battle.net", bn = id, msgs = {}, unread = 0 }
        if tag then
            c.tag = tag
        end
        ns.convos[view] = c
    end
    return view
end

function ns.OpenKey(key)
    if type(key) ~= "string" or key == "" then
        return key
    end
    local view = ns.EnsureMerged(key) or key
    if view ~= key and ns.GetDraft and ns.SetDraft then
        local have = ns.GetDraft(view)
        if have == "" then
            local old = ns.GetDraft(key)
            if old ~= "" then
                ns.SetDraft(view, old)
            end
        end
    end
    return view
end

function ns.ShownLines(c)
    local rows = {}
    if not c or type(c.msgs) ~= "table" then
        return rows
    end
    local function take(owner, bn)
        if not owner or type(owner.msgs) ~= "table" then
            return
        end
        for i = 1, #owner.msgs do
            local line = owner.msgs[i]
            if type(line) == "table" then
                rows[#rows + 1] = {
                    line = line,
                    owner = owner,
                    bn = bn and true or false,
                    t = type(line.t) == "number" and line.t or 0,
                    seq = type(line.seq) == "number" and line.seq or 0,
                }
            end
        end
    end
    if ns.MergeWhispers() and c.bn then
        take(c, true)
        local chars = ns.LinkedChars(c.bn)
        for i = 1, #chars do
            take(chars[i], false)
        end
        table.sort(rows, function(a, b)
            if a.t ~= b.t then
                return a.t < b.t
            end
            return a.seq < b.seq
        end)
        return rows
    end
    take(c, c.bn and true or false)
    return rows
end

function ns.ShownCount(c)
    return #ns.ShownLines(c)
end

function ns.ShownAt(c)
    local at = c and c.at or 0
    if c and ns.MergeWhispers() and c.bn then
        local chars = ns.LinkedChars(c.bn)
        for i = 1, #chars do
            if (chars[i].at or 0) > at then
                at = chars[i].at or 0
            end
        end
    end
    return at
end

function ns.ShownPinned(c)
    if not c then
        return false
    end
    if c.pinned then
        return true
    end
    if ns.MergeWhispers() and c.bn then
        local chars = ns.LinkedChars(c.bn)
        for i = 1, #chars do
            if chars[i].pinned then
                return true
            end
        end
    end
    return false
end

function ns.ShownUnread(c)
    local n = c and (c.unread or 0) or 0
    if c and ns.MergeWhispers() and c.bn then
        local chars = ns.LinkedChars(c.bn)
        for i = 1, #chars do
            n = n + (chars[i].unread or 0)
        end
    end
    return n
end

function ns.ShownLast(c)
    local rows = ns.ShownLines(c)
    local row = rows[#rows]
    return row and row.line or nil, row
end

function ns.ShownRev(c)
    local rev = c and (c.msgRev or 0) or 0
    if c and ns.MergeWhispers() and c.bn then
        local chars = ns.LinkedChars(c.bn)
        for i = 1, #chars do
            rev = rev + (chars[i].msgRev or 0)
        end
    end
    return rev
end

function ns.PeerTarget(c)
    if not c or not ns.MergeWhispers() or not c.bn or not ns.Peer or not ns.Peer.IsLinked then
        return c
    end
    if ns.Peer.IsLinked(c) then
        return c
    end
    local chars = ns.LinkedChars(c.bn)
    for i = 1, #chars do
        if ns.Peer.IsLinked(chars[i]) then
            return chars[i]
        end
    end
    return c
end

function ns.OwnerOfSeq(c, seq)
    if not c or type(seq) ~= "number" then
        return c
    end
    local function has(owner)
        if not owner or type(owner.msgs) ~= "table" then
            return false
        end
        for i = 1, #owner.msgs do
            if owner.msgs[i] and owner.msgs[i].seq == seq then
                return true
            end
        end
        return false
    end
    if has(c) then
        return c
    end
    if ns.MergeWhispers() and c.bn then
        local chars = ns.LinkedChars(c.bn)
        for i = 1, #chars do
            if has(chars[i]) then
                return chars[i]
            end
        end
    end
    return ns.PeerTarget(c)
end

noteReplyRoute = function(c, viaChar, charKey)
    if not c or not ns.MergeWhispers() then
        return
    end
    local viewKey = ns.ViewKey(c.key)
    local view = viewKey and ns.convos[viewKey] or c
    if not view then
        return
    end
    if viaChar and type(charKey) == "string" and charKey ~= "" then
        view.replyVia = "char"
        view.replyChar = charKey
    else
        view.replyVia = "bn"
    end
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
        ns.Print("That conversation is a demo. Nothing was sent.")
        return false
    end
    if ns.Locked() then
        if not toldLocked then
            toldLocked = true
            ns.Print("Chat is locked during this fight. Whispers can be sent again after it.")
        end
        return false
    end
    if c.group then
        if ns.Peer and ns.Peer.SendGroupMessage then
            if ns.Complete and ns.Complete.Learn then
                ns.Complete.Learn(text)
            end
            return ns.Peer.SendGroupMessage(c, text)
        end
        return false
    end
    local parts = ns.SplitMessage(text, 255)
    if #parts == 0 then
        return false
    end
    local sendBn = c.bn
    local sendChar = c
    if ns.MergeWhispers() and c.bn then
        local via = c.replyVia
        local charKey = c.replyChar
        if via ~= "char" and via ~= "bn" then
            local last, row = ns.ShownLast(c)
            if last and row and row.owner and not row.bn then
                via = "char"
                charKey = row.owner.key
            else
                via = "bn"
            end
        end
        if via == "char" and type(charKey) == "string" and charKey ~= "" then
            sendBn = nil
            sendChar = ns.Get(charKey) or { key = charKey, name = charKey }
        end
    end
    if sendBn then
        if not (C_BattleNet and C_BattleNet.SendWhisper) then
            return false
        end
        for i = 1, #parts do
            C_BattleNet.SendWhisper(sendBn, parts[i])
        end
    else
        -- Forever whispers need "First Last"; stored keys stay "First-Last".
        local target = (ns.FriendName and ns.FriendName(sendChar)) or sendChar.name
        if type(target) ~= "string" or target == "" then
            return false
        end
        if C_ChatInfo and type(C_ChatInfo.SendChatMessage) == "function" then
            for i = 1, #parts do
                C_ChatInfo.SendChatMessage(parts[i], "WHISPER", nil, target)
            end
        elseif type(SendChatMessage) == "function" then
            for i = 1, #parts do
                SendChatMessage(parts[i], "WHISPER", nil, target)
            end
        else
            return false
        end
    end
    if ns.Complete and ns.Complete.Learn then
        ns.Complete.Learn(text)
    end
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
    -- Only our own reply starts the 15-minute gate. Messages you type do not.
    if ns.Send(c, text) then
        ns.awaySent[c.key] = GetTime()
    end
end

-- Returns "done" when the whisper was recorded, "ignored" when it is not one we keep,
local function isGuildOrGroupMember(key)
    local want = contactKey(key)
    if not want then return false end
    if type(IsInGuild) == "function" and IsInGuild()
        and type(GetNumGuildMembers) == "function" and type(GetGuildRosterInfo) == "function" then
        local okN, total = pcall(GetNumGuildMembers)
        if okN and type(total) == "number" then
            for i = 1, total do
                local okG, fullName = pcall(GetGuildRosterInfo, i)
                if okG and ns.Plain(fullName) and type(fullName) == "string" and fullName ~= "" then
                    if contactKey(fullName) == want then
                        return true
                    end
                end
            end
        end
    end
    if type(IsInGroup) == "function" and IsInGroup()
        and type(GetNumGroupMembers) == "function" and type(UnitFullName) == "function" then
        local inRaid = type(IsInRaid) == "function" and IsInRaid()
        local count = GetNumGroupMembers() or 0
        local prefix = inRaid and "raid" or "party"
        local maxIdx = inRaid and count or (count - 1)
        for i = 1, maxIdx do
            local okU, n, r = pcall(UnitFullName, prefix .. i)
            if okU and ns.Plain(n) and type(n) == "string" and n ~= "" then
                local full = (ns.Plain(r) and type(r) == "string" and r ~= "") and (n .. "-" .. r) or n
                if contactKey(full) == want then
                    return true
                end
            end
        end
    end
    return false
end

local function isKnownContact(c)
    if not c then return true end
    if c.bn then return true end
    if ns.IsTrusted(c) then return true end
    if ns.IsFriend(c) then return true end
    if isGuildOrGroupMember(c.key or c.name) then return true end
    return false
end

-- and "secret" when WoW hides its text or sender right now (chat lockdown), so it can be retried.
local function heard(event, ...)
    local text = select(1, ...)
    if not ns.Plain(text) then
        return "secret"
    end
    if type(text) ~= "string" or text == "" then
        return "ignored"
    end
    local me = event == "CHAT_MSG_WHISPER_INFORM" or event == "CHAT_MSG_BN_WHISPER_INFORM"
    local c
    local isNew = false
    if event == "CHAT_MSG_BN_WHISPER" or event == "CHAT_MSG_BN_WHISPER_INFORM" then
        local id = select(13, ...)
        if not ns.Plain(id) then
            return "secret"
        end
        if type(id) ~= "number" then
            return "ignored"
        end
        local key = "bn:" .. id
        if not me and ns.IsBlocked(key) then
            return "ignored"
        end
        ns.RememberBNetChars()
        isNew = (ns.convos[key] == nil)
        local tag = battleTag(id)
        c = make(key, tag or "Battle.net", id)
        if tag then
            c.tag = tag
            c.name = tag
        end
    else
        local sender = select(2, ...)
        if not ns.Plain(sender) then
            return "secret"
        end
        local key = ns.ToonKey(sender)
        if not key then
            return "ignored"
        end
        ns.RememberBNetChars()
        if not me and ns.IsBlocked(key) then
            return "ignored"
        end
        isNew = (ns.convos[key] == nil)
        c = make(key, key, nil)
        learnClass(c, select(12, ...))
    end
    if not me and isNew and ns.Setting("requestsOn") == true and not isKnownContact(c) then
        c.request = true
    end
    if c.bn then
        text = ns.ColorBareLinks(text)
    end
    ns.Add(c, text, me)
    if not me then
        maybeAway(c)
        if isNew and not c.request then
            ns.MaybePromptRequests(c)
        end
        ns.MaybePromptMergeWhispers(c)
    end
    return "done"
end

-- Whispers that arrived while their text was hidden. Kept only in memory, so a /reload drops them.
local PENDING_MAX = 100
local PENDING_TTL = 3600
local PENDING_EVERY = 2
ns.pendingChat = {}
ns.pendingDropped = 0
local pendingTicker

local flushPending

local function stopPendingTicker()
    if pendingTicker then
        pendingTicker:Cancel()
        pendingTicker = nil
    end
end

local function queueChat(event, ...)
    local pending = ns.pendingChat
    if #pending >= PENDING_MAX then
        table.remove(pending, 1)
        ns.pendingDropped = ns.pendingDropped + 1
    end
    pending[#pending + 1] = { event = event, n = select("#", ...), at = GetTime(), args = { ... } }
    if not pendingTicker and C_Timer and type(C_Timer.NewTicker) == "function" then
        pendingTicker = C_Timer.NewTicker(PENDING_EVERY, flushPending)
    end
end

-- Records every queued whisper whose text can be read now, in arrival order.
flushPending = function()
    local pending = ns.pendingChat
    if #pending == 0 then
        stopPendingTicker()
        return
    end
    local now = GetTime()
    local keep = {}
    for i = 1, #pending do
        local item = pending[i]
        local ok, result = ns.SafeCall("queued whisper", heard, item.event, unpack(item.args, 1, item.n))
        if not ok then
            ns.pendingDropped = ns.pendingDropped + 1
        elseif result == "secret" then
            if now - item.at < PENDING_TTL then
                keep[#keep + 1] = item
            else
                ns.pendingDropped = ns.pendingDropped + 1
            end
        end
    end
    ns.pendingChat = keep
    if #keep == 0 then
        stopPendingTicker()
    end
end

local function receive(event, ...)
    -- Keep arrival order: while anything waits, new whispers queue behind it.
    if #ns.pendingChat == 0 and heard(event, ...) ~= "secret" then
        return
    end
    queueChat(event, ...)
    flushPending()
end

local function chatEventKey(event, ...)
    if event == "CHAT_MSG_BN_WHISPER" or event == "CHAT_MSG_BN_WHISPER_INFORM" then
        local id = select(13, ...)
        if ns.Plain(id) and type(id) == "number" then
            return "bn:" .. id
        end
        return nil
    end
    local sender = select(2, ...)
    if ns.Plain(sender) and type(sender) == "string" then
        return ns.ToonKey(sender)
    end
    return nil
end

local function hideFromChat(_, event, ...)
    local text = select(1, ...)
    if not ns.Plain(text) or type(text) ~= "string" or text == "" then
        return false
    end
    if not ns.Locked() then
        local key = chatEventKey(event, ...)
        if key and ns.IsBlocked(key) then
            return true
        end
    end
    if (event == "CHAT_MSG_WHISPER_INFORM" or event == "CHAT_MSG_BN_WHISPER_INFORM")
        and ns.Setting("popOnSend") == false then
        local key = chatEventKey(event, ...)
        if not (key and ns.IsOpen(key)) then
            return false
        end
    end
    return true
end
ns.HideFromChat = hideFromChat

-- The game's own AFK and DND auto-replies. They are not ours, so we take one only when we
-- already have a conversation with that person. Taken notices leave the default chat.
local function noticeKey(sender)
    if not ns.Plain(sender) or type(sender) ~= "string" or sender == "" then
        return nil
    end
    local key = ns.ToonKey(sender)
    if key and ns.convos[key] then
        return key
    end
    return nil
end

function ns.NoticeCaptured(sender)
    return noticeKey(sender) ~= nil
end

function ns.OnNotice(_, text, sender)
    local key = noticeKey(sender)
    if not key or not ns.Plain(text) or type(text) ~= "string" or text == "" then
        return
    end
    local c = ns.convos[key]
    c.msgs[#c.msgs + 1] = { t = time(), notice = true, text = text }
    ns.BumpRev(c)
    local cap = ns.Setting("maxLines") or 80
    while #c.msgs > cap do
        table.remove(c.msgs, 1)
    end
    ns.Save(c)
    ns.Fire(c.key, "heard")
end

local function hideNotice(_, _, text, sender)
    if not ns.Plain(text) or type(text) ~= "string" or text == "" then
        return false
    end
    return ns.NoticeCaptured(sender)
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
    for _, event in ipairs({ "CHAT_MSG_AFK", "CHAT_MSG_DND" }) do
        frame:RegisterEvent(event)
        addChatFilter(event, hideNotice)
    end
    frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    ns.OnChatEvent = receive
end

-- Recolor Battle.net item links that were stored white before the item was cached.
function ns.OnItemInfo(itemId, success)
    if not ns.Plain(itemId) or not ns.Plain(success) then
        return
    end
    if success ~= true or type(itemId) ~= "number" then
        return
    end
    pendingItemColor[itemId] = nil
    for key, c in pairs(ns.convos) do
        if c and c.bn and type(c.msgs) == "table" then
            local dirty = false
            for i = 1, #c.msgs do
                local line = c.msgs[i]
                if type(line) == "table" and type(line.text) == "string" then
                    local nextText = ns.ColorBareLinks(line.text)
                    if nextText ~= line.text then
                        line.text = nextText
                        dirty = true
                    end
                end
            end
            if dirty then
                ns.Save(c)
                ns.Fire(key, "heard")
            end
        end
    end
end

function ns.GameAccountId(bnId)
    if not ns.Plain(bnId) then
        return nil
    end
    if not (C_BattleNet and type(C_BattleNet.GetAccountInfoByID) == "function") then
        return nil
    end
    local info = C_BattleNet.GetAccountInfoByID(bnId)
    if type(info) ~= "table" then
        return nil
    end
    local game = info.gameAccountInfo
    if type(game) ~= "table" then
        return nil
    end
    local id = game.gameAccountID
    if not ns.Plain(id) or type(id) ~= "number" or id <= 0 then
        return nil
    end
    return id
end

function ns.Invite(c)
    if not c or c.demo then
        return
    end
    if c.bn then
        local id = ns.GameAccountId(c.bn)
        if id and type(BNInviteFriend) == "function" then
            BNInviteFriend(id)
        end
        return
    end
    if type(c.name) ~= "string" then
        return
    end
    if C_PartyInfo and type(C_PartyInfo.InviteUnit) == "function" then
        C_PartyInfo.InviteUnit(c.name)
        return
    end
    if type(InviteUnit) == "function" then
        InviteUnit(c.name)
    end
end

function ns.Ignore(c)
    if not c or c.bn or c.demo or type(c.name) ~= "string" then
        return
    end
    if C_FriendList and type(C_FriendList.AddOrDelIgnore) == "function" then
        C_FriendList.AddOrDelIgnore(c.name)
        return
    end
    if type(AddOrDelIgnore) == "function" then
        AddOrDelIgnore(c.name)
    end
end

-- Wire name for whispers / friends / player links. Forever wants "First Last";
-- retail keeps Name-Realm. Never use nicknames here — those are display-only.
function ns.FriendName(c)
    if not c or type(c.name) ~= "string" or c.name == "" then
        return nil
    end
    if ns.IsForever() then
        local real = ns.RealName(c)
        if type(real) == "string" and real ~= "" then
            return real
        end
    end
    return c.name
end

-- True when the character is already on the friends list.
function ns.IsFriend(c)
    local name = ns.FriendName(c)
    if not name then
        return false
    end
    if C_FriendList and type(C_FriendList.GetFriendInfo) == "function" then
        return C_FriendList.GetFriendInfo(name) ~= nil
    end
    return false
end

-- Sends a character friend request. Battle.net friends are not handled here.
function ns.AddFriend(c)
    if not c or c.bn or c.demo then
        return false
    end
    local name = ns.FriendName(c)
    if not name or ns.IsFriend(c) then
        return false
    end
    if C_FriendList and type(C_FriendList.AddFriend) == "function" then
        C_FriendList.AddFriend(name)
        return true
    end
    if type(AddFriend) == "function" then
        AddFriend(name)
        return true
    end
    return false
end

function ns.ShowGuildInvite(c)
    if not c or c.bn or c.demo then
        return false
    end
    if type(IsInGuild) ~= "function" or not IsInGuild() then
        return false
    end
    if type(CanGuildInvite) ~= "function" or not CanGuildInvite() then
        return false
    end
    return true
end

-- Both Retail (Midnight 12.1.7+) and WoW Forever protect C_GuildInfo.Invite /
-- GuildInvite from addons, so open a pre-selected /ginvite command to copy.
function ns.GuildInvite(c)
    if not ns.ShowGuildInvite(c) then
        return false
    end
    local target = ns.FriendName(c) or c.name
    if type(target) ~= "string" or target == "" then
        return false
    end
    showText("/ginvite " .. target, ns.L("Invite to guild"),
        ns.L("Press Ctrl+C, then paste in chat to invite."))
    return true
end

function ns.ShowTip(owner, c)
    if not c then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local r, g, b = ns.ClassColor(c.class)
    GameTooltip:SetText(ns.DisplayName(c), r, g, b)
    local nick = ns.Nickname and ns.Nickname(c)
    local real = ns.RealName and ns.RealName(c)
    if nick and type(real) == "string" and real ~= "" and real ~= nick then
        GameTooltip:AddLine(real, 0.72, 0.72, 0.72, true)
    end
    local note = ns.Note(c)
    if type(note) == "string" and note ~= "" then
        GameTooltip:AddLine(note, 0.8, 0.8, 0.8, true)
    end
    local last, row = ns.ShownLast(c)
    if last and type(last.text) == "string" then
        local lineBn = row and row.bn
        if lineBn == nil then
            lineBn = c.bn and true or false
        end
        local line = ns.Emote(last.text, lineBn)
        if last.me then
            line = ns.NameJoin(ns.L("You"), line)
        end
        GameTooltip:AddLine(line, 1, 1, 1, true)
    end
    GameTooltip:AddLine(ns.L("Click to open. Right-click for more."), 0.6, 0.6, 0.6, true)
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

local function soundChannelName()
    local ch = ns.Setting("soundChannel")
    if ch == "SFX" or ch == "Master" then
        return ch
    end
    return "Master"
end

function ns.PlayFile(path, fallback)
    path = soundPath(path, fallback)
    if not path or type(PlaySoundFile) ~= "function" then
        return
    end
    pcall(PlaySoundFile, path, soundChannelName())
end

function ns.OpenSettings(pageName)
    local host = ns.Host()
    if not host then
        return
    end
    if type(pageName) == "string" and pageName ~= "" then
        if type(host.OpenPlugin) == "function" then
            host.OpenPlugin("Whisperwell", "General", pageName)
        elseif type(host.ShowModule) == "function" then
            host:ShowModule("Whisperwell", pageName)
        end
        return
    end
    if type(host.OpenPlugin) == "function" then
        host.OpenPlugin("Whisperwell")
    end
end

function ns.CloseSettings()
    local function tryHide(f)
        if type(f) ~= "table" or type(f.Hide) ~= "function" then
            return false
        end
        local okShown, shown = pcall(function()
            return f.IsShown and f:IsShown()
        end)
        if not okShown or not shown then
            return false
        end
        local okHide = pcall(f.Hide, f)
        return okHide == true
    end

    local host = ns.Host()
    if type(host) == "table" then
        if type(host.ClosePlugin) == "function" then
            host.ClosePlugin("Whisperwell")
            return
        end
        if type(host.HidePlugin) == "function" then
            host.HidePlugin("Whisperwell")
            return
        end
        local frames = {
            host.frame, host.Frame, host.configFrame, host.ConfigFrame,
            host.panel, host.Panel, host.window, host.Window,
            host.settingsFrame, host.SettingsFrame, host.mainFrame, host.MainFrame,
        }
        for i = 1, #frames do
            if tryHide(frames[i]) then
                return
            end
        end
    end
    local names = {
        "EllesmereUIFrame",
        "EllesmereUIConfig",
        "EllesmereUIConfigFrame",
        "EllesmereUI_Config",
        "EllesmereUIOptions",
        "EllesmereUIOptionsFrame",
    }
    for i = 1, #names do
        if tryHide(_G[names[i]]) then
            return
        end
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
        pcall(PlaySound, id, soundChannelName())
        return
    end
    if choice == "click" then
        local id = SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856
        pcall(PlaySound, id, soundChannelName())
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

local promptFrames = {}

local function makePromptDialog(name, titleText, maxLen, onSubmit, opts)
    if promptFrames[name] then
        return promptFrames[name]
    end
    opts = opts or {}
    local showClear = opts.clear == true
    local frame = CreateFrame("Frame", name, UIParent)
    frame:SetSize(280, showClear and 118 or 88)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:EnableMouse(true)
    frame:Hide()
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 12, -10)
    ns.TrackFont(title, "name")
    title:SetText(titleText)
    local edit = CreateFrame("EditBox", nil, frame)
    edit:SetFontObject("GameFontHighlight")
    edit:SetAutoFocus(false)
    edit:SetSize(256, 22)
    edit:SetPoint("TOPLEFT", 12, -32)
    edit:SetMaxLetters(maxLen)
    local function submit(text)
        if frame.convo and onSubmit then
            onSubmit(frame.convo, text or "")
        end
        frame:Hide()
    end
    edit:SetScript("OnEnterPressed", function(self)
        submit(self:GetText() or "")
    end)
    edit:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    frame.edit = edit
    frame.title = title
    ns.TrackEdit(edit)

    if showClear then
        local function makePromptBtn(label, width)
            local btn = CreateFrame("Button", nil, frame)
            btn:SetSize(width or 72, 22)
            local lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lbl:SetPoint("CENTER")
            lbl:SetText(label)
            btn.label = lbl
            if ns.TrackFont then
                ns.TrackFont(lbl, "message")
            end
            if ns.TrackButton then
                ns.TrackButton(btn)
            end
            return btn
        end
        local okBtn = makePromptBtn(ns.L("OK"), 72)
        okBtn:SetPoint("BOTTOMRIGHT", -12, 12)
        okBtn:SetScript("OnClick", function()
            submit(edit:GetText() or "")
        end)
        frame.okBtn = okBtn
        local clearBtn = makePromptBtn(ns.L("Clear"), 72)
        clearBtn:SetPoint("RIGHT", okBtn, "LEFT", -8, 0)
        clearBtn:SetScript("OnClick", function()
            edit:SetText("")
            submit("")
        end)
        frame.clearBtn = clearBtn
    end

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
        if ns.PaintEllesmere then
            if self.okBtn then
                ns.PaintEllesmere(self.okBtn)
            end
            if self.clearBtn then
                ns.PaintEllesmere(self.clearBtn)
            end
        end
        self.edit:SetFocus()
    end)
    promptFrames[name] = frame
    return frame
end

function ns.PromptGroupName(c)
    if not c or not c.group or c.demo then return end
    local frame = makePromptDialog("WhisperwellGroupName", ns.L("Rename group"),
        (ns.Peer and ns.Peer.MaxGroupName) or 28, function(convo, text)
            if ns.Peer and ns.Peer.RenameGroup then
                ns.Peer.RenameGroup(convo, text)
            end
        end)
    frame.convo = c
    frame.edit:SetText(c.name or "")
    frame:Show()
end

function ns.PromptNote(c)
    if not c or c.bn or c.demo then return end
    local frame = makePromptDialog("WhisperwellNote", ns.L("Note"), 80, function(convo, text)
        ns.SetNote(convo, text)
    end)
    frame.convo = c
    frame.edit:SetText(ns.Note(c) or "")
    frame:Show()
end

function ns.PromptNickname(c)
    if not c or c.group or c.demo then return end
    local frame = makePromptDialog("WhisperwellNickname", ns.L("Set nickname"), 32, function(convo, text)
        ns.SetNickname(convo, text)
    end, { clear = true })
    frame.convo = c
    frame.edit:SetText(ns.Nickname(c) or "")
    frame:Show()
end

local whoFrame
local whoPending
local whoToken = 0

local function plainString(v)
    if not ns.Plain(v) or type(v) ~= "string" or v == "" then
        return nil
    end
    return v
end

local function plainNumber(v)
    if not ns.Plain(v) or type(v) ~= "number" then
        return nil
    end
    return v
end

local function readWhoTable(info)
    local full = plainString(info.fullName)
    if not full then
        full = plainString(info.name)
    end
    if not full then
        return nil
    end
    local level = plainNumber(info.level)
    if not level then
        level = plainString(info.level)
    end
    local race = plainString(info.raceStr)
    if not race then
        race = plainString(info.race)
    end
    local class = plainString(info.classStr)
    if not class then
        class = plainString(info.class)
    end
    local zone = plainString(info.area)
    if not zone then
        zone = plainString(info.zone)
    end
    local guild = plainString(info.fullGuildName)
    if not guild then
        guild = plainString(info.guild)
    end
    return {
        name = full,
        level = level,
        race = race,
        class = class,
        zone = zone,
        guild = guild,
    }
end

local function readWho(index)
    if type(GetWhoInfo) == "function" then
        local name, guild, level, race, class, zone = GetWhoInfo(index)
        if type(name) == "table" then
            return readWhoTable(name)
        end
        local full = plainString(name)
        if full then
            local shownLevel = plainNumber(level)
            if not shownLevel then
                shownLevel = plainString(level)
            end
            return {
                name = full,
                level = shownLevel,
                race = plainString(race),
                class = plainString(class),
                zone = plainString(zone),
                guild = plainString(guild),
            }
        end
    end
    if C_FriendList and type(C_FriendList.GetWhoInfo) == "function" then
        local info = C_FriendList.GetWhoInfo(index)
        if type(info) == "table" then
            return readWhoTable(info)
        end
    end
    return nil
end

local function whoCount()
    local count
    if type(GetNumWhoResults) == "function" then
        count = GetNumWhoResults()
    end
    if (type(count) ~= "number" or count <= 0) and C_FriendList and type(C_FriendList.GetNumWhoResults) == "function" then
        local other = C_FriendList.GetNumWhoResults()
        if type(other) == "number" and other > 0 then
            count = other
        end
    end
    if type(count) ~= "number" or count < 1 then
        return 0
    end
    if count > 50 then
        return 50
    end
    return count
end

local function samePerson(fullName, stored)
    if type(fullName) ~= "string" or type(stored) ~= "string" then
        return false
    end
    if fullName == stored then
        return true
    end
    local spaced = string.gsub(stored, "%-", " ")
    if fullName == spaced then
        return true
    end
    local hyphenated = string.gsub(fullName, "%s+", "-")
    if hyphenated == stored then
        return true
    end
    return false
end

local function findWho(stored)
    local n = whoCount()
    local i = 1
    while i <= n do
        local info = readWho(i)
        if info and samePerson(info.name, stored) then
            return info
        end
        i = i + 1
    end
    return nil
end

local function showWhoTip(owner, c, info)
    if not owner or not GameTooltip or not info then
        return
    end
    local r, g, b = 1, 1, 1
    if c then
        r, g, b = ns.ClassColor(c.class)
    end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    local title = c and ns.DisplayName(c) or info.name
    GameTooltip:SetText(title, r, g, b)
    if c and ns.Nickname and ns.Nickname(c) then
        local real = ns.RealName and ns.RealName(c)
        if type(real) == "string" and real ~= "" and real ~= title then
            GameTooltip:AddLine(real, 0.72, 0.72, 0.72, true)
        end
    end
    local parts = {}
    if info.level then
        parts[#parts + 1] = tostring(info.level)
    end
    if info.race then
        parts[#parts + 1] = info.race
    end
    if info.class then
        parts[#parts + 1] = info.class
    end
    if parts[1] then
        GameTooltip:AddLine(table.concat(parts, " "), 1, 1, 1, true)
    end
    if info.zone then
        GameTooltip:AddLine(info.zone, 0.85, 0.85, 0.85, true)
    end
    if info.guild then
        GameTooltip:AddLine(info.guild, 0.7, 0.85, 0.7, true)
    end
    GameTooltip:SetFrameStrata("TOOLTIP")
    GameTooltip:Show()
end

local function whoFrameGet()
    if whoFrame then
        return whoFrame
    end
    whoFrame = CreateFrame("Frame")
    whoFrame:SetScript("OnEvent", function(self)
        self:UnregisterEvent("WHO_LIST_UPDATE")
        local pending = whoPending
        whoPending = nil
        if not pending then
            return
        end
        local info = findWho(pending.name)
        if not info then
            ns.Print("No one found.")
            return
        end
        pcall(showWhoTip, pending.owner, pending.convo, info)
    end)
    return whoFrame
end

function ns.Who(owner, c)
    if not c or c.bn or c.demo or type(c.name) ~= "string" or c.name == "" then
        return
    end
    local query = "n-" .. c.name
    local useC = C_FriendList and type(C_FriendList.SendWho) == "function"
    if not useC and type(SendWho) ~= "function" then
        return
    end
    whoToken = whoToken + 1
    local token = whoToken
    whoPending = { owner = owner, convo = c, name = c.name, token = token }
    local frame = whoFrameGet()
    frame:UnregisterEvent("WHO_LIST_UPDATE")
    frame:RegisterEvent("WHO_LIST_UPDATE")
    if useC then
        if type(C_FriendList.SetWhoToUi) == "function" then
            C_FriendList.SetWhoToUi(true)
        end
        C_FriendList.SendWho(query)
    else
        SendWho(query)
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(6, function()
            if whoPending and whoPending.token == token then
                whoPending = nil
                frame:UnregisterEvent("WHO_LIST_UPDATE")
                ns.Print("No one found.")
            end
        end)
    end
end

local groupInvFrame

local function groupInviteDialog()
    if groupInvFrame then
        return groupInvFrame
    end
    local frame = CreateFrame("Frame", "WhisperwellGroupInvite", UIParent)
    frame:SetSize(360, 148)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:EnableMouse(true)
    if frame.SetClampedToScreen then
        frame:SetClampedToScreen(true)
    end
    frame:Hide()

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText(ns.L("Whisperwell Group Invite"))
    if ns.TrackFont then ns.TrackFont(title, "name") end
    frame.title = title

    local body = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    body:SetPoint("TOPLEFT", 14, -42)
    body:SetPoint("RIGHT", -14, 0)
    body:SetJustifyH("LEFT")
    if ns.TrackFont then ns.TrackFont(body, "msg") end
    frame.body = body

    local accept = CreateFrame("Button", nil, frame)
    accept:SetSize(110, 24)
    accept:SetPoint("BOTTOMLEFT", 14, 14)
    local acceptLabel = accept:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    acceptLabel:SetPoint("CENTER")
    acceptLabel:SetText(ns.L("Accept"))
    accept.label = acceptLabel
    if ns.TrackFont then ns.TrackFont(acceptLabel, "msg") end
    if ns.RegisterButton then ns.RegisterButton(accept) end
    accept:SetScript("OnClick", function()
        local inv = frame.inv
        frame.inv = nil
        frame:Hide()
        if inv and ns.Peer and ns.Peer.AcceptGroupInvite then
            local c = ns.Peer.AcceptGroupInvite(inv)
            if c and ns.OpenConversation then
                ns.OpenConversation(c)
            end
        end
    end)

    local decline = CreateFrame("Button", nil, frame)
    decline:SetSize(110, 24)
    decline:SetPoint("BOTTOMRIGHT", -14, 14)
    local declineLabel = decline:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    declineLabel:SetPoint("CENTER")
    declineLabel:SetText(ns.L("Decline"))
    decline.label = declineLabel
    if ns.TrackFont then ns.TrackFont(declineLabel, "msg") end
    if ns.RegisterButton then ns.RegisterButton(decline) end
    decline:SetScript("OnClick", function()
        local inv = frame.inv
        frame.inv = nil
        frame:Hide()
        if inv and ns.Peer and ns.Peer.DeclineGroupInvite then
            ns.Peer.DeclineGroupInvite(inv)
        end
    end)

    if ns.PaintWindow then
        ns.PaintWindow(frame)
    elseif ns.RegisterWindow then
        ns.RegisterWindow(frame)
    end
    frame:SetScript("OnShow", function(self)
        if ns.PaintWindow then
            ns.PaintWindow(self)
        end
        if ns.Restyle then
            ns.Restyle()
        end
    end)
    groupInvFrame = frame
    return frame
end

function ns.ShowGroupInvite(inv)
    if type(inv) ~= "table" then
        return false
    end
    local frame = groupInviteDialog()
    frame.inv = inv
    local from = inv.from and inv.from ~= "" and inv.from or "?"
    local room = inv.roomName and inv.roomName ~= "" and inv.roomName or "Whisperwell Group"
    frame.body:SetText(from .. " " .. ns.L("invited you to") .. " " .. room)
    frame:Show()
    return true
end

local function addThemeAndFontMenus(root, c)
    local sub = root:CreateButton(ns.L("Room theme"))
    for i = 1, #ns.Peer.THEME_ORDER do
        local id = ns.Peer.THEME_ORDER[i]
        local label = string.upper(string.sub(id, 1, 1)) .. string.sub(id, 2)
        if sub.CreateCheckbox then
            sub:CreateCheckbox(ns.L(label), function()
                return (c.peerTheme or "default") == id
            end, function()
                ns.Peer.SetTheme(c, id)
            end)
        else
            sub:CreateButton(ns.L(label), function()
                ns.Peer.SetTheme(c, id)
            end)
        end
    end
    local fontSub = root:CreateButton(ns.L("Font"))
    local fontLabels = {
        [""] = ns.L("Default"),
        blizzard = ns.L("Blizzard"),
        chat = "Blizzard Chat",
        skurri = "Skurri",
        morpheus = "Morpheus",
    }
    for i = 1, #ns.Peer.FONT_ORDER do
        local fid = ns.Peer.FONT_ORDER[i]
        local flabel = fontLabels[fid] or fid
        if fontSub.CreateCheckbox then
            fontSub:CreateCheckbox(flabel, function()
                return (c.myFont or "") == fid
            end, function()
                ns.Peer.SetChatFont(c, fid)
            end)
        else
            fontSub:CreateButton(flabel, function()
                ns.Peer.SetChatFont(c, fid)
            end)
        end
    end
end

function ns.OpenMenu(owner, c)
    if not c or not MenuUtil or not MenuUtil.CreateContextMenu then
        if c then
            ns.Pin(c, not c.pinned)
        end
        return
    end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        if c.group then
            root:CreateButton(c.pinned and ns.L("Unpin") or ns.L("Pin"), function()
                ns.Pin(c, not c.pinned)
            end)
            root:CreateButton(ns.L("Rename group"), function()
                ns.PromptGroupName(c)
            end)
            if ns.Peer and ns.Peer.ICON_SECTIONS then
                local function iconOption(menu, label, key)
                    if menu.CreateCheckbox then
                        menu:CreateCheckbox(label, function()
                            return c.groupIcon == key
                        end, function()
                            ns.Peer.SetGroupIcon(c, key)
                        end)
                    else
                        menu:CreateButton(label, function()
                            ns.Peer.SetGroupIcon(c, key)
                        end)
                    end
                end
                local iconRoot = root:CreateButton(ns.L("Group icon"))
                iconOption(iconRoot, ns.L("No icon"), nil)
                local sectionTitles = {
                    ns.L("Raid markers"),
                    ns.L("Classes"),
                    ns.L("Professions"),
                }
                for s = 1, #ns.Peer.ICON_SECTIONS do
                    local section = ns.Peer.ICON_SECTIONS[s]
                    local sub = iconRoot:CreateButton(sectionTitles[s] or "")
                    for k = 1, #section.keys do
                        local key = section.keys[k]
                        iconOption(sub, ns.Peer.GroupIconLabel(key), key)
                    end
                end
            end
            if ns.Peer and ns.Peer.LinkedPeers then
                local peersList = ns.Peer.LinkedPeers()
                if #peersList > 0 then
                    local invSub = root:CreateButton(ns.L("Invite peer"))
                    for i = 1, #peersList do
                        local peer = peersList[i]
                        invSub:CreateButton(ns.DisplayName(peer), function()
                            ns.Peer.InviteToGroup(c, peer)
                        end)
                    end
                end
            end
            if ns.Peer then
                addThemeAndFontMenus(root, c)
            end
            if ns.CanCopy(c) then
                root:CreateButton(ns.L("Copy conversation"), function()
                    ns.CopyConversation(c)
                end)
            end
            root:CreateButton(ns.L("Leave group"), function()
                if ns.Peer and ns.Peer.LeaveGroup then
                    ns.Peer.LeaveGroup(c)
                end
            end)
            return
        end
        root:CreateButton(c.pinned and ns.L("Unpin") or ns.L("Pin"), function()
            ns.Pin(c, not c.pinned)
        end)
        if not c.demo then
            root:CreateButton(ns.IsMuted(c) and ns.L("Unmute") or ns.L("Mute"), function()
                ns.SetMuted(c, not ns.IsMuted(c))
            end)
            root:CreateButton(ns.L("Set nickname"), function()
                ns.PromptNickname(c)
            end)
            local alertLabel = ns.HasAlert(c) and ns.L("Stop online / zone alerts") or ns.L("Notify when online / zone change")
            root:CreateButton(alertLabel, function()
                ns.SetAlert(c, not ns.HasAlert(c))
            end)
        end
        if not c.bn and not c.demo then
            root:CreateButton(ns.L("Note"), function()
                ns.PromptNote(c)
            end)
        end
        if not c.demo then
            local showGroup = true
            if c.bn then
                local gameId = ns.GameAccountId(c.bn)
                showGroup = gameId and type(BNInviteFriend) == "function"
            end
            if showGroup then
                root:CreateButton(ns.L("Invite to group"), function()
                    ns.Invite(c)
                end)
            end
        end
        if ns.ShowGuildInvite(c) then
            root:CreateButton(ns.L("Invite to guild"), function()
                ns.GuildInvite(c)
            end)
        end
        if not c.bn and not c.demo then
            root:CreateButton(ns.L("Who"), function()
                ns.Who(owner, c)
            end)
            if not ns.IsFriend(c) then
                root:CreateButton(ns.L("Add friend"), function()
                    ns.AddFriend(c)
                end)
            end
            root:CreateButton(ns.L("Ignore"), function()
                ns.Ignore(c)
            end)
        end
        if not c.demo then
            local blkSub = root:CreateButton(ns.L("Block player"))
            blkSub:CreateButton(ns.L("1 day"), function()
                ns.Block(c, 86400)
                ns.Forget(c)
            end)
            blkSub:CreateButton(ns.L("1 week"), function()
                ns.Block(c, 604800)
                ns.Forget(c)
            end)
            blkSub:CreateButton(ns.L("Forever"), function()
                ns.Block(c, 0)
                ns.Forget(c)
            end)
        end
        if ns.CanCopy(c) then
            root:CreateButton(ns.L("Copy conversation"), function()
                ns.CopyConversation(c)
            end)
        end
        if ns.Peer and ns.Peer.IsLinked(c) then
            addThemeAndFontMenus(root, c)
            root:CreateButton(ns.L("Nudge"), function()
                ns.Peer.Nudge(c)
            end)
            root:CreateButton(ns.L("Start group chat"), function()
                local g = ns.Peer.CreateGroup(ns.DisplayName(c) .. " Group", c)
                if g and ns.OpenConversation then
                    ns.OpenConversation(g)
                end
            end)
            local groups = ns.Peer.Groups and ns.Peer.Groups() or {}
            if #groups > 0 then
                local gSub = root:CreateButton(ns.L("Add to group"))
                for i = 1, #groups do
                    local g = groups[i]
                    gSub:CreateButton(g.name or g.key, function()
                        ns.Peer.InviteToGroup(g, c)
                    end)
                end
            end
        end
        if ns.TrustKey(c) then
            local trusting = ns.IsTrusted(c)
            root:CreateButton(trusting and ns.L("Stop trusting") or ns.L("Trust this contact"), function()
                ns.SetTrusted(c, not trusting)
            end)
        end
        root:CreateButton(ns.L("Close"), function()
            ns.CloseConvo(c)
        end)
    end)
end

ns.eventFrame = CreateFrame("Frame")
ns.eventFrame:RegisterEvent("ADDON_LOADED")
ns.eventFrame:RegisterEvent("PLAYER_LOGIN")
ns.eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
ns.eventFrame:RegisterEvent("ADDON_ACTION_FORBIDDEN")
ns.eventFrame:RegisterEvent("ADDON_ACTION_BLOCKED")
ns.eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_ACTION_FORBIDDEN" or event == "ADDON_ACTION_BLOCKED" then
        local who, func = ...
        if who == addonName then
            ns.RecordError(event, func or "?")
        end
        return
    end
    if event == "CHAT_MSG_AFK" or event == "CHAT_MSG_DND" then
        ns.SafeCall("game notice", ns.OnNotice, event, ...)
        return
    end
    if event == "GET_ITEM_INFO_RECEIVED" then
        ns.SafeCall("item color", ns.OnItemInfo, ...)
        return
    end
    if event == "CHAT_MSG_ADDON" then
        local prefix, payload, channel, sender = ...
        if ns.Peer and prefix == ns.Peer.PREFIX then
            ns.Peer.OnMessage(channel, sender, payload, nil)
        end
        return
    end
    if event == "BN_CHAT_MSG_ADDON" then
        local prefix, payload, channel, bnGameId = ...
        if ns.Peer and prefix == ns.Peer.PREFIX then
            ns.Peer.OnMessage(channel, nil, payload, bnGameId)
        end
        return
    end
    if event == "BN_FRIEND_INFO_CHANGED"
        or event == "BN_FRIEND_ACCOUNT_ONLINE"
        or event == "BN_FRIEND_ACCOUNT_OFFLINE" then
        if ns.Peer and ns.Peer.InvalidateBNetCache then
            ns.Peer.InvalidateBNetCache()
        end
        return
    end
    if event == "ADDON_LOADED" then
        if ... == addonName then
            ns.InitDB()
        end
        return
    end
    if event == "PLAYER_LOGIN" then
        ns.InitDB()
        -- Login stays quiet. /ww shows the notice when chat is missing.
        if not ns.ChatReady() then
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
        if ns.Peer and ns.Peer.Init then
            ns.Peer.Init()
        end
        if ns.Presence then
            ns.Presence.OnAlert = function(alertKey, info, prev)
                local c = ns.convos[alertKey]
                local who = c and ns.DisplayName(c) or alertKey
                local msg
                if prev and not prev.online and info.online then
                    msg = ns.Lf("%s came online", who)
                elseif prev and prev.online and not info.online then
                    msg = ns.Lf("%s went offline", who)
                elseif info.online and info.zone and info.zone ~= "" then
                    msg = ns.Lf("%s moved to %s", who, info.zone)
                end
                if msg and DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
                    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffWhisperwell:|r " .. msg)
                end
            end
            if ns.Presence.Init then
                ns.Presence.Init()
            end
        end
        if ns.Discovery and ns.Discovery.Init then
            ns.Discovery.Init()
        end
        if ns.Side and ns.Side.Init then
            ns.Side.Init()
        end
        if ns.MaybeWhatsNewNotice then
            ns.MaybeWhatsNewNotice()
        end
        if ns.Tutorial and ns.Tutorial.Init then
            ns.Tutorial.Init()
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
