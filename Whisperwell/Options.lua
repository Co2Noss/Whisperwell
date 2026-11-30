local _, ns = ...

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
        off = "Off",
        whisper = "Whisper",
        click = "Click",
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
        local label = "Saved file"
        if type(file) == "string" and file ~= "" then
            label = string.match(file, "([^\\/]+)$") or file
        end
        values.custom = label
        order[#order + 1] = "custom"
    end
    return values, order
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
    if pageName == "Display" then
        _, h = W:SectionHeader(parent, "SIDE STRIP", y)
        y = y - h
        _, h = W:Dropdown(parent, "Side", y,
            { right = "Right", left = "Left" },
            function() return ns.Setting("side") end,
            function(v) set("side", v) end,
            { "right", "left" },
            "Which corner of the main chat frame the strip starts on, until you drag it in EllesmereUI unlock mode.")
        y = y - h
        _, h = W:Dropdown(parent, "Grow", y,
            { right = "Right", left = "Left", down = "Down", up = "Up" },
            function() return ns.Setting("grow") end,
            function(v) set("grow", v) end,
            { "right", "left", "down", "up" },
            "Which way the tiles extend from the logo. Right reads left to right. Down stacks them under it.")
        y = y - h
        _, h = W:Dropdown(parent, "Flyout", y,
            { right = "Right", left = "Left", down = "Down", up = "Up" },
            function() return ns.Setting("flyout") end,
            function(v) set("flyout", v) end,
            { "right", "left", "down", "up" },
            "Where the conversation card opens from the strip.")
        y = y - h
        _, h = W:Toggle(parent, "Preview new whispers", y,
            function() return ns.Setting("preview") and true or false end,
            function(v) set("preview", v and true or false) end,
            "Show a short line above the tiles when a whisper arrives.")
        y = y - h
        _, h = W:Slider(parent, "Tiles shown", y, 1, 12, 1,
            function() return ns.Setting("maxTiles") end,
            function(v) set("maxTiles", v) end,
            "How many conversations can sit on the strip at once.")
        y = y - h
        _, h = W:SectionHeader(parent, "BUTTONS", y)
        y = y - h
        _, h = W:Toggle(parent, "Minimap button", y,
            function() return ns.Setting("showMinimap") ~= false end,
            function(v) set("showMinimap", v and true or false) end,
            "Sunwell on the minimap. Left-click opens your whisper windows. Right-click opens these settings. Drag it around the minimap.")
        y = y - h
        _, h = W:Toggle(parent, "Chat icon", y,
            function() return ns.Setting("showStrip") ~= false end,
            function(v) set("showStrip", v and true or false) end,
            "The Sunwell tile beside the chat. Tiles still grow from that spot. It stays visible in unlock mode so you can drag it.")
        y = y - h
        _, h = W:Toggle(parent, "Settings gear", y,
            function() return ns.Setting("showGear") ~= false end,
            function(v) set("showGear", v and true or false) end,
            "A gear beside Clear all that opens these settings.")
        y = y - h
        _, h = W:Button(parent, "Reset position", y, function()
            if host.IsSearchPrebuild and host.IsSearchPrebuild() then
                return
            end
            ns.SetSetting("stripPoint", nil)
        end)
        y = y - h
        _, h = W:SectionHeader(parent, "CARD", y)
        y = y - h
        _, h = W:Slider(parent, "Card width", y, 160, 600, 1,
            function() return ns.Setting("cardWidth") end,
            function(v) set("cardWidth", v) end)
        y = y - h
        _, h = W:Slider(parent, "Compact height", y, 180, 700, 1,
            function() return ns.Setting("cardHeight") end,
            function(v) set("cardHeight", v) end,
            "Height of the card when it opens up or down, when the strip has been moved, and while the Compact look is selected.")
        y = y - h
        _, h = W:SectionHeader(parent, "DEMO", y)
        y = y - h
        _, h = W:WideDualButton(parent, "Play demo", "Clear demo", y,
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
                    print("|cff0cd29fWhisperwell:|r Demo cleared.")
                end
            end)
        y = y - h
    elseif pageName == "Window" then
        _, h = W:SectionHeader(parent, "LAYOUT", y)
        y = y - h
        _, h = W:Dropdown(parent, "Windows", y,
            { one = "One window", separate = "Separate windows" },
            function() return ns.Setting("windows") end,
            function(v) set("windows", v) end,
            { "one", "separate" },
            "One window keeps every conversation in a list. Separate windows gives each person their own window.")
        y = y - h
        _, h = W:Toggle(parent, "Show logo", y,
            function() return ns.Setting("showLogo") ~= false end,
            function(v) set("showLogo", v and true or false) end,
            "Sunwell in the title bar of the whisper window.")
        y = y - h
        _, h = W:Toggle(parent, "Show search", y,
            function() return ns.Setting("showSearch") ~= false end,
            function(v) set("showSearch", v and true or false) end,
            "Search box in the one window. A name finds that person. A word finds every conversation that mentions it.")
        y = y - h
        _, h = W:Toggle(parent, "Show clear all", y,
            function() return ns.Setting("showClear") ~= false end,
            function(v) set("showClear", v and true or false) end,
            "Clear all button in the one window. Pinned conversations stay.")
        y = y - h
        _, h = W:SectionHeader(parent, "ONE WINDOW", y)
        y = y - h
        _, h = W:Slider(parent, "Width", y, 480, 1200, 1,
            function() return ns.Setting("hubW") end,
            function(v) set("hubW", v) end,
            "Drag the bottom-right corner of the window to set this too.")
        y = y - h
        _, h = W:Slider(parent, "Height", y, 320, 900, 1,
            function() return ns.Setting("hubH") end,
            function(v) set("hubH", v) end)
        y = y - h
        _, h = W:Slider(parent, "List width", y, 56, 420, 1,
            function() return ns.Setting("listW") end,
            function(v) set("listW", v) end,
            "Drag the divider in the one window. A narrow list drops the name and fills the column with the class icon.")
        y = y - h
        _, h = W:SectionHeader(parent, "SEPARATE WINDOWS", y)
        y = y - h
        _, h = W:Slider(parent, "Width", y, 240, 700, 1,
            function() return ns.Setting("soloW") end,
            function(v) set("soloW", v) end,
            "Each person's window. Drag a corner to set this for all of them.")
        y = y - h
        _, h = W:Slider(parent, "Height", y, 220, 800, 1,
            function() return ns.Setting("soloH") end,
            function(v) set("soloH", v) end)
        y = y - h
        _, h = W:Button(parent, "Reset window", y, function()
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
    elseif pageName == "Behavior" then
        _, h = W:SectionHeader(parent, "STRIP", y)
        y = y - h
        _, h = W:Dropdown(parent, "Tile click", y,
            { card = "Mini window", one = "One window", solo = "Their window" },
            function() return ns.StripClick() end,
            function(v) set("stripClick", v) end,
            { "card", "one", "solo" },
            "Left-click on a chat tile. Mini window is the card beside the chat. One window opens the shared window on that person. Their window opens only that conversation. Click the same tile again to close it.")
        y = y - h
        _, h = W:SectionHeader(parent, "HISTORY", y)
        y = y - h
        _, h = W:Slider(parent, "Conversations kept", y, 10, 30, 1,
            function() return ns.Setting("maxConvos") end,
            function(v) set("maxConvos", v) end,
            "Oldest unpinned conversations are dropped first.")
        y = y - h
        _, h = W:Slider(parent, "Lines kept", y, 20, 80, 1,
            function() return ns.Setting("maxLines") end,
            function(v) set("maxLines", v) end,
            "Lines kept in each conversation.")
        y = y - h
        _, h = W:Dropdown(parent, "Timestamps", y,
            { off = "Off", ["24"] = "24-hour", ["12"] = "12-hour" },
            function() return ns.Setting("clock") or "24" end,
            function(v) set("clock", v) end,
            { "24", "12", "off" },
            "Time in front of each line. Saved history stays grey. New lines use the name color.")
        y = y - h
        _, h = W:SectionHeader(parent, "SOUNDS", y)
        y = y - h
        local inValues, inOrder = soundChoices("in")
        _, h = W:Dropdown(parent, "Incoming", y, inValues,
            function() return ns.Setting("soundIn") or "whisper" end,
            function(v) set("soundIn", v) end,
            inOrder,
            "Played when a whisper arrives. Whisper is the game tell. Every other name is a sound registered with LibSharedMedia.")
        y = y - h
        local outValues, outOrder = soundChoices("out")
        _, h = W:Dropdown(parent, "Outgoing", y, outValues,
            function() return ns.Setting("soundOut") or "off" end,
            function(v) set("soundOut", v) end,
            outOrder,
            "Played when you send a whisper, including whispers sent by another addon. Extra names come from LibSharedMedia.")
        y = y - h
        _, h = W:WideDualButton(parent, "Test incoming", "Test outgoing", y,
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
        _, h = W:Toggle(parent, "Flash the taskbar", y,
            function() return ns.Setting("flashTaskbar") ~= false end,
            function(v) set("flashTaskbar", v and true or false) end,
            "When a whisper arrives and WoW is in the background, the game icon flashes on the taskbar. It stays still while the game window is in front.")
        y = y - h
        _, h = W:SectionHeader(parent, "SENDING", y)
        y = y - h
        _, h = W:Toggle(parent, "Open when you send", y,
            function() return ns.Setting("popOnSend") ~= false end,
            function(v) set("popOnSend", v and true or false) end,
            "Out of combat, a whisper you send brings that conversation forward. Separate windows opens theirs. Stays closed during combat.")
        y = y - h
        _, h = W:SectionHeader(parent, "AWAY", y)
        y = y - h
        _, h = W:Toggle(parent, "Away reply", y,
            function() return ns.Setting("awayOn") and true or false end,
            function(v) set("awayOn", v and true or false) end,
            "While you are flagged Away, reply once every 15 minutes. Set the text with /ww away your message.")
        y = y - h
    elseif pageName == "Look" then
        _, h = W:SectionHeader(parent, "LOOK", y)
        y = y - h
        _, h = W:Dropdown(parent, "Window theme", y,
            {
                AUTO = "Auto",
                BLIZZARD = "Blizzard",
                ELVUI = "ElvUI",
                ELLESMERE = "EllesmereUI",
                GW2 = "GW2 UI",
                W2UI = "W2UI",
                REALUI = "RealUI",
                MINIMAL = "Minimal",
            },
            function() return ns.Setting("theme") or "AUTO" end,
            function(v) set("theme", v) end,
            { "AUTO", "BLIZZARD", "ELVUI", "ELLESMERE", "GW2", "W2UI", "REALUI", "MINIMAL" },
            "Auto keeps the EllesmereUI skin. Blizzard Style and Classic WoW UI use Blizzard's panel instead. ElvUI, GW2 UI, and W2UI use that addon's own colors when it is installed. The preview above follows this.")
        y = y - h
        _, h = W:Dropdown(parent, "Look", y,
            {
                match = "Match EllesmereUI",
                soft = "Soft",
                compact = "Compact",
                class = "Class",
                inset = "Inset",
            },
            function() return ns.Setting("look") end,
            function(v) set("look", v) end,
            { "match", "soft", "compact", "class", "inset" },
            "How the conversation is drawn on top of your EllesmereUI theme.")
        y = y - h
        _, h = W:SectionHeader(parent, "TYPE", y)
        y = y - h
        local values, order
        if host.BuildFontDropdownData then
            values, order = host.BuildFontDropdownData()
        else
            values = { __global = "EUI Global Font" }
            order = { "__global" }
        end
        _, h = W:Dropdown(parent, "Font", y, values,
            function() return ns.Setting("font") end,
            function(v) set("font", v) end,
            order,
            "EUI Global Font follows the font chosen in EllesmereUI.")
        y = y - h
        _, h = W:Slider(parent, "Message size", y, 8, 24, 1,
            function() return ns.Setting("messageSize") end,
            function(v) set("messageSize", v) end)
        y = y - h
        _, h = W:Slider(parent, "Name size", y, 8, 24, 1,
            function() return ns.Setting("nameSize") end,
            function(v) set("nameSize", v) end)
        y = y - h
        _, h = W:Dropdown(parent, "Outline", y,
            {
                __global = "Match EllesmereUI",
                none = "None",
                outline = "Outline",
                thick = "Thick",
            },
            function() return ns.Setting("outline") end,
            function(v) set("outline", v) end,
            { "__global", "none", "outline", "thick" })
        y = y - h
    elseif pageName == "Changes" then
        _, h = W:SectionHeader(parent, "CURRENT", y)
        y = y - h
        h = blurb(parent, y, "The corner of a window resizes it. The divider in the one window can shrink the list until each person is only their class icon, and that icon fills the column. Window themes cover Blizzard, ElvUI, GW2 UI, W2UI, RealUI, and Minimal, or stay on EllesmereUI. The preview above this page follows those settings as you change them. A few emoticons, such as :), show as emoji in the conversation. A whisper can flash the game icon on the taskbar while WoW is in the background.")
        y = y - h
        _, h = W:SectionHeader(parent, "0.1", y)
        y = y - h
        h = blurb(parent, y, "Whispers Whisperwell can read stay here instead of in the default chat window. One shared window, or a window per person. The strip can be placed in unlock mode, and a tile can open the card, the one window, or that person's window. Sounds come from LibSharedMedia. Search, pin, notes, history, and a minimap button.")
        y = y - h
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
    host.RegisterPlugin("Whisperwell", {
        label = "Whisperwell",
        modules = {
            {
                key = "General",
                title = "Whisperwell",
                description = "Whisper conversations beside your chat.",
                pages = { "Display", "Window", "Behavior", "Look", "Changes" },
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
