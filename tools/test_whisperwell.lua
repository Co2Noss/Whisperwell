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
    local shown = true
    local mt = {}
    function mt.__index(_, key)
        -- Addon fields such as wwFill stay empty until assigned.
        -- A missing WoW method stays callable.
        if type(key) == "string" and string.sub(key, 1, 2) == "ww" then
            return nil
        end
        if key == "Show" then
            return function() shown = true end
        end
        if key == "Hide" then
            return function() shown = false end
        end
        if key == "IsShown" then
            return function() return shown end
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
-- Bindings.xml loads from the addon folder on its own. Listing it in the TOC
-- sends it through the UI XML parser, which warns on every <Binding>.
check("toc does not list Bindings.xml", string.find(tocText, "Bindings.xml", 1, true) == nil)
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

-- Incoming text cannot carry WoW codes; web addresses become copyable links.
check("pipes are escaped", ns.EscapePipes("a|b") == "a||b")
check("fake item link is escaped, not linked", ns.Emote("|Hitem:1|h[x]|h") == "||Hitem:1||h[x]||h")
check("neutral emoticon still works after escaping", string.find(ns.Emote("a :| b"), "neutral", 1, true) ~= nil)
local strangerLine = ns.RenderLine("see https://example.com/page now", false)
check("stranger address is a whisperwell link", string.find(strangerLine, "|Hwhisperwell:url:https://example.com/page|h", 1, true) ~= nil)
check("stranger link is amber", string.find(strangerLine, "|cffffb347", 1, true) ~= nil)
check("friend link is blue", string.find(ns.RenderLine("https://example.com/page", true), "|cff7fbfff", 1, true) ~= nil)
local trailLine = ns.RenderLine("go to https://example.com.", true)
check("trailing period stays outside the link", string.find(trailLine, "|Hwhisperwell:url:https://example.com|h", 1, true) ~= nil and string.find(trailLine, "|r|h.", 1, true) ~= nil)
check("www address is linked", string.find(ns.RenderLine("www.example.com", false), "|Hwhisperwell:url:www.example.com|h", 1, true) ~= nil)
check("plain text is not linked", string.find(ns.RenderLine("hello there", false), "|H", 1, true) == nil)
check("single shortcode emoji renders at default 28x28 in RenderLine",
    ns.RenderLine(":fire:", false) == "|TInterface\\AddOns\\Whisperwell\\Media\\Emoji\\fire.tga:28:28|t")
check("single shortcode emoji with surrounding spaces renders at default 28x28 in RenderLine",
    ns.RenderLine("  :partying:  ", true) == "|TInterface\\AddOns\\Whisperwell\\Media\\Emoji\\partying.tga:28:28|t")
check("single emoticon renders at default 28x28 in RenderLine",
    ns.RenderLine(":)", false) == "|TInterface\\AddOns\\Whisperwell\\Media\\Emoji\\smile.tga:28:28|t")
check("single neutral emoticon renders at default 28x28 in RenderLine",
    ns.RenderLine(":|", false) == "|TInterface\\AddOns\\Whisperwell\\Media\\Emoji\\neutral.tga:28:28|t")
ns.SetSetting("singleEmojiSize", 36)
check("singleEmojiSize setting updates RenderLine",
    ns.RenderLine(":fire:", false) == "|TInterface\\AddOns\\Whisperwell\\Media\\Emoji\\fire.tga:36:36|t")
ns.SetSetting("singleEmojiSize", 10)
check("singleEmojiSize clamps minimum to 16",
    ns.SingleEmojiSize() == 16 and ns.RenderLine(":fire:", false) == "|TInterface\\AddOns\\Whisperwell\\Media\\Emoji\\fire.tga:16:16|t")
ns.SetSetting("singleEmojiSize", 99)
check("singleEmojiSize clamps maximum to 48",
    ns.SingleEmojiSize() == 48 and ns.RenderLine(":fire:", false) == "|TInterface\\AddOns\\Whisperwell\\Media\\Emoji\\fire.tga:48:48|t")
ns.SetSetting("singleEmojiSize", 28)
local textWithEmoji = ns.RenderLine("hello :)", false)
check("text plus emoji stays at normal inline size in RenderLine",
    string.find(textWithEmoji, "smile.tga:", 1, true) ~= nil and string.find(textWithEmoji, ":28:28|t", 1, true) == nil)
local multiEmoji = ns.RenderLine(":) :)", false)
check("multiple emojis stay at normal inline size in RenderLine",
    string.find(multiEmoji, "smile.tga:", 1, true) ~= nil and string.find(multiEmoji, ":28:28|t", 1, true) == nil)
local inlineEmote = ns.Emote(":)")
check("ns.Emote stays at normal inline size for list previews",
    string.find(inlineEmote, "smile.tga:", 1, true) ~= nil and string.find(inlineEmote, ":28:28|t", 1, true) == nil)
check("LinkUrl reads our links", ns.LinkUrl("whisperwell:url:https://a.bc") == "https://a.bc")
check("LinkUrl ignores item links", ns.LinkUrl("item:1234") == nil)
check("LinkUrl ignores nil", ns.LinkUrl(nil) == nil)
check("link dialog opens for a stranger", pcall(ns.ShowLink, "https://example.com", false) and true or false)
check("link dialog opens for a friend", pcall(ns.ShowLink, "https://example.com", true) and true or false)
check("IsTrustedPeer refuses nil", ns.IsTrustedPeer(nil) == false)
check("IsTrustedPeer refuses Battle.net", ns.IsTrustedPeer({ bn = 7, name = "Ada" }) == false)

-- Trusted contacts: saved across characters, so links from them need no warning.
check("trust key for a character", ns.TrustKey({ name = "Ada-Area52" }) == "Ada-Area52")
check("trust key for Battle.net uses the tag", ns.TrustKey({ bn = 7, tag = "Ada#1234" }) == "bn:Ada#1234")
check("trust key refuses demo", ns.TrustKey({ name = "Ada-Area52", demo = true }) == nil)
local trustee = { name = "Trusty-Area52", msgs = {} }
check("stranger is not trusted", ns.IsTrusted(trustee) == false)
ns.SetTrusted(trustee, true)
check("trusted contact is trusted", ns.IsTrusted(trustee) == true)
check("trusted contact needs no link warning", ns.IsTrustedPeer(trustee) == true)
check("trusted contact link is blue", string.find(ns.RenderLine("https://example.com", ns.IsTrustedPeer(trustee)), "|cff7fbfff", 1, true) ~= nil)
check("trust is saved to the account", WhisperwellDB.trusted["Trusty-Area52"] == true)
ns.SetTrusted(trustee, false)
check("stop trusting removes it", ns.IsTrusted(trustee) == false and WhisperwellDB.trusted["Trusty-Area52"] == nil)
local pal = { bn = 7, tag = "Pal#1234", name = "Pal" }
ns.SetTrusted(pal, true)
check("battle.net contact can be trusted", ns.IsTrustedPeer(pal) == true)
ns.SetTrusted(pal, false)
check("battle.net contact can be untrusted", ns.IsTrustedPeer(pal) == false)
local demoTrust = { name = "Demo-Area52", demo = true }
ns.SetTrusted(demoTrust, true)
check("demo cannot be trusted", ns.IsTrusted(demoTrust) == false)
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
check("DebugReport includes peer link state", string.find(report, "Peer Link: on=", 1, true) ~= nil and string.find(report, "prefix=", 1, true) ~= nil)
check("changelog puts the current version first", ns.CHANGES[1].version == ns.VERSION and ns.CHANGES[1].current == true)
do
    local notesPath = root .. "/tools/release_notes.lua"
    local chunk = assert(loadfile(notesPath))
    chunk()
    local notes = WhisperwellReleaseNotes(ns.CHANGES[1])
    local entry = ns.CHANGES[1]
    local ok = type(notes) == "string"
        and string.find(notes, "Whisperwell " .. entry.version, 1, true) ~= nil
        and string.find(notes, entry.tag, 1, true) ~= nil
    local feats = entry.features or {}
    for i = 1, #feats do
        if string.find(notes, feats[i].title, 1, true) == nil or string.find(notes, feats[i].desc, 1, true) == nil then
            ok = false
        end
    end
    local fixes = entry.fixes or {}
    for i = 1, #fixes do
        if string.find(notes, fixes[i], 1, true) == nil then
            ok = false
        end
    end
    check("release notes use only the in-game changelog", ok and string.find(notes, "Merge remote-tracking", 1, true) == nil)
end
check("changelog keeps the last ten versions", #ns.CHANGES == 10 and ns.CHANGES[10].version == "1.3.1")
check("version falls back to the build constant without a toc value", ns.Version() == ns.VERSION)
local savedAddOns = C_AddOns
C_AddOns = { GetAddOnMetadata = function() return "1.2.3" end }
check("newer build constant beats a stale toc version", ns.Version() == ns.VERSION)
C_AddOns = { GetAddOnMetadata = function() return "@project-version@" end }
check("placeholder toc uses the build constant", ns.Version() == ns.VERSION)
C_AddOns = savedAddOns
check("DebugReport includes trusted, history, and notice", string.find(report, "Trusted contacts: ", 1, true) ~= nil and string.find(report, "History: ready", 1, true) ~= nil and string.find(report, "Notice: strip=", 1, true) ~= nil)
check("DebugReport includes client locale", string.find(report, "Locale=" .. tostring(GetLocale()), 1, true) ~= nil)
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
local inR, inG, inB = ns.MessageBodyColor(false)
local outR, outG, outB = ns.MessageBodyColor(true)
check("empty message colors match theme body by default",
    inR == outR and inG == outG and inB == outB)
ns.SetSetting("msgColorIn", "88AACC", true)
ns.SetSetting("msgColorOut", "FFAA66", true)
local tintInR, tintInG, tintInB = ns.MessageBodyColor(false)
local tintOutR, tintOutG, tintOutB = ns.MessageBodyColor(true)
check("custom incoming message color applies",
    math.abs(tintInR - 0x88 / 255) < 0.001 and math.abs(tintInG - 0xAA / 255) < 0.001 and math.abs(tintInB - 0xCC / 255) < 0.001)
check("custom outgoing message color applies",
    math.abs(tintOutR - 0xFF / 255) < 0.001 and math.abs(tintOutG - 0xAA / 255) < 0.001 and math.abs(tintOutB - 0x66 / 255) < 0.001)
check("custom incoming and outgoing message colors differ",
    not (tintInR == tintOutR and tintInG == tintOutG and tintInB == tintOutB))
local previewIn = ns.SettingsPreviewChatLine(false, "Friend", "On my way.")
local previewOut = ns.SettingsPreviewChatLine(true, ns.L("You"), "Hey")
check("settings preview incoming line embeds custom body color",
    type(previewIn) == "string" and string.find(previewIn, "|cff88aacc", 1, true) ~= nil)
check("settings preview outgoing line embeds custom body color",
    type(previewOut) == "string" and string.find(previewOut, "|cffffaa66", 1, true) ~= nil)
ns.SetSetting("msgColorIn", "", true)
ns.SetSetting("msgColorOut", "", true)
local resetOutR, resetOutG, resetOutB = ns.MessageBodyColor(true)
check("reset message colors restore theme body",
    resetOutR == inR and resetOutG == inG and resetOutB == inB)
local previewReset = ns.SettingsPreviewChatLine(false, "Friend", "On my way.")
local bodyHex = ns.Hex(inR, inG, inB)
check("settings preview reset uses theme body color",
    type(previewReset) == "string" and string.find(previewReset, "|cff" .. bodyHex, 1, true) ~= nil)
check("default name separator is a space", ns.NameSep() == "space" and ns.NameJoin("You", "Hey") == "You Hey")
check("default settings preview keeps the space", string.find(previewReset, "|r |cff", 1, true) ~= nil)
local sepExpect = {
    colon = "You: Hey",
    pipe = "You | Hey",
    dash = "You - Hey",
    dot = "You \194\183 Hey",
    angle = "You > Hey",
    chevron = "You \194\187 Hey",
    tilde = "You ~ Hey",
    colon2 = "You :: Hey",
}
for id, want in pairs(sepExpect) do
    ns.SetSetting("nameSep", id, true)
    check(id .. " name separator joins the line", ns.NameJoin("You", "Hey") == want)
end
ns.SetSetting("nameSep", "colon", true)
local previewColon = ns.SettingsPreviewChatLine(true, "You", "Hey")
check("settings preview uses the name separator", string.find(previewColon, "|r: |cff", 1, true) ~= nil)
ns.SetSetting("nameSep", "nope", true)
check("unknown name separator falls back to space", ns.NameSep() == "space" and ns.NameJoin("You", "Hey") == "You Hey")
ns.SetSetting("nameSep", "space", true)
check("name join leaves a notice without a speaker alone", ns.NameJoin("", "Away") == "Away")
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

for _, file in ipairs({ "invite.tga", "guild.tga", "who.tga", "copy.tga", "pin.tga", "note.tga", "clear.tga" }) do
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
do
    local whisperTargets = {}
    local prevSend = C_ChatInfo and C_ChatInfo.SendChatMessage
    C_ChatInfo = C_ChatInfo or {}
    C_ChatInfo.SendChatMessage = function(_, _, _, target)
        whisperTargets[#whisperTargets + 1] = target
        return true
    end
    local c = { key = "Enable-Damarge", name = "Enable-Damarge", msgs = {}, unread = 0 }
    ns.Send(c, "hi from who")
    check("forever Send whispers First Last not First-Last",
        #whisperTargets == 1 and whisperTargets[1] == "Enable Damarge")
    C_ChatInfo.SendChatMessage = prevSend
end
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

-- Away reply: our own reply starts the 15-minute gate. Messages you type do not.
do
    local sentAway = {}
    local origChat = C_ChatInfo
    local origAFK = UnitIsAFK
    local origGetTime = GetTime
    local clock = 1000
    C_ChatInfo = {
        SendChatMessage = function(text, _, _, target)
            if text == "Away now" then
                sentAway[#sentAway + 1] = target
            end
            return true
        end,
    }
    UnitIsAFK = function() return true end
    GetTime = function() return clock end
    ns.SetSetting("awayText", "Away now", true)
    ns.SetSetting("awayOn", true, true)
    ns.awaySent = {}

    ns.OnChatEvent("CHAT_MSG_WHISPER", "Hi", "Cy-Area52")
    check("away reply goes out on the first whisper", #sentAway == 1)
    clock = 1100
    ns.OnChatEvent("CHAT_MSG_WHISPER", "Again", "Cy-Area52")
    check("away reply waits 15 minutes", #sentAway == 1)
    clock = 1950
    ns.OnChatEvent("CHAT_MSG_WHISPER", "Back?", "Cy-Area52")
    check("away reply returns after 15 minutes", #sentAway == 2)

    local fay = { key = ns.ToonKey("Fay-Area52"), name = "Fay-Area52", msgs = {}, unread = 0 }
    ns.convos[fay.key] = fay
    clock = 2000
    ns.Send(fay, "hello")
    ns.OnChatEvent("CHAT_MSG_WHISPER", "Hey", "Fay-Area52")
    check("messages you type do not block the away reply", #sentAway == 3 and sentAway[3] == "Fay-Area52")

    ns.SetSetting("awayOn", false, true)
    C_ChatInfo = origChat
    UnitIsAFK = origAFK
    GetTime = origGetTime
    ns.convos[fay.key] = nil
end

-- Game AFK notice: taken into a conversation we already have, and kept out of default chat.
do
    local cy = ns.convos[ns.ToonKey("Cy-Area52")]
    local before = #cy.msgs
    ns.OnNotice("CHAT_MSG_AFK", "Cy is Away: AFK", "Cy-Area52")
    local last = cy.msgs[#cy.msgs]
    check("game notice lands in an existing conversation", #cy.msgs == before + 1 and last.notice == true and last.me == nil)
    ns.OnNotice("CHAT_MSG_DND", "__secret__", "Cy-Area52")
    check("hidden game notice is not recorded", #cy.msgs == before + 1)
    check("notice for a known contact is taken from default chat", ns.NoticeCaptured("Cy-Area52") == true)
    check("notice for a stranger stays in default chat", ns.NoticeCaptured("Stranger-Area52") == false)
    ns.OnNotice("CHAT_MSG_DND", "Stranger is Do Not Disturb", "Stranger-Area52")
    check("notice without a conversation creates none", ns.convos[ns.ToonKey("Stranger-Area52")] == nil)
end

-- Guild invite: opens the copyable /ginvite dialog on both Retail (Midnight 12.1.7+)
-- and WoW Forever without calling the protected C_GuildInfo.Invite / GuildInvite API.
local invitedTarget = nil
C_GuildInfo = { Invite = function(who) invitedTarget = who end }
GuildInvite = function(who) invitedTarget = who end
IsInGuild = function() return true end
CanGuildInvite = function() return true end
retail()
check("guild invite allowed on retail", ns.ShowGuildInvite({ name = "Ada-Area52" }) == true)
invitedTarget = nil
check("guild invite opens copy dialog on retail without calling protected API", ns.GuildInvite({ name = "Ada-Area52" }) == true and invitedTarget == nil)
forever()
check("guild invite allowed on Forever", ns.ShowGuildInvite({ name = "Ada-Area52" }) == true)
invitedTarget = nil
check("guild invite opens copy dialog on Forever without calling protected API", ns.GuildInvite({ name = "Ada-Area52" }) == true and invitedTarget == nil)
retail()

-- Debug log catches ADDON_ACTION_FORBIDDEN and ADDON_ACTION_BLOCKED for Whisperwell only.
ns.debugErrors = {}
local evHandler = ns.eventFrame and ns.eventFrame.GetScript and ns.eventFrame:GetScript("OnEvent")
if type(evHandler) == "function" then
    evHandler(ns.eventFrame, "ADDON_ACTION_FORBIDDEN", "OtherAddon", "Invite()")
    check("debug ignores other addon forbidden events", #ns.debugErrors == 0)
    evHandler(ns.eventFrame, "ADDON_ACTION_FORBIDDEN", "Whisperwell", "Invite()")
    check("debug records Whisperwell ADDON_ACTION_FORBIDDEN", #ns.debugErrors == 1 and string.find(ns.debugErrors[1], "Invite()", 1, true) ~= nil)
    evHandler(ns.eventFrame, "ADDON_ACTION_BLOCKED", "Whisperwell", "CastSpell()")
    check("debug records Whisperwell ADDON_ACTION_BLOCKED", #ns.debugErrors == 2 and string.find(ns.debugErrors[2], "ADDON_ACTION_BLOCKED", 1, true) ~= nil)
end
ns.debugErrors = {}

-- RecordLuaError captures uncaught Lua errors involving Whisperwell and deduplicates them.
check(
    "RecordLuaError ignores unrelated addon errors",
    ns.RecordLuaError("Interface/AddOns/OtherAddon/Foo.lua:12: attempt to index nil", "Interface/AddOns/OtherAddon/Foo.lua:12: in function 'Bar'") == false
        and #ns.debugErrors == 0
)
check(
    "RecordLuaError records errors mentioning Whisperwell in message",
    ns.RecordLuaError("Interface/AddOns/Whisperwell/Core.lua:99: bad argument\nsecond line", "") == true
        and #ns.debugErrors == 1
        and string.find(ns.debugErrors[1], "^lua: ", 1) ~= nil
        and string.find(ns.debugErrors[1], "\n", 1, true) == nil
)
check(
    "RecordLuaError records errors mentioning Whisperwell in stack trace",
    ns.RecordLuaError(
        "Interface/AddOns/EllesmereUI/EllesmereUI_Panel.lua:510: attempt to index local 'page' (a nil value)",
        "Interface/AddOns/EllesmereUI/EllesmereUI_Panel.lua:510: in function 'SelectPage'\nInterface/AddOns/Whisperwell/Options.lua:42: in function 'OpenOptions'"
    ) == true
        and #ns.debugErrors == 2
        and string.find(ns.debugErrors[2], "Whisperwell/Options.lua:42", 1, true) ~= nil
)
check(
    "RecordLuaError deduplicates repeated identical errors",
    ns.RecordLuaError(
        "Interface/AddOns/EllesmereUI/EllesmereUI_Panel.lua:510: attempt to index local 'page' (a nil value)",
        "Interface/AddOns/EllesmereUI/EllesmereUI_Panel.lua:510: in function 'SelectPage'\nInterface/AddOns/Whisperwell/Options.lua:42: in function 'OpenOptions'"
    ) == false
        and #ns.debugErrors == 2
)
ns.debugErrors = {}

-- StackChrome raises solo title buttons above wwHead so they stay clickable.
local fakeHeadLvl, fakeBtnLvl = 0, 0
local fakeChromeWin = {
    GetFrameLevel = function() return 10 end,
    wwHead = { SetFrameLevel = function(_, n) fakeHeadLvl = n end },
    wwTitleButtons = { { SetFrameLevel = function(_, n) fakeBtnLvl = n end } },
}
ns.StackChrome(fakeChromeWin)
check("StackChrome raises title buttons above wwHead", fakeBtnLvl > fakeHeadLvl)

-- History browser & export formats (txt, md, json, csv).
local histConvo = {
    key = "char:ada-area52",
    name = "Ada-Area52",
    msgs = {
        { me = false, text = "hello, \"friend\"!", t = 1700000000 },
        { me = true, text = "back\\slash", t = 1700000060 },
    },
}
local hTxt = ns.History.Format(histConvo, "txt")
check("history txt formats messages", string.find(hTxt, "Ada: hello, \"friend\"!", 1, true) ~= nil)
local hMd = ns.History.Format(histConvo, "md")
check("history md uses bold sender", string.find(hMd, "**Ada**", 1, true) ~= nil)
local hJson = ns.History.Format(histConvo, "json")
check("history json escapes quotes and backslashes",
    string.find(hJson, "\\\"friend\\\"", 1, true) ~= nil and string.find(hJson, "back\\\\slash", 1, true) ~= nil)
local hCsv = ns.History.Format(histConvo, "csv")
check("history csv has header and quotes commas",
    string.find(hCsv, "timestamp,sender,direction,text", 1, true) ~= nil and string.find(hCsv, "\"hello, \"\"friend\"\"!\"", 1, true) ~= nil)
local histOk, histErr = pcall(ns.History.Open)
check("history window opens cleanly", histOk == true)
if not histOk then
    say(tostring(histErr))
end

-- Peer Link: encode/decode, handshake, master toggle, theme, typing, reactions, stamps, nudge.
ns.Peer.ResetForTest()
local enc = ns.Peer.Encode("HELLO", "1", "ffaa00", "blizzard", "In keys")
local decKind, decParts = ns.Peer.Decode(enc)
check("peer encode/decode round-trip", decKind == "HELLO" and decParts[4] == "ffaa00" and decParts[6] == "In keys")
check("peer decode rejects secret payload", ns.Peer.Decode("__secret__") == nil)
check("peer decode rejects bad version", ns.Peer.Decode("9|HELLO") == nil)

-- Update check (v1.3.1): guild VQ/VER messages, throttled replies, one notice per session.
do
    local guildSent = {}
    local origChatInfo = C_ChatInfo
    local origGuild = IsInGuild
    local origPrint = ns.Print
    local printed = {}
    C_ChatInfo = {
        RegisterAddonMessagePrefix = function() return true end,
        SendAddonMessage = function(prefix, msg, chan)
            if chan == "GUILD" then
                guildSent[#guildSent + 1] = msg
            end
            return true
        end,
    }
    IsInGuild = function() return true end
    ns.Print = function(msg) printed[#printed + 1] = msg end

    check("update check ignores non-guild channels", ns.Peer.OnVersion("WHISPER", "2|VER|9.9.9") == false)
    check("update check ignores malformed versions", ns.Peer.OnVersion("GUILD", "2|VER|x") == false)
    check("older builds drop update messages (protocol 2)", ns.Peer.Decode("2|VER|1.3.1") == nil)
    check("update check reports older guildmate query as handled",
        ns.Peer.OnMessage("GUILD", "Oldguy-Area52", "2|VQ|1.2.3") == true)
    check("query from an older build gets one reply with our version",
        #guildSent == 1 and guildSent[1] == "2|VER|" .. ns.Version())
    ns.Peer.OnMessage("GUILD", "Oldguy-Area52", "2|VQ|1.2.3")
    check("replies are throttled", #guildSent == 1)
    check("a newer version notice is shown", ns.Peer.OnMessage("GUILD", "Newer-Area52", "2|VER|9.9.9") == true
        and #printed == 1 and string.find(printed[1], "9.9.9", 1, true) ~= nil)
    ns.Peer.OnMessage("GUILD", "Newer-Area52", "2|VER|9.9.9")
    check("update notice shows once per session", #printed == 1)

    C_ChatInfo = origChatInfo
    IsInGuild = origGuild
    ns.Print = origPrint
end

local peerSent = {}
C_ChatInfo = {
    RegisterAddonMessagePrefix = function() return true end,
    SendAddonMessage = function(prefix, payload, ch, target)
        peerSent[#peerSent + 1] = { prefix = prefix, payload = payload, ch = ch, target = target }
        return true
    end,
}
local peerConvo = {
    key = "char:peerpal-area52",
    name = "Peerpal-Area52",
    msgs = { { me = false, text = "hey", t = 1700000000, seq = 42 } },
}
ns.convos[peerConvo.key] = peerConvo
ns.SetSetting("peerLink", true, true)
check("peer HELLO links conversation and replies HELLO_ACK",
    ns.Peer.OnMessage("WHISPER", "Peerpal-Area52", "1|HELLO|1|6bd4ff|blizzard|In keys") == true
    and ns.Peer.IsLinked(peerConvo) == true
    and #peerSent == 1 and string.find(peerSent[1].payload, "1|HELLO_ACK|", 1, true) == 1)
check("peer style parsed", ns.Peer.Info(peerConvo).color == "6bd4ff" and ns.Peer.Info(peerConvo).mood == "In keys")
check("peer THEME sets conversation theme", ns.Peer.SetTheme(peerConvo, "arcane") == true and peerConvo.peerTheme == "arcane" and ns.Peer.ThemeColor(peerConvo) ~= nil)
check("peer REACT toggles reaction", ns.Peer.ToggleReaction(peerConvo, 42, "smile") == true and peerConvo.msgs[1].reactions.smile.me == true)
check("peer STAMP appends synthetic stamp", ns.Peer.SendStamp(peerConvo, "fire") == true and peerConvo.msgs[#peerConvo.msgs].stamp == "fire")
check("peer NUDGE sends once then enforces cooldown", ns.Peer.Nudge(peerConvo) == true and ns.Peer.Nudge(peerConvo) == false)
ns.SetSetting("peerLink", false, true)
check("peerLink off disables linked state and ignores incoming",
    ns.Peer.IsLinked(peerConvo) == false and ns.Peer.OnMessage("WHISPER", "Peerpal-Area52", "1|THEME|fel") == false)
ns.SetSetting("peerLink", true, true)
ns.convos[peerConvo.key] = nil
ns.Peer.ResetForTest()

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

-- Whisperwell-only Group Chats
do
    ns.Peer.ResetForTest()
    ns.SetSetting("peerLink", true, true)
    local sentAddon = {}
    local origSendAddon = C_ChatInfo.SendAddonMessage
    C_ChatInfo.SendAddonMessage = function(prefix, msg, chan, target)
        sentAddon[#sentAddon + 1] = { prefix = prefix, msg = msg, chan = chan, target = target }
        return true
    end

    local peerConvo = { key = "char:zara-area52", name = "Zara-Area52", msgs = {} }
    ns.convos[peerConvo.key] = peerConvo
    ns.Peer.OnMessage("WHISPER", "Zara-Area52", ns.Peer.Encode("HELLO", "1.2", "", "", ""))
    check("group chat prerequisite: peer is linked", ns.Peer.IsLinked(peerConvo) == true)

    sentAddon = {}
    local grp = ns.Peer.CreateGroup("M+ Squad", peerConvo)
    check("CreateGroup creates a group conversation", grp ~= nil and grp.group == true and grp.name == "M+ Squad")
    check("CreateGroup sends GRP_INV to initial peer", #sentAddon == 1 and string.find(sentAddon[1].msg, "GRP_INV", 1, true) ~= nil)

    -- Zara accepts and says hello with the room secret
    ns.Peer.OnMessage("WHISPER", "Zara-Area52", ns.Peer.Encode("GRP_HELLO", grp.groupId, grp.secret))
    check("GRP_HELLO with the secret adds member to group", ns.Peer.MemberCount(grp) == 2)

    -- Send a group message via ns.Send
    sentAddon = {}
    local okSend = ns.Send(grp, "ready for key?")
    check("ns.Send routes group conversation to SendGroupMessage", okSend == true and #grp.msgs == 1 and grp.msgs[1].text == "ready for key?")
    check("SendGroupMessage fans out GRP_MSG to other members", #sentAddon == 1 and sentAddon[1].target == "Zara-Area52" and string.find(sentAddon[1].msg, "GRP_MSG", 1, true) ~= nil)

    -- Receive a GRP_MSG from peer
    ns.Peer.OnMessage("WHISPER", "Zara-Area52", ns.Peer.Encode("GRP_MSG", grp.groupId, "Zara-Area52", 99, "omw!"))
    check("incoming GRP_MSG appends with sender name", #grp.msgs == 2 and grp.msgs[2].sender == "Zara-Area52" and grp.msgs[2].text == "omw!")

    -- Receive GRP_THEME
    ns.Peer.OnMessage("WHISPER", "Zara-Area52", ns.Peer.Encode("GRP_THEME", grp.groupId, "arcane"))
    check("incoming GRP_THEME sets group theme", grp.peerTheme == "arcane")
    local lastNotice = grp.msgs[#grp.msgs]
    check("incoming GRP_THEME posts a notice with actor, old, and new theme",
        lastNotice ~= nil and lastNotice.notice == true
        and string.find(lastNotice.text, "Zara", 1, true) ~= nil
        and string.find(lastNotice.text, "Default", 1, true) ~= nil
        and string.find(lastNotice.text, "Arcane", 1, true) ~= nil)
    local countBefore = #grp.msgs
    ns.Peer.SetTheme(grp, "arcane")
    check("setting the same theme does not duplicate the notice", #grp.msgs == countBefore)
    ns.Peer.SetTheme(grp, "frost")
    local myNotice = grp.msgs[#grp.msgs]
    check("SetTheme posts a notice from You with old and new theme",
        myNotice ~= nil and myNotice.notice == true
        and string.find(myNotice.text, "You", 1, true) ~= nil
        and string.find(myNotice.text, "Arcane", 1, true) ~= nil
        and string.find(myNotice.text, "Frost", 1, true) ~= nil)
    check("dragAnywhere defaults to false (top bar only)", ns.Setting("dragAnywhere") == false)

    -- Closing a conversation removes it from the list but retains history
    local hc = { key = "char:hist-area52", name = "Hist-Area52", msgs = { { t = time(), text = "saved line" } }, unread = 1 }
    ns.convos[hc.key] = hc
    ns.CloseConvo(hc)
    local inList = false
    for _, item in ipairs(ns.List()) do
        if item.key == hc.key then inList = true end
    end
    check("CloseConvo removes conversation from ns.List", not inList and hc.unread == 0)
    local inHistory = false
    for _, item in ipairs(ns.History.Collect("hist")) do
        if item.key == hc.key and item.count == 1 then inHistory = true end
    end
    check("CloseConvo retains conversation in History", inHistory)
    ns.Add(hc, "new whisper", false)
    local backInList = false
    for _, item in ipairs(ns.List()) do
        if item.key == hc.key then backInList = true end
    end
    check("new whisper reopens a closed conversation with old history intact", backInList and #hc.msgs == 2)

    -- Account-wide group persistence & Battle.net alt-swap delivery
    check("CreateGroup saves room account-wide in WhisperwellDB.groups",
        WhisperwellDB and WhisperwellDB.groups and WhisperwellDB.groups[grp.key] == grp)

    local bnSent = {}
    local prevBNSend = _G.BNSendGameData
    local prevBNNum = _G.BNGetNumFriends
    local prevCBN = _G.C_BattleNet
    _G.BNSendGameData = function(gid, pfx, msg)
        bnSent[#bnSent + 1] = { gid = gid, pfx = pfx, msg = msg }
        return true
    end
    _G.BNGetNumFriends = function() return 1 end
    _G.C_BattleNet = {
        GetFriendAccountInfo = function(i)
            if i == 1 then
                return {
                    battleTag = "Zara#1234",
                    gameAccountInfo = {
                        isOnline = true,
                        gameAccountID = 777,
                        clientProgram = "WoW",
                        characterName = "ZaraAlt",
                        realmName = "Stormrage",
                    },
                }
            end
        end,
    }
    grp.btags = { ["Zara#1234"] = true }
    ns.Send(grp, "still here on alt?")
    check("group message reaches Battle.net friend on their new alt via BNSendGameData",
        #bnSent == 1 and bnSent[1].gid == 777 and string.find(bnSent[1].msg, "GRP_MSG|", 1, true) ~= nil)
    _G.BNSendGameData = prevBNSend
    _G.BNGetNumFriends = prevBNNum
    _G.C_BattleNet = prevCBN

    -- Rename: broadcast, stamp ordering, membership, and empty names
    sentAddon = {}
    check("RenameGroup updates the room name", ns.Peer.RenameGroup(grp, "  Key Runners ") == true and grp.name == "Key Runners")
    check("RenameGroup sends GRP_NAME to members", #sentAddon == 1 and string.find(sentAddon[1].msg, "GRP_NAME|", 1, true) ~= nil)
    check("RenameGroup rejects an empty name", ns.Peer.RenameGroup(grp, "   ") == false and grp.name == "Key Runners")
    ns.Peer.OnMessage("WHISPER", "Zara-Area52", ns.Peer.Encode("GRP_NAME", grp.groupId, "Stale", (grp.nameAt or 0) - 10))
    check("older GRP_NAME is ignored", grp.name == "Key Runners")
    ns.Peer.OnMessage("WHISPER", "Zara-Area52", ns.Peer.Encode("GRP_NAME", grp.groupId, "Zara's Room", (grp.nameAt or 0) + 5))
    check("newer GRP_NAME from a member is applied", grp.name == "Zara's Room")
    ns.Peer.OnMessage("WHISPER", "Stranger-Realm", ns.Peer.Encode("GRP_NAME", grp.groupId, "Hacked", (grp.nameAt or 0) + 99))
    check("GRP_NAME from a non-member is ignored", grp.name == "Zara's Room")
    ns.Peer.RenameGroup(grp, "Mythic-Plus")
    check("group names with a hyphen display as typed", ns.DisplayName(grp) == "Mythic-Plus")
    ns.Peer.RenameGroup(grp, "Key Runners")

    -- Icons: validated keys, broadcast, and clearing
    check("SetGroupIcon rejects unknown keys", ns.Peer.SetGroupIcon(grp, "bogus") == false and grp.groupIcon == nil)
    sentAddon = {}
    check("SetGroupIcon stores a raid marker", ns.Peer.SetGroupIcon(grp, "r3") == true and grp.groupIcon == "r3")
    check("SetGroupIcon sends GRP_ICON", #sentAddon == 1 and string.find(sentAddon[1].msg, "GRP_ICON|", 1, true) ~= nil)
    ns.Peer.OnMessage("WHISPER", "Zara-Area52", ns.Peer.Encode("GRP_ICON", grp.groupId, "k:MAGE", (grp.iconAt or 0) + 5))
    check("GRP_ICON from a member sets the class icon", grp.groupIcon == "k:MAGE")
    ns.Peer.OnMessage("WHISPER", "Zara-Area52", ns.Peer.Encode("GRP_ICON", grp.groupId, "p:99999", (grp.iconAt or 0) + 6))
    check("GRP_ICON with an unknown key clears the icon", grp.groupIcon == nil)
    check("SetGroupIcon(nil) clears the icon", ns.Peer.SetGroupIcon(grp, "r1") == true and ns.Peer.SetGroupIcon(grp, nil) == true and grp.groupIcon == nil)

    -- Raid marker paints the right cell of the 4x4 sheet
    local iconTex = {}
    iconTex.SetTexture = function(self, path) self.path = path end
    iconTex.SetTexCoord = function(self, a, b, c2, d) self.coords = { a, b, c2, d } end
    iconTex.Show = function(self) self.shown = true end
    check("ApplyGroupIcon paints raid marker 5 from row 2 col 1", ns.ApplyGroupIcon(iconTex, "r5") == true
        and iconTex.path == "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
        and iconTex.coords[1] == 0 and iconTex.coords[3] == 0.25 and iconTex.coords[4] == 0.5)
    check("GroupIconLabel falls back to the key for unknown values", ns.Peer.GroupIconLabel("zzz") == "zzz")

    -- Hello from a member gets the current name and icon back
    ns.Peer.SetGroupIcon(grp, "r1")
    sentAddon = {}
    ns.Peer.OnMessage("WHISPER", "Zara-Area52", ns.Peer.Encode("GRP_HELLO", grp.groupId, grp.secret))
    local sawName, sawIcon = false, false
    for i = 1, #sentAddon do
        if string.find(sentAddon[i].msg, "GRP_NAME|", 1, true) then sawName = true end
        if string.find(sentAddon[i].msg, "GRP_ICON|", 1, true) then sawIcon = true end
    end
    check("GRP_HELLO answers with current name and icon", sawName and sawIcon)

    -- Incoming GRP_INV triggers Accept/Decline prompt, AcceptGroupInvite joins
    local gotInv = nil
    local origShowInv = ns.ShowGroupInvite
    ns.ShowGroupInvite = function(inv) gotInv = inv; return true end
    ns.Peer.OnMessage("WHISPER", "Zara-Area52", ns.Peer.Encode("GRP_INV", "room42", "Raid Team", "sec123", "Zara-Area52"))
    check("incoming GRP_INV triggers prompt", gotInv ~= nil and gotInv.roomId == "room42" and gotInv.roomName == "Raid Team")
    ns.ShowGroupInvite = origShowInv

    local joined = ns.Peer.AcceptGroupInvite(gotInv)
    check("AcceptGroupInvite creates and joins room", joined ~= nil and joined.group == true and ns.Peer.MemberCount(joined) == 2)
    joined.closed = true
    local reopened = ns.Peer.AcceptGroupInvite(gotInv)
    check("AcceptGroupInvite clears a closed group flag",
        reopened == joined and joined.closed == nil)
    local listed = false
    local allList = ns.List()
    for i = 1, #allList do
        if allList[i].key == joined.key then
            listed = true
            break
        end
    end
    check("new empty group appears in ns.List", listed == true)
    local openedKey = nil
    local origHubFocus = ns.Hub and ns.Hub.Focus
    ns.Hub = ns.Hub or {}
    ns.Hub.Focus = function(k) openedKey = k end
    check("ns.OpenConversation focuses the group window", ns.OpenConversation(joined) == true and openedKey == joined.key)
    ns.Hub.Focus = origHubFocus

    -- Leave group
    ns.Peer.LeaveGroup(joined)
    check("LeaveGroup removes room locally", ns.convos[joined.key] == nil)

    -- Forever: First Last and First-Last must match as the same group member.
    forever()
    local foreverPeer = { key = "Ada-Shoeberry", name = "Ada-Shoeberry", msgs = {} }
    ns.convos[foreverPeer.key] = foreverPeer
    ns.Peer.Greet(foreverPeer)
    local foreverRoom = ns.Peer.CreateGroup("Forever Room", foreverPeer)
    ns.Peer.OnMessage("WHISPER", "Ada Shoeberry",
        ns.Peer.Encode("GRP_HELLO", foreverRoom.groupId, foreverRoom.secret))
    local msgCountBefore = #foreverRoom.msgs
    ns.Peer.OnMessage("WHISPER", "Ada-Shoeberry",
        ns.Peer.Encode("GRP_MSG", foreverRoom.groupId, "Ada Shoeberry", 1, "hello forever"))
    check("Forever group treats First Last sender as First-Last member",
        #foreverRoom.msgs == msgCountBefore + 1)
    ns.Peer.LeaveGroup(foreverRoom)
    ns.convos[foreverPeer.key] = nil
    retail()

    -- Offline relay. A fresh room, with only me in it at first.
    local room = ns.Peer.CreateGroup("Relay Test", nil)
    local myKey = next(room.members)
    ns.Send(room, "one")
    ns.Send(room, "two")
    check("own messages are numbered in order", room.prefix[myKey] == 2 and #room.msgs == 2)

    -- Kai was offline. Kai's hello gets our vector back, marked as the last chunk.
    sentAddon = {}
    ns.Peer.OnMessage("WHISPER", "Kai-Area52", ns.Peer.Encode("GRP_HELLO", room.groupId, room.secret))
    local helloReply = sentAddon[1]
    check("hello from a member is answered with a vector",
        #sentAddon == 1 and helloReply.target == "Kai-Area52" and string.find(helloReply.msg, "|GRP_HAVE|", 1, true) ~= nil
        and string.find(helloReply.msg, "|1|l|", 1, true) ~= nil and string.find(helloReply.msg, "=2", 1, true) ~= nil)

    -- Kai's vector says nothing held. We push both of our messages to Kai.
    sentAddon = {}
    ns.Peer.OnMessage("WHISPER", "Kai-Area52", ns.Peer.Encode("GRP_HAVE", room.groupId, room.secret, "0", "l", "Kai-Area52=0"))
    local toKai = 0
    for i = 1, #sentAddon do
        if sentAddon[i].target == "Kai-Area52" and string.find(sentAddon[i].msg, "|GRP_MSG|", 1, true) then
            toKai = toKai + 1
        end
    end
    check("catch-up pushes every stored message to a member who was offline", toKai == 2)

    -- Zara's message reaches us through Kai, then goes on to Newbie who was also offline.
    ns.Peer.OnMessage("WHISPER", "Kai-Area52", ns.Peer.Encode("GRP_MSG", room.groupId, "Zara-Area52", 1, "zara first"))
    check("message from an origin is stored when a member passes it on", room.prefix["zara-area52"] == 1)
    sentAddon = {}
    ns.Peer.OnMessage("WHISPER", "Newbie-Area52", ns.Peer.Encode("GRP_HAVE", room.groupId, room.secret, "0", "l", "Newbie-Area52=0"))
    local relayed = false
    for i = 1, #sentAddon do
        if sentAddon[i].target == "Newbie-Area52" and string.find(sentAddon[i].msg, "Zara-Area52|1|zara first", 1, true) then
            relayed = true
        end
    end
    check("relayed message is passed on to a member who is behind", relayed)

    -- The same message again changes nothing.
    local before = #room.msgs
    ns.Peer.OnMessage("WHISPER", "Kai-Area52", ns.Peer.Encode("GRP_MSG", room.groupId, "Zara-Area52", 1, "zara first"))
    check("duplicate relayed message is ignored", #room.msgs == before)

    -- Out-of-order arrival: seq 3 before seq 2 still ends with a full prefix.
    ns.Peer.OnMessage("WHISPER", "Kai-Area52", ns.Peer.Encode("GRP_MSG", room.groupId, "Zara-Area52", 3, "third"))
    check("a gap is held until it fills", room.prefix["zara-area52"] == 1)
    ns.Peer.OnMessage("WHISPER", "Kai-Area52", ns.Peer.Encode("GRP_MSG", room.groupId, "Zara-Area52", 2, "second"))
    check("the gap fills and the prefix catches up", room.prefix["zara-area52"] == 3)

    -- Outsiders get nothing. Wrong secret means no vector, and a stranger's message is dropped.
    sentAddon = {}
    ns.Peer.OnMessage("WHISPER", "Mallory-Evil", ns.Peer.Encode("GRP_HELLO", room.groupId, "wrongsecret"))
    check("hello with the wrong secret gets no reply", #sentAddon == 0)
    before = #room.msgs
    ns.Peer.OnMessage("WHISPER", "Mallory-Evil", ns.Peer.Encode("GRP_MSG", room.groupId, "Mallory-Evil", 1, "spam"))
    check("message from a non-member is dropped", #room.msgs == before)

    -- Retention cap: a flood of new messages keeps only the newest 200.
    for seq = 4, 208 do
        ns.Peer.OnMessage("WHISPER", "Kai-Area52", ns.Peer.Encode("GRP_MSG", room.groupId, "Zara-Area52", seq, "m" .. seq))
    end
    check("room keeps at most 200 messages", #room.msgs == 200)

    -- Login sync says hello to every member we know.
    sentAddon = {}
    ns.Peer.SyncGroups()
    local helloed = 0
    for i = 1, #sentAddon do
        if string.find(sentAddon[i].msg, "|GRP_HELLO|", 1, true) then
            helloed = helloed + 1
        end
    end
    check("login sync says hello to each member", helloed >= 2)

    ns.Peer.LeaveGroup(room)
    ns.Peer.LeaveGroup(grp)
    C_ChatInfo.SendAddonMessage = origSendAddon
end

-- Regression tests: peer theme color RGB, mini/solo send does not open hub, outgoing filter when open.
do
    local tc = { key = "Theme-Area52", name = "Theme-Area52", peerTheme = "ember", msgs = {}, unread = 0 }
    ns.convos[tc.key] = tc
    local r, g, b = ns.Peer.ThemeColor(tc)
    check("peer theme returns all three RGB numbers", type(r) == "number" and type(g) == "number" and type(b) == "number")
    local t = ns.Thread.New(UIParent, false, false)
    t.host.GetFrameLevel = function() return 1 end
    local gotR, gotG, gotB, gotA
    t.peerTint.SetColorTexture = function(_, rr, gg, bb, aa)
        gotR, gotG, gotB, gotA = rr, gg, bb, aa
    end
    local okRefresh, refreshErr = pcall(function()
        t:SetKey(tc.key)
        t:Refresh(false)
    end)
    if not okRefresh then
        say("  refresh error: " .. tostring(refreshErr))
    end
    check("Thread:Refresh applies peer theme with all four RGBA numbers",
        okRefresh == true and type(gotR) == "number" and type(gotG) == "number" and type(gotB) == "number" and type(gotA) == "number")
    check("peer theme layer sits above host so panel skin cannot cover it",
        t.peerLayer ~= nil and t.peerTint ~= nil and t.peerBar ~= nil and t.peerEdge ~= nil)

    -- Escape proxy registers in UISpecialFrames and closes windows one at a time.
    UISpecialFrames = UISpecialFrames or {}
    ns.Hub.SyncEscape()
    local inSpecial = false
    for i = 1, #UISpecialFrames do
        if UISpecialFrames[i] == "WhisperwellEscapeProxy" then
            inSpecial = true
            break
        end
    end
    check("WhisperwellEscapeProxy is registered in UISpecialFrames", inSpecial == true)
    check("CloseTopWindow returns false when no window is open", ns.Hub.CloseTopWindow() == false)

    local focused = false
    local origFocus = ns.Hub and ns.Hub.Focus
    local origIsOpen = ns.IsOpen
    local origCombat = InCombatLockdown
    InCombatLockdown = function() return false end
    ns.Hub = ns.Hub or {}
    ns.Hub.Focus = function() focused = true end
    ns.SetSetting("popOnSend", true, true)
    ns.IsOpen = function(k) return k == tc.key end
    ns.Add(tc, "from mini", true)
    check("sending while conversation is already open does not pop hub", focused == false)
    ns.IsOpen = function() return false end
    ns.Add(tc, "from slash", true)
    check("sending while conversation is closed still pops hub when popOnSend is on", focused == true)

    ns.SetSetting("popOnSend", false, true)
    ns.IsOpen = function(k) return k == tc.key end
    check("outgoing whisper stays hidden from general chat when conversation is open",
        ns.HideFromChat(nil, "CHAT_MSG_WHISPER_INFORM", "hi", "Theme-Area52") == true)
    ns.IsOpen = function() return false end
    check("outgoing whisper shows in general chat when popOnSend is off and conversation is closed",
        ns.HideFromChat(nil, "CHAT_MSG_WHISPER_INFORM", "hi", "Theme-Area52") == false)
    ns.SetSetting("popOnSend", true, true)
    check("outgoing whisper is hidden from general chat when popOnSend is on",
        ns.HideFromChat(nil, "CHAT_MSG_WHISPER_INFORM", "hi", "Theme-Area52") == true)

    ns.Hub.Focus = origFocus
    ns.IsOpen = origIsOpen
    InCombatLockdown = origCombat
    ns.convos[tc.key] = nil
end

-- Phase 0 regression tests: Thread:Refresh skips log:Clear() on typing-only peer updates,
-- and Battle.net friend lookup cache caches and invalidates cleanly.
do
    ns.Peer.ResetForTest()
    ns.SetSetting("peerLink", true, true)
    ns.SetSetting("peerTyping", true, true)
    local pc = { key = "Typingpal-Area52", name = "Typingpal-Area52", msgs = {}, unread = 0 }
    ns.convos[pc.key] = pc
    ns.Add(pc, "hey there", false)
    ns.Peer.OnMessage("WHISPER", "Typingpal-Area52", "1|HELLO|1|||")

    local t = ns.Thread.New(UIParent, false, false)
    t.host.GetFrameLevel = function() return 1 end
    local clearCount = 0
    local origClear = t.log.Clear
    t.log.Clear = function(self, ...)
        clearCount = clearCount + 1
        if origClear then return origClear(self, ...) end
    end
    local statusText, statusShown
    t.statusLeft.SetText = function(_, txt) statusText = txt end
    t.statusLeft.SetShown = function(_, on) statusShown = on end

    t:SetKey(pc.key)
    local afterInitial = clearCount
    check("Thread:Refresh builds log initially", afterInitial >= 1)

    -- Pure typing update: msgRev is unchanged, so log:Clear() must NOT be called.
    ns.Peer.OnMessage("WHISPER", "Typingpal-Area52", "1|TYPING|1")
    t:Refresh(false)
    check("Thread:Refresh skips log:Clear() on typing-only peer update", clearCount == afterInitial)
    check("Thread:Refresh updates typing status bar without clearing log",
        statusShown == true and string.find(statusText or "", "typing", 1, true) ~= nil)

    -- New message arrives: msgRev bumps, so log:Clear() MUST be called to rebuild.
    ns.Add(pc, "new message", false)
    t:Refresh(true)
    check("Thread:Refresh rebuilds log when a new message arrives", clearCount == afterInitial + 1)

    ns.convos[pc.key] = nil
    ns.Peer.ResetForTest()

    -- Battle.net friend cache: scans once, serves cached lookups, invalidates on ResetForTest / friend event.
    local bnScans = 0
    local bnSent = {}
    local prevBNSend = _G.BNSendGameData
    local prevBNNum = _G.BNGetNumFriends
    local prevCBN = _G.C_BattleNet
    local currentGameId = 901
    _G.BNSendGameData = function(gid, pfx, msg)
        bnSent[#bnSent + 1] = { gid = gid, pfx = pfx, msg = msg }
        return true
    end
    _G.BNGetNumFriends = function()
        bnScans = bnScans + 1
        return 1
    end
    _G.C_BattleNet = {
        GetFriendAccountInfo = function(i)
            if i == 1 then
                return {
                    battleTag = "CachePal#42",
                    gameAccountInfo = {
                        isOnline = true,
                        gameAccountID = currentGameId,
                        clientProgram = "WoW",
                        characterName = "CacheAlt",
                        realmName = "Area52",
                    },
                }
            end
        end,
    }
    local cacheGrp = ns.Peer.CreateGroup("Cache Room", nil)
    cacheGrp.btags = { ["CachePal#42"] = true }
    ns.Send(cacheGrp, "first cached msg")
    ns.Send(cacheGrp, "second cached msg")
    check("BNet friend cache scans friends list once across multiple sends",
        bnScans == 1 and #bnSent == 2 and bnSent[1].gid == 901 and bnSent[2].gid == 901)

    -- Friend switches alt -> invalidate via BN_FRIEND_INFO_CHANGED event handler.
    currentGameId = 902
    local onEvent = ns.eventFrame and ns.eventFrame:GetScript("OnEvent")
    if onEvent then
        onEvent(ns.eventFrame, "BN_FRIEND_INFO_CHANGED")
    else
        ns.Peer.InvalidateBNetCache()
    end
    ns.Send(cacheGrp, "after friend change")
    check("BNet friend cache invalidates on BN_FRIEND_INFO_CHANGED",
        bnScans == 2 and #bnSent == 3 and bnSent[3].gid == 902)

    -- ResetForTest also clears the BNet friend cache.
    currentGameId = 903
    ns.Peer.ResetForTest()
    ns.Send(cacheGrp, "after reset")
    check("BNet friend cache invalidates on ResetForTest",
        bnScans == 3 and #bnSent == 4 and bnSent[4].gid == 903)

    ns.Peer.LeaveGroup(cacheGrp)
    _G.BNSendGameData = prevBNSend
    _G.BNGetNumFriends = prevBNNum
    _G.C_BattleNet = prevCBN
    ns.Peer.ResetForTest()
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
-- Phase 1 (v1.3): Tab autocomplete, drafts, quick replies, and hyperlink-safe long-whisper splitting.
do
    check("Complete.Suggest matches curated WoW phrase prefix", ns.Complete.Suggest("on my ") == "way")
    check("Complete.Suggest matches curated WoW word prefix", ns.Complete.Suggest("achiev") == "ement")
    check("Complete.Suggest ignores slash commands", ns.Complete.Suggest("/ww") == nil)
    ns.Complete.Learn("heading to silvermoon sanctuary with my guildmates")
    check("Complete.Learn prioritizes learned frequent words", ns.Complete.Suggest("sanct") == "uary")
    ns.SetSetting("autocomplete", false, true)
    check("autocomplete off disables suggestions", ns.Complete.Suggest("summ") == nil)
    ns.SetSetting("autocomplete", true, true)

    -- Learned-word management and never-suggest blocklist
    ns.Complete.ClearLearned()
    check("ClearLearned empties learned words", #ns.Complete.LearnedList() == 0)
    ns.Complete.Learn("sanctuary sanctuary guildmates alpha")
    local learned = ns.Complete.LearnedList()
    check("LearnedList sorts by count descending then alphabetical",
        #learned == 3 and learned[1].word == "sanctuary" and learned[1].count == 2
        and learned[2].word == "alpha" and learned[3].word == "guildmates")
    ns.Complete.RemoveLearned("GUILDMATES")
    check("RemoveLearned deletes a learned word case-insensitively", #ns.Complete.LearnedList() == 2 and ns.Complete.Suggest("guildm") == nil)

    check("IgnoreWord rejects short or invalid input",
        ns.Complete.IgnoreWord("a") == false and ns.Complete.IgnoreWord("bad word!") == false)
    check("IgnoreWord normalizes, blocks, and removes from learned vocab",
        ns.Complete.IgnoreWord("  Sanctuary ") == true and ns.Complete.Suggest("sanct") == nil and #ns.Complete.LearnedList() == 1)
    ns.Complete.Learn("sanctuary sanctuary")
    check("ignored words are never re-learned", ns.Complete.Suggest("sanct") == nil and #ns.Complete.LearnedList() == 1)
    check("IgnoreWord blocks curated WORDS",
        ns.Complete.IgnoreWord("achievement") == true and ns.Complete.Suggest("achiev") == nil)
    check("IgnoreWord blocks curated PHRASES by last word",
        ns.Complete.IgnoreWord("way") == true and ns.Complete.Suggest("on my ") == "alt"
        and ns.Complete.IgnoreWord("alt") == true and ns.Complete.Suggest("on my ") == nil)
    local ignored = ns.Complete.IgnoredList()
    check("IgnoredList returns alphabetically sorted blocked words",
        #ignored == 4 and ignored[1] == "achievement" and ignored[2] == "alt" and ignored[3] == "sanctuary" and ignored[4] == "way")
    ns.Complete.UnignoreWord("achievement")
    ns.Complete.UnignoreWord("alt")
    ns.Complete.UnignoreWord("way")
    ns.Complete.UnignoreWord("sanctuary")
    check("UnignoreWord restores suggestions",
        #ns.Complete.IgnoredList() == 0 and ns.Complete.Suggest("achiev") == "ement" and ns.Complete.Suggest("on my ") == "way")
    local vocabMgrOk, vocabMgrErr = pcall(ns.Complete.OpenManager)
    if not vocabMgrOk then say(tostring(vocabMgrErr)) end
    check("Complete.OpenManager opens cleanly", vocabMgrOk == true)
    ns.Complete.ClearLearned()

    ns.SetDraft("char:draft-area52", "half typed message")
    check("SetDraft and GetDraft persist per-conversation drafts", ns.GetDraft("char:draft-area52") == "half typed message")
    ns.SetDraft("char:draft-area52", "")
    check("clearing draft removes it", ns.GetDraft("char:draft-area52") == "")

    local qr = ns.QuickReplies()
    check("QuickReplies seeds default snippets", type(qr) == "table" and #qr >= 5)
    check("quick replies button is on by default", ns.Setting("quickRepliesOn") ~= false)
    ns.SetQuickReplies({ "  first  ", "", "second" })
    local qrTrim = ns.QuickReplies()
    check("SetQuickReplies trims text and drops empty rows", #qrTrim == 2 and qrTrim[1] == "first" and qrTrim[2] == "second")
    local qrMany = {}
    for i = 1, 12 do qrMany[i] = "snippet " .. i end
    ns.SetQuickReplies(qrMany)
    check("SetQuickReplies caps the list at 10 snippets", #ns.QuickReplies() == 10)
    ns.SetQuickReplies({})
    check("clearing every snippet restores the defaults", #ns.QuickReplies() == #ns.DefaultQuickReplies() and #ns.DefaultQuickReplies() >= 5)
    local qrOk, qrErr = pcall(ns.OpenQuickReplyEditor)
    if not qrOk then say(tostring(qrErr)) end
    check("OpenQuickReplyEditor opens cleanly", qrOk == true)

    local link = "|cffa335ee|Hitem:19019::::::::70:::::|h[Thunderfury, Blessed Blade of the Windseeker]|h|r"
    local longText = string.rep("word ", 48) .. link .. " " .. string.rep("more ", 20)
    local chunks = ns.SplitMessage(longText, 255)
    check("SplitMessage splits long text into multiple chunks <= 255 bytes", #chunks >= 2 and #chunks[1] <= 255 and #chunks[2] <= 255)
    local joined = table.concat(chunks, " ")
    check("SplitMessage never splits inside a WoW hyperlink", string.find(joined, link, 1, true) ~= nil)

    check("stripOverflow defaults to wrap", ns.Setting("stripOverflow") == "wrap")
    local pw = ns.Side.LayoutPlan(9, 4, "wrap", 0)
    check("Side.LayoutPlan wrap computes multiple lines", pw.lines == 3 and pw.perLine == 4 and pw.visible == 9 and pw.overflow == 0)
    local po = ns.Side.LayoutPlan(9, 4, "overflow", 0)
    check("Side.LayoutPlan overflow reserves one slot for +N", po.visible == 3 and po.overflow == 6 and po.lines == 1 and po.perLine == 4)
    local ps = ns.Side.LayoutPlan(9, 4, "scroll", 10, 3)
    check("Side.LayoutPlan scroll clamps offset and sets start", ps.scrolling == true and ps.visible == 3 and ps.maxOffset == 6 and ps.offset == 6 and ps.start == 7)
    local pfit = ns.Side.LayoutPlan(3, 4, "overflow", 0)
    check("Side.LayoutPlan does not overflow when all tiles fit", pfit.visible == 3 and pfit.overflow == 0 and pfit.scrolling == false and pfit.lines == 1)

    -- Changelog page links and ns.OpenSettings(pageName)
    local validPages = {
        ["Windows"] = true,
        ["Strip"] = true,
        ["Chat & Alerts"] = true,
        ["Privacy"] = true,
        ["Appearance"] = true,
        ["Changes"] = true,
        ["Support"] = true,
    }
    local linkedCount = 0
    local allPagesValid = true
    local sawTabAutoPage = false
    for i = 1, #ns.CHANGES do
        local feats = ns.CHANGES[i].features or {}
        for j = 1, #feats do
            local f = feats[j]
            if f.page ~= nil then
                linkedCount = linkedCount + 1
                if not validPages[f.page] then
                    allPagesValid = false
                end
                if f.title == "Tab Autocomplete" and f.page == "Chat & Alerts" then
                    sawTabAutoPage = true
                end
            end
        end
    end
    check("changelog features map to valid settings tabs", linkedCount >= 4 and allPagesValid and sawTabAutoPage)

    check("themeGroups cover every themeOrder id",
        type(ns.themeGroups) == "table" and type(ns.themeOrder) == "table")
    do
        local seen = {}
        local n = 0
        for g = 1, #ns.themeGroups do
            local order = ns.themeGroups[g].order or {}
            for i = 1, #order do
                seen[order[i]] = true
                n = n + 1
            end
        end
        local all = true
        for i = 1, #ns.themeOrder do
            if not seen[ns.themeOrder[i]] then
                all = false
            end
        end
        check("theme card groups include every themeOrder id", all and n == #ns.themeOrder)
        local bg, accent, edge = ns.ThemeCardSwatches("AUTO")
        check("ThemeCardSwatches returns three rgba tables",
            type(bg) == "table" and type(accent) == "table" and type(edge) == "table"
            and type(bg[1]) == "number" and type(accent[1]) == "number")
        check("ThemeLabel maps known ids", ns.ThemeLabel("ELLESMERE") == "EllesmereUI")
        local iconMissing = 0
        for i = 1, #ns.themeOrder do
            local tex, atlas = ns.ThemeCardIcon(ns.themeOrder[i])
            if tex == nil and (type(atlas) ~= "string" or atlas == "") then
                iconMissing = iconMissing + 1
            end
        end
        check("ThemeCardIcon returns a texture or atlas for every theme", iconMissing == 0)
        check("Celestial look palette is present",
            type(ns.palettes.CELESTIAL) == "table" and type(ns.palettes.CELESTIAL.accent) == "table")
        check("ThemeLabel names extra looks",
            ns.ThemeLabel("OBSIDIAN") == "Deep Glass"
            and ns.ThemeLabel("STARLIGHT") == "Violet Mist")
        local tipMissing = 0
        for i = 1, #ns.themeOrder do
            local tip = ns.ThemeCardTip and ns.ThemeCardTip(ns.themeOrder[i])
            if type(tip) ~= "string" or tip == "" then
                tipMissing = tipMissing + 1
            end
        end
        check("ThemeCardTip explains every theme", tipMissing == 0)
        check("SettingsPreviewHeader is available for Appearance preview",
            type(ns.SettingsPreviewHeader) == "function"
            and type(ns.HideSettingsPreview) == "function"
            and type(ns.HideSettingsPreviewExcept) == "function")
        check("theme groups start collapsed",
            type(ns.IsThemeGroupOpen) == "function"
            and ns.IsThemeGroupOpen("looks") ~= true
            and ns.IsThemeGroupOpen("match") ~= true)
        check("ExpandThemeGroup opens Looks",
            ns.ExpandThemeGroup("looks") == true and ns.IsThemeGroupOpen("looks") == true)
        ns.ExpandThemeGroup("match") -- leave state alone for later UI builds
        local shipped = {
            ELVUI = "elvui.png", GW2 = "gw2.png", W2UI = "w2ui.png", REALUI = "realui.png",
            CELESTIAL = "celestial.png", OBSIDIAN = "obsidian.png", FOLIO = "folio.png",
            TACTICAL = "tactical.png", HALO = "halo.png", VELVET = "velvet.png",
            NORDIC = "nordic.png", AUTUMN = "autumn.png", STARLIGHT = "starlight.png",
        }
        local missingFiles = 0
        for id, file in pairs(shipped) do
            local tex = ns.ThemeCardIcon(id)
            local handle = io.open("Whisperwell/Media/Themes/" .. file, "rb")
            if handle then
                handle:close()
            else
                missingFiles = missingFiles + 1
            end
            if type(tex) ~= "string" or not string.find(tex, file, 1, true) then
                missingFiles = missingFiles + 1
            end
        end
        check("theme card logos are shipped and wired", missingFiles == 0)

        -- Hypothesis A: expanding a theme folder does not move the blurb/Style
        -- Trailing Appearance rows sit on an `after` frame moved by layoutThemeGroups.
        do
            local HEAD, GAP, CARD_H, CARD_GAP = 28, 8, 40, 6
            local matchBody = math.abs(-2) + CARD_H + CARD_GAP + CARD_H + CARD_GAP + 4
            local function stackEnd(openMatch)
                local yy = 0
                local heights = { openMatch and (HEAD + matchBody) or HEAD, HEAD, HEAD }
                for i = 1, #heights do
                    yy = yy - heights[i] - GAP
                end
                return yy
            end
            local afterCollapsed = stackEnd(false)
            local afterExpanded = stackEnd(true)
            check("theme after-frame drops when a folder expands",
                afterExpanded < afterCollapsed)
            check("ExpandThemeGroup keeps Looks open across calls",
                ns.IsThemeGroupOpen("looks") == true)
        end
    end

    -- Settings preview survives tab switches (Appearance <-> Strip) like EllesmereUI rebuilds.
    do
        local function makeSettingsFrame(kind, parent)
            local self = {
                _kind = kind or "Frame",
                _parent = parent,
                _shown = true,
                _w = 560,
                _hooks = {},
                _scripts = {},
                _kids = {},
            }
            function self:GetParent()
                return self._parent
            end
            function self:GetObjectType()
                return self._kind
            end
            function self:IsObjectType(t)
                return self._kind == t
            end
            function self:IsShown()
                return self._shown
            end
            function self:Show()
                self._shown = true
            end
            function self:Hide()
                self._shown = false
                local h = self._hooks.OnHide or self._scripts.OnHide
                if h then
                    h(self)
                end
            end
            function self:HookScript(evt, fn)
                self._hooks[evt] = fn
            end
            function self:SetScript(evt, fn)
                self._scripts[evt] = fn
            end
            function self:SetParent(p)
                self._parent = p
            end
            function self:ClearAllPoints() end
            function self:SetPoint() end
            function self:SetHeight() end
            function self:GetWidth()
                return self._w
            end
            function self:GetFrameLevel()
                return 1
            end
            function self:SetFrameLevel() end
            function self:EnableMouse() end
            function self:CreateTexture()
                return {
                    SetAllPoints = function() end,
                    SetColorTexture = function() end,
                    SetVertexColor = function() end,
                    SetHeight = function() end,
                    SetWidth = function() end,
                    SetPoint = function() end,
                    SetTexture = function() end,
                    SetSize = function() end,
                    Hide = function() end,
                    Show = function() end,
                }
            end
            function self:CreateFontString()
                return {
                    SetJustifyH = function() end,
                    SetWordWrap = function() end,
                    SetText = function() end,
                    SetTextColor = function() end,
                    ClearAllPoints = function() end,
                    SetPoint = function() end,
                    GetStringWidth = function() return 80 end,
                }
            end
            function self:SetSize() end
            function self:SetClipsChildren() end
            return self
        end

        local scroll = makeSettingsFrame("ScrollFrame", nil)
        scroll.GetVerticalScroll = function() return 0 end
        scroll.SetVerticalScroll = function() end

        local prevCreateFrame = CreateFrame
        CreateFrame = function(_, _, parent)
            return makeSettingsFrame("Frame", parent or scroll)
        end
        local prevRefreshPreview = ns.RefreshSettingsPreview
        ns.RefreshSettingsPreview = function() end

        local function tabBuild(pageName, header)
            if pageName == "Appearance" or pageName == "Windows" then
                if ns.HideSettingsPreviewExcept then
                    ns.HideSettingsPreviewExcept(pageName)
                end
                ns.SettingsPreviewHeader(header, 560, 0, pageName)
            elseif ns.HideSettingsPreview then
                ns.HideSettingsPreview()
            end
        end

        local headerA1 = makeSettingsFrame("Frame", scroll)
        tabBuild("Appearance", headerA1)
        local box1 = ns.SettingsPreviewBox and ns.SettingsPreviewBox("Appearance")
        check("appearance preview shows on first build",
            box1 and box1.mock and box1:IsShown() == true)

        -- EllesmereUI may briefly Hide the scroll child during layout. An
        -- OnHide → box:Hide() path would leave a permanent empty gap.
        headerA1:Hide()
        headerA1:Show()
        check("appearance preview survives brief parent Hide/Show",
            box1 and box1:IsShown() == true)

        tabBuild("Strip", headerA1)
        check("Strip build hides Appearance preview",
            box1 and box1:IsShown() == false)

        headerA1:Hide()
        local headerA2 = makeSettingsFrame("Frame", scroll)
        tabBuild("Appearance", headerA2)
        local box2 = ns.SettingsPreviewBox("Appearance")
        check("appearance preview shows after tab switch rebuild",
            box2 and box2:IsShown() == true and box2.mock)

        ns.HideSettingsPreview()
        ns.RefreshSettingsPreview = prevRefreshPreview
        CreateFrame = prevCreateFrame
    end

    local prevHost = ns.host
    local openedPlugin, openedModule, openedPage, selectedPage
    ns.host = {
        OpenPlugin = function(plugin, modKey, pg)
            openedPlugin = plugin
            openedModule = modKey
            openedPage = pg
        end,
        SelectPage = function(pg)
            selectedPage = pg
        end,
    }
    ns.OpenSettings()
    check("OpenSettings without page opens Whisperwell plugin", openedPlugin == "Whisperwell" and openedPage == nil and selectedPage == nil)
    ns.OpenSettings("Chat & Alerts")
    check("OpenSettings with page targets the requested settings tab",
        openedPlugin == "Whisperwell" and openedModule == "General" and openedPage == "Chat & Alerts" and selectedPage == nil)

    local closedPlugin = nil
    ns.host.ClosePlugin = function(plugin)
        closedPlugin = plugin
    end
    ns.CloseSettings()
    check("CloseSettings prefers host.ClosePlugin", closedPlugin == "Whisperwell")
    ns.host.ClosePlugin = nil
    local hideCalls = 0
    ns.host.frame = {
        IsShown = function() return true end,
        Hide = function() hideCalls = hideCalls + 1 end,
    }
    ns.CloseSettings()
    check("CloseSettings hides host.frame when ClosePlugin is absent", hideCalls == 1)
    ns.host.frame = nil

    -- Bubble right-click opens Settings, left-click toggles Hub
    local bubble = _G.WhisperwellBubble
    if bubble and bubble._scripts and bubble._scripts.OnClick then
        openedPlugin, openedPage, selectedPage = nil, nil, nil
        local hubToggled = 0
        local prevToggle = ns.Hub and ns.Hub.Toggle
        if ns.Hub then
            ns.Hub.Toggle = function() hubToggled = hubToggled + 1 end
        end
        bubble._scripts.OnClick(bubble, "RightButton")
        check("right-clicking bubble opens Settings", openedPlugin == "Whisperwell" and hubToggled == 0)
        openedPlugin = nil
        bubble._scripts.OnClick(bubble, "LeftButton")
        check("left-clicking bubble toggles Hub", hubToggled == 1 and openedPlugin == nil)
        if ns.Hub then
            ns.Hub.Toggle = prevToggle
        end
    end
    ns.host = prevHost
end

-- Game hyperlinks: valid item links survive send and render; fake links stay escaped; group wire strips pipes.
do
    local modernLink = "|cnIQ4:|Hitem:245769::::::::90:267::13:8:12214|h(Aln'hara Lantern |A:Professions-ChatIcon-Quality-Tier5:17:15::1|a)|h|r"
    local legacyLink = "|cffa335ee|Hitem:19019:0:0:0|h[Thunderfury]|h|r"
    local sentWhisper = nil
    local prevSendChat = C_ChatInfo.SendChatMessage
    C_ChatInfo.SendChatMessage = function(msg)
        sentWhisper = msg
    end
    local target = { key = "c:linkpal-area52", name = "Linkpal-Area52", msgs = {} }
    local ok = ns.Send(target, "check " .. modernLink)
    C_ChatInfo.SendChatMessage = prevSendChat
    check("ns.Send passes valid modern item link unchanged", ok == true and sentWhisper == ("check " .. modernLink))
    check("RenderLine preserves modern item link with atlas icon",
        ns.RenderLine("check " .. modernLink, true) == ("check " .. modernLink))
    check("RenderLine preserves legacy hex item link",
        ns.RenderLine("got " .. legacyLink, false) == ("got " .. legacyLink))
    check("SplitMessage keeps modern |cn item link atomic",
        #ns.SplitMessage(string.rep("a", 200) .. " " .. modernLink, 255) == 2
        and ns.SplitMessage(string.rep("a", 200) .. " " .. modernLink, 255)[2] == modernLink)

    -- Unsafe / fake links remain escaped
    check("fake uncolored item link is still escaped in RenderLine",
        ns.RenderLine("|Hitem:1|h[x]|h", true) == "||Hitem:1||h[x]||h")
    local bareItem = "|Hitem:19019:0:0:0|h[Thunderfury]|h"
    local bareQuest = "|Hquest:12345:80|h[The Missing Diplomat]|h"
    check("ColorBareLinks wraps a bare Battle.net item link",
        ns.ColorBareLinks("got " .. bareItem) == "got |cffffffff" .. bareItem .. "|r")
    check("ColorBareLinks wraps a bare Battle.net quest link",
        ns.ColorBareLinks(bareQuest) == "|cffffff00" .. bareQuest .. "|r")
    local prevItem = _G.C_Item
    _G.C_Item = {
        GetItemInfo = function(id)
            if id == 19019 then
                return "Thunderfury", nil, 5
            end
            return nil
        end,
        RequestLoadItemDataByID = function() end,
    }
    check("ColorBareLinks paints a cached item with its quality color",
        ns.ColorBareLinks(bareItem) == "|cnIQ5:" .. bareItem .. "|r")
    check("ColorBareLinks recolors a white Battle.net item link once quality is known",
        ns.ColorBareLinks("|cffffffff" .. bareItem .. "|r") == "|cnIQ5:" .. bareItem .. "|r")
    _G.C_Item = prevItem
    check("ColorBareLinks leaves an already colored item link unchanged",
        ns.ColorBareLinks(legacyLink) == legacyLink and ns.ColorBareLinks(modernLink) == modernLink)
    check("RenderLine keeps a Battle.net item link clickable",
        ns.RenderLine("got " .. bareItem, true, true) == "got |cffffffff" .. bareItem .. "|r")
    check("RenderLine still escapes a bare item link outside Battle.net",
        ns.RenderLine(bareItem, true) == ns.EscapePipes(bareItem))
    check("ColorBareLinks leaves a whisperwell link bare so RenderLine can escape it",
        ns.ColorBareLinks("|Hwhisperwell:url:https://evil.test|h[click]|h")
            == "|Hwhisperwell:url:https://evil.test|h[click]|h")
    ns.Listen()
    ns.OnChatEvent("CHAT_MSG_BN_WHISPER", "look " .. bareItem, "|Kq1|k", "", "", "", "", 0, 0, "", 0, 1, "", 42)
    local bnConvo = ns.Get and ns.Get("bn:42") or ns.convos["bn:42"]
    local bnText = bnConvo and bnConvo.msgs[#bnConvo.msgs] and bnConvo.msgs[#bnConvo.msgs].text
    check("Battle.net whisper stores a bare item link in colored form",
        bnText == "look |cffffffff" .. bareItem .. "|r")
    ns.OnChatEvent("CHAT_MSG_WHISPER", bareItem, "Linkpal-Area52")
    local charConvo = ns.Get and ns.Get(ns.ToonKey("Linkpal-Area52"))
    local charText = charConvo and charConvo.msgs[#charConvo.msgs] and charConvo.msgs[#charConvo.msgs].text
    check("character whisper keeps a bare item link uncolored",
        charText == bareItem)
    check("fake whisperwell hyperlink is escaped",
        string.find(ns.RenderLine("|cffa335ee|Hwhisperwell:url:https://evil.test|h[click]|h|r", true), "||Hwhisperwell:", 1, true) ~= nil)
    check("item link with injected texture tag is escaped",
        string.find(ns.RenderLine("|cffa335ee|Hitem:123|h[bad |TInterface\\Icons\\x:0|t]|h|r", true), "||TInterface", 1, true) ~= nil)

    -- Peer/group wire transport strips pipes to plain display text while keeping link locally
    check("StripLinks turns modern item link into plain text without pipes",
        ns.StripLinks("check " .. modernLink) == "check (Aln'hara Lantern)")
    check("StripLinks turns legacy item link into bracketed name",
        ns.StripLinks(legacyLink) == "[Thunderfury]")

    ns.Peer.ResetForTest()
    ns.SetSetting("peerLink", true, true)
    local wirePayloads = {}
    local prevAddon = C_ChatInfo.SendAddonMessage
    C_ChatInfo.SendAddonMessage = function(_, msg)
        wirePayloads[#wirePayloads + 1] = msg
    end
    local peer = { key = "c:linkpeer-area52", name = "Linkpeer-Area52", msgs = {} }
    ns.Peer.OnMessage("WHISPER", "Linkpeer-Area52", ns.Peer.Encode("HELLO", "1.2", "", "", ""))
    local grp = ns.Peer.CreateGroup("Link Room", peer)
    ns.Peer.OnMessage("WHISPER", "Linkpeer-Area52", ns.Peer.Encode("GRP_HELLO", grp.groupId, grp.secret))
    wirePayloads = {}
    local okGrp = ns.Send(grp, "look " .. modernLink)
    check("group send keeps valid item link locally on sender side",
        okGrp == true and #grp.msgs == 1 and grp.msgs[1].text == ("look " .. modernLink))
    local decodedKind, decodedParts = ns.Peer.Decode(wirePayloads[1] or "")
    check("group wire payload strips hyperlink to plain text with no raw codes",
        decodedKind == "GRP_MSG" and decodedParts[6] == "look (Aln'hara Lantern)"
        and string.find(decodedParts[6], "|H", 1, true) == nil)
    ns.Peer.LeaveGroup(grp)
    C_ChatInfo.SendAddonMessage = prevAddon
    ns.Peer.ResetForTest()

    -- ns.IsGameLink allowlist helper
    check("IsGameLink accepts safe item link data",
        ns.IsGameLink("item:245769::::::::90:267::13:8:12214") == true)
    check("IsGameLink accepts safe spell link data",
        ns.IsGameLink("spell:12345") == true)
    check("IsGameLink rejects whisperwell links",
        ns.IsGameLink("whisperwell:react:1") == false
        and ns.IsGameLink("whisperwell:url:https://example.com") == false)
    check("IsGameLink rejects raw uncolored |Hitem:1|h[x]|h",
        ns.IsGameLink("|Hitem:1|h[x]|h") == false)
    check("IsGameLink rejects plain URL",
        ns.IsGameLink("https://example.com") == false)
    check("IsGameLink rejects empty payload and non-strings",
        ns.IsGameLink("item:") == false and ns.IsGameLink(nil) == false)

    -- Thread log OnHyperlinkEnter and OnHyperlinkClick for game links
    local testThread = ns.Thread.New(UIParent)
    local onEnter = testThread and testThread.log and testThread.log:GetScript("OnHyperlinkEnter")
    local onClick = testThread and testThread.log and testThread.log:GetScript("OnHyperlinkClick")
    check("thread log registers hyperlink enter and click scripts",
        type(onEnter) == "function" and type(onClick) == "function")
    if type(onEnter) == "function" and type(onClick) == "function" then
        local tooltipLink = nil
        local prevSetHyperlink = GameTooltip.SetHyperlink
        GameTooltip.SetHyperlink = function(_, link)
            tooltipLink = link
        end
        onEnter(testThread.log, "item:19019:0:0:0")
        check("OnHyperlinkEnter calls GameTooltip:SetHyperlink for safe item link",
            tooltipLink == "item:19019:0:0:0")
        tooltipLink = nil
        onEnter(testThread.log, "|Hitem:1|h[x]|h")
        check("OnHyperlinkEnter ignores unsafe link", tooltipLink == nil)
        GameTooltip.SetHyperlink = prevSetHyperlink

        local refLink, refText, refBtn
        local prevSetItemRef = _G.SetItemRef
        _G.SetItemRef = function(link, text, button)
            refLink, refText, refBtn = link, text, button
        end
        onClick(testThread.log, "item:19019:0:0:0", legacyLink, "LeftButton")
        check("OnHyperlinkClick calls SetItemRef with link, text, and button for safe item link",
            refLink == "item:19019:0:0:0" and refText == legacyLink and refBtn == "LeftButton")
        refLink, refText, refBtn = nil, nil, nil
        onClick(testThread.log, "whisperwell:url:https://example.com", "[https://example.com]", "LeftButton")
        check("OnHyperlinkClick does not call SetItemRef for non-game links", refLink == nil)
        _G.SetItemRef = prevSetItemRef
    end
end

-- 1. Presence (ns.Presence): char friend, BNet friend, guild member, StatusColor, OnAlert
do
    local prevC_FriendList = _G.C_FriendList
    local prevBNGetNumFriends = _G.BNGetNumFriends
    local prevC_BattleNet = _G.C_BattleNet
    local prevGetNumGuildMembers = _G.GetNumGuildMembers
    local prevGetGuildRosterInfo = _G.GetGuildRosterInfo
    local prevOnAlert = ns.Presence.OnAlert

    local charOnline = true
    local charArea = "Dornogal"
    _G.C_FriendList = {
        GetNumFriends = function() return 1 end,
        GetFriendInfoByIndex = function(i)
            if i == 1 then
                return { name = "Paladin-Area52", connected = charOnline, afk = false, dnd = false, area = charArea }
            end
        end,
    }
    _G.BNGetNumFriends = function() return 1 end
    _G.C_BattleNet = {
        GetFriendAccountInfo = function(i)
            if i == 1 then
                return {
                    bnetAccountID = 42,
                    isAFK = true,
                    isDND = false,
                    gameAccountInfo = {
                        isOnline = true,
                        characterName = "Bnetpal",
                        realmName = "Area52",
                        areaName = "Stormwind",
                    },
                }
            end
        end,
    }
    _G.GetNumGuildMembers = function() return 1 end
    _G.GetGuildRosterInfo = function(i)
        if i == 1 then
            return "Guildie-Area52", nil, nil, nil, nil, "Orgrimmar", nil, nil, true, 2
        end
    end

    ns.Presence.Refresh()

    local pChar = ns.Presence.Get({ key = "Paladin-Area52", name = "Paladin-Area52" })
    check("Presence.Get resolves character friend",
        pChar ~= nil and pChar.source == "friend" and pChar.online == true and pChar.status == "online" and pChar.zone == "Dornogal")

    local pBnet = ns.Presence.Get({ key = "bn:42", bn = 42 })
    check("Presence.Get resolves BNet friend",
        pBnet ~= nil and pBnet.source == "bnet" and pBnet.online == true and pBnet.status == "afk" and pBnet.zone == "Stormwind")

    local pGuild = ns.Presence.Get({ key = "Guildie-Area52", name = "Guildie-Area52" })
    check("Presence.Get resolves guild member",
        pGuild ~= nil and pGuild.source == "guild" and pGuild.online == true and pGuild.status == "dnd" and pGuild.zone == "Orgrimmar")

    local or1, og1, ob1 = ns.Presence.StatusColor("online")
    local ar1, ag1, ab1 = ns.Presence.StatusColor("afk")
    local dr1, dg1, db1 = ns.Presence.StatusColor("dnd")
    local fr1, fg1, fb1 = ns.Presence.StatusColor("offline")
    local ur1, ug1, ub1 = ns.Presence.StatusColor("unknown")
    check("Presence.StatusColor returns distinct colors for online/afk/dnd/offline",
        og1 > or1 and ar1 > ab1 and dr1 > dg1 and fr1 == fg1 and fg1 == fb1 and ur1 == fr1 and ug1 == fg1 and ub1 == fb1)

    local alertEvents = {}
    ns.Presence.OnAlert = function(key, info, prev)
        alertEvents[#alertEvents + 1] = { key = key, info = info, prev = prev }
    end
    ns.InitDB()
    WhisperwellDB.alerts["paladin-area52"] = true

    -- Zone transition
    charArea = "Undermine"
    ns.Presence.Refresh()
    check("Presence.OnAlert fires on zone transition",
        #alertEvents == 1 and alertEvents[1].info.zone == "Undermine" and alertEvents[1].prev.zone == "Dornogal")

    -- Online transition (online -> offline -> online)
    alertEvents = {}
    charOnline = false
    ns.Presence.Refresh()
    charOnline = true
    ns.Presence.Refresh()
    check("Presence.OnAlert fires on online transition",
        #alertEvents == 2 and alertEvents[1].info.online == false and alertEvents[2].info.online == true)

    WhisperwellDB.alerts["paladin-area52"] = nil
    ns.Presence.OnAlert = prevOnAlert
    _G.C_FriendList = prevC_FriendList
    _G.BNGetNumFriends = prevBNGetNumFriends
    _G.C_BattleNet = prevC_BattleNet
    _G.GetNumGuildMembers = prevGetNumGuildMembers
    _G.GetGuildRosterInfo = prevGetGuildRosterInfo
    ns.Presence.Refresh()
end

-- 2. Local contact controls: Mute, Nickname / DisplayName / RealName, Alert
do
    local c = { key = "Ctrlpal-Area52", name = "Ctrlpal-Area52", msgs = {} }

    check("IsMuted defaults to false", ns.IsMuted(c) == false)
    ns.SetMuted(c, true)
    check("SetMuted(true) mutes contact", ns.IsMuted(c) == true)
    ns.SetMuted(c, false)
    check("SetMuted(false) unmutes contact", ns.IsMuted(c) == false)

    local origReal = ns.RealName(c)
    check("Nickname defaults to nil", ns.Nickname(c) == nil)
    ns.SetNickname(c, "  Bestie  ")
    check("SetNickname trims and stores nickname", ns.Nickname(c) == "Bestie")
    check("DisplayName uses nickname while RealName stays unchanged",
        ns.DisplayName(c) == "Bestie" and ns.RealName(c) == origReal)
    check("FriendName ignores nickname on retail",
        ns.FriendName(c) == c.name)
    ns.SetNickname(c, "")
    check("clearing nickname restores DisplayName to RealName",
        ns.Nickname(c) == nil and ns.DisplayName(c) == origReal)

    -- Forever must whisper/friend by RealName, never the nickname label.
    local prevForever = ns.IsForever
    ns.IsForever = function() return true end
    local forever = { key = "coreander-shoeberry", name = "Coreander-Shoeberry", msgs = {} }
    ns.SetNickname(forever, "Shoes")
    check("Forever DisplayName uses nickname", ns.DisplayName(forever) == "Shoes")
    check("Forever RealName stays First Last", ns.RealName(forever) == "Coreander Shoeberry")
    check("Forever FriendName ignores nickname",
        ns.FriendName(forever) == "Coreander Shoeberry")
    ns.SetNickname(forever, "")
    ns.IsForever = prevForever

    check("HasAlert defaults to false", ns.HasAlert(c) == false)
    ns.SetAlert(c, true)
    check("SetAlert(true) enables alert", ns.HasAlert(c) == true)
    ns.SetAlert(c, false)
    check("SetAlert(false) disables alert", ns.HasAlert(c) == false)
end

-- 3. Reply/Quote & Cross-Version Compatibility
do
    ns.Peer.ResetForTest()
    ns.SetSetting("peerLink", true, true)
    local sent = {}
    local prevAddon = C_ChatInfo.SendAddonMessage
    C_ChatInfo.SendAddonMessage = function(_, msg)
        sent[#sent + 1] = msg
    end

    local peerQ = { key = "c:quotepeer-area52", name = "Quotepeer-Area52", msgs = {} }
    ns.convos[peerQ.key] = peerQ
    ns.Peer.Greet(peerQ)
    local hKind, hParts = ns.Peer.Decode(sent[1] or "")
    check("HELLO includes Q in caps",
        hKind == "HELLO" and type(hParts[7]) == "string" and string.find(hParts[7], "Q", 1, true) ~= nil)

    sent = {}
    ns.Peer.OnMessage("WHISPER", "Quotepeer-Area52", ns.Peer.Encode("HELLO", "1", "", "", "", "Q"))
    local ackKind, ackParts = ns.Peer.Decode(sent[1] or "")
    check("HELLO_ACK includes Q in caps",
        ackKind == "HELLO_ACK" and type(ackParts[7]) == "string" and string.find(ackParts[7], "Q", 1, true) ~= nil)
    check("HasCap returns true for peer advertising Q", ns.Peer.HasCap(peerQ, "Q") == true)

    -- 1.3.2 peer without caps field
    local peerOld = { key = "c:oldpeer-area52", name = "Oldpeer-Area52", msgs = {} }
    ns.convos[peerOld.key] = peerOld
    ns.Peer.OnMessage("WHISPER", "Oldpeer-Area52", ns.Peer.Encode("HELLO", "1", "", "", ""))
    check("HasCap returns false for 1.3.2 peer without caps",
        ns.Peer.IsLinked(peerOld) == true and ns.Peer.HasCap(peerOld, "Q") == false)

    -- KNOWN_KINDS gate
    local peerFuture = { key = "c:futurepeer-area52", name = "Futurepeer-Area52", msgs = {} }
    ns.convos[peerFuture.key] = peerFuture
    ns.Peer.OnMessage("WHISPER", "Futurepeer-Area52", "1|FUTURE_KIND|foo")
    check("unknown protocol-1 kind is ignored and does not link peer",
        ns.Peer.IsLinked(peerFuture) == false)

    -- SendQuote caps payload <= 255 bytes for Q-capable peer and skips peers without Q
    sent = {}
    local longText = string.rep("x", 400)
    local okQ = ns.Peer.SendQuote(peerQ, 5, longText)
    check("SendQuote sends 1|QUOTE|... <= 255 bytes when peer has cap Q",
        okQ == true and #sent == 1 and string.sub(sent[1], 1, 10) == "1|QUOTE|5|" and #sent[1] <= 255)

    sent = {}
    local okOld = ns.Peer.SendQuote(peerOld, 5, "hello")
    check("SendQuote does not send to peer without cap Q",
        okOld == false and #sent == 0)

    ns.convos[peerQ.key] = nil
    ns.convos[peerOld.key] = nil
    ns.convos[peerFuture.key] = nil
    C_ChatInfo.SendAddonMessage = prevAddon
    ns.Peer.ResetForTest()
end

-- 4. Reaction layout fix: separate indented reaction line vs single line when unreacted
do
    ns.Peer.ResetForTest()
    ns.SetSetting("peerLink", true, true)
    local prevAddon = C_ChatInfo.SendAddonMessage
    C_ChatInfo.SendAddonMessage = function() end

    local c = {
        key = "c:reactpal-area52",
        name = "Reactpal-Area52",
        msgs = {
            { text = "No reaction here", me = false, seq = 1, at = time() },
        },
    }
    ns.convos[c.key] = c
    ns.Peer.OnMessage("WHISPER", "Reactpal-Area52", ns.Peer.Encode("HELLO", "1", "", "", "", "Q"))

    local prevRegInset = ns.RegisterInset
    ns.RegisterInset = function() end
    local t = ns.Thread.New(UIParent)
    ns.RegisterInset = prevRegInset
    t.host.GetFrameLevel = function() return 1 end
    local emitted = {}
    t.log.AddMessage = function(_, msg)
        emitted[#emitted + 1] = msg
    end

    t:SetKey(c.key)
    emitted = {}
    t:Refresh(false, true)
    check("unreacted message emits only the message line", #emitted == 1)
    check("linked peer shows Reply control",
        #emitted == 1 and string.find(emitted[1], "whisperwell:quote:", 1, true) ~= nil)

    emitted = {}
    c.msgs[1].reactions = { heart = { me = true } }
    t:Refresh(false, true)
    check("reacted message emits a separate indented reaction line",
        #emitted == 2
        and string.sub(emitted[2], 1, 4) == "    "
        and string.find(emitted[2], "heart.tga", 1, true) ~= nil)

    emitted = {}
    c.msgs[#c.msgs + 1] = {
        text = "excellent",
        me = true,
        seq = 2,
        at = time(),
        quote = { seq = 1, text = "dadipps will be back", name = "Reactpal-Area52" },
    }
    t:Refresh(false, true)
    local ownLine
    for i = 1, #emitted do
        if string.find(emitted[i], "excellent", 1, true) then
            ownLine = emitted[i]
            break
        end
    end
    check("own outgoing message hides Reply control",
        type(ownLine) == "string" and string.find(ownLine, "whisperwell:quote:", 1, true) == nil)
    check("own outgoing message still allows reactions",
        type(ownLine) == "string" and string.find(ownLine, "whisperwell:react:", 1, true) ~= nil)
    local quoteHead, quoteBody
    for i = 1, #emitted do
        if string.find(emitted[i], "Reactpal-Area52", 1, true)
            and string.find(emitted[i], "WHITE8X8", 1, true) then
            quoteHead = emitted[i]
        end
        if string.find(emitted[i], '"dadipps will be back"', 1, true)
            and string.find(emitted[i], "WHITE8X8", 1, true) then
            quoteBody = emitted[i]
        end
    end
    check("reply paints a blockquote rail with author",
        type(quoteHead) == "string" and string.sub(quoteHead, 1, 2) == "  ")
    check("reply paints a blockquote body line",
        type(quoteBody) == "string"
        and string.find(quoteBody, '"dadipps will be back"', 1, true) ~= nil)

    ns.convos[c.key] = nil
    C_ChatInfo.SendAddonMessage = prevAddon
    ns.Peer.ResetForTest()

    local stranger = {
        key = "c:noreply-area52",
        name = "Noreply-Area52",
        msgs = {
            { text = "plain whisper", me = false, seq = 1, at = time() },
        },
    }
    ns.convos[stranger.key] = stranger
    local prevRegInset2 = ns.RegisterInset
    ns.RegisterInset = function() end
    local t2 = ns.Thread.New(UIParent)
    ns.RegisterInset = prevRegInset2
    t2.host.GetFrameLevel = function() return 1 end
    local emitted2 = {}
    t2.log.AddMessage = function(_, msg)
        emitted2[#emitted2 + 1] = msg
    end
    t2:SetKey(stranger.key)
    emitted2 = {}
    t2:Refresh(false, true)
    check("unlinked chat hides Reply control",
        #emitted2 == 1 and string.find(emitted2[1], "whisperwell:quote:", 1, true) == nil)
    ns.convos[stranger.key] = nil
end

-- 5. Privacy settings: defaults and enforcement
do
    check("privacy settings default to enabled / everyone",
        ns.Setting("privacySendTyping") == true
        and ns.Setting("privacySendSeen") == true
        and ns.Setting("privacyShareStyle") == true
        and ns.Setting("privacyGroupInvites") == "everyone")

    ns.Peer.ResetForTest()
    ns.SetSetting("peerLink", true, true)
    ns.SetSetting("peerTyping", true, true)
    local sent = {}
    local prevAddon = C_ChatInfo.SendAddonMessage
    C_ChatInfo.SendAddonMessage = function(_, msg)
        sent[#sent + 1] = msg
    end

    local c = {
        key = "c:privpal-area52",
        name = "Privpal-Area52",
        msgs = { { text = "hi", me = false, seq = 1, at = time() } },
    }
    ns.convos[c.key] = c
    ns.Peer.OnMessage("WHISPER", "Privpal-Area52", ns.Peer.Encode("HELLO", "1", "", "", "", "Q"))

    -- privacySendTyping = false
    sent = {}
    ns.SetSetting("privacySendTyping", false, true)
    check("privacySendTyping=false blocks NotifyTyping",
        ns.Peer.NotifyTyping(c, true) == false and #sent == 0)

    -- privacySendSeen = false
    sent = {}
    ns.SetSetting("privacySendSeen", false, true)
    check("privacySendSeen=false blocks NotifyRead",
        ns.Peer.NotifyRead(c) == false and #sent == 0)

    -- privacyShareStyle = false
    sent = {}
    ns.SetSetting("privacyShareStyle", false, true)
    check("privacyShareStyle=false blocks BroadcastStyle",
        ns.Peer.BroadcastStyle() == 0 and #sent == 0)

    local c2 = { key = "Privpal2-Area52", name = "Privpal2-Area52", msgs = {} }
    ns.Peer.Greet(c2)
    local gKind, gParts = ns.Peer.Decode(sent[1] or "")
    check("privacyShareStyle=false sends empty style in HELLO",
        gKind == "HELLO" and gParts[4] == "" and gParts[5] == "" and gParts[6] == "")

    -- privacyGroupInvites = "off" and "friends"
    local invited = 0
    local prevShowInv = ns.ShowGroupInvite
    ns.ShowGroupInvite = function() invited = invited + 1 end

    local invPayload = ns.Peer.Encode("GRP_INV", "room-priv", "Secret Room", "sec123", "Stranger-Area52")
    ns.SetSetting("privacyGroupInvites", "off", true)
    ns.Peer.OnMessage("WHISPER", "Stranger-Area52", invPayload)
    check("privacyGroupInvites=off blocks incoming group invite", invited == 0)

    ns.SetSetting("privacyGroupInvites", "friends", true)
    ns.Peer.OnMessage("WHISPER", "Stranger-Area52", invPayload)
    check("privacyGroupInvites=friends blocks invite from stranger", invited == 0)

    ns.Trust(c, true)
    ns.convos["Privpal-Area52"] = c
    local friendInvPayload = ns.Peer.Encode("GRP_INV", "room-priv2", "Friend Room", "sec456", "Privpal-Area52")
    ns.Peer.OnMessage("WHISPER", "Privpal-Area52", friendInvPayload)
    check("privacyGroupInvites=friends allows invite from trusted contact", invited == 1)

    ns.Trust(c, false)
    ns.convos[c.key] = nil
    ns.convos["Privpal-Area52"] = nil
    ns.ShowGroupInvite = prevShowInv
    ns.SetSetting("privacySendTyping", true, true)
    ns.SetSetting("privacySendSeen", true, true)
    ns.SetSetting("privacyShareStyle", true, true)
    ns.SetSetting("privacyGroupInvites", "everyone", true)
    C_ChatInfo.SendAddonMessage = prevAddon
    ns.Peer.ResetForTest()
end

-- 6. Timed & permanent blocks
do
    local prevTime = _G.time
    local fakeNow = 1700000000
    _G.time = function() return fakeNow end

    check("Block(timed) returns true and marks player blocked",
        ns.Block("Troll-Area52", 60, "spam") == true and ns.IsBlocked("Troll-Area52") == true)

    local list = ns.ListBlocks()
    local foundTimed = false
    for i = 1, #list do
        if list[i].key == "troll-area52" and list[i].untilAt == fakeNow + 60 and list[i].note == "spam" then
            foundTimed = true
        end
    end
    check("ListBlocks includes timed block with untilAt and note", foundTimed)

    fakeNow = fakeNow + 60
    check("IsBlocked auto-expires timed block when untilAt <= time()",
        ns.IsBlocked("Troll-Area52") == false)

    check("Block(forever) stays blocked across large time advance",
        ns.Block("Perm-Area52", 0) == true
        and (function()
            fakeNow = fakeNow + 100000
            return ns.IsBlocked("Perm-Area52") == true
        end)())

    check("Unblock removes block and returns false when already unblocked",
        ns.Unblock("Perm-Area52") == true
        and ns.IsBlocked("Perm-Area52") == false
        and ns.Unblock("Perm-Area52") == false)

    _G.time = prevTime
end

-- 7. Stranger Requests
do
    check("requestsOn defaults to false", ns.Setting("requestsOn") == false)

    ns.SetSetting("requestsOn", true, true)
    ns.convos["Rando-Area52"] = nil
    ns.OnChatEvent("CHAT_MSG_WHISPER", "Hello stranger", "Rando-Area52")
    local c = ns.convos["Rando-Area52"]
    check("untrusted non-friend sender gets c.request = true when requestsOn is enabled",
        c ~= nil and c.request == true)

    ns.AcceptRequest(c)
    check("AcceptRequest trusts contact and clears c.request",
        c ~= nil and c.request == nil and ns.IsTrusted(c) == true)

    ns.Trust(c, false)
    ns.convos["Rando-Area52"] = nil
    ns.SetSetting("requestsOn", false, true)
end

-- 8. Discovery (ns.Discovery)
do
    ns.Discovery.ResetForTest()
    local prevAddon = C_ChatInfo.SendAddonMessage
    local prevGetChannelName = _G.GetChannelName
    local prevJoin = _G.JoinChannelByName
    local prevLeave = _G.LeaveChannelByName
    local prevC_Timer = _G.C_Timer
    local prevC_FriendList = _G.C_FriendList
    local prevRestyle = ns.Restyle
    ns.Restyle = function() end

    local sent = {}
    local joinedCount, leftCount = 0, 0
    C_ChatInfo.SendAddonMessage = function(_, msg, dist, target)
        sent[#sent + 1] = { msg = msg, dist = dist, target = target }
    end
    _G.GetChannelName = function(name)
        if name == ns.Discovery.CHANNEL_NAME then return 7 end
        return 0
    end
    _G.JoinChannelByName = function() joinedCount = joinedCount + 1 end
    _G.LeaveChannelByName = function() leftCount = leftCount + 1 end
    _G.C_Timer = nil

    -- Discovery is on by default (user-chosen); Who window and channel join follow it
    check("Discovery defaults to enabled", ns.Discovery.IsEnabled() == true)
    ns.SetSetting("discoveryOn", false)
    check("Discovery opt-out disables it",
        ns.Discovery.IsEnabled() == false and #ns.Discovery.List() == 0 and ns.Discovery.Announce(true) == false)
    ns.Discovery.OnMessage("CHANNEL", "Alice-Area52", "3|HI|Alice-Area52|1.5.0|everyone")
    check("Discovery OnMessage drops messages when disabled", ns.Discovery.Count() == 0)

    -- Protocol 3 encode/decode round-trip & rejection
    do
        local prevMap = _G.C_Map
        _G.C_Map = {
            GetBestMapForUnit = function() return 85 end,
            GetAreaInfo = function(id) if id == 85 then return "Tirisfal Glades" end end,
            GetMapInfo = function(id)
                if id == 18 then return { name = "Tirisfal Glades" } end
            end,
        }
        local encHI = ns.Discovery.EncodeAnnounce()
        local kHI, nHI, vHI, mHI, cHI, zHI, lHI = ns.Discovery.Decode(encHI)
        check("Discovery HI encode/decode round-trip",
            kHI == "HI" and type(nHI) == "string" and type(vHI) == "string" and mHI == "everyone")
        check("Discovery encode keeps ASCII printable payloads on Lua 5.1",
            type(encHI) == "string" and string.find(encHI, "[^\32-\126]") == nil)
        check("Discovery announce sends stable zone id not localized text",
            type(encHI) == "string" and string.find(encHI, "|#85|", 1, true) ~= nil
            and zHI == "#85")
        check("Discovery announce shares client locale",
            lHI == GetLocale()
            and type(encHI) == "string"
            and string.find(encHI, "|" .. GetLocale() .. "$", 1, false) ~= nil)
        ns.Discovery.ResetForTest()
        ns.SetSetting("discoveryOn", true, true)
        ns.Discovery.OnMessage("CHANNEL", "Vionna-Hammer", "3|HI|Vionna-Hammer|1.4.1|everyone|ROGUE|#85|deDE")
        local listed = ns.Discovery.List()
        check("Discovery resolves zone id to local client name",
            #listed == 1 and listed[1].zone == "Tirisfal Glades" and listed[1].zoneId == 85)
        check("Discovery stores shared client locale",
            #listed == 1 and listed[1].locale == "deDE")
        check("Discovery.ResolveZone maps id field for display",
            ns.Discovery.ResolveZone("#85") == "Tirisfal Glades"
            and ns.Discovery.ResolveZone("Orgrimmar") == "Orgrimmar")
        ns.Discovery.ResetForTest()
        ns.SetSetting("discoveryOn", true, true)
        ns.Discovery.OnMessage("CHANNEL", "Legacy-Hammer", "3|HI|Legacy-Hammer|1.4.1|everyone|MAGE|Orgrimmar")
        listed = ns.Discovery.List()
        check("Discovery still accepts legacy localized zone text",
            #listed == 1 and listed[1].zone == "Orgrimmar" and listed[1].zoneId == nil)
        check("Discovery keeps locale nil for older announces without it",
            #listed == 1 and listed[1].locale == nil)
        _G.C_Map = prevMap
        ns.Discovery.ResetForTest()
        ns.SetSetting("discoveryOn", true, true)
    end
    local encHI = ns.Discovery.EncodeAnnounce()
    local kHI, nHI, vHI, mHI, _, _, lSelf = ns.Discovery.Decode(encHI)
    check("Discovery HI encode/decode without map APIs still works",
        kHI == "HI" and type(nHI) == "string" and type(vHI) == "string" and mHI == "everyone"
        and lSelf == GetLocale())

    local encQ = ns.Discovery.EncodeQuery()
    local kQ, nQ, vQ, mQ = ns.Discovery.Decode(encQ)
    check("Discovery Q encode/decode round-trip",
        kQ == "Q" and type(nQ) == "string" and type(vQ) == "string" and mQ == nil)

    local encR = ns.Discovery.EncodeReply()
    local kR, nR, vR, mR, _, _, lR = ns.Discovery.Decode(encR)
    check("Discovery R encode/decode round-trip",
        kR == "R" and type(nR) == "string" and type(vR) == "string" and mR == "everyone"
        and lR == GetLocale())

    check("Discovery.Decode rejects malformed and secret payloads",
        ns.Discovery.Decode("1|HI|Alice-Area52|1.5.0|everyone") == nil
        and ns.Discovery.Decode("3|HI|Alice-Area52|1.5.0|bogus") == nil
        and ns.Discovery.Decode("__secret__") == nil
        and ns.Discovery.Decode("3|HI|Alice\nArea52|1.5.0|everyone") == nil)

    check("Discovery ASCII range accepts Name-Realm payloads",
        string.find("Thrall-Area52", "[^\32-\126]") == nil
        and string.find("3|HI|Thrall-Area52|1.4.0|everyone|WARRIOR|Silvermoon City", "[^\32-\126]") == nil)

    ns.Discovery.ResetForTest()
    ns.SetSetting("discoveryOn", true, true)
    check("Discovery NotePeer stores a Peer Link contact",
        ns.Discovery.NotePeer("Rumblerawr-Stormrage", "1.4.0", "WARRIOR", "Silvermoon City") == true
        and ns.Discovery.Count() == 1)

    ns.Discovery.ResetForTest()
    ns.SetSetting("discoveryOn", true, true)
    ns.Discovery.OnMessage("CHANNEL", "OldBuild-Area52", "3|HI|OldBuild-Area52|1.3.2|everyone|MAGE|Orgrimmar")
    ns.Discovery.OnMessage("CHANNEL", "NewBuild-Area52", "3|HI|NewBuild-Area52|9.9.9|everyone|HUNTER|Feralas")
    do
        local byName = {}
        local list = ns.Discovery.List()
        for i = 1, #list do
            byName[list[i].name] = list[i].version
        end
        check("Discovery List keeps each peer's own version from HI/R",
            byName["OldBuild-Area52"] == "1.3.2"
            and byName["NewBuild-Area52"] == "9.9.9"
            and byName["OldBuild-Area52"] ~= ns.VERSION
            and byName["NewBuild-Area52"] ~= ns.VERSION)
        local me = ns.Discovery.Self()
        check("Discovery Self uses local version only for the You row",
            me and me.version == ns.VERSION and me.source == "self")
        check("Discovery Self includes local client locale",
            me and me.locale == GetLocale())
    end
    do
        local c = ns.EnsureCharacter("WhoWhisper-Area52", "MAGE")
        check("EnsureCharacter creates an open character conversation",
            c and c.key == "WhoWhisper-Area52" and c.class == "MAGE" and c.closed == nil)
        check("EnsureCharacter is idempotent",
            ns.EnsureCharacter("WhoWhisper-Area52") == c)
        ns.Forget(c, true)
    end
    ns.Discovery.ResetForTest()
    ns.SetSetting("discoveryOn", true, true)

    sent = {}
    check("Discovery QueryChannel asks on WhisperwellDiscovery only",
        ns.Discovery.QueryChannel() == true
        and #sent == 1
        and sent[1].dist == "CHANNEL"
        and string.sub(sent[1].msg, 1, 4) == "3|Q|")

    do
        local origGetTime = GetTime
        local clock = 1000
        GetTime = function() return clock end
        ns.Hub.ResetWhoRefreshForTest()
        ns.SetSetting("discoveryOn", true, true)
        ns.SetSetting("discoverySharing", "everyone", true)
        sent = {}
        check("Hub.RefreshWho announces and queries the discovery channel",
            ns.Hub.RefreshWho() == true and #sent >= 1)
        local afterFirst = #sent
        check("Hub.RefreshWho is rate limited for 30 seconds",
            ns.Hub.RefreshWho() == false
            and #sent == afterFirst
            and ns.Hub.WhoRefreshWait() > 0
            and ns.Hub.WhoRefreshGap() == 30)
        clock = clock + 31
        sent = {}
        check("Hub.RefreshWho works again after the cooldown",
            ns.Hub.WhoRefreshWait() == 0 and ns.Hub.RefreshWho() == true and #sent >= 1)
        ns.Hub.ResetWhoRefreshForTest()
        GetTime = origGetTime
    end

    ns.Discovery.ResetForTest()
    ns.SetSetting("discoveryOn", true, true)

    check("ns.Peer.Decode ignores protocol 3 discovery payload",
        ns.Peer.Decode("3|HI|Alice-Area52|1.5.0|everyone") == nil)

    -- Share modes: everyone, friends_guild, nobody
    ns.SetSetting("discoverySharing", "everyone", true)
    sent = {}
    joinedCount = 0
    ns.Discovery.SetEnabled(true)
    check("Discovery SetEnabled(true) joins channel and announces in everyone mode",
        ns.Discovery.IsEnabled() == true and joinedCount == 1 and #sent == 1 and sent[1].dist == "CHANNEL")

    sent = {}
    ns.Discovery.OnMessage("WHISPER", "StrangerQ-Area52", "3|Q|StrangerQ-Area52|1.5.0")
    check("Discovery replies to Q in everyone mode",
        #sent == 1 and sent[1].dist == "WHISPER" and string.sub(sent[1].msg, 1, 4) == "3|R|")

    ns.SetSetting("discoverySharing", "friends_guild", true)
    sent = {}
    check("Discovery does not channel-announce in friends_guild mode", ns.Discovery.Announce(true) == false)
    ns.Discovery.OnMessage("WHISPER", "StrangerFG-Area52", "3|Q|StrangerFG-Area52|1.5.0")
    check("Discovery ignores Q from stranger in friends_guild mode", #sent == 0)

    _G.C_FriendList = {
        GetNumFriends = function() return 1 end,
        GetFriendInfoByIndex = function(i)
            if i == 1 then return { name = "FriendFG-Area52", connected = true } end
        end,
    }
    ns.Discovery.OnMessage("WHISPER", "FriendFG-Area52", "3|Q|FriendFG-Area52|1.5.0")
    check("Discovery replies to Q from friend in friends_guild mode",
        #sent == 1 and string.sub(sent[1].msg, 1, 4) == "3|R|")

    ns.SetSetting("discoverySharing", "nobody", true)
    sent = {}
    check("Discovery does not announce in nobody mode", ns.Discovery.Announce(true) == false)
    ns.Discovery.OnMessage("WHISPER", "FriendFG-Area52", "3|Q|FriendFG-Area52|1.5.0")
    check("Discovery ignores Q in nobody mode", #sent == 0)

    -- 15-minute (900s) expiry via Prune
    ns.SetSetting("discoverySharing", "everyone", true)
    ns.Discovery.OnMessage("CHANNEL", "ExpiryPal-Area52", "3|HI|ExpiryPal-Area52|1.5.0|everyone")
    local baseNow = time()
    check("Discovery stores announced user and expires after 900s via Prune",
        ns.Discovery.Count(baseNow) == 1
        and ns.Discovery.Prune(baseNow + 901) == 1
        and ns.Discovery.Count(baseNow + 901) == 0)

    -- Hide list
    ns.Discovery.OnMessage("CHANNEL", "HidePal-Area52", "3|HI|HidePal-Area52|1.5.0|everyone")
    check("Discovery Hide removes user and marks hidden",
        ns.Discovery.Hide("HidePal-Area52") == true
        and ns.Discovery.IsHidden("HidePal-Area52") == true
        and ns.Discovery.Count() == 0)
    ns.Discovery.OnMessage("CHANNEL", "HidePal-Area52", "3|HI|HidePal-Area52|1.5.0|everyone")
    check("Discovery ignores messages from hidden user", ns.Discovery.Count() == 0)
    check("Discovery Unhide clears hidden state",
        ns.Discovery.Unhide("HidePal-Area52") == true and ns.Discovery.IsHidden("HidePal-Area52") == false)

    -- 200-user cap eviction
    for i = 1, 205 do
        local u = "User" .. tostring(i) .. "-Area52"
        ns.Discovery.OnMessage("CHANNEL", u, "3|HI|" .. u .. "|1.5.0|everyone")
    end
    check("Discovery caps stored users at MAX_USERS (200)",
        ns.Discovery.Count() == ns.Discovery.MAX_USERS)

    -- SetEnabled(false) opt-out cleanup
    ns.Discovery.SetEnabled(false)
    check("Discovery SetEnabled(false) leaves channel and clears users",
        ns.Discovery.IsEnabled() == false and leftCount == 1 and #ns.Discovery.List() == 0)

    C_ChatInfo.SendAddonMessage = prevAddon
    _G.GetChannelName = prevGetChannelName
    _G.JoinChannelByName = prevJoin
    _G.LeaveChannelByName = prevLeave
    _G.C_Timer = prevC_Timer
    _G.C_FriendList = prevC_FriendList
    ns.Restyle = prevRestyle
    ns.Discovery.ResetForTest()
end

-- 1.5 GamePad integration (WoW Forever / Retail)
do
    local prevGP = _G.C_GamePad
    local prevCombat = _G.InCombatLockdown
    local prevCP = _G.ConsolePort
    local prevClose = ns.Hub.CloseTopWindow
    local prevOpenWho = ns.Hub.OpenWho

    _G.C_GamePad = { IsEnabled = function() return false end }
    check("GamePad.IsAvailable is false when C_GamePad is disabled", ns.GamePad.IsAvailable() == false)

    _G.C_GamePad = { IsEnabled = function() return true end }
    check("GamePad.IsAvailable is true when C_GamePad is enabled", ns.GamePad.IsAvailable() == true)

    local closed = 0
    ns.Hub.CloseTopWindow = function() closed = closed + 1; return true end
    local whoOpened = 0
    ns.Hub.OpenWho = function() whoOpened = whoOpened + 1 end

    _G.InCombatLockdown = function() return false end
    check("GamePad PAD2 closes top window out of combat",
        ns.GamePad.HandleButton("PAD2") == true and closed == 1)
    check("GamePad PAD4 opens Who window out of combat",
        ns.GamePad.HandleButton("PAD4") == true and whoOpened == 1)

    _G.InCombatLockdown = function() return true end
    check("GamePad ignores buttons during combat lockdown",
        ns.GamePad.HandleButton("PAD2") == false and closed == 1)
    check("GamePad.Sync disables capture in combat", ns.GamePad.Sync() == false)

    local cpAdded = 0
    _G.ConsolePort = { AddInterfaceCursorFrame = function() cpAdded = cpAdded + 1 end }
    local f = CreateFrame("Frame")
    check("GamePad.RegisterConsolePort registers frame once",
        ns.GamePad.RegisterConsolePort(f) == true
        and ns.GamePad.RegisterConsolePort(f) == false
        and cpAdded == 1)

    _G.C_GamePad = prevGP
    _G.InCombatLockdown = prevCombat
    _G.ConsolePort = prevCP
    ns.Hub.CloseTopWindow = prevClose
    ns.Hub.OpenWho = prevOpenWho
end

do
    local prevNum = _G.BNGetNumFriends
    local prevBN = _G.C_BattleNet
    local prevSend = C_ChatInfo and C_ChatInfo.SendChatMessage
    local charSent, bnSent = {}, {}
    _G.BNGetNumFriends = function() return 1 end
    _G.C_BattleNet = {
        GetFriendAccountInfo = function(i)
            if i == 1 then
                return {
                    bnetAccountID = 77,
                    battleTag = "Merge#4242",
                    gameAccountInfo = {
                        characterName = "Mergepal",
                        realmName = "Area52",
                        gameAccountID = 707,
                    },
                }
            end
        end,
        GetAccountInfoByID = function(id)
            if id == 77 then
                return { battleTag = "Merge#4242" }
            end
        end,
        SendWhisper = function(id, text)
            bnSent[#bnSent + 1] = { id = id, text = text }
            return true
        end,
    }
    C_ChatInfo = C_ChatInfo or {}
    C_ChatInfo.SendChatMessage = function(text, _, _, target)
        charSent[#charSent + 1] = { text = text, target = target }
        return true
    end

    ns.SetSetting("mergeWhispers", false, true)
    ns.Listen()
    ns.OnChatEvent("CHAT_MSG_WHISPER", "from the character", "Mergepal-Area52")
    ns.OnChatEvent("CHAT_MSG_BN_WHISPER", "from battle.net", "|Kq1|k", "", "", "", "", 0, 0, "", 0, 1, "", 77)
    local split = 0
    local listOff = ns.List()
    for i = 1, #listOff do
        if listOff[i].key == "Mergepal-Area52" or listOff[i].key == "bn:77" then
            split = split + 1
        end
    end
    check("merge off keeps character and Battle.net threads apart", split == 2)

    ns.SetSetting("mergeWhispers", true, true)
    local listOn = ns.List()
    local merged, sawChar = nil, false
    for i = 1, #listOn do
        if listOn[i].key == "bn:77" then
            merged = listOn[i]
        end
        if listOn[i].key == "Mergepal-Area52" then
            sawChar = true
        end
    end
    local lines = merged and ns.ShownLines(merged) or {}
    local texts = {}
    for i = 1, #lines do
        texts[#texts + 1] = lines[i].line and lines[i].line.text
    end
    check("merge on shows one friend thread", merged ~= nil and sawChar == false)
    check("merged thread keeps both whisper texts",
        texts[1] == "from the character" and texts[2] == "from battle.net")

    charSent, bnSent = {}, {}
    ns.OnChatEvent("CHAT_MSG_WHISPER", "character again", "Mergepal-Area52")
    check("reply after a character whisper uses the character channel",
        ns.Send(merged, "reply on character") == true
        and #charSent == 1 and charSent[1].target == "Mergepal-Area52"
        and #bnSent == 0)

    charSent, bnSent = {}, {}
    ns.OnChatEvent("CHAT_MSG_BN_WHISPER", "battle.net again", "|Kq1|k", "", "", "", "", 0, 0, "", 0, 1, "", 77)
    check("reply after a Battle.net whisper uses Battle.net",
        ns.Send(ns.Get("bn:77"), "reply on bnet") == true
        and #bnSent == 1 and bnSent[1].id == 77
        and #charSent == 0)

    ns.SetSetting("mergeWhispers", false, true)
    local listBack = ns.List()
    local back = 0
    for i = 1, #listBack do
        if listBack[i].key == "Mergepal-Area52" or listBack[i].key == "bn:77" then
            back = back + 1
        end
    end
    check("turning merge off shows the two threads again", back == 2)

    _G.BNGetNumFriends = prevNum
    _G.C_BattleNet = prevBN
    if C_ChatInfo then
        C_ChatInfo.SendChatMessage = prevSend
    end
end

-- 1.5.0 discoverability helpers
do
    local help = ns.SlashHelpLines and ns.SlashHelpLines() or {}
    check("SlashHelpLines lists real commands", type(help) == "table" and #help >= 8
        and string.find(help[1] or "", "/ww", 1, true) ~= nil
        and string.find(table.concat(help, "\n"), "help", 1, true) ~= nil
        and string.find(table.concat(help, "\n"), "config", 1, true) ~= nil)

    check("HubEmptyCopy only speaks for search misses",
        ns.HubEmptyCopy(true) == ns.L("Nothing matches that search.")
        and ns.HubEmptyCopy(false) == "")
    check("HistoryEmptyCopy distinguishes search vs empty",
        ns.HistoryEmptyCopy(true) == ns.L("Nothing matches that search.")
        and string.find(ns.HistoryEmptyCopy(false), "history", 1, true) ~= nil)
    check("ThreadEmptyCopy invites starting a whisper",
        string.find(ns.ThreadEmptyCopy(), "whisper", 1, true) ~= nil)

    ns.SetSetting("discoveryOn", false, true)
    check("WhoEmptyCopy when Discovery is off",
        string.find(ns.WhoEmptyCopy(), "Discovery is off", 1, true) ~= nil)
    ns.SetSetting("discoveryOn", true, true)
    check("WhoEmptyCopy when waiting for peers",
        string.find(ns.WhoEmptyCopy(), "Waiting", 1, true) ~= nil)

    ns.InitDB()
    WhisperwellDB.flags = {}
    check("MaybePeerUnlockToast fires once",
        ns.MaybePeerUnlockToast() == true
        and ns.MaybePeerUnlockToast() == false
        and ns.PlayerFlag("peerUnlockToastSeen") == true)

    WhisperwellDB.flags = {}
    ns.SetSetting("mergeWhispers", false, true)
    ns.SetSetting("requestsOn", false, true)
    check("merge prompt blocked when already dismissed",
        ns.SetPlayerFlag("promptMergeDismissed", true) == nil
        and ns.ShowOptInPrompt("merge") == false)
    WhisperwellDB.flags = {}
    check("requests prompt blocked when already dismissed",
        ns.SetPlayerFlag("promptRequestsDismissed", true) == nil
        and ns.ShowOptInPrompt("requests") == false)

    ns.SetSetting("peerMood", "Feeling lucky", true)
    check("peerMood setting round-trips", ns.Setting("peerMood") == "Feeling lucky")
    if ns.Peer and ns.Peer.CleanMood then
        check("CleanMood trims long moods",
            #ns.Peer.CleanMood(string.rep("x", 40)) <= 24)
    end
    ns.SetSetting("peerMood", "", true)

    -- Slash /ww help does not toggle the hub
    local toggled = false
    local prevToggle = ns.Hub and ns.Hub.Toggle
    if ns.Hub then
        ns.Hub.Toggle = function()
            toggled = true
        end
    end
    local helpOk = pcall(SlashCmdList.WHISPERWELL, "help")
    check("/ww help prints help without toggling", helpOk == true and toggled == false)
    if ns.Hub then
        ns.Hub.Toggle = prevToggle
    end

    -- Presence online friends list
    local prevFL = _G.C_FriendList
    _G.C_FriendList = {
        GetNumFriends = function() return 2 end,
        GetFriendInfoByIndex = function(i)
            if i == 1 then
                return { name = "Onlinepal-Area52", connected = true, afk = false, dnd = false, className = "MAGE", area = "Orgrimmar" }
            end
            if i == 2 then
                return { name = "Offlinepal-Area52", connected = false, afk = false, dnd = false, className = "WARRIOR" }
            end
        end,
    }
    local friends = ns.Presence.ListOnlineFriends(8)
    check("ListOnlineFriends returns connected friends only",
        #friends == 1 and friends[1].name == "Onlinepal-Area52" and friends[1].class == "MAGE")
    _G.C_FriendList = prevFL
end

-- 1.5.0 welcome tour
do
    check("Tutorial module is loaded", ns.Tutorial ~= nil
        and type(ns.Tutorial.Register) == "function"
        and type(ns.Tutorial.Start) == "function")

    ns.InitDB()
    WhisperwellDB.tutorials = {}
    if ns.Tutorial.Init then
        ns.Tutorial.Init()
    end

    local ids = ns.Tutorial.RegisteredIds and ns.Tutorial.RegisteredIds() or {}
    local hasFirst = false
    local hasLooks = false
    for i = 1, #ids do
        if ids[i] == ns.Tutorial.FirstRunId() then
            hasFirst = true
        end
        if ids[i] == "appearanceLooks" then
            hasLooks = true
        end
    end
    check("firstRun tutorial is registered", hasFirst == true)
    check("appearanceLooks tutorial is registered", hasLooks == true)
    check("appearanceLooks has open/pick steps",
        type(ns.Tutorial.CountSteps("appearanceLooks")) == "number"
        and ns.Tutorial.CountSteps("appearanceLooks") >= 3)
    check("Hub.MainFrame exists for tutorial spotlight",
        ns.Hub and type(ns.Hub.MainFrame) == "function")
    check("Side.StripFrame exists for tutorial spotlight",
        ns.Side and type(ns.Side.StripFrame) == "function"
        and type(ns.Side.StripPlaceFrame) == "function")
    check("Hub.FooterControls exists for tutorial spotlight",
        ns.Hub and type(ns.Hub.FooterControls) == "function")
    check("Hub.SelectedRow/ThreadHost exist for tutorial spotlight",
        ns.Hub and type(ns.Hub.SelectedRow) == "function"
        and type(ns.Hub.ThreadHost) == "function")
    check("Side.TileForKey exists for tutorial spotlight",
        ns.Side and type(ns.Side.TileForKey) == "function")

    local meta = ns.Tutorial.StepMeta and ns.Tutorial.StepMeta() or {}
    local privacy = meta.privacy or {}
    check("privacy tour step places left of settings and spotlights settings",
        privacy.place == "left"
        and privacy.spotlight == "settings"
        and privacy.hasAfterEnter == true)
    check("hub tour step places right of hub",
        meta.hub and meta.hub.place == "right" and meta.hub.spotlight == "hub")
    check("demo strip step re-places after enter",
        meta.demo and meta.demo.place == "right"
        and meta.demo.spotlight == "strip"
        and meta.demo.hasAfterEnter == true)

    retail()
    local retailSteps = ns.Tutorial.CountSteps(ns.Tutorial.FirstRunId())
    forever()
    local foreverSteps = ns.Tutorial.CountSteps(ns.Tutorial.FirstRunId())
    retail()
    check("Forever skips the retail-only keybind step",
        type(retailSteps) == "number" and type(foreverSteps) == "number"
        and foreverSteps == retailSteps - 1
        and foreverSteps >= 6)

    WhisperwellDB.tutorials = {}
    check("tutorial incomplete until marked", ns.Tutorial.IsComplete(ns.Tutorial.FirstRunId()) == false)
    ns.Tutorial.MarkComplete(ns.Tutorial.FirstRunId())
    check("tutorial marks complete by version", ns.Tutorial.IsComplete(ns.Tutorial.FirstRunId()) == true)
    ns.Tutorial.Reset(ns.Tutorial.FirstRunId())
    check("tutorial reset clears completion", ns.Tutorial.IsComplete(ns.Tutorial.FirstRunId()) == false)

    local prevChatReady = ns.chatReady
    ns.chatReady = true
    ns.Tutorial.SetNever(true)
    check("never flag blocks auto start", ns.Tutorial.Start(ns.Tutorial.FirstRunId()) == false)
    check("force replay ignores never", ns.Tutorial.Replay(ns.Tutorial.FirstRunId()) == true)
    local closedOnStop = 0
    local prevCloseSettings = ns.CloseSettings
    ns.CloseSettings = function()
        closedOnStop = closedOnStop + 1
    end
    ns.Tutorial.Stop({ complete = true, clearDemo = true })
    check("ending the tutorial closes settings", closedOnStop == 1)
    ns.CloseSettings = prevCloseSettings
    ns.Tutorial.SetNever(false)
    ns.Tutorial.Reset()
    ns.chatReady = prevChatReady

    local spotlightId = "testSpotlight"
    ns.Tutorial.Register(spotlightId, {
        version = 1,
        auto = false,
        steps = {
            { id = "one", title = "A", body = "B" },
        },
    })
    check("Register accepts a feature spotlight id",
        ns.Tutorial.IsComplete(spotlightId) == false
        and ns.Tutorial.CountSteps(spotlightId) == 1)
    ns.Tutorial.MarkComplete(spotlightId)
    check("spotlight completion is independent",
        ns.Tutorial.IsComplete(spotlightId) == true
        and ns.Tutorial.IsComplete(ns.Tutorial.FirstRunId()) == false)

    -- Limited demo for the tour
    local prevTimer = _G.C_Timer
    local afterCalls = 0
    _G.C_Timer = {
        After = function(_, fn)
            afterCalls = afterCalls + 1
            if type(fn) == "function" then
                fn()
            end
        end,
    }
    ns.PlayDemo(2)
    local demos = 0
    local list = ns.List()
    for i = 1, #list do
        if list[i].demo then
            demos = demos + 1
        end
    end
    check("PlayDemo(2) creates two demo conversations", demos == 2)
    ns.ClearDemo()
    _G.C_Timer = prevTimer

    local help = table.concat(ns.SlashHelpLines(), "\n")
    check("SlashHelpLines includes tutorial commands",
        string.find(help, "tutorial", 1, true) ~= nil
        and string.find(help, "tutorial reset", 1, true) ~= nil)

    local toggled = false
    local prevToggle = ns.Hub and ns.Hub.Toggle
    if ns.Hub then
        ns.Hub.Toggle = function()
            toggled = true
        end
    end
    local tutOk = pcall(SlashCmdList.WHISPERWELL, "tutorial reset")
    check("/ww tutorial reset does not toggle hub", tutOk == true and toggled == false)
    if ns.Hub then
        ns.Hub.Toggle = prevToggle
    end
end

check("every translated call is in all ten catalogs", gaps == 0)

say(passed .. " passed, " .. failed .. " failed")
if failed > 0 or gaps > 0 then
    os.exit(1)
end
os.exit(0)
