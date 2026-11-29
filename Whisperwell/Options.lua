local _, ns = ...

local LOGO = "Interface\\AddOns\\Whisperwell\\Media\\logo.png"

local function logoHeader(header)
    local tex = header:CreateTexture(nil, "ARTWORK")
    tex:SetSize(96, 96)
    tex:SetPoint("TOP", header, "TOP", 0, -4)
    tex:SetTexture(LOGO)
    return 108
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
    elseif pageName == "Behavior" then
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
        _, h = W:SectionHeader(parent, "AWAY", y)
        y = y - h
        _, h = W:Toggle(parent, "Away reply", y,
            function() return ns.Setting("awayOn") and true or false end,
            function(v) set("awayOn", v and true or false) end,
            "While you are flagged Away, reply once every 15 minutes. Set the text with /ww away your message.")
        y = y - h
    else
        _, h = W:SectionHeader(parent, "LOOK", y)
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
                pages = { "Display", "Behavior", "Look" },
                buildPage = function(pageName, parent, yOffset)
                    return page(pageName, parent, yOffset)
                end,
                getHeaderBuilder = function()
                    if host.IsSearchPrebuild and host.IsSearchPrebuild() then
                        return nil
                    end
                    return logoHeader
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
