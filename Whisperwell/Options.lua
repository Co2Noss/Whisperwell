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

-- Changes page. EllesmereUI-inspired collapsible release cards with Whisperwell's
-- Sunwell gold + arcane teal accents. The newest version starts open.
local HEAD_H = 48
local changesOpen = {}

local function paintCardChrome(frame, isCurrent)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.06, 0.08, 0.10, 0.88)

    local top = frame:CreateTexture(nil, "BORDER")
    top:SetPoint("TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", 0, 0)
    top:SetHeight(1)
    top:SetColorTexture(1, 1, 1, 0.09)

    local bot = frame:CreateTexture(nil, "BORDER")
    bot:SetPoint("BOTTOMLEFT", 0, 0)
    bot:SetPoint("BOTTOMRIGHT", 0, 0)
    bot:SetHeight(1)
    bot:SetColorTexture(1, 1, 1, 0.09)

    local right = frame:CreateTexture(nil, "BORDER")
    right:SetPoint("TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", 0, 0)
    right:SetWidth(1)
    right:SetColorTexture(1, 1, 1, 0.09)

    local accent = frame:CreateTexture(nil, "BORDER")
    accent:SetPoint("TOPLEFT", 0, 0)
    accent:SetPoint("BOTTOMLEFT", 0, 0)
    accent:SetWidth(2)
    if isCurrent then
        accent:SetColorTexture(0.90, 0.75, 0.44, 0.95)
    else
        accent:SetColorTexture(0.39, 0.89, 0.83, 0.45)
    end
end

local function addCardText(parent, y, text, fontObj, r, g, b, padLeft, padRight)
    local fs = parent:CreateFontString(nil, "OVERLAY", fontObj or "GameFontHighlightSmall")
    local pl = padLeft or 18
    local pr = padRight or 18
    local width = parent and parent.GetWidth and parent:GetWidth()
    if type(width) ~= "number" or width < 80 then
        width = 520
    end
    local textW = width - pl - pr
    if textW < 80 then
        textW = 80
    end
    -- Explicit width + TOP justify so changelog lines wrap; RIGHT-only anchors stay one line.
    fs:SetWidth(textW)
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", pl, y)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    if fs.SetNonSpaceWrap then
        fs:SetNonSpaceWrap(true)
    end
    fs:SetTextColor(r or 0.76, g or 0.80, b or 0.83, 1)
    fs:SetText(text)
    local h = fs:GetStringHeight()
    if type(h) ~= "number" or h < 14 then
        h = 16
    end
    return h
end

local pendingFocusPage = nil
local pendingFocusKey = nil

local function layoutChanges(parent, sections, startY)
    local y = startY
    for i = 1, #sections do
        local s = sections[i]
        local h = HEAD_H
        if s.open then
            h = HEAD_H + s.bodyH
        end
        s.frame:ClearAllPoints()
        s.frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, y)
        s.frame:SetPoint("RIGHT", parent, "RIGHT", -12, 0)
        s.frame:SetHeight(h)
        s.body:SetShown(s.open)
        s.divider:SetShown(s.open)
        s.chevron:SetText(s.open and "^" or "v")
        y = y - h - 10
    end
    if parent.SetHeight then
        parent:SetHeight(math.abs(y) + 12)
    end
    return y
end

local function changesPage(parent, y)
    local intro = blurb(parent, y, "Installed: Whisperwell " .. ns.Version() .. ". Newest release first - click any card to expand or collapse.")
    y = y - intro - 4
    local startY = y
    local sections = {}
    local list = ns.CHANGES or {}
    local width = parent:GetWidth()
    for i = 1, #list do
        local entry = list[i]
        local isCurrent = entry.current == true
        local frame = CreateFrame("Frame", nil, parent)
        if type(width) == "number" and width > 24 then
            frame:SetWidth(width - 24)
        end
        paintCardChrome(frame, isCurrent)

        local header = CreateFrame("Button", nil, frame)
        header:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, 0)
        header:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
        header:SetHeight(HEAD_H)
        header:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

        local title = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOPLEFT", header, "TOPLEFT", 16, -9)
        title:SetText("Whisperwell " .. tostring(entry.version))
        title:SetTextColor(0.95, 0.97, 0.98, 1)

        if isCurrent then
            local badge = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            badge:SetPoint("LEFT", title, "RIGHT", 8, 0)
            badge:SetText("Latest")
            badge:SetTextColor(0.39, 0.89, 0.83, 1)
        end

        local feats = type(entry.features) == "table" and entry.features or {}
        local fixes = type(entry.fixes) == "table" and entry.fixes or {}
        local subParts = {}
        if type(entry.tag) == "string" and entry.tag ~= "" then
            subParts[#subParts + 1] = entry.tag
        end
        if #feats > 0 then
            subParts[#subParts + 1] = "Additional Features: " .. tostring(#feats)
        end
        if #fixes > 0 then
            subParts[#subParts + 1] = "Bug Fixes: " .. tostring(#fixes)
        end
        local sub = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sub:SetPoint("TOPLEFT", header, "TOPLEFT", 16, -27)
        sub:SetText(table.concat(subParts, "   "))
        sub:SetTextColor(0.58, 0.64, 0.68, 1)

        local chevron = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        chevron:SetPoint("RIGHT", header, "RIGHT", -16, 0)
        chevron:SetTextColor(0.68, 0.74, 0.78, 1)

        local divider = frame:CreateTexture(nil, "BORDER")
        divider:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -HEAD_H)
        divider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -HEAD_H)
        divider:SetHeight(1)
        divider:SetColorTexture(1, 1, 1, 0.07)

        local body = CreateFrame("Frame", nil, frame)
        body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -HEAD_H)
        body:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
        if type(width) == "number" and width > 24 then
            body:SetWidth(width - 24)
        end
        local by = -12
        if #feats > 0 then
            by = by - addCardText(body, by, "ADDITIONAL FEATURES", "GameFontHighlightSmall", 0.90, 0.75, 0.44, 18) - 8
            for j = 1, #feats do
                local f = feats[j]
                local hasLink = type(f.page) == "string" and f.page ~= ""
                if hasLink then
                    local targetPage = f.page
                    local targetFocus = f.focus
                    local row = CreateFrame("Button", nil, body)
                    row:SetPoint("TOPLEFT", body, "TOPLEFT", 8, by + 4)
                    row:SetPoint("RIGHT", body, "RIGHT", -8, 0)
                    local hl = row:CreateTexture(nil, "BACKGROUND")
                    hl:SetAllPoints()
                    hl:SetColorTexture(1, 1, 1, 0.08)
                    hl:Hide()
                    local titleH = addCardText(row, -4, f.title or "", "GameFontHighlight", 0.93, 0.95, 0.96, 10, 10)
                    local rowH = 4 + titleH + 2
                    if f.desc and f.desc ~= "" then
                        local descH = addCardText(row, -rowH, f.desc, "GameFontHighlightSmall", 0.64, 0.70, 0.74, 10, 10)
                        rowH = rowH + descH + 6
                    else
                        rowH = rowH + 4
                    end
                    row:SetHeight(rowH)
                    row:SetScript("OnEnter", function()
                        hl:Show()
                    end)
                    row:SetScript("OnLeave", function()
                        hl:Hide()
                    end)
                    row:SetScript("OnClick", function()
                        pendingFocusPage = targetPage
                        pendingFocusKey = targetFocus
                        ns.OpenSettings(targetPage)
                    end)
                    by = by - rowH - 2
                else
                    local titleH = addCardText(body, by, f.title or "", "GameFontHighlight", 0.93, 0.95, 0.96, 18, 18)
                    by = by - titleH - 2
                    if f.desc and f.desc ~= "" then
                        by = by - addCardText(body, by, f.desc, "GameFontHighlightSmall", 0.64, 0.70, 0.74, 18) - 10
                    else
                        by = by - 6
                    end
                end
            end
        end
        if #fixes > 0 then
            if #feats > 0 then
                by = by - 4
            end
            by = by - addCardText(body, by, "BUG FIXES", "GameFontHighlightSmall", 0.39, 0.89, 0.83, 18) - 8
            for j = 1, #fixes do
                by = by - addCardText(body, by, "-  " .. fixes[j], "GameFontHighlightSmall", 0.72, 0.77, 0.81, 22) - 6
            end
        end
        if #feats == 0 and #fixes == 0 and type(entry.notes) == "table" then
            for j = 1, #entry.notes do
                by = by - addCardText(body, by, "-  " .. entry.notes[j], "GameFontHighlightSmall", 0.72, 0.77, 0.81, 22) - 6
            end
        end
        by = by - 10

        local open = changesOpen[entry.version]
        if open == nil then
            open = isCurrent
        end
        local s = {
            frame = frame,
            body = body,
            divider = divider,
            chevron = chevron,
            version = entry.version,
            current = isCurrent,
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

local focusOverlay = nil
local focusGen = 0

local function flashSetting(parent, topY, height, widget)
    if not parent or type(topY) ~= "number" or type(height) ~= "number" or height <= 0 then
        return
    end
    focusGen = focusGen + 1
    local gen = focusGen
    local function run()
        if focusGen ~= gen then return end
        if not focusOverlay then
            focusOverlay = CreateFrame("Frame", nil, parent)
            if focusOverlay.EnableMouse then focusOverlay:EnableMouse(false) end
            focusOverlay.bg = focusOverlay:CreateTexture(nil, "OVERLAY")
            focusOverlay.bg:SetAllPoints()
            focusOverlay.bar = focusOverlay:CreateTexture(nil, "OVERLAY")
            focusOverlay.bar:SetWidth(4)
            focusOverlay.bar:SetPoint("TOPLEFT", focusOverlay, "TOPLEFT", 0, 0)
            focusOverlay.bar:SetPoint("BOTTOMLEFT", focusOverlay, "BOTTOMLEFT", 0, 0)
        else
            focusOverlay:SetParent(parent)
        end
        local ar, ag, ab = ns.Accent()
        focusOverlay.bg:SetColorTexture(ar, ag, ab, 0.30)
        focusOverlay.bar:SetColorTexture(ar, ag, ab, 1.0)
        focusOverlay:ClearAllPoints()
        if type(widget) == "table" and widget.GetObjectType then
            focusOverlay:SetPoint("TOPLEFT", widget, "TOPLEFT", -4, 2)
            focusOverlay:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT", 4, -2)
        else
            focusOverlay:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, topY)
            focusOverlay:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, topY)
            focusOverlay:SetHeight(height)
        end
        focusOverlay:SetFrameLevel((parent:GetFrameLevel() or 1) + 50)
        focusOverlay:Show()

        local sf = parent.GetParent and parent:GetParent()
        if sf and type(sf.SetVerticalScroll) == "function" then
            local scrollY = math.max(0, math.abs(topY) - 60)
            pcall(sf.SetVerticalScroll, sf, scrollY)
        end

        if C_Timer and C_Timer.After then
            C_Timer.After(0.30, function()
                if focusGen == gen and focusOverlay then focusOverlay:Hide() end
            end)
            C_Timer.After(0.46, function()
                if focusGen == gen and focusOverlay then focusOverlay:Show() end
            end)
            C_Timer.After(0.82, function()
                if focusGen == gen and focusOverlay then focusOverlay:Hide() end
            end)
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0, run)
    else
        run()
    end
end

-- Forward decls: page() closes over these; locals must exist before page is defined.
local hookColorPickerSaveLabel
local msgColorLive = {}
local msgColorRowRefresh = {}
local msgColorLastKey = nil
local pickerWatchFrame

local function page(pageName, parent, y)
    local host = ns.Host()
    local rawW = host and host.Widgets
    if not rawW then
        return 0
    end
    local W = rawW
    local isSearchPrebuild = host.IsSearchPrebuild and host.IsSearchPrebuild()
    local targetLabel = (not isSearchPrebuild and pendingFocusKey and pendingFocusPage == pageName)
        and L(pendingFocusKey) or nil
    local focusY, focusH, focusWidget = nil, nil, nil
    if targetLabel then
        pendingFocusPage = nil
        pendingFocusKey = nil
        W = setmetatable({}, {
            __index = function(_, k)
                local fn = rawW[k]
                if type(fn) ~= "function" then
                    return fn
                end
                if k == "SectionHeader" or k == "Toggle" or k == "Slider" or k == "Dropdown" or k == "Button" or k == "ColorPicker" then
                    return function(_, p, lbl, wy, ...)
                        local w, wh = fn(rawW, p, lbl, wy, ...)
                        if not focusY and lbl == targetLabel and type(wy) == "number" and type(wh) == "number" then
                            focusY = wy
                            focusH = wh
                            focusWidget = w
                        end
                        return w, wh
                    end
                end
                return function(_, ...)
                    return fn(rawW, ...)
                end
            end,
        })
    end
    local function set(key, value)
        if host.IsSearchPrebuild and host.IsSearchPrebuild() then
            return
        end
        ns.SetSetting(key, value)
    end
    local _, h
    if (pageName == "Windows" or pageName == "Appearance") and not isSearchPrebuild and ns.SettingsPreviewHeader then
        local pw = parent and parent.GetWidth and parent:GetWidth() or nil
        h = ns.SettingsPreviewHeader(parent, pw, y)
        y = y - h
    elseif ns.HideSettingsPreview then
        ns.HideSettingsPreview(parent)
    end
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
        _, h = W:Slider(parent, L("Window scale"), y, 75, 150, 5,
            function() return ns.Setting("windowScale") or 100 end,
            function(v) set("windowScale", v) end,
            L("Scale of the whisper window, separate windows, and mini card (75% to 150%)."))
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
        _, h = W:Dropdown(parent, L("Strip overflow"), y,
            { wrap = L("Wrap"), overflow = L("+N tile"), scroll = L("Scroll") },
            function() return ns.Setting("stripOverflow") or "wrap" end,
            function(v) set("stripOverflow", v) end,
            { "wrap", "overflow", "scroll" },
            L("What to do when more tiles are open than fit on screen. Wrap adds another row or column. +N tile groups the rest into a menu. Scroll adds arrows and mouse-wheel scrolling."))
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
        _, h = W:Dropdown(parent, L("Sound channel"), y,
            { Master = L("Master"), SFX = L("SFX") },
            function() return ns.Setting("soundChannel") or "Master" end,
            function(v) set("soundChannel", v) end,
            { "Master", "SFX" },
            L("Master plays whisper alerts even when in-game sound effects are muted."))
        y = y - h
        _, h = W:Toggle(parent, L("Combine Battle.net and character whispers"), y,
            function() return ns.Setting("mergeWhispers") == true end,
            function(v) set("mergeWhispers", v and true or false) end,
            L("When a Battle.net friend also whispers from a character, show both in one thread. Replies go out on the channel of the last message. Turning this off shows the two threads again."))
        y = y - h
        _, h = W:Toggle(parent, L("Auto-open on incoming whisper"), y,
            function() return ns.Setting("autoOpen") == true end,
            function(v) set("autoOpen", v and true or false) end,
            L("Out of combat, automatically open the whisper window when a new whisper arrives."))
        y = y - h
        _, h = W:SectionHeader(parent, L("AUTOCOMPLETE"), y)
        y = y - h
        _, h = W:Toggle(parent, L("Tab autocomplete"), y,
            function() return ns.Setting("autocomplete") ~= false end,
            function(v) set("autocomplete", v and true or false) end,
            L("Suggest common WoW words and phrases as you type. Press Tab to complete."))
        y = y - h
        _, h = W:Button(parent, L("Manage autocomplete words"), y, function()
            if host.IsSearchPrebuild and host.IsSearchPrebuild() then
                return
            end
            if ns.Complete and ns.Complete.OpenManager then
                ns.Complete.OpenManager()
            end
        end)
        y = y - h
        _, h = W:SectionHeader(parent, L("QUICK REPLIES"), y)
        y = y - h
        _, h = W:Toggle(parent, L("Quick replies button"), y,
            function() return ns.Setting("quickRepliesOn") ~= false end,
            function(v) set("quickRepliesOn", v and true or false) end,
            L("Show the + button beside the emoji button. Its menu sends saved snippets in one click."))
        y = y - h
        _, h = W:Button(parent, L("Edit quick replies"), y, function()
            if host.IsSearchPrebuild and host.IsSearchPrebuild() then
                return
            end
            if ns.OpenQuickReplyEditor then
                ns.OpenQuickReplyEditor()
            end
        end, L("Up to 10 snippets. Empty rows are dropped when you save. Clearing every row restores the defaults."))
        y = y - h
        _, h = W:SectionHeader(parent, L("AWAY"), y)
        y = y - h
        _, h = W:Toggle(parent, L("Away reply"), y,
            function() return ns.Setting("awayOn") and true or false end,
            function(v) set("awayOn", v and true or false) end,
            L("While you are flagged Away, reply once every 15 minutes. Set the text with /ww away your message."))
        y = y - h
    elseif pageName == "Privacy" then
        _, h = W:SectionHeader(parent, L("WHISPERWELL LINK"), y)
        y = y - h
        _, h = W:Toggle(parent, L("Whisperwell Link"), y,
            function() return ns.Setting("peerLink") ~= false end,
            function(v) set("peerLink", v and true or false) end,
            L("Silently detect other Whisperwell users to unlock shared room themes, typing indicators, reactions, and stamps."))
        y = y - h

        _, h = W:SectionHeader(parent, L("VISIBILITY & SIGNALS"), y)
        y = y - h
        _, h = W:Toggle(parent, L("Send typing indicator"), y,
            function() return ns.Setting("privacySendTyping") ~= false end,
            function(v) set("privacySendTyping", v and true or false) end,
            L("Let linked peers see when you are typing a reply."))
        y = y - h
        _, h = W:Toggle(parent, L("Send read receipts"), y,
            function() return ns.Setting("privacySendSeen") ~= false end,
            function(v) set("privacySendSeen", v and true or false) end,
            L("Let linked peers see when you have read their last message."))
        y = y - h
        _, h = W:Toggle(parent, L("Share personal style & mood"), y,
            function() return ns.Setting("privacyShareStyle") ~= false end,
            function(v)
                set("privacyShareStyle", v and true or false)
                if v and ns.Peer and ns.Peer.BroadcastStyle then
                    ns.Peer.BroadcastStyle()
                end
            end,
            L("Share your chosen whisper color, font, and mood with linked peers."))
        y = y - h
        _, h = W:Toggle(parent, L("Allow nudges"), y,
            function() return ns.Setting("peerNudge") ~= false end,
            function(v) set("peerNudge", v and true or false) end,
            L("Let linked peers send a rate-limited chime to get your attention."))
        y = y - h
        _, h = W:Dropdown(parent, L("Group invites"), y,
            {
                everyone = L("Everyone"),
                friends = L("Friends"),
                off = L("Off"),
            },
            function() return ns.Setting("privacyGroupInvites") or "everyone" end,
            function(v) set("privacyGroupInvites", v) end,
            { "everyone", "friends", "off" })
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

        _, h = W:SectionHeader(parent, L("USER DISCOVERY"), y)
        y = y - h
        _, h = W:Toggle(parent, L("Enable User Discovery"), y,
            function() return ns.Setting("discoveryOn") == true end,
            function(v)
                if ns.Discovery and ns.Discovery.SetEnabled then
                    ns.Discovery.SetEnabled(v and true or false)
                else
                    set("discoveryOn", v and true or false)
                end
            end,
            L("Opt in to join the public WhisperwellDiscovery channel. Your character name, realm, addon version, and client language will be visible to everyone on that channel."))
        y = y - h
        _, h = W:Dropdown(parent, L("Discovery sharing"), y,
            {
                everyone = L("Everyone"),
                friends_guild = L("Friends and guild"),
                nobody = L("Nobody"),
            },
            function() return ns.Setting("discoverySharing") or "everyone" end,
            function(v) set("discoverySharing", v) end,
            { "everyone", "friends_guild", "nobody" })
        y = y - h
        _, h = W:Toggle(parent, L("Reopen Who after combat"), y,
            function() return ns.Setting("whoReopenAfterCombat") ~= false end,
            function(v) set("whoReopenAfterCombat", v and true or false) end,
            L("If the Who window closes when combat starts, automatically reopen it when combat ends."))
        y = y - h
        _, h = W:Button(parent, L("Open Who window"), y, function()
            if ns.Hub and ns.Hub.OpenWho then
                ns.Hub.OpenWho()
            end
        end)
        y = y - h
        local hiddenCount = 0
        if type(WhisperwellDB) == "table" and type(WhisperwellDB.discoveryHide) == "table" then
            for _ in pairs(WhisperwellDB.discoveryHide) do
                hiddenCount = hiddenCount + 1
            end
        end
        _, h = W:Button(parent, ns.Lf("Clear hidden users (%d)", hiddenCount), y, function()
            if type(WhisperwellDB) == "table" then
                WhisperwellDB.discoveryHide = {}
            end
            ns.Fire("discovery")
            if ns.OpenSettings then
                ns.OpenSettings("Privacy")
            end
        end)
        y = y - h

        _, h = W:SectionHeader(parent, L("STRANGER REQUESTS"), y)
        y = y - h
        _, h = W:Toggle(parent, L("Enable Stranger Requests"), y,
            function() return ns.Setting("requestsOn") == true end,
            function(v) set("requestsOn", v and true or false) end,
            L("Route whispers from players who are not friends, guildmates, group members, or trusted into a separate Requests list."))
        y = y - h

        _, h = W:SectionHeader(parent, L("BLOCKED PLAYERS"), y)
        y = y - h
        local blocks = ns.ListBlocks and ns.ListBlocks() or {}
        if #blocks == 0 then
            local emptyLbl = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            emptyLbl:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, y - 4)
            emptyLbl:SetText(L("No blocked players."))
            emptyLbl:SetTextColor(0.65, 0.65, 0.65)
            y = y - 24
        else
            for i = 1, #blocks do
                local b = blocks[i]
                local bKey = b.key
                local bName = b.name or bKey
                _, h = W:Button(parent, ns.Lf("Unblock %s", bName), y, function()
                    if ns.Unblock then
                        ns.Unblock(bKey)
                    end
                    if ns.OpenSettings then
                        ns.OpenSettings("Privacy")
                    end
                end)
                y = y - h
            end
        end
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
        _, h = W:SectionHeader(parent, L("MESSAGE COLORS"), y)
        y = y - h
        local function msgColorGet(key)
            local r, g, b
            if ns.ParseHexColor then
                r, g, b = ns.ParseHexColor(ns.Setting(key))
            end
            if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
                r, g, b = ns.BodyColor()
            end
            if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
                r, g, b = 1, 1, 1
            end
            return r, g, b, 1
        end
        local function msgColorSet(key)
            return function(r, g, b)
                if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
                    return
                end
                local hex = ns.Hex(r, g, b)
                msgColorLastKey = key
                msgColorLive[key] = hex
                set(key, hex)
            end
        end
        hookColorPickerSaveLabel()
        local inColorRow, outColorRow
        if type(W.ColorPicker) == "function" then
            inColorRow, h = W:ColorPicker(parent, L("Incoming message color"), y,
                function() return msgColorGet("msgColorIn") end,
                msgColorSet("msgColorIn"),
                false)
            y = y - h
            outColorRow, h = W:ColorPicker(parent, L("Outgoing message color"), y,
                function() return msgColorGet("msgColorOut") end,
                msgColorSet("msgColorOut"),
                false)
            y = y - h
            msgColorRowRefresh.msgColorIn = inColorRow
            msgColorRowRefresh.msgColorOut = outColorRow
        else
            -- Older EllesmereUI without ColorPicker: keep search labels working.
            _, h = W:Button(parent, L("Incoming message color"), y, function() end)
            y = y - h
            _, h = W:Button(parent, L("Outgoing message color"), y, function() end)
            y = y - h
        end
        _, h = W:Button(parent, L("Reset message colors"), y, function()
            msgColorLive.msgColorIn = nil
            msgColorLive.msgColorOut = nil
            set("msgColorIn", "")
            set("msgColorOut", "")
            if inColorRow and inColorRow.RefreshSwatch then
                inColorRow.RefreshSwatch()
            end
            if outColorRow and outColorRow.RefreshSwatch then
                outColorRow.RefreshSwatch()
            end
        end)
        y = y - h
        _, h = W:Dropdown(parent, L("Name separator"), y,
            {
                space = L("Space"),
                colon = L("Colon"),
                pipe = L("Pipe"),
                dash = L("Dash"),
                dot = L("Middle dot"),
                angle = L("Angle bracket"),
                chevron = L("Double chevron"),
                tilde = L("Tilde"),
                colon2 = L("Double colon"),
            },
            function() return (ns.NameSep and ns.NameSep()) or "space" end,
            function(v) set("nameSep", v) end,
            { "space", "colon", "pipe", "dash", "dot", "angle", "chevron", "tilde", "colon2" },
            L("Character between the name and the message. Space keeps the current look."))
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
        _, h = W:Slider(parent, L("Single emoji size"), y, 16, 48, 2,
            function() return ns.SingleEmojiSize() end,
            function(v) set("singleEmojiSize", v) end,
            L("Size in pixels when a message is just a single emoji."))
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
    if focusY and focusH then
        flashSetting(parent, focusY, focusH, focusWidget)
    end
    return math.abs(y)
end

-- EllesmereUI's shared picker: Whisperwell-only UX polish (do not edit EUI files).
-- 1) Restyle OK -> accent "Save"
-- 2) Click-off / Esc keeps the live color; Cancel and the X still revert.
-- EUI may define ShowColorPicker later (deferred init), so the wrap is re-armed.
local function collectPickerUI(frame, fonts, buttons)
    if not frame then
        return
    end
    if frame.GetRegions then
        local regions = { frame:GetRegions() }
        for i = 1, #regions do
            local r = regions[i]
            if r and r.GetObjectType and r:GetObjectType() == "FontString" then
                fonts[#fonts + 1] = r
            end
        end
    end
    if frame.GetChildren then
        local kids = { frame:GetChildren() }
        for i = 1, #kids do
            local c = kids[i]
            if c and c.IsObjectType and c:IsObjectType("Button") then
                buttons[#buttons + 1] = c
            end
            collectPickerUI(c, fonts, buttons)
        end
    end
end

local function buttonHasCloseArt(btn)
    if not btn or not btn.GetRegions then
        return false
    end
    local regions = { btn:GetRegions() }
    for i = 1, #regions do
        local r = regions[i]
        if r and r.GetTexture then
            local tex = r:GetTexture()
            if type(tex) == "string" and string.find(string.lower(tex), "eui-close", 1, true) then
                return true
            end
        end
    end
    return false
end

local function refreshMsgColorRows()
    for _, row in pairs(msgColorRowRefresh) do
        if row and row.RefreshSwatch then
            row.RefreshSwatch()
        end
    end
end

local function restoreMsgColorLive()
    for key, hex in pairs(msgColorLive) do
        if type(hex) == "string" and hex ~= "" then
            ns.SetSetting(key, hex)
        end
    end
    refreshMsgColorRows()
end

local function wirePickerDismissKeepsColor(popup)
    if not popup then
        return
    end
    popup.wwWantRevert = false
    local fonts, buttons = {}, {}
    collectPickerUI(popup, fonts, buttons)
    local function markRevert()
        popup.wwWantRevert = true
    end
    for i = 1, #fonts do
        local t = fonts[i]:GetText()
        if type(t) == "string" and string.lower(t) == "cancel" then
            local btn = fonts[i]:GetParent()
            if btn and btn.IsObjectType and btn:IsObjectType("Button") and not btn.wwRevertWired then
                btn.wwRevertWired = true
                local prev = btn:GetScript("OnClick")
                btn:SetScript("OnClick", function(self, ...)
                    markRevert()
                    if prev then
                        prev(self, ...)
                    end
                end)
            end
        end
    end
    for i = 1, #buttons do
        local btn = buttons[i]
        if buttonHasCloseArt(btn) and not btn.wwRevertWired then
            btn.wwRevertWired = true
            local prev = btn:GetScript("OnClick")
            btn:SetScript("OnClick", function(self, ...)
                markRevert()
                if prev then
                    prev(self, ...)
                end
            end)
        end
    end
    if not popup.wwHideKeepWired and popup.HookScript then
        popup.wwHideKeepWired = true
        popup:HookScript("OnHide", function(self)
            local wantRevert = self.wwWantRevert
            self.wwWantRevert = false
            if wantRevert then
                msgColorLive = {}
                msgColorLastKey = nil
                return
            end
            local function commit()
                -- Picker still knows the chosen RGB even if cancel already reverted settings.
                if self.GetColorRGB and msgColorLastKey then
                    local r, g, b = self:GetColorRGB()
                    if type(r) == "number" and type(g) == "number" and type(b) == "number" then
                        local hex = ns.Hex(r, g, b)
                        msgColorLive[msgColorLastKey] = hex
                        ns.SetSetting(msgColorLastKey, hex)
                    end
                end
                restoreMsgColorLive()
            end
            if C_Timer and C_Timer.After then
                C_Timer.After(0, commit)
            else
                commit()
            end
        end)
    end
end

local function polishColorPickerSave(popup)
    if not popup then
        return
    end
    local fonts, buttons = {}, {}
    collectPickerUI(popup, fonts, buttons)
    local okFs, okBtn
    for i = 1, #fonts do
        local t = fonts[i]:GetText()
        if t == "OK" or t == "Ok" or t == "Okay" or t == L("Save") then
            local parent = fonts[i]:GetParent()
            if parent and parent.IsObjectType and parent:IsObjectType("Button") then
                okFs, okBtn = fonts[i], parent
                break
            end
        end
    end
    if not okFs or not okBtn then
        for i = 1, #buttons do
            local b = buttons[i]
            local fs = b.GetFontString and b:GetFontString()
            local t = fs and fs:GetText()
            if t == "OK" or t == "Ok" or t == "Okay" then
                okFs, okBtn = fs, b
                break
            end
        end
    end
    if not okFs or not okBtn then
        return
    end
    okFs:SetText(L("Save"))
    local ar, ag, ab = 0.05, 0.82, 0.62
    if ns.Accent then
        ar, ag, ab = ns.Accent()
    end
    local function paint(fillA)
        if okBtn.GetRegions then
            local regions = { okBtn:GetRegions() }
            for i = 1, #regions do
                local r = regions[i]
                if r and r.GetObjectType and r:GetObjectType() == "Texture" and r.GetDrawLayer and r:GetDrawLayer() == "BACKGROUND" and r.SetColorTexture then
                    r:SetColorTexture(ar, ag, ab, fillA)
                end
            end
        end
        okFs:SetTextColor(0.06, 0.08, 0.09, 1)
    end
    paint(0.95)
    if okBtn.SetHeight then
        local h = okBtn:GetHeight()
        if type(h) == "number" and h > 0 and h < 26 then
            okBtn:SetHeight(26)
        end
    end
    if not okBtn.wwSavePolished then
        okBtn.wwSavePolished = true
        local prevEnter = okBtn:GetScript("OnEnter")
        local prevLeave = okBtn:GetScript("OnLeave")
        okBtn:SetScript("OnEnter", function(self, ...)
            if prevEnter then prevEnter(self, ...) end
            paint(1)
        end)
        okBtn:SetScript("OnLeave", function(self, ...)
            if prevLeave then prevLeave(self, ...) end
            paint(0.95)
        end)
    else
        paint(0.95)
    end
end

local function afterColorPickerShow()
    local E = _G.EllesmereUI
    local popup = (E and E._colorPickerPopup) or _G.EllesmereUIColorPicker
    polishColorPickerSave(popup)
    wirePickerDismissKeepsColor(popup)
end

local function installShowColorPickerWrap()
    local E = _G.EllesmereUI
    if type(E) ~= "table" or type(E.ShowColorPicker) ~= "function" then
        return false
    end
    if E.__wwShowColorPickerWrap == E.ShowColorPicker then
        return true
    end
    local prev = E.ShowColorPicker
    local wrapped
    wrapped = function(self, info, anchor)
        info = info or {}
        local realCancel = info.cancelFunc
        info.cancelFunc = function(...)
            local popup = E._colorPickerPopup or _G.EllesmereUIColorPicker
            local wantRevert = popup and popup.wwWantRevert
            if wantRevert then
                msgColorLive = {}
                msgColorLastKey = nil
                if realCancel then
                    realCancel(...)
                end
                -- wwWantRevert stays set so OnHide does not re-commit.
            end
            -- else: keep live picks (click-off / Esc / Save path)
        end
        prev(self, info, anchor)
        if C_Timer and C_Timer.After then
            C_Timer.After(0, afterColorPickerShow)
        else
            afterColorPickerShow()
        end
    end
    E.ShowColorPicker = wrapped
    E.__wwShowColorPickerWrap = wrapped
    E.__wwShowColorPickerPrev = prev
    return true
end

hookColorPickerSaveLabel = function()
    installShowColorPickerWrap()
    if pickerWatchFrame then
        return
    end
    pickerWatchFrame = CreateFrame("Frame")
    pickerWatchFrame.elapsed = 0
    pickerWatchFrame:SetScript("OnUpdate", function(self, elapsed)
        self.elapsed = (self.elapsed or 0) + (elapsed or 0)
        if self.elapsed < 0.5 then
            return
        end
        self.elapsed = 0
        installShowColorPickerWrap()
        local popup = _G.EllesmereUIColorPicker
        if popup and popup.IsShown and popup:IsShown() then
            afterColorPickerShow()
        end
    end)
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
    hookColorPickerSaveLabel()
    ns.SafeCall("RegisterPlugin", host.RegisterPlugin, "Whisperwell", {
        label = "Whisperwell",
        modules = {
            {
                key = "General",
                title = "Whisperwell",
                description = L("Whisper conversations beside your chat."),
                pages = { "Windows", "Strip", "Chat & Alerts", "Privacy", "Appearance", "Changes" },
                buildPage = function(pageName, parent, yOffset)
                    return page(pageName, parent, yOffset)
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

-- Dedicated popup window for managing learned autocomplete words and the
-- never-suggest blocklist.
local vocabFrame
local learnedRows = {}
local ignoredRows = {}

local function makeSmallButton(parent, label, width, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width, 20)
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, 0.08)
    btn.bg = bg
    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("CENTER")
    fs:SetText(label)
    fs:SetTextColor(0.86, 0.90, 0.92, 1)
    if ns.TrackFont then ns.TrackFont(fs, "message") end
    btn.label = fs
    btn:SetScript("OnEnter", function()
        bg:SetColorTexture(0.39, 0.89, 0.83, 0.22)
        fs:SetTextColor(1, 1, 1, 1)
    end)
    btn:SetScript("OnLeave", function()
        bg:SetColorTexture(1, 1, 1, 0.08)
        fs:SetTextColor(0.86, 0.90, 0.92, 1)
    end)
    btn:SetScript("OnClick", onClick)
    return btn
end

local function refreshVocabManager()
    if not vocabFrame or not ns.Complete then
        return
    end
    local learned = ns.Complete.LearnedList()
    local ignored = ns.Complete.IgnoredList()

    vocabFrame.learnedHead:SetText(L("Learned words") .. " (" .. tostring(#learned) .. ")")
    vocabFrame.ignoredHead:SetText(L("Never suggest") .. " (" .. tostring(#ignored) .. ")")
    vocabFrame.learnedEmpty:SetShown(#learned == 0)
    vocabFrame.ignoredEmpty:SetShown(#ignored == 0)

    local rowH = 24
    for i = 1, #learned do
        local entry = learned[i]
        local row = learnedRows[i]
        if not row then
            row = CreateFrame("Frame", nil, vocabFrame.learnedList)
            row:SetHeight(rowH)
            local bg = row:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            row.bg = bg

            local del = makeSmallButton(row, "x", 20, function(self)
                local w = self:GetParent().word
                if w then
                    ns.Complete.RemoveLearned(w)
                    refreshVocabManager()
                end
            end)
            del:SetPoint("RIGHT", row, "RIGHT", -2, 0)

            local blk = makeSmallButton(row, L("Block"), 44, function(self)
                local w = self:GetParent().word
                if w then
                    ns.Complete.IgnoreWord(w)
                    refreshVocabManager()
                end
            end)
            blk:SetPoint("RIGHT", del, "LEFT", -4, 0)

            local cnt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            cnt:SetPoint("RIGHT", blk, "LEFT", -6, 0)
            cnt:SetTextColor(0.58, 0.64, 0.68, 1)
            if ns.TrackFont then ns.TrackFont(cnt, "message") end
            row.cnt = cnt

            local nameFs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nameFs:SetPoint("LEFT", row, "LEFT", 6, 0)
            nameFs:SetPoint("RIGHT", cnt, "LEFT", -6, 0)
            nameFs:SetJustifyH("LEFT")
            nameFs:SetWordWrap(false)
            if ns.TrackFont then ns.TrackFont(nameFs, "message") end
            row.nameFs = nameFs

            learnedRows[i] = row
        end
        row.word = entry.word
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", vocabFrame.learnedList, "TOPLEFT", 0, -((i - 1) * rowH))
        row:SetPoint("RIGHT", vocabFrame.learnedList, "RIGHT", 0, 0)
        row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0.01)
        row.nameFs:SetText(entry.word)
        row.cnt:SetText("x" .. tostring(entry.count))
        row:Show()
    end
    for i = #learned + 1, #learnedRows do
        learnedRows[i]:Hide()
    end
    vocabFrame.learnedList:SetHeight(math.max(1, #learned * rowH))

    for i = 1, #ignored do
        local word = ignored[i]
        local row = ignoredRows[i]
        if not row then
            row = CreateFrame("Frame", nil, vocabFrame.ignoredList)
            row:SetHeight(rowH)
            local bg = row:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            row.bg = bg

            local del = makeSmallButton(row, "x", 20, function(self)
                local w = self:GetParent().word
                if w then
                    ns.Complete.UnignoreWord(w)
                    refreshVocabManager()
                end
            end)
            del:SetPoint("RIGHT", row, "RIGHT", -2, 0)

            local nameFs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nameFs:SetPoint("LEFT", row, "LEFT", 6, 0)
            nameFs:SetPoint("RIGHT", del, "LEFT", -6, 0)
            nameFs:SetJustifyH("LEFT")
            nameFs:SetWordWrap(false)
            if ns.TrackFont then ns.TrackFont(nameFs, "message") end
            row.nameFs = nameFs

            ignoredRows[i] = row
        end
        row.word = word
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", vocabFrame.ignoredList, "TOPLEFT", 0, -((i - 1) * rowH))
        row:SetPoint("RIGHT", vocabFrame.ignoredList, "RIGHT", 0, 0)
        row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0.01)
        row.nameFs:SetText(word)
        row:Show()
    end
    for i = #ignored + 1, #ignoredRows do
        ignoredRows[i]:Hide()
    end
    vocabFrame.ignoredList:SetHeight(math.max(1, #ignored * rowH))
end

local function ensureVocabManager()
    if vocabFrame then
        return vocabFrame
    end
    local win = CreateFrame("Frame", "WhisperwellVocabFrame", UIParent)
    win:SetSize(560, 390)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    if win.SetFrameLevel then
        win:SetFrameLevel(100)
    end
    win:EnableMouse(true)
    win:SetMovable(true)
    if win.SetClampedToScreen then
        win:SetClampedToScreen(true)
    end
    win:Hide()
    if ns.RegisterWindow then
        ns.RegisterWindow(win)
    end
    if type(UISpecialFrames) == "table" then
        local found = false
        for i = 1, #UISpecialFrames do
            if UISpecialFrames[i] == "WhisperwellVocabFrame" then
                found = true
                break
            end
        end
        if not found then
            UISpecialFrames[#UISpecialFrames + 1] = "WhisperwellVocabFrame"
        end
    end

    local title = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 14, -10)
    title:SetText("Whisperwell - " .. L("Autocomplete Words"))
    if ns.TrackFont then ns.TrackFont(title, "name") end
    win.title = title

    local drag = CreateFrame("Button", nil, win)
    drag:SetPoint("TOPLEFT", 0, 0)
    drag:SetPoint("TOPRIGHT", -32, 0)
    drag:SetHeight(28)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function()
        if not (InCombatLockdown and InCombatLockdown()) then
            win:StartMoving()
        end
    end)
    drag:SetScript("OnDragStop", function()
        win:StopMovingOrSizing()
    end)

    local close = CreateFrame("Button", nil, win)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -6, -4)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    closeLabel:SetPoint("CENTER")
    closeLabel:SetText("x")
    close.label = closeLabel
    if ns.TrackFont then ns.TrackFont(closeLabel, "name") end
    if ns.TrackClose then ns.TrackClose(close) end
    close:SetScript("OnClick", function() win:Hide() end)

    -- Left column: Learned words
    local left = CreateFrame("Frame", nil, win)
    left:SetPoint("TOPLEFT", 12, -36)
    left:SetPoint("BOTTOMLEFT", 12, 12)
    left:SetWidth(274)

    local learnedHead = left:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    learnedHead:SetPoint("TOPLEFT", 2, -2)
    learnedHead:SetTextColor(0.90, 0.75, 0.44, 1)
    if ns.TrackFont then ns.TrackFont(learnedHead, "name") end
    win.learnedHead = learnedHead

    local clearBtn = makeSmallButton(left, L("Clear all"), 64, function()
        if ns.Complete and ns.Complete.ClearLearned then
            ns.Complete.ClearLearned()
            refreshVocabManager()
        end
    end)
    clearBtn:SetPoint("TOPRIGHT", left, "TOPRIGHT", 0, 0)

    local learnedScroll = CreateFrame("ScrollFrame", nil, left, "UIPanelScrollFrameTemplate")
    learnedScroll:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -26)
    learnedScroll:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -22, 0)
    local learnedChild = CreateFrame("Frame", nil, learnedScroll)
    learnedChild:SetSize(250, 1)
    learnedScroll:SetScrollChild(learnedChild)
    win.learnedList = learnedChild

    local learnedEmpty = left:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    learnedEmpty:SetPoint("CENTER", learnedScroll, "CENTER", 0, 0)
    learnedEmpty:SetWidth(220)
    learnedEmpty:SetText(L("No learned words yet."))
    learnedEmpty:SetTextColor(0.58, 0.64, 0.68, 1)
    if ns.TrackFont then ns.TrackFont(learnedEmpty, "message") end
    win.learnedEmpty = learnedEmpty

    -- Right column: Never suggest
    local right = CreateFrame("Frame", nil, win)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 14, 0)
    right:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, 12)

    local ignoredHead = right:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ignoredHead:SetPoint("TOPLEFT", 2, -2)
    ignoredHead:SetTextColor(0.39, 0.89, 0.83, 1)
    if ns.TrackFont then ns.TrackFont(ignoredHead, "name") end
    win.ignoredHead = ignoredHead

    local addEdit = CreateFrame("EditBox", nil, right)
    addEdit:SetFontObject("GameFontHighlight")
    addEdit:SetAutoFocus(false)
    addEdit:SetHeight(22)
    addEdit:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -26)
    addEdit:SetPoint("TOPRIGHT", right, "TOPRIGHT", -54, -26)
    addEdit:SetMaxLetters(32)
    if addEdit.SetTextInsets then addEdit:SetTextInsets(6, 6, 0, 0) end
    if ns.TrackEdit then ns.TrackEdit(addEdit) end

    local function submitIgnore()
        local raw = addEdit:GetText()
        if ns.Complete and ns.Complete.IgnoreWord and ns.Complete.IgnoreWord(raw) then
            addEdit:SetText("")
            refreshVocabManager()
        end
    end
    addEdit:SetScript("OnEnterPressed", function(self)
        submitIgnore()
        self:ClearFocus()
    end)
    addEdit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    local addBtn = makeSmallButton(right, L("Add"), 48, submitIgnore)
    addBtn:SetHeight(22)
    addBtn:SetPoint("LEFT", addEdit, "RIGHT", 6, 0)

    local ignoredScroll = CreateFrame("ScrollFrame", nil, right, "UIPanelScrollFrameTemplate")
    ignoredScroll:SetPoint("TOPLEFT", addEdit, "BOTTOMLEFT", 0, -8)
    ignoredScroll:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -22, 0)
    local ignoredChild = CreateFrame("Frame", nil, ignoredScroll)
    ignoredChild:SetSize(224, 1)
    ignoredScroll:SetScrollChild(ignoredChild)
    win.ignoredList = ignoredChild

    local ignoredEmpty = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ignoredEmpty:SetPoint("CENTER", ignoredScroll, "CENTER", 0, 0)
    ignoredEmpty:SetWidth(200)
    ignoredEmpty:SetText(L("No blocked words."))
    ignoredEmpty:SetTextColor(0.58, 0.64, 0.68, 1)
    if ns.TrackFont then ns.TrackFont(ignoredEmpty, "message") end
    win.ignoredEmpty = ignoredEmpty

    if ns.PaintWindow then
        ns.PaintWindow(win)
    end
    vocabFrame = win
    return win
end

-- Quick replies editor: up to 10 snippets, saved through ns.SetQuickReplies.
local quickFrame
local quickEdits = {}

local function fillQuickEditor()
    local list = ns.QuickReplies and ns.QuickReplies() or {}
    for i = 1, #quickEdits do
        quickEdits[i]:SetText(list[i] or "")
        quickEdits[i]:SetCursorPosition(0)
    end
end

local function ensureQuickEditor()
    if quickFrame then
        return quickFrame
    end
    local win = CreateFrame("Frame", "WhisperwellQuickFrame", UIParent)
    win:SetSize(480, 440)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    if win.SetFrameLevel then
        win:SetFrameLevel(100)
    end
    win:EnableMouse(true)
    win:SetMovable(true)
    if win.SetClampedToScreen then
        win:SetClampedToScreen(true)
    end
    win:Hide()
    if ns.RegisterWindow then
        ns.RegisterWindow(win)
    end
    if type(UISpecialFrames) == "table" then
        local found = false
        for i = 1, #UISpecialFrames do
            if UISpecialFrames[i] == "WhisperwellQuickFrame" then
                found = true
                break
            end
        end
        if not found then
            UISpecialFrames[#UISpecialFrames + 1] = "WhisperwellQuickFrame"
        end
    end

    local title = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 14, -10)
    title:SetText("Whisperwell - " .. L("Quick replies"))
    if ns.TrackFont then ns.TrackFont(title, "name") end
    win.title = title

    local drag = CreateFrame("Button", nil, win)
    drag:SetPoint("TOPLEFT", 0, 0)
    drag:SetPoint("TOPRIGHT", -32, 0)
    drag:SetHeight(28)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function()
        if not (InCombatLockdown and InCombatLockdown()) then
            win:StartMoving()
        end
    end)
    drag:SetScript("OnDragStop", function()
        win:StopMovingOrSizing()
    end)

    local close = CreateFrame("Button", nil, win)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -6, -4)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    closeLabel:SetPoint("CENTER")
    closeLabel:SetText("x")
    close.label = closeLabel
    if ns.TrackFont then ns.TrackFont(closeLabel, "name") end
    if ns.TrackClose then ns.TrackClose(close) end
    close:SetScript("OnClick", function() win:Hide() end)

    local hint = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 14, -34)
    hint:SetWidth(452)
    hint:SetJustifyH("LEFT")
    hint:SetText(L("Up to 10 snippets. Empty rows are dropped when you save. Clearing every row restores the defaults."))
    hint:SetTextColor(0.58, 0.64, 0.68, 1)
    if ns.TrackFont then ns.TrackFont(hint, "message") end

    quickEdits = {}
    for i = 1, 10 do
        local y = -66 - (i - 1) * 32
        local num = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        num:SetPoint("TOPLEFT", 14, y - 5)
        num:SetText(tostring(i) .. ".")
        if ns.TrackFont then ns.TrackFont(num, "message") end

        local edit = CreateFrame("EditBox", nil, win)
        edit:SetFontObject("GameFontHighlight")
        edit:SetAutoFocus(false)
        edit:SetHeight(24)
        edit:SetPoint("TOPLEFT", 36, y)
        edit:SetPoint("TOPRIGHT", -14, y)
        edit:SetMaxLetters(120)
        if edit.SetTextInsets then edit:SetTextInsets(6, 6, 0, 0) end
        if ns.TrackEdit then ns.TrackEdit(edit) end
        edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        quickEdits[i] = edit
    end

    local save = makeSmallButton(win, L("Save"), 96, function()
        local list = {}
        for i = 1, #quickEdits do
            list[#list + 1] = quickEdits[i]:GetText()
        end
        if ns.SetQuickReplies then
            ns.SetQuickReplies(list)
        end
        fillQuickEditor()
        win:Hide()
    end)
    save:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -14, 14)

    local reset = makeSmallButton(win, L("Reset to defaults"), 170, function()
        local defaults = ns.DefaultQuickReplies and ns.DefaultQuickReplies() or {}
        for i = 1, #quickEdits do
            quickEdits[i]:SetText(defaults[i] or "")
            quickEdits[i]:SetCursorPosition(0)
        end
    end)
    reset:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 14, 14)

    if ns.PaintWindow then
        ns.PaintWindow(win)
    end
    quickFrame = win
    return win
end

function ns.OpenQuickReplyEditor()
    local win = ensureQuickEditor()
    fillQuickEditor()
    win:Show()
    if win.Raise then
        win:Raise()
    end
end

if ns.Complete then
    function ns.Complete.OpenManager()
        local win = ensureVocabManager()
        refreshVocabManager()
        win:Show()
        if win.Raise then
            win:Raise()
        end
    end
end

ns.InstallOptions()
