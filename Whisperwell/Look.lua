local _, ns = ...

local ACCENT_R, ACCENT_G, ACCENT_B = 12 / 255, 210 / 255, 157 / 255

ns.fontEntries = {}
ns.editBoxes = {}
ns.buttons = {}
ns.closes = {}
ns.windows = {}
ns.insets = {}
ns.plates = {}
ns.rounders = {}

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

-- Window fills, edges, arcs and bands live on a child frame (wwBacking). The
-- EllesmereUI window skin sets every texture its frame owns to alpha 0 on each
-- restyle and window show, so textures on the window itself went see-through.
-- A child frame is not in that list. It sits at the window's own level, so
-- the window's content frames still draw above it.
function ns.EnsureBacking(frame)
    if not frame or not frame.CreateTexture then
        return nil
    end
    if frame.wwBacking then
        return frame.wwBacking
    end
    local backing = CreateFrame("Frame", nil, frame)
    backing:SetAllPoints(frame)
    if frame.GetFrameLevel and backing.SetFrameLevel then
        backing:SetFrameLevel(frame:GetFrameLevel())
    end
    if backing.EnableMouse then
        backing:EnableMouse(false)
    end
    backing.wwKeep = true
    frame.wwBacking = backing
    return backing
end

local function surface(frame)
    return frame.wwBacking or frame
end

function ns.EnsureFill(frame)
    if frame.wwFill then
        return frame.wwFill
    end
    local fill = surface(frame):CreateTexture(nil, "BACKGROUND")
    fill.wwOwn = true
    fill:SetAllPoints()
    fill:SetColorTexture(0.05, 0.05, 0.06, 0.94)
    frame.wwFill = fill
    return fill
end

-- Owned radius for the Ellesmere theme. Other themes stay square.
-- Not read from an Ellesmere profile.
local ROUND = 6
local ROUND_INSET = { 4, 3, 2, 1, 1, 1 }

function ns.CornerRadius()
    if ns.forceRound then
        return ROUND
    end
    if ns.CurrentTheme and ns.CurrentTheme() == "ELLESMERE" then
        return ROUND
    end
    return 0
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
        local line = surface(frame):CreateTexture(nil, "BORDER")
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

local function hideList(list)
    if not list then
        return
    end
    for i = 1, #list do
        list[i]:Hide()
    end
end

local function arcSlot(frame, key, index, layer)
    local list = frame[key]
    if not list then
        list = {}
        frame[key] = list
    end
    local tex = list[index]
    if tex then
        return tex
    end
    tex = surface(frame):CreateTexture(nil, layer)
    tex.wwOwn = true
    list[index] = tex
    return tex
end

local function tint(tex, color)
    tex:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    tex:Show()
end

local function hideArcs(frame)
    hideList(frame.wwArcEdge)
    hideList(frame.wwArcFill)
    if frame.wwBandTop then
        frame.wwBandTop:Hide()
    end
    if frame.wwBandBot then
        frame.wwBandBot:Hide()
    end
end

local function squareEdges(frame)
    local left, right, top, bottom = frame.wwEdge[1], frame.wwEdge[2], frame.wwEdge[3], frame.wwEdge[4]
    left:ClearAllPoints()
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(1)
    right:ClearAllPoints()
    right:SetPoint("TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    right:SetWidth(1)
    top:ClearAllPoints()
    top:SetPoint("TOPLEFT")
    top:SetPoint("TOPRIGHT")
    top:SetHeight(1)
    bottom:ClearAllPoints()
    bottom:SetPoint("BOTTOMLEFT")
    bottom:SetPoint("BOTTOMRIGHT")
    bottom:SetHeight(1)
end

local function roundEdges(frame)
    local inset = ROUND_INSET[1]
    local left, right, top, bottom = frame.wwEdge[1], frame.wwEdge[2], frame.wwEdge[3], frame.wwEdge[4]
    left:ClearAllPoints()
    left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -ROUND)
    left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, ROUND)
    left:SetWidth(1)
    right:ClearAllPoints()
    right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -ROUND)
    right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, ROUND)
    right:SetWidth(1)
    top:ClearAllPoints()
    top:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, 0)
    top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -inset, 0)
    top:SetHeight(1)
    bottom:ClearAllPoints()
    bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", inset, 0)
    bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, 0)
    bottom:SetHeight(1)
    local n = 0
    for row = 2, ROUND do
        local y = row - 1
        local cut = ROUND_INSET[row]
        local span = ROUND - cut - 1
        n = n + 1
        local tl = arcSlot(frame, "wwArcEdge", n, "BORDER")
        tl:ClearAllPoints()
        tl:SetPoint("TOPLEFT", frame, "TOPLEFT", cut, -y)
        tl:SetSize(1, 1)
        n = n + 1
        local tr = arcSlot(frame, "wwArcEdge", n, "BORDER")
        tr:ClearAllPoints()
        tr:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -cut, -y)
        tr:SetSize(1, 1)
        n = n + 1
        local bl = arcSlot(frame, "wwArcEdge", n, "BORDER")
        bl:ClearAllPoints()
        bl:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", cut, y)
        bl:SetSize(1, 1)
        n = n + 1
        local br = arcSlot(frame, "wwArcEdge", n, "BORDER")
        br:ClearAllPoints()
        br:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -cut, y)
        br:SetSize(1, 1)
        if span > 0 then
            local fillN = n
            local ftl = arcSlot(frame, "wwArcFill", fillN - 3, "BACKGROUND")
            ftl:ClearAllPoints()
            ftl:SetPoint("TOPLEFT", frame, "TOPLEFT", cut + 1, -y)
            ftl:SetSize(span, 1)
            local ftr = arcSlot(frame, "wwArcFill", fillN - 2, "BACKGROUND")
            ftr:ClearAllPoints()
            ftr:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -(cut + 1), -y)
            ftr:SetSize(span, 1)
            local fbl = arcSlot(frame, "wwArcFill", fillN - 1, "BACKGROUND")
            fbl:ClearAllPoints()
            fbl:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", cut + 1, y)
            fbl:SetSize(span, 1)
            local fbr = arcSlot(frame, "wwArcFill", fillN, "BACKGROUND")
            fbr:ClearAllPoints()
            fbr:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(cut + 1), y)
            fbr:SetSize(span, 1)
        end
    end
end

local function paintArcFill(frame, color)
    local arcs = frame.wwArcFill
    if not arcs then
        return
    end
    for i = 1, #arcs do
        tint(arcs[i], color)
    end
end

local function paintEdges(frame, color)
    ensureEdges(frame)
    local radius = ns.CornerRadius()
    if radius > 0 then
        roundEdges(frame)
        if frame.wwFillColor then
            paintArcFill(frame, frame.wwFillColor)
        end
    else
        squareEdges(frame)
        hideArcs(frame)
    end
    for i = 1, 4 do
        local line = frame.wwEdge[i]
        line:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
        line:Show()
    end
    if radius <= 0 then
        return
    end
    local arcs = frame.wwArcEdge
    if arcs then
        for i = 1, #arcs do
            tint(arcs[i], color)
        end
    end
end

local function hideEdges(frame)
    hideArcs(frame)
    if not frame.wwEdge then
        return
    end
    for i = 1, 4 do
        frame.wwEdge[i]:Hide()
    end
end

local function ensureBands(frame)
    if frame.wwBandTop then
        return
    end
    local top = surface(frame):CreateTexture(nil, "BACKGROUND")
    top.wwOwn = true
    local bottom = surface(frame):CreateTexture(nil, "BACKGROUND")
    bottom.wwOwn = true
    frame.wwBandTop = top
    frame.wwBandBot = bottom
end

local function paintFill(frame, color)
    local fill = ns.EnsureFill(frame)
    frame.wwFillColor = color
    fill:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    local radius = ns.CornerRadius()
    if radius <= 0 then
        fill:ClearAllPoints()
        fill:SetAllPoints()
        hideArcs(frame)
        fill:Show()
        return fill
    end
    ensureBands(frame)
    fill:ClearAllPoints()
    fill:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -ROUND)
    fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, ROUND)
    fill:Show()
    local top = frame.wwBandTop
    top:ClearAllPoints()
    top:SetPoint("TOPLEFT", frame, "TOPLEFT", ROUND, -1)
    top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -ROUND, -1)
    top:SetHeight(ROUND - 1)
    tint(top, color)
    local bottom = frame.wwBandBot
    bottom:ClearAllPoints()
    bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", ROUND, 1)
    bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -ROUND, 1)
    bottom:SetHeight(ROUND - 1)
    tint(bottom, color)
    paintArcFill(frame, color)
    return fill
end

local function quietForeignBackground(frame)
    if not frame.GetRegions or not frame.GetObjectType then
        return
    end
    local regions = { frame:GetRegions() }
    for i = 1, #regions do
        local region = regions[i]
        if type(region) == "table" and region.GetObjectType and region.GetDrawLayer and region.wwOwn ~= true then
            local kind = region:GetObjectType()
            local layer = region:GetDrawLayer()
            if kind == "Texture" and layer == "BACKGROUND" and region.Hide then
                region:Hide()
            end
        end
    end
end

local function watchQuiet(frame)
    if frame.wwQuietHook or not frame.HookScript then
        return
    end
    frame.wwQuietHook = true
    frame:HookScript("OnSizeChanged", function(self)
        if ns.CornerRadius() > 0 then
            quietForeignBackground(self)
        end
    end)
end

function ns.PaintRounded(frame, fill, edge)
    if not frame then
        return
    end
    paintFill(frame, fill)
    if ns.CornerRadius() > 0 then
        paintEdges(frame, edge or fill)
    else
        hideEdges(frame)
    end
end

-- One frame, Ellesmere palette and radius, even when the active theme is square.
-- The flag is only set for this call so other frames stay on CornerRadius.
function ns.PaintEllesmere(frame)
    local palette = ns.palettes and ns.palettes.ELLESMERE
    if not frame or not palette then
        return
    end
    ns.forceRound = true
    local ok, err = pcall(ns.PaintRounded, frame, palette.panel, palette.accent)
    ns.forceRound = false
    if not ok then
        error(err, 0)
    end
end

function ns.RegisterRound(frame, fill, edge)
    frame.wwRoundFill = fill
    frame.wwRoundEdge = edge
    ns.rounders[#ns.rounders + 1] = frame
    ns.PaintRounded(frame, fill, edge)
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

-- Blizzard DefaultPanel / Dialog border sits on the outer edge; content and
-- our 1px edges must stay inside or the left list bleeds under the gold trim.
local CHROME_PAD = 8

local function hideCloseCandidate(btn, keep)
    -- Mock frames may __index stub missing fields as functions — require a table.
    if type(btn) ~= "table" or btn == keep or type(rawget(btn, "Hide") or btn.Hide) ~= "function" then
        return
    end
    btn:Hide()
    if type(btn.EnableMouse) == "function" then
        btn:EnableMouse(false)
    end
end

local function closeField(root, key)
    if type(root) ~= "table" then
        return nil
    end
    local v = rawget(root, key)
    if type(v) == "table" then
        return v
    end
    return nil
end

-- EllesmereUI Shell and DefaultPanelTemplate can inject UIPanelCloseButton
-- (red X). That survives theme switches. Keep Whisperwell's wwClose only.
function ns.HideForeignCloseButtons(frame, keep)
    if type(frame) ~= "table" then
        return
    end
    keep = keep or rawget(frame, "wwClose")
    if type(keep) == "table" and type(keep.Show) == "function" then
        keep:Show()
        if type(keep.EnableMouse) == "function" then
            keep:EnableMouse(true)
        end
    end
    local named = {
        closeField(frame, "CloseButton"),
        closeField(frame, "closeButton"),
        closeField(frame, "TitleCloseButton"),
        closeField(frame, "titleCloseButton"),
    }
    for i = 1, #named do
        hideCloseCandidate(named[i], keep)
    end
    local function looksLikePanelClose(btn)
        if type(btn) ~= "table" or btn == keep then
            return false
        end
        local name = btn.GetName and btn:GetName() or ""
        if type(name) == "string" and name ~= "" and string.find(string.lower(name), "close", 1, true) then
            return true
        end
        -- Anonymous UIPanelCloseButton often has a NormalTexture atlas/path.
        if type(btn.GetNormalTexture) == "function" then
            local ok, tex = pcall(btn.GetNormalTexture, btn)
            if ok and type(tex) == "table" and type(tex.GetTexture) == "function" then
                local okPath, path = pcall(tex.GetTexture, tex)
                if okPath and type(path) == "string" and (
                    string.find(string.lower(path), "uipanel", 1, true)
                    or string.find(string.lower(path), "closebutton", 1, true)
                    or string.find(string.lower(path), "redx", 1, true)
                ) then
                    return true
                end
            end
        end
        if type(btn.GetNormalAtlas) == "function" then
            local ok, atlas = pcall(btn.GetNormalAtlas, btn)
            if ok and type(atlas) == "string" and string.find(string.lower(atlas), "close", 1, true) then
                return true
            end
        end
        return false
    end
    local function walk(root, depth)
        if type(root) ~= "table" or (depth or 0) > 5 then
            return
        end
        hideCloseCandidate(closeField(root, "CloseButton"), keep)
        hideCloseCandidate(closeField(root, "closeButton"), keep)
        if type(root.GetChildren) ~= "function" then
            return
        end
        local okKids, kids = pcall(function()
            return { root:GetChildren() }
        end)
        if not okKids or type(kids) ~= "table" then
            return
        end
        for i = 1, #kids do
            local kid = kids[i]
            if type(kid) == "table" and kid ~= keep then
                local isBtn = kid.IsObjectType and kid:IsObjectType("Button")
                if isBtn and looksLikePanelClose(kid) then
                    hideCloseCandidate(kid, keep)
                end
                walk(kid, (depth or 0) + 1)
            end
        end
    end
    walk(frame, 0)
    local chrome = rawget(frame, "wwChrome")
    if type(chrome) == "table" then
        walk(chrome, 0)
    end
end

local function applyChromePad(frame, pad)
    if type(pad) ~= "number" then
        pad = 0
    end
    local fill = frame.wwFill
    if fill and fill.ClearAllPoints then
        fill:ClearAllPoints()
        if pad > 0 then
            fill:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -pad)
            fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -pad, pad)
        else
            fill:SetAllPoints()
        end
    end
    if frame.left and frame.left.ClearAllPoints then
        frame.left:ClearAllPoints()
        frame.left:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -28)
        frame.left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", pad, pad)
    end
    if frame.right and frame.right.ClearAllPoints and frame.left then
        frame.right:ClearAllPoints()
        frame.right:SetPoint("TOPLEFT", frame.left, "TOPRIGHT", 0, 0)
        frame.right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -pad, pad)
    end
    if frame.wwBody and frame.wwBody.ClearAllPoints then
        frame.wwBody:ClearAllPoints()
        frame.wwBody:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -28)
        frame.wwBody:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -pad, pad)
    end
end

local function paintPaletteWindow(frame, colors, name)
    paintFill(frame, colors.bg)
    if name == "BLIZZARD" then
        local chrome = ns.EnsureChrome(frame)
        if chrome then
            chrome:Show()
            -- NineSlice supplies the border; our 1px edges fight it on the left.
            hideEdges(frame)
            applyChromePad(frame, CHROME_PAD)
            liftTitle(frame, true)
            ns.HideForeignCloseButtons(frame, frame.wwClose)
        else
            paintEdges(frame, colors.border)
            applyChromePad(frame, 0)
            liftTitle(frame, false)
        end
    else
        paintEdges(frame, colors.border)
        if frame.wwChrome then
            frame.wwChrome:Hide()
        end
        applyChromePad(frame, 0)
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
        local lvl = frame:GetFrameLevel()
        if type(lvl) == "number" then
            holder:SetFrameLevel(lvl + 8)
        end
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
    ns.EnsureBacking(frame)
    local colors, name = ns.ResolvePalette()
    if name ~= "ELLESMERE" then
        paintPaletteWindow(frame, colors, name)
        -- Shell / leftover chrome may still leave a panel CloseButton on
        -- non-Blizzard themes after a theme switch.
        ns.HideForeignCloseButtons(frame, frame.wwClose)
        return
    end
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
        skin.Shell(frame, { noBorder = true })
    end
    paintFill(frame, colors.bg)
    paintEdges(frame, colors.border)
    quietForeignBackground(frame)
    watchQuiet(frame)
    if not frame.wwAccent then
        local holder = CreateFrame("Frame", nil, frame)
        holder:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -2)
        holder:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -2)
        holder:SetHeight(2)
        local lvl = frame:GetFrameLevel()
        if type(lvl) == "number" then
            holder:SetFrameLevel(lvl + 8)
        end
        local line = holder:CreateTexture(nil, "OVERLAY")
        line:SetAllPoints()
        line:SetColorTexture(1, 1, 1, 0.95)
        frame.wwAccent = line
    end
    local r, g, b = ns.Accent()
    frame.wwAccent:SetVertexColor(r, g, b)
    -- EllesmereUI Shell often injects UIPanelCloseButton beside our own "x".
    ns.HideForeignCloseButtons(frame, frame.wwClose)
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
    -- Appearance theme cards paint their own swatches; EUI Button skin would wipe them.
    if button.wwThemeCard then
        return
    end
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
    for i = 1, #ns.rounders do
        local owned = ns.rounders[i]
        if owned and owned.wwRoundFill then
            ns.PaintRounded(owned, owned.wwRoundFill, owned.wwRoundEdge)
        end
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
    -- SkinClose / Shell can re-inject a panel CloseButton after PaintWindow.
    for i = 1, #ns.windows do
        local win = ns.windows[i]
        if win then
            ns.HideForeignCloseButtons(win, win.wwClose)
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

function ns.ParseHexColor(hex)
    if type(hex) ~= "string" then
        return nil
    end
    hex = string.gsub(hex, "^#", "")
    if not string.match(hex, "^%x%x%x%x%x%x$") then
        return nil
    end
    local r = tonumber(string.sub(hex, 1, 2), 16)
    local g = tonumber(string.sub(hex, 3, 4), 16)
    local b = tonumber(string.sub(hex, 5, 6), 16)
    if not r or not g or not b then
        return nil
    end
    return r / 255, g / 255, b / 255
end

-- Optional per-direction body colors (Appearance). Empty settings keep BodyColor().
function ns.MessageBodyColor(mine)
    local key = mine and "msgColorOut" or "msgColorIn"
    local r, g, b = ns.ParseHexColor(ns.Setting(key))
    if r then
        return r, g, b
    end
    return ns.BodyColor()
end

function ns.NameColor(c, mine)
    if mine then
        return ns.Accent()
    end
    local senders = true
    if ns.ColorSenders then
        senders = ns.ColorSenders()
    end
    if senders and c and c.class then
        return ns.ClassColor(c.class)
    end
    return 1, 1, 1
end

local FADE = 0.2
local fadeJobs = {}
local fadeDriver

local function fadeClock()
    if type(GetTime) ~= "function" then
        return 0
    end
    local t = GetTime()
    if type(t) ~= "number" then
        return 0
    end
    return t
end

local function dropFade(frame)
    local i = 1
    while i <= #fadeJobs do
        if fadeJobs[i].frame == frame then
            table.remove(fadeJobs, i)
        else
            i = i + 1
        end
    end
    if #fadeJobs == 0 and fadeDriver then
        fadeDriver:Hide()
    end
end

local function runFades()
    local now = fadeClock()
    local i = 1
    while i <= #fadeJobs do
        local job = fadeJobs[i]
        local p = (now - job.t0) / FADE
        if p < 0 then
            p = 0
        end
        if p > 1 then
            p = 1
        end
        local alpha = job.from + (job.to - job.from) * p
        job.frame:SetAlpha(alpha)
        if p >= 1 then
            if job.hide then
                job.frame:Hide()
                job.frame:SetAlpha(1)
            else
                job.frame:SetAlpha(1)
            end
            local done = job.done
            table.remove(fadeJobs, i)
            if done then
                done()
            end
        else
            i = i + 1
        end
    end
    if #fadeJobs == 0 and fadeDriver then
        fadeDriver:Hide()
    end
end

local function pumpFades()
    if fadeDriver then
        return fadeDriver
    end
    fadeDriver = CreateFrame("Frame")
    fadeDriver:Hide()
    fadeDriver:SetScript("OnUpdate", function()
        runFades()
    end)
    return fadeDriver
end

local function startFade(frame, from, to, hide, done)
    dropFade(frame)
    fadeJobs[#fadeJobs + 1] = {
        frame = frame,
        from = from,
        to = to,
        hide = hide,
        done = done,
        t0 = fadeClock(),
    }
    frame:SetAlpha(from)
    local driver = pumpFades()
    driver:Show()
end

local function shownFrame(frame)
    if not frame.IsShown then
        return true
    end
    if frame:IsShown() then
        return true
    end
    return false
end

local function frameAlpha(frame)
    if not frame.GetAlpha then
        return 1
    end
    local alpha = frame:GetAlpha()
    if type(alpha) ~= "number" then
        return 1
    end
    return alpha
end

function ns.FadeStop(frame)
    if not frame then
        return
    end
    dropFade(frame)
    frame:SetAlpha(1)
end

function ns.FadeShow(frame)
    if not frame then
        return
    end
    if frame.wwKeepVisible then
        dropFade(frame)
        frame:SetAlpha(1)
        frame:Show()
        return
    end
    if not ns.Setting("fade") then
        dropFade(frame)
        frame:SetAlpha(1)
        frame:Show()
        return
    end
    if shownFrame(frame) then
        local alpha = frameAlpha(frame)
        if alpha >= 1 then
            dropFade(frame)
            frame:SetAlpha(1)
            frame:Show()
            return
        end
        startFade(frame, alpha, 1, false, nil)
        return
    end
    frame:Show()
    startFade(frame, 0, 1, false, nil)
end

function ns.FadeHide(frame, done)
    if not frame then
        if done then
            done()
        end
        return
    end
    if frame.wwKeepVisible then
        dropFade(frame)
        frame:SetAlpha(1)
        frame:Show()
        if done then
            done()
        end
        return
    end
    if not ns.Setting("fade") then
        dropFade(frame)
        frame:Hide()
        frame:SetAlpha(1)
        if done then
            done()
        end
        return
    end
    if not shownFrame(frame) then
        dropFade(frame)
        frame:SetAlpha(1)
        if done then
            done()
        end
        return
    end
    startFade(frame, frameAlpha(frame), 0, true, done)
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
    ns.SafeCall("RegisterSkin", host.RegisterSkin, "Whisperwell", function(S)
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
