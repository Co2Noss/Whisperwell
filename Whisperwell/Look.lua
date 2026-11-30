local _, ns = ...

local ACCENT_R, ACCENT_G, ACCENT_B = 12 / 255, 210 / 255, 157 / 255

ns.fontEntries = {}
ns.editBoxes = {}
ns.buttons = {}
ns.closes = {}
ns.windows = {}
ns.insets = {}
ns.plates = {}

function ns.Accent()
    if ns.UsePalette and ns.UsePalette() and ns.colors and ns.colors.accent then
        local color = ns.colors.accent
        return color[1], color[2], color[3]
    end
    local skin = ns.skin
    if skin and skin.GetAccentColor and skin.IsEnabled and skin.IsEnabled() then
        local r, g, b = skin.GetAccentColor()
        if type(r) == "number" then
            return r, g, b
        end
    end
    return ACCENT_R, ACCENT_G, ACCENT_B
end

function ns.FontPath()
    local key = ns.Setting("font") or "__global"
    local host = ns.Host()
    if key == "__global" or key == "" then
        if ns.UsePalette and ns.UsePalette() and type(ns.themeFont) == "string" and ns.themeFont ~= "" then
            return ns.themeFont
        end
        if host and host.GetFontPath then
            return host.GetFontPath()
        end
        return STANDARD_TEXT_FONT
    end
    if host and host.BuildFontDropdownData then
        local values = host.BuildFontDropdownData()
        local entry = values and values[key]
        if type(entry) == "table" and type(entry.font) == "string" then
            return entry.font
        end
    end
    if host and host.ResolveFontName then
        return host.ResolveFontName(key)
    end
    return STANDARD_TEXT_FONT
end

function ns.OutlineFlag()
    local mode = ns.Setting("outline") or "__global"
    local host = ns.Host()
    if mode == "__global" then
        if host and host.GetFontOutlineFlag then
            return host.GetFontOutlineFlag()
        end
        return ""
    end
    if mode == "none" then
        return ""
    end
    if host and host.OutlineFlagForMode then
        return host.OutlineFlagForMode(mode)
    end
    if mode == "outline" then
        return "OUTLINE"
    end
    if mode == "thick" then
        return "THICKOUTLINE"
    end
    return ""
end

local function setFont(fs, size, flag, path)
    local shadow = flag == ""
    local host = ns.Host()
    local applied = false
    if host and host.SetFontFamily then
        applied = pcall(host.SetFontFamily, fs, path, size, flag, shadow)
    end
    if applied and fs.GetFont and fs:GetFont() then
        return
    end
    if host and host.PrimeFontShadow then
        pcall(host.PrimeFontShadow, fs, shadow)
    end
    if not pcall(fs.SetFont, fs, path, size, flag) then
        pcall(fs.SetFont, fs, STANDARD_TEXT_FONT, size, flag)
    end
end

function ns.ApplyFont(fs, size)
    if not fs or not fs.SetFont then return end
    size = size or ns.Setting("messageSize") or 12
    if size < 8 then size = 8 end
    setFont(fs, size, ns.OutlineFlag() or "", ns.FontPath())
end

function ns.ApplyEditFont(edit)
    if not edit or not edit.SetFont then return end
    local size = ns.Setting("messageSize") or 12
    setFont(edit, size, ns.OutlineFlag() or "", ns.FontPath())
    if edit.SetTextColor then
        edit:SetTextColor(1, 1, 1, 1)
    end
end

function ns.TrackFont(fs, kind)
    ns.fontEntries[#ns.fontEntries + 1] = { fs = fs, kind = kind }
    local size = ns.Setting("messageSize") or 12
    if kind == "name" or kind == "tile" then
        size = ns.Setting("nameSize") or 14
    end
    ns.ApplyFont(fs, size)
end

function ns.TrackEdit(edit)
    ns.editBoxes[#ns.editBoxes + 1] = edit
    ns.ApplyEditFont(edit)
end

function ns.TrackButton(button)
    ns.buttons[#ns.buttons + 1] = button
end

function ns.TrackClose(button)
    ns.closes[#ns.closes + 1] = button
end

function ns.RegisterWindow(frame)
    ns.windows[#ns.windows + 1] = frame
end

function ns.RegisterInset(frame)
    ns.insets[#ns.insets + 1] = frame
end

function ns.RegisterPlate(frame)
    ns.plates[#ns.plates + 1] = frame
end

function ns.ApplyAllFonts()
    local messageSize = ns.Setting("messageSize") or 12
    local nameSize = ns.Setting("nameSize") or 14
    for i = 1, #ns.fontEntries do
        local entry = ns.fontEntries[i]
        local size = messageSize
        if entry.kind == "name" or entry.kind == "tile" then
            size = nameSize
        end
        ns.ApplyFont(entry.fs, size)
    end
    for i = 1, #ns.editBoxes do
        ns.ApplyEditFont(ns.editBoxes[i])
    end
end

function ns.EnsureFill(frame)
    if frame.wwFill then
        return frame.wwFill
    end
    local fill = frame:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(0.05, 0.05, 0.06, 0.94)
    frame.wwFill = fill
    return fill
end

function ns.SkinEnabled()
    local skin = ns.skin
    return skin and skin.IsEnabled and skin.IsEnabled() and true or false
end

local function ensureEdges(frame)
    if frame.wwEdge then
        return
    end
    local function bar()
        local line = frame:CreateTexture(nil, "BORDER")
        line.wwOwn = true
        return line
    end
    local left, right, top, bottom = bar(), bar(), bar(), bar()
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(1)
    right:SetPoint("TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    right:SetWidth(1)
    top:SetPoint("TOPLEFT")
    top:SetPoint("TOPRIGHT")
    top:SetHeight(1)
    bottom:SetPoint("BOTTOMLEFT")
    bottom:SetPoint("BOTTOMRIGHT")
    bottom:SetHeight(1)
    frame.wwEdge = { left, right, top, bottom }
end

local function paintEdges(frame, color)
    ensureEdges(frame)
    for i = 1, 4 do
        local line = frame.wwEdge[i]
        line:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
        line:Show()
    end
end

local function hideEdges(frame)
    if not frame.wwEdge then
        return
    end
    for i = 1, 4 do
        frame.wwEdge[i]:Hide()
    end
end

local function paintFill(frame, color)
    local fill = ns.EnsureFill(frame)
    fill:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    fill:Show()
    return fill
end

local function liftTitle(frame, up)
    if not frame.title then
        return
    end
    if up and not frame.wwTitleHold then
        local hold = CreateFrame("Frame", nil, frame)
        hold:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
        hold:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
        hold:SetHeight(32)
        hold:EnableMouse(false)
        if hold.SetMouseClickEnabled then
            hold:SetMouseClickEnabled(false)
        end
        hold.wwKeep = true
        frame.wwTitleHold = hold
    end
    if not frame.wwTitleHold then
        return
    end
    if up then
        frame.title:SetParent(frame.wwTitleHold)
        frame.wwTitleHold:Show()
        frame.wwTitleHold:SetFrameLevel(frame:GetFrameLevel() + 8)
    else
        frame.title:SetParent(frame)
        frame.wwTitleHold:Hide()
    end
end

local function paintPaletteWindow(frame, colors, name)
    paintFill(frame, colors.bg)
    paintEdges(frame, colors.border)
    if name == "BLIZZARD" then
        local chrome = ns.EnsureChrome(frame)
        if chrome then
            chrome:Show()
        end
        liftTitle(frame, chrome ~= nil)
    else
        if frame.wwChrome then
            frame.wwChrome:Hide()
        end
        liftTitle(frame, false)
    end
    ns.StackChrome(frame)
    if frame.title and frame.title.SetTextColor then
        frame.title:SetTextColor(colors.accent[1], colors.accent[2], colors.accent[3])
    end
    if name ~= "BLIZZARD" and not frame.wwAccent then
        local holder = CreateFrame("Frame", nil, frame)
        holder:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -2)
        holder:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -2)
        holder:SetHeight(2)
        holder:SetFrameLevel(frame:GetFrameLevel() + 8)
        holder.wwKeep = true
        local line = holder:CreateTexture(nil, "OVERLAY")
        line:SetAllPoints()
        line:SetColorTexture(1, 1, 1, 0.95)
        frame.wwAccent = line
    end
    if frame.wwAccent then
        frame.wwAccent:SetVertexColor(colors.accent[1], colors.accent[2], colors.accent[3])
        frame.wwAccent:SetShown(name ~= "BLIZZARD")
    end
end

local function paintPaletteButton(button, colors)
    paintFill(button, colors.card)
    paintEdges(button, colors.border)
    if button.label then
        button.label:SetAlpha(1)
        button.label:SetTextColor(colors.text[1], colors.text[2], colors.text[3])
    end
    if button.icon then
        button.icon:SetAlpha(1)
        button.icon:Show()
    end
end

function ns.PaintWindow(frame)
    if not frame then return end
    local colors, name = ns.ResolvePalette()
    if name ~= "ELLESMERE" then
        paintPaletteWindow(frame, colors, name)
        return
    end
    hideEdges(frame)
    if frame.wwChrome then
        frame.wwChrome:Hide()
    end
    if frame.wwTitleHold and frame.title then
        frame.title:SetParent(frame)
        frame.wwTitleHold:Hide()
    end
    if frame.title and frame.title.SetTextColor then
        frame.title:SetTextColor(1, 1, 1)
    end
    local skin = ns.skin
    if ns.SkinEnabled() and skin.Shell then
        skin.Shell(frame)
        if frame.wwFill then
            frame.wwFill:Hide()
        end
    else
        ns.EnsureFill(frame):Show()
    end
    if not frame.wwAccent then
        local holder = CreateFrame("Frame", nil, frame)
        holder:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -2)
        holder:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -2)
        holder:SetHeight(2)
        holder:SetFrameLevel(frame:GetFrameLevel() + 8)
        local line = holder:CreateTexture(nil, "OVERLAY")
        line:SetAllPoints()
        line:SetColorTexture(1, 1, 1, 0.95)
        frame.wwAccent = line
    end
    local r, g, b = ns.Accent()
    frame.wwAccent:SetVertexColor(r, g, b)
end

function ns.PaintPlate(frame)
    if not frame then return end
    local colors, name = ns.ResolvePalette()
    if name ~= "ELLESMERE" then
        paintFill(frame, colors.card)
        paintEdges(frame, colors.border)
        return
    end
    hideEdges(frame)
    if ns.SkinEnabled() and ns.skin.Panel then
        ns.skin.Panel(frame)
        if frame.wwFill then
            frame.wwFill:Hide()
        end
    else
        ns.EnsureFill(frame):Show()
    end
end

function ns.SkinEdit(edit)
    if not edit then return end
    local colors, name = ns.ResolvePalette()
    if name ~= "ELLESMERE" then
        paintFill(edit, colors.panel)
        paintEdges(edit, colors.border)
        return
    end
    hideEdges(edit)
    if edit.wwFill then
        edit.wwFill:Hide()
    end
    if ns.SkinEnabled() and ns.skin.EditBox then
        ns.skin.EditBox(edit, { padInput = true })
        if edit.wwFill then
            edit.wwFill:Hide()
        end
        return
    end
    if not edit.wwFill then
        local fill = edit:CreateTexture(nil, "BACKGROUND")
        fill:SetAllPoints()
        fill:SetColorTexture(0, 0, 0, 0.45)
        edit.wwFill = fill
    end
    edit.wwFill:Show()
end

function ns.SkinButton(button)
    if not button then return end
    local colors, name = ns.ResolvePalette()
    if name ~= "ELLESMERE" then
        paintPaletteButton(button, colors)
        return
    end
    hideEdges(button)
    if button.wwFill then
        button.wwFill:Hide()
    end
    if ns.SkinEnabled() and ns.skin.Button then
        ns.skin.Button(button)
    end
    if button.label then
        button.label:SetAlpha(1)
        button.label:SetTextColor(1, 1, 1)
    end
end

function ns.SkinClose(button)
    if not button then return end
    local colors, name = ns.ResolvePalette()
    if name ~= "ELLESMERE" then
        paintPaletteButton(button, colors)
        return
    end
    hideEdges(button)
    if button.wwFill then
        button.wwFill:Hide()
    end
    if ns.SkinEnabled() and ns.skin.CloseButton then
        ns.skin.CloseButton(button)
    end
end

function ns.PaintInsets()
    local colors, name = ns.ResolvePalette()
    local inset = ns.Setting("look") == "inset"
    for i = 1, #ns.insets do
        local frame = ns.insets[i]
        if name ~= "ELLESMERE" then
            paintFill(frame, colors.panel)
            paintEdges(frame, colors.border)
        elseif ns.SkinEnabled() and ns.skin.Panel then
            hideEdges(frame)
            if not frame.wwPanelDone then
                ns.skin.Panel(frame, inset and { inset = true } or nil)
                frame.wwPanelDone = true
                frame.wwPanelInset = inset
            end
            if frame.wwFill then
                frame.wwFill:Hide()
            end
        else
            hideEdges(frame)
            local fill = ns.EnsureFill(frame)
            if inset then
                fill:SetColorTexture(0.02, 0.02, 0.025, 0.9)
            else
                fill:SetColorTexture(0.05, 0.05, 0.06, 0.5)
            end
            fill:Show()
        end
        if not frame.wwShade then
            local holder = CreateFrame("Frame", nil, frame)
            holder:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
            holder:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
            holder:SetFrameLevel(frame:GetFrameLevel() + 1)
            local shade = holder:CreateTexture(nil, "BACKGROUND")
            shade:SetAllPoints()
            shade:SetColorTexture(0, 0, 0, 0.28)
            frame.wwShade = shade
        end
        frame.wwShade:SetShown(inset and not frame.wwPanelInset)
    end
end

function ns.Restyle()
    ns.ApplyAllFonts()
    for i = 1, #ns.windows do
        ns.PaintWindow(ns.windows[i])
    end
    ns.PaintInsets()
    for i = 1, #ns.plates do
        ns.PaintPlate(ns.plates[i])
    end
    for i = 1, #ns.editBoxes do
        ns.SkinEdit(ns.editBoxes[i])
    end
    for i = 1, #ns.buttons do
        ns.SkinButton(ns.buttons[i])
    end
    for i = 1, #ns.closes do
        local button = ns.closes[i]
        ns.SkinClose(button)
        if button.label then
            if ns.UsePalette and ns.UsePalette() and ns.colors and ns.colors.text then
                local text = ns.colors.text
                button.label:SetAlpha(1)
                button.label:SetTextColor(text[1], text[2], text[3])
            else
                button.label:SetTextColor(1, 1, 1)
                button.label:SetAlpha(ns.SkinEnabled() and 0 or 1)
            end
        end
    end
end

function ns.Pad()
    local look = ns.Setting("look")
    if look == "soft" then return 14 end
    if look == "compact" then return 4 end
    return 8
end

function ns.TileSize()
    if ns.Setting("look") == "compact" then
        return 26
    end
    return 34
end

function ns.BodyColor()
    if ns.Setting("look") == "soft" then
        return 0.70, 0.72, 0.74
    end
    return 0.92, 0.92, 0.93
end

function ns.NameColor(c, mine)
    if mine then
        return ns.Accent()
    end
    if c and c.class then
        return ns.ClassColor(c.class)
    end
    return 1, 1, 1
end

function ns.Hex(r, g, b)
    r = math.floor((r or 1) * 255 + 0.5)
    g = math.floor((g or 1) * 255 + 0.5)
    b = math.floor((b or 1) * 255 + 0.5)
    if r < 0 then r = 0 elseif r > 255 then r = 255 end
    if g < 0 then g = 0 elseif g > 255 then g = 255 end
    if b < 0 then b = 0 elseif b > 255 then b = 255 end
    return string.format("%02x%02x%02x", r, g, b)
end

function ns.InstallSkin()
    if ns.skinInstalled or not ns.ChatReady() then
        return
    end
    local host = ns.Host()
    if not (host and host.RegisterSkin) then
        return
    end
    ns.skinInstalled = true
    host.RegisterSkin("Whisperwell", function(S)
        ns.skin = S
        if S.OnLooksChanged then
            S.OnLooksChanged(function()
                ns.Fire(nil, "settings")
            end)
        end
        ns.Restyle()
    end)
end

ns.InstallSkin()
