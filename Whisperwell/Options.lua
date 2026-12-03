local _, ns = ...

local function L(text)
    return ns.L(text)
end

local function blurb(parent, y, text)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    local width = parent:GetWidth()
    if type(width) ~= "number" or width < 200 then
        width = 520
    end
    fs:SetWidth(width - 36)
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 18, y)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    fs:SetSpacing(3)
    ns.TrackFont(fs, "message")
    fs:SetText(text)
    local height = fs:GetStringHeight() or 16
    if height < 16 then
        height = 16
    end
    return height + 10
end

local function soundChoices(which)
    local host = ns.Host()
    if not (host and host.IsSearchPrebuild and host.IsSearchPrebuild()) and ns.AdoptLibrarySounds then
        ns.AdoptLibrarySounds()
    end
    local values = {
        off = L("Off"),
        whisper = L("Whisper"),
        click = L("Click"),
    }
    local order = { "off", "whisper", "click" }
    local names = {}
    if LibStub then
        local lsm = LibStub("LibSharedMedia-3.0", true)
        local list = lsm and lsm.List and lsm:List("sound")
        if type(list) == "table" then
            for i = 1, #list do
                local name = list[i]
                if type(name) == "string" and name ~= "" then
                    names[#names + 1] = name
                end
            end
        end
    end
    table.sort(names)
    for i = 1, #names do
        local key = "lsm:" .. names[i]
        values[key] = names[i]
        order[#order + 1] = key
    end
    local settingKey = which == "out" and "soundOut" or "soundIn"
    if ns.Setting(settingKey) == "custom" then
        local fileKey = which == "out" and "soundOutFile" or "soundInFile"
        local file = ns.Setting(fileKey)
        local label = L("Saved file")
        if type(file) == "string" and file ~= "" then
            label = string.match(file, "([^\\/]+)$") or file
        end
        values.custom = label
        order[#order + 1] = "custom"
    end
    return values, order
end

-- Changes page. Each version is a header that folds its notes open or shut.
-- The newest version starts open. Fold state is kept while the settings are open.
local HEAD_H = 28
local changesOpen = {}

local function layoutChanges(parent, sections, startY)
    local y = startY
    for i = 1, #sections do
        local s = sections[i]
        local h = HEAD_H
        if s.open then
            h = HEAD_H + s.bodyH
        end
        s.frame:ClearAllPoints()
        s.frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
        s.frame:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
        s.frame:SetHeight(h)
        s.body:SetShown(s.open)
        s.label:SetText((s.open and "- " or "+ ") .. s.version .. (s.current and "  (current)" or ""))
        y = y - h - 8
    end
    if parent.SetHeight then
        parent:SetHeight(math.abs(y))
    end
    return y
end

local function changesPage(parent, y)
    local intro = blurb(parent, y, "Installed: Whisperwell " .. ns.Version() .. ". The newest changes are first. Older releases fold away, and only the four most recent are kept.")
    y = y - intro
    local startY = y
    local sections = {}
    local list = ns.CHANGES or {}
    local width = parent:GetWidth()
    for i = 1, #list do
        local entry = list[i]
        local frame = CreateFrame("Frame", nil, parent)
        if type(width) == "number" and width > 0 then
            frame:SetWidth(width)
        end
        local header = CreateFrame("Button", nil, frame)
        header:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
        header:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
        header:SetHeight(HEAD_H)
        header:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        local label = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        label:SetPoint("LEFT", header, "LEFT", 18, 0)

        local body = CreateFrame("Frame", nil, frame)
        body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -HEAD_H)
        body:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
        if type(width) == "number" and width > 0 then
            body:SetWidth(width)
        end
        local by = 0
        for j = 1, #entry.notes do
            by = by - blurb(body, by, entry.notes[j])
        end

        local open = changesOpen[entry.version]
        if open == nil then
            open = entry.current == true
        end
        local s = {
            frame = frame,
            body = body,
            label = label,
            version = entry.version,
            current = entry.current == true,
            bodyH = math.abs(by),
            open = open,
        }
        header:SetScript("OnClick", function()
            s.open = not s.open
            changesOpen[s.version] = s.open
            layoutChanges(parent, sections, startY)
        end)
        sections[#sections + 1] = s
    end
    return layoutChanges(parent, sections, startY)
end

local function page(pageName, parent, y)
    local host = ns.Host()
    local W = host and host.Widgets
    if not W then
        return 0
    end
    local function set(key, value)
        if host.IsSearchPrebuild and host.IsSearchPrebuild() then
            return
        end
        ns.SetSetting(key, value)
    end
    local _, h
    if pageName == "Windows" then
        _, h = W:SectionHeader(parent, L("LAYOUT"), y)
        y = y - h
        _, h = W:Dropdown(parent, L("Windows"), y,
            { one = L("One window"), separate = L("Separate windows") },
            function() return ns.Setting("windows") end,
            function(v) set("windows", v) end,
            { "one", "separate" },
            L("One window keeps every conversation in a list. Separate windows gives each person their own window."))
        y = y - h
        _, h = W:Toggle(parent, L("Open when you send"), y,
            function() return ns.Setting("popOnSend") ~= false end,
            function(v) set("popOnSend", v and true or false) end,
            L("Out of combat, a whisper you send brings that conversation forward. Separate windows opens theirs. Stays closed during combat."))
        y = y - h
        _, h = W:Toggle(parent, L("Drag window from anywhere"), y,
            function() return ns.Setting("dragAnywhere") == true end,
            function(v) set("dragAnywhere", v and true or false) end,
            L("Click and drag anywhere inside a whisper window to move it, not just the top bar."))
        y = y - h
        _, h = W:SectionHeader(parent, L("CONTROLS"), y)
        y = y - h
        _, h = W:Toggle(parent, L("Show logo"), y,
            function() return ns.Setting("showLogo") ~= false end,
            function(v) set("showLogo", v and true or false) end,
            L("Sunwell in the title bar of the whisper window."))
        y = y - h
        _, h = W:Toggle(parent, L("Show search"), y,
            function() return ns.Setting("showSearch") ~= false end,
            function(v) set("showSearch", v and true or false) end,
            L("Search box in the one window. A name finds that person. A word finds every conversation that mentions it."))
        y = y - h
        _, h = W:Toggle(parent, L("Show clear all"), y,
            function() return ns.Setting("showClear") ~= false end,
            function(v) set("showClear", v and true or false) end,
            L("Clear all button in the one window. Pinned conversations stay."))
        y = y - h
        _, h = W:Toggle(parent, L("Settings gear"), y,
            function() return ns.Setting("showGear") ~= false end,
            function(v) set("showGear", v and true or false) end,
            L("A gear beside Clear all that opens these settings."))
        y = y - h
        _, h = W:Toggle(parent, L("Minimap button"), y,
            function() return ns.Setting("showMinimap") ~= false end,
            function(v) set("showMinimap", v and true or false) end,
            L("Sunwell on the minimap. Left-click opens your whisper windows. Right-click opens these settings. Drag it around the minimap."))
        y = y - h
        _, h = W:SectionHeader(parent, L("ONE WINDOW"), y)
        y = y - h
        _, h = W:Slider(parent, L("Width"), y, 480, 1200, 1,
            function() return ns.Setting("hubW") end,
            function(v) set("hubW", v) end,
            L("Drag the bottom-right corner of the window to set this too."))
        y = y - h
        _, h = W:Slider(parent, L("Height"), y, 320, 900, 1,
            function() return ns.Setting("hubH") end,
            function(v) set("hubH", v) end)
        y = y - h
        _, h = W:Slider(parent, L("List width"), y, 56, 420, 1,
            function() return ns.Setting("listW") end,
            function(v) set("listW", v) end,
            L("Drag the divider in the one window. A narrow list drops the name and fills the column with the class icon."))
        y = y - h
        _, h = W:SectionHeader(parent, L("SEPARATE WINDOWS"), y)
        y = y - h
        _, h = W:Slider(parent, L("Width"), y, 240, 700, 1,
            function() return ns.Setting("soloW") end,
            function(v) set("soloW", v) end,
            L("Each person's window. Drag a corner to set this for all of them."))
        y = y - h
        _, h = W:Slider(parent, L("Height"), y, 220, 800, 1,
            function() return ns.Setting("soloH") end,
            function(v) set("soloH", v) end)
        y = y - h
        _, h = W:Button(parent, L("Reset window"), y, function()
            if host.IsSearchPrebuild and host.IsSearchPrebuild() then
                return
            end
            ns.SetSetting("hubX", nil, true)
            ns.SetSetting("hubY", nil, true)
            ns.SetSetting("hubW", nil, true)
            ns.SetSetting("hubH", nil, true)
            ns.SetSetting("listW", nil, true)
            ns.SetSetting("soloW", nil, true)
            ns.SetSetting("soloH", nil, true)
            ns.SetSetting("soloPos", nil)
        end)
        y = y - h
    elseif pageName == "Strip" then
        _, h = W:SectionHeader(parent, L("SIDE STRIP"), y)
        y = y - h
        _, h = W:Toggle(parent, L("Chat icon"), y,
            function() return ns.Setting("showStrip") ~= false end,
            function(v) set("showStrip", v and true or false) end,
            L("The Sunwell tile beside the chat. Tiles still grow from that spot. It stays visible in unlock mode so you can drag it."))
        y = y - h
        _, h = W:Dropdown(parent, L("Side"), y,
            { right = L("Right"), left = L("Left") },
            function() return ns.Setting("side") end,
            function(v) set("side", v) end,
            { "right", "left" },
            L("Which corner of the main chat frame the strip starts on, until you drag it in EllesmereUI unlock mode."))
        y = y - h
        _, h = W:Dropdown(parent, L("Grow"), y,
            { right = L("Right"), left = L("Left"), down = L("Down"), up = L("Up") },
            function() return ns.Setting("grow") end,
            function(v) set("grow", v) end,
            { "right", "left", "down", "up" },
            L("Which way the tiles extend from the logo. Right reads left to right. Down stacks them under it."))
        y = y - h
        _, h = W:Dropdown(parent, L("Flyout"), y,
            { right = L("Right"), left = L("Left"), down = L("Down"), up = L("Up") },
            function() return ns.Setting("flyout") end,
            function(v) set("flyout", v) end,
            { "right", "left", "down", "up" },
            L("Where the conversation card opens from the strip."))
        y = y - h
        _, h = W:Dropdown(parent, L("Tile click"), y,
            { card = L("Mini window"), one = L("One window"), solo = L("Their window") },
            function() return ns.StripClick() end,
            function(v) set("stripClick", v) end,
            { "card", "one", "solo" },
            L("Left-click on a chat tile. Mini window is the card beside the chat. One window opens the shared window on that person. Their window opens only that conversation. Click the same tile again to close it."))
        y = y - h
        _, h = W:Slider(parent, L("Tiles shown"), y, 1, 12, 1,
            function() return ns.Setting("maxTiles") end,
            function(v) set("maxTiles", v) end,
            L("How many conversations can sit on the strip at once."))
        y = y - h
        _, h = W:Toggle(parent, L("Preview new whispers"), y,
            function() return ns.Setting("preview") and true or false end,
            function(v) set("preview", v and true or false) end,
            L("Show a short line above the tiles when a whisper arrives."))
        y = y - h
        _, h = W:Button(parent, L("Reset position"), y, function()
            if host.IsSearchPrebuild and host.IsSearchPrebuild() then
                return
            end
            ns.SetSetting("stripPoint", nil)
            ns.SetSetting("previewPoint", nil)
        end)
        y = y - h
        _, h = W:SectionHeader(parent, L("MINI CARD"), y)
        y = y - h
        _, h = W:Slider(parent, L("Card width"), y, 160, 600, 1,
            function() return ns.Setting("cardWidth") end,
            function(v) set("cardWidth", v) end)
        y = y - h
        _, h = W:Slider(parent, L("Compact height"), y, 180, 700, 1,
            function() return ns.Setting("cardHeight") end,
            function(v) set("cardHeight", v) end,
            L("Height of the card when it opens up or down, when the strip has been moved, and while the Compact look is selected."))
        y = y - h
        _, h = W:SectionHeader(parent, L("DEMO"), y)
        y = y - h
        _, h = W:WideDualButton(parent, L("Play demo"), L("Clear demo"), y,
            function()
                if host.IsSearchPrebuild and host.IsSearchPrebuild() then
                    return
                end
                ns.PlayDemo()
            end,
            function()
                if host.IsSearchPrebuild and host.IsSearchPrebuild() then
                    return
                end
                if ns.ClearDemo() then
                    ns.Print("Demo cleared.")
                end
            end)
        y = y - h
    elseif pageName == "Chat & Alerts" then
        _, h = W:SectionHeader(parent, L("HISTORY"), y)
        y = y - h
        _, h = W:Button(parent, L("Open History"), y, function()
            if host.IsSearchPrebuild and host.IsSearchPrebuild() then
                return
            end
            if ns.History and ns.History.Open then
                ns.History.Open()
            end
        end, L("Browse and export saved whisper history as text, Markdown, JSON, or CSV."))
        y = y - h
        _, h = W:Slider(parent, L("Conversations kept"), y, 10, 30, 1,
            function() return ns.Setting("maxConvos") end,
            function(v) set("maxConvos", v) end,
            L("Oldest unpinned conversations are dropped first."))
        y = y - h
        _, h = W:Slider(parent, L("Lines kept"), y, 20, 80, 1,
            function() return ns.Setting("maxLines") end,
            function(v) set("maxLines", v) end,
            L("Lines kept in each conversation."))
        y = y - h
        _, h = W:Dropdown(parent, L("Timestamps"), y,
            { off = L("Off"), ["24"] = L("24-hour"), ["12"] = L("12-hour") },
            function() return ns.Setting("clock") or "24" end,
            function(v) set("clock", v) end,
            { "24", "12", "off" },
            L("Time in front of each line. Saved history stays grey. New lines use the name color."))
        y = y - h
        _, h = W:SectionHeader(parent, L("SOUNDS"), y)
        y = y - h
        local inValues, inOrder = soundChoices("in")
        _, h = W:Dropdown(parent, L("Incoming"), y, inValues,
            function() return ns.Setting("soundIn") or "whisper" end,
            function(v) set("soundIn", v) end,
            inOrder,
            L("Played when a whisper arrives. Whisper is the game tell. Every other name is a sound registered with LibSharedMedia."))
        y = y - h
        local outValues, outOrder = soundChoices("out")
        _, h = W:Dropdown(parent, L("Outgoing"), y, outValues,
            function() return ns.Setting("soundOut") or "off" end,
            function(v) set("soundOut", v) end,
            outOrder,
            L("Played when you send a whisper, including whispers sent by another addon. Extra names come from LibSharedMedia."))
        y = y - h
        _, h = W:WideDualButton(parent, L("Test incoming"), L("Test outgoing"), y,
            function()
                if host.IsSearchPrebuild and host.IsSearchPrebuild() then
                    return
                end
                ns.PlayWhisperSound("in")
            end,
            function()
                if host.IsSearchPrebuild and host.IsSearchPrebuild() then
                    return
                end
                ns.PlayWhisperSound("out")
            end)
        y = y - h
        _, h = W:Toggle(parent, L("Flash the taskbar"), y,
            function() return ns.Setting("flashTaskbar") ~= false end,
            function(v) set("flashTaskbar", v and true or false) end,
            L("When a whisper arrives and WoW is in the background, the game icon flashes on the taskbar. It stays still while the game window is in front."))
        y = y - h
        _, h = W:SectionHeader(parent, L("AWAY"), y)
        y = y - h
        _, h = W:Toggle(parent, L("Away reply"), y,
            function() return ns.Setting("awayOn") and true or false end,
            function(v) set("awayOn", v and true or false) end,
            L("While you are flagged Away, reply once every 15 minutes. Set the text with /ww away your message."))
        y = y - h
    elseif pageName == "Peer Link" then
        _, h = W:SectionHeader(parent, L("WHISPERWELL LINK"), y)
        y = y - h
        _, h = W:Toggle(parent, L("Whisperwell Link"), y,
            function() return ns.Setting("peerLink") ~= false end,
            function(v) set("peerLink", v and true or false) end,
            L("Silently detect other Whisperwell users to unlock shared room themes, typing indicators, reactions, and stamps."))
        y = y - h
        _, h = W:Toggle(parent, L("Typing and read receipts"), y,
            function() return ns.Setting("peerTyping") ~= false end,
            function(v) set("peerTyping", v and true or false) end,
            L("Show when a linked peer is typing and when your last message was seen."))
        y = y - h
        _, h = W:Toggle(parent, L("Allow nudges"), y,
            function() return ns.Setting("peerNudge") ~= false end,
            function(v) set("peerNudge", v and true or false) end,
            L("Let linked peers send a rate-limited chime to get your attention."))
        y = y - h
        _, h = W:SectionHeader(parent, L("PEER STYLE"), y)
        y = y - h
        _, h = W:Toggle(parent, L("Use peer's font"), y,
            function() return ns.Setting("peerApplyFont") ~= false end,
            function(v) set("peerApplyFont", v and true or false) end,
            L("Show a linked peer's chosen bundled font in their conversation."))
        y = y - h
        _, h = W:Dropdown(parent, L("Default whisper font"), y,
            {
                [""] = L("Default"),
                blizzard = L("Blizzard"),
                chat = "Blizzard Chat",
                skurri = "Skurri",
                morpheus = "Morpheus",
            },
            function() return ns.Setting("peerFont") or "" end,
            function(v)
                set("peerFont", v)
                if ns.Peer and ns.Peer.BroadcastStyle then
                    ns.Peer.BroadcastStyle()
                end
            end,
            { "", "blizzard", "chat", "skurri", "morpheus" })
        y = y - h
    elseif pageName == "Appearance" then
        _, h = W:SectionHeader(parent, L("THEME"), y)
        y = y - h
        _, h = W:Dropdown(parent, L("Window theme"), y,
            {
                AUTO = L("Auto"),
                BLIZZARD = L("Blizzard"),
                ELVUI = L("ElvUI"),
                ELLESMERE = L("EllesmereUI"),
                GW2 = L("GW2 UI"),
                W2UI = L("W2UI"),
                REALUI = L("RealUI"),
                MINIMAL = L("Minimal"),
            },
            function() return ns.Setting("theme") or "AUTO" end,
            function(v) set("theme", v) end,
            { "AUTO", "BLIZZARD", "ELVUI", "ELLESMERE", "GW2", "W2UI", "REALUI", "MINIMAL" },
            L("Auto keeps the EllesmereUI skin. Blizzard Style and Classic WoW UI use Blizzard's panel instead. The WoW Forever chat look stays on the EllesmereUI skin. ElvUI, GW2 UI, and W2UI use that addon's own colors when it is installed. The preview above follows this."))
        y = y - h
        _, h = W:Dropdown(parent, L("Style"), y,
            {
                match = L("Match EllesmereUI"),
                soft = L("Soft"),
                compact = L("Compact"),
                class = L("Class"),
                inset = L("Inset"),
            },
            function() return ns.Setting("look") end,
            function(v) set("look", v) end,
            { "match", "soft", "compact", "class", "inset" },
            L("How the conversation is drawn on top of your EllesmereUI theme."))
        y = y - h
        _, h = W:Toggle(parent, L("Soft fade"), y,
            function() return ns.Setting("fade") and true or false end,
            function(v) set("fade", v and true or false) end,
            L("The whisper window, separate windows, the card, and the emoji grid fade in and out. Starts off. Unread tiles on the strip stay visible."))
        y = y - h
        _, h = W:SectionHeader(parent, L("TYPE"), y)
        y = y - h
        local values, order
        if host.BuildFontDropdownData then
            values, order = host.BuildFontDropdownData()
        else
            values = { __global = L("EUI Global Font") }
            order = { "__global" }
        end
        _, h = W:Dropdown(parent, L("Font"), y, values,
            function() return ns.Setting("font") end,
            function(v) set("font", v) end,
            order,
            L("EUI Global Font follows the font chosen in EllesmereUI."))
        y = y - h
        _, h = W:Slider(parent, L("Message size"), y, 8, 24, 1,
            function() return ns.Setting("messageSize") end,
            function(v) set("messageSize", v) end)
        y = y - h
        _, h = W:Slider(parent, L("Name size"), y, 8, 24, 1,
            function() return ns.Setting("nameSize") end,
            function(v) set("nameSize", v) end)
        y = y - h
        _, h = W:Dropdown(parent, L("Outline"), y,
            {
                __global = L("Match EllesmereUI"),
                none = L("None"),
                outline = L("Outline"),
                thick = L("Thick"),
            },
            function() return ns.Setting("outline") end,
            function(v) set("outline", v) end,
            { "__global", "none", "outline", "thick" })
        y = y - h
    elseif pageName == "Changes" then
        y = changesPage(parent, y)
    end
    return math.abs(y)
end

function ns.InstallOptions()
    if ns.optionsInstalled or not ns.ChatReady() then
        return
    end
    local host = ns.Host()
    if not (host and host.RegisterPlugin) then
        return
    end
    ns.optionsInstalled = true
    ns.SafeCall("RegisterPlugin", host.RegisterPlugin, "Whisperwell", {
        label = "Whisperwell",
        modules = {
            {
                key = "General",
                title = "Whisperwell",
                description = L("Whisper conversations beside your chat."),
                pages = { "Windows", "Strip", "Chat & Alerts", "Peer Link", "Appearance", "Changes" },
                buildPage = function(pageName, parent, yOffset)
                    return page(pageName, parent, yOffset)
                end,
                getHeaderBuilder = function()
                    if host.IsSearchPrebuild and host.IsSearchPrebuild() then
                        return nil
                    end
                    return ns.SettingsPreviewHeader
                end,
                onReset = function()
                    local current = ns.Host()
                    if current and current.IsSearchPrebuild and current.IsSearchPrebuild() then
                        return
                    end
                    if WhisperwellDB then
                        WhisperwellDB.settings = {}
                    end
                    ns.Fire(nil, "settings")
                end,
            },
        },
    })
end

ns.InstallOptions()
