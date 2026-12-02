-- Lua 5.1 / LuaJIT. Compiles Whisperwell and checks names, theme, and locales.
-- WoW does not need to be running.

local function scriptDir()
    local src = debug.getinfo(1, "S").source
    if string.sub(src, 1, 1) == "@" then
        src = string.sub(src, 2)
    end
    return string.match(src, "^(.*)[/\\][^/\\]+$") or "."
end

local isLua51 = _VERSION == "Lua 5.1"
local isJit = type(jit) == "table"
if not isLua51 and not isJit then
    io.stderr:write("Whisperwell tests need Lua 5.1 or LuaJIT, found " .. tostring(_VERSION) .. ".\n")
    os.exit(1)
end

local root = scriptDir() .. "/.."
local addon = root .. "/Whisperwell"
local tocPath = addon .. "/Whisperwell.toc"

local passed = 0
local failed = 0
local say = print

local function check(name, ok)
    if ok then
        passed = passed + 1
        say("ok " .. name)
    else
        failed = failed + 1
        say("FAIL " .. name)
    end
end

local nativeFormat = string.format
function string.format(fmt, ...)
    if type(fmt) ~= "string" or not string.find(fmt, "%%%d+%$", 1) then
        return nativeFormat(fmt, ...)
    end
    local args = { ... }
    return (string.gsub(fmt, "%%(%d+)%$([%a])", function(index, spec)
        local value = args[tonumber(index)]
        if spec == "d" or spec == "i" then
            return tostring(tonumber(value) or 0)
        end
        return tostring(value)
    end))
end

local function widget()
    local self = {}
    local scripts = {}
    local mt = {}
    function mt.__index(_, key)
        -- Addon fields such as wwFill stay empty until assigned.
        -- A missing WoW method stays callable.
        if type(key) == "string" and string.sub(key, 1, 2) == "ww" then
            return nil
        end
        if key == "SetScript" then
            return function(_, script, fn)
                scripts[script] = fn
            end
        end
        if key == "GetScript" then
            return function(_, script)
                return scripts[script]
            end
        end
        return function()
            return widget()
        end
    end
    return setmetatable(self, mt)
end

UIParent = widget()
Minimap = widget()
GameTooltip = widget()
SlashCmdList = {}
CreateFrame = function()
    return widget()
end

local iface = 120107
function GetBuildInfo()
    return "12.1.7", "1", "", iface
end

local locale = "enUS"
function GetLocale()
    return locale
end

local fullName, fullRealm = "Thrall", "Area 52"
function UnitFullName()
    return fullName, fullRealm
end

function UnitName()
    return fullName, fullRealm
end

function UnitGUID()
    return "Player-1"
end

local realmName = "Area 52"
function GetRealmName()
    return realmName
end

local loadedAddons = { EllesmereUI = true }
C_AddOns = {
    IsAddOnLoaded = function(name)
        return loadedAddons[name] and true or false
    end,
}

function issecretvalue(value)
    return value == "__secret__"
end

-- WoW has date() as a global. Lua's os.date is the same thing outside the game.
date = date or os.date
time = time or os.time
-- Seconds since start, as WoW's GetTime() reports them.
GetTime = GetTime or function()
    return os.clock()
end

EllesmereUIDB = {
    activeProfile = "Default",
    profiles = {
        Default = {
            addons = {
                EllesmereUIChat = {
                    chat = {},
                },
            },
        },
    },
}

local function chatTable()
    return EllesmereUIDB.profiles.Default.addons.EllesmereUIChat.chat
end

local function resetChat()
    local chat = chatTable()
    chat.useForeverStyle = nil
    chat.useClassicStyle = nil
    chat.useBlizzardStyle = nil
end

local function tocFiles()
    local list = {}
    for line in io.lines(tocPath) do
        if not string.match(line, "^%s*#") and string.match(line, "%S") then
            local file = string.match(line, "^%s*(.-)%s*$")
            if file and string.match(file, "%.lua$") then
                list[#list + 1] = file
            end
        end
    end
    return list
end

local files = tocFiles()
if #files == 0 then
    say("FAIL no lua files in " .. tocPath)
    os.exit(1)
end

local chunks = {}
for i = 1, #files do
    local path = addon .. "/" .. files[i]
    local chunk, err = loadfile(path)
    if not chunk then
        say("FAIL syntax " .. files[i] .. ": " .. tostring(err))
        os.exit(1)
    end
    chunks[i] = chunk
    say("ok syntax " .. files[i])
    passed = passed + 1
end

local ns = {}
for i = 1, #files do
    local ok, err = pcall(chunks[i], "Whisperwell", ns)
    if not ok then
        say("FAIL load " .. files[i] .. ": " .. tostring(err))
        os.exit(1)
    end
    say("ok load " .. files[i])
    passed = passed + 1
end

local function retail()
    iface = 120107
    realmName = "Area 52"
    fullName, fullRealm = "Thrall", "Area 52"
end

local function forever()
    iface = 16001
    realmName = "Shoeberry"
    fullName, fullRealm = "Coreander", "Shoeberry"
end

retail()
check("retail interface is not Forever", ns.IsForever() == false)
iface = 120200
check("12.2 interface is not Forever", ns.IsForever() == false)
retail()

local tocText = ""
local tocHandle = io.open(tocPath, "r")
if tocHandle then
    tocText = tocHandle:read("*a")
    tocHandle:close()
end
check("toc lists live 12.1.7", string.find(tocText, "120107", 1, true) ~= nil)
check("toc lists 12.2", string.find(tocText, "120200", 1, true) ~= nil)
check("toc drops 12.1.5", string.find(tocText, "120105", 1, true) == nil)
check("toc keeps Forever", string.find(tocText, "16001", 1, true) ~= nil)
check("retail Thrall-Area 52", ns.ToonKey("Thrall-Area 52") == "Thrall-Area52")
check("retail rejects a space in the base name", ns.ToonKey("First Last") == nil)
check("retail same realm shows the base name", ns.DisplayName({ name = "Thrall-Area52" }) == "Thrall")
check("retail other realm keeps Name-Realm", ns.DisplayName({ name = "Jaina-Proudmoore" }) == "Jaina-Proudmoore")
check("retail player key", ns.PlayerKey() == "Thrall-Area52")
local smiled = ns.Emote("Hey :)")
check("smile emoticon becomes a texture", type(smiled) == "string"
    and string.find(smiled, "smile.tga", 1, true) ~= nil
    and string.find(smiled, ":)", 1, true) == nil)
check("emoticon inside a word stays put", ns.Emote("xDragon") == "xDragon")
local broken = ns.Emote("</3")
check("broken heart is not the whole heart", type(broken) == "string"
    and string.find(broken, "broken.tga", 1, true) ~= nil
    and string.find(broken, "heart.tga", 1, true) == nil)
local up = ns.Emote("nice :thumbsup:")
check("shortcode becomes a texture", type(up) == "string"
    and string.find(up, "thumbsup.tga", 1, true) ~= nil
    and string.find(up, ":thumbsup:", 1, true) == nil)
check("shortcode glued to a word stays put", ns.Emote(":thumbsup:now") == ":thumbsup:now")
check("emoji picker has the noto set", type(ns.Emoji) == "table" and #ns.Emoji >= 30)

forever()
check("forever interface", ns.IsForever() == true)
check("forever First-Last stays", ns.ToonKey("Coreander-Shoeberry") == "Coreander-Shoeberry")
check("forever First Last becomes First-Last", ns.ToonKey("Coreander Shoeberry") == "Coreander-Shoeberry")
check("forever first name alone is nil", ns.ToonKey("Coreander") == nil)
check("forever display is First Last", ns.DisplayName({ name = "Coreander-Shoeberry" }) == "Coreander Shoeberry")
check("forever player key", ns.PlayerKey() == "Coreander-Shoeberry")

loadedAddons.EllesmereUI = true
resetChat()
chatTable().useBlizzardStyle = true
chatTable().useForeverStyle = true
check("forever style stays Ellesmere", ns.DetectTheme() == "ELLESMERE")
check("ellesmere chrome has our radius", ns.CornerRadius() == 6)

resetChat()
chatTable().useBlizzardStyle = true
check("blizzard style alone", ns.DetectTheme() == "BLIZZARD")
check("blizzard theme stays square", ns.CornerRadius() == 0)

resetChat()
chatTable().useClassicStyle = true
check("classic style alone", ns.DetectTheme() == "BLIZZARD")
check("classic theme stays square", ns.CornerRadius() == 0)

local printed = {}
local hostPrint = print
print = function(text)
    printed[#printed + 1] = tostring(text)
end
local shown, showErr = pcall(SlashCmdList.WHISPERWELL, "")
local shownAgain = pcall(SlashCmdList.WHISPERWELL, "options")
print = hostPrint
check("missing chat slash does not error", shown == true)
if not shown then
    say(tostring(showErr))
end
check("missing chat slash again does not error", shownAgain == true)
local leaked = false
for i = 1, #printed do
    if string.find(printed[i], "Enable EllesmereUI Chat", 1, true) then
        leaked = true
    end
end
check("missing chat does not print", leaked == false)
check("corners stay square after the notice", ns.CornerRadius() == 0)
check("chat stays unready without chat", ns.ChatReady() == false)

local okSafe = ns.SafeCall("probe", function() error("boom") end)
check("SafeCall catches errors", okSafe == false and #ns.debugErrors == 1)
local report = ns.DebugReport()
check("DebugReport includes addon and error", string.find(report, "Whisperwell", 1, true) ~= nil and string.find(report, "probe: ", 1, true) ~= nil)
local debugOk, debugErr = pcall(SlashCmdList.WHISPERWELL, "debug")
check("debug slash works without chat", debugOk == true)
if not debugOk then
    say(tostring(debugErr))
end
ns.debugErrors = {}

resetChat()
check("fade defaults off", ns.Setting("fade") == false)
local savedDb = WhisperwellDB
WhisperwellDB = { settings = {} }
check("missing fade key stays off", ns.Setting("fade") == false)
WhisperwellDB = savedDb
check("missing class color flag does not crash", ns.ColorSenders() == true)
local nameR, nameG, nameB = ns.NameColor({ class = "MAGE" }, false)
check("missing class color flag keeps a sender color", type(nameR) == "number" and type(nameG) == "number" and type(nameB) == "number" and not (nameR == 1 and nameG == 1 and nameB == 1))
check("names inside a message stay written", ns.Emote("Hello Jaina") == "Hello Jaina")
chatTable().classColorChatter = false
local plainR, plainG, plainB = ns.NameColor({ class = "MAGE" }, false)
check("chatter flag off is plain", plainR == 1 and plainG == 1 and plainB == 1)
local youR, youG, youB = ns.NameColor({ class = "MAGE" }, true)
check("your own name stays the accent", type(youR) == "number" and type(youG) == "number" and type(youB) == "number")
chatTable().classColorChatter = nil

locale = "deDE"
check("deDE translates Pin", ns.L("Pin") == "Anheften")
check("deDE translates Close", ns.L("Close") == "Schlie\195\159en")
check("missing catalog line stays English", ns.L("This key is not translated.") == "This key is not translated.")
check("deDE formats You", ns.Lf("You: %1$s", "Ada") == "Du: Ada")
check("secret value is not translated", ns.L("__secret__") == "__secret__")

locale = "enUS"
check("enUS stays English", ns.L("Pin") == "Pin")
locale = "enGB"
check("enGB stays English", ns.L("Pin") == "Pin")

for _, file in ipairs({ "invite.tga", "guild.tga", "who.tga", "copy.tga" }) do
    local handle = io.open(addon .. "/Media/Actions/" .. file, "rb")
    check("header icon " .. file .. " exists", handle ~= nil)
    if handle then
        handle:close()
    end
end
local demoGroup, demoGuild, demoWho = ns.ActionsFor({ name = "Ada-Area52", demo = true })
check("demo header actions stay off", not demoGroup and not demoGuild and not demoWho)
local charGroup, charGuild, charWho = ns.ActionsFor({ name = "Ada-Area52", class = "MAGE" })
check("character header Who stays on", charWho == true and charGroup == true)
local noneGroup, noneGuild, noneWho = ns.ActionsFor(nil)
check("no conversation disables header actions", not noneGroup and not noneGuild and not noneWho)
local built, thread = pcall(ns.Thread.New, UIParent, false, false)
check("thread builds with header actions", built and type(thread) == "table" and thread.icons ~= nil and thread.icons.who ~= nil)
if built and thread then
    -- The mock widgets return tables for frame levels, so give the host a number.
    thread.host.GetFrameLevel = function()
        return 1
    end
    local refreshed = pcall(thread.Refresh, thread, false)
    check("empty thread refresh disables header actions", refreshed and thread.icons.who.wwEnabled == false and thread.icons.invite.wwEnabled == false)
    check("empty thread refresh disables copy", refreshed and thread.icons.copy.wwEnabled == false)
end

-- Copy conversation: only real conversations with lines can be copied.
local copyable = { name = "Ada-Area52", msgs = { { text = "hi", t = 1 } } }
check("conversation with lines can be copied", ns.CanCopy(copyable) == true)
check("empty conversation cannot be copied", ns.CanCopy({ name = "Ada-Area52", msgs = {} }) == false)
check("demo conversation cannot be copied", ns.CanCopy({ name = "Ada-Area52", demo = true, msgs = { { text = "hi" } } }) == false)
check("nil cannot be copied", ns.CanCopy(nil) == false)
check("copy opens for a real conversation", ns.CopyConversation(copyable) == true)
check("copy stays off for a demo", ns.CopyConversation({ name = "Ada-Area52", demo = true, msgs = { { text = "hi" } } }) == false)

-- Add friend: only character whispers get a friend request.
check("add friend refuses a demo", ns.AddFriend({ name = "Ada-Area52", demo = true }) == false)
check("add friend refuses Battle.net", ns.AddFriend({ bn = 7, name = "Ada" }) == false)
check("add friend refuses no name", ns.AddFriend({ name = "" }) == false)
local friendAsked = nil
C_FriendList = { AddFriend = function(name) friendAsked = name end }
retail()
check("add friend sends a character request", ns.AddFriend({ name = "Ada-Area52" }) == true and friendAsked == "Ada-Area52")
C_FriendList = nil

-- Match WIM: a Forever friend request uses "First Last", retail uses Name-Realm,
-- and someone already on the friends list is not asked again.
local friendCalls = {}
C_FriendList = {
    AddFriend = function(name) friendCalls[#friendCalls + 1] = name end,
    GetFriendInfo = function(name)
        if name == "Bob Shoeberry" then
            return { name = name }
        end
        return nil
    end,
}
forever()
check("forever friend request keeps the space", ns.FriendName({ name = "Coreander-Shoeberry" }) == "Coreander Shoeberry")
check("forever friend request is sent with the space", ns.AddFriend({ name = "Coreander-Shoeberry" }) == true and friendCalls[#friendCalls] == "Coreander Shoeberry")
retail()
check("retail friend request keeps Name-Realm", ns.FriendName({ name = "Ada-Area52" }) == "Ada-Area52")
check("retail friend request is sent as Name-Realm", ns.AddFriend({ name = "Ada-Area52" }) == true and friendCalls[#friendCalls] == "Ada-Area52")
forever()
local callsBefore = #friendCalls
check("existing friend is detected", ns.IsFriend({ name = "Bob-Shoeberry" }) == true)
check("existing friend is not asked again", ns.AddFriend({ name = "Bob-Shoeberry" }) == false and #friendCalls == callsBefore)
check("stranger is not a friend", ns.IsFriend({ name = "Eve-Shoeberry" }) == false)
retail()
C_FriendList = nil

-- Window fills sit on a child frame, so the EllesmereUI skin cannot fade them.
local windowTextures, backingTextures = 0, 0
local fakeWindow = {}
function fakeWindow.CreateTexture()
    windowTextures = windowTextures + 1
    return { SetAllPoints = function() end, SetColorTexture = function() end }
end
fakeWindow.GetFrameLevel = function()
    return 1
end
ns.EnsureBacking(fakeWindow)
local backing = fakeWindow.wwBacking
backing.CreateTexture = function()
    backingTextures = backingTextures + 1
    return { SetAllPoints = function() end, SetColorTexture = function() end }
end
ns.EnsureFill(fakeWindow)
check("window backing exists", backing ~= nil)
check("window fill lives on the backing frame", backingTextures == 1 and windowTextures == 0)
check("backing is reused", ns.EnsureBacking(fakeWindow) == backing)

-- Locked chat: a whisper whose text is hidden waits in the queue, then is recorded once readable.
ns.Listen()
ns.pendingChat = {}
ns.OnChatEvent("CHAT_MSG_WHISPER", "__secret__", "Ada-Area52")
check("hidden whisper waits in the queue", #ns.pendingChat == 1)
ns.pendingChat[1].args[1] = "Readable after lockdown"
ns.OnChatEvent("CHAT_MSG_WHISPER", "Ping", "Bob-Area52")
local adaConvo = ns.Get("Ada-Area52")
check("queued whisper lands in its conversation", adaConvo ~= nil and adaConvo.msgs[#adaConvo.msgs].text == "Readable after lockdown")
check("queue empties once the text is readable", #ns.pendingChat == 0)

local function collectKeys(path)
    local handle = io.open(path, "r")
    if not handle then
        return
    end
    local src = handle:read("*a")
    handle:close()
    local keys = {}
    local function add(text)
        if type(text) == "string" and text ~= "" then
            keys[text] = true
        end
    end
    for text in string.gmatch(src, "ns%.Lf?%(\"(.-)\"") do
        add(text)
    end
    for text in string.gmatch(src, "ns%.Print%(\"(.-)\"") do
        add(text)
    end
    for text in string.gmatch(src, "[^%.]L%(\"(.-)\"") do
        add(text)
    end
    return keys
end

local wanted = {}
for i = 1, #files do
    if not string.match(files[i], "^Locales/") then
        local keys = collectKeys(addon .. "/" .. files[i])
        if keys then
            for text in pairs(keys) do
                wanted[text] = true
            end
        end
    end
end

local catalogs = { "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
local gaps = 0
for i = 1, #catalogs do
    local code = catalogs[i]
    local cat = ns.localeTables and ns.localeTables[code]
    if type(cat) ~= "table" then
        gaps = gaps + 1
        say("FAIL locale " .. code .. " has no catalog")
    else
        for text in pairs(wanted) do
            if type(cat[text]) ~= "string" or cat[text] == "" then
                gaps = gaps + 1
                say("FAIL " .. code .. " missing: " .. text)
            end
        end
    end
end
check("every translated call is in all ten catalogs", gaps == 0)

say(passed .. " passed, " .. failed .. " failed")
if failed > 0 or gaps > 0 then
    os.exit(1)
end
os.exit(0)
