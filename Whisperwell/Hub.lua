local _, ns = ...

ns.Hub = {}

local frame, list, search, thread, empty, clearBtn
local rows = {}
local picked
local confirmClear = 0
local solos = {}
local titleSolo
local LOGO = "Interface\\AddOns\\Whisperwell\\Media\\logo.png"
local nextBand = 40
local topWin

local function isControl(frame)
    return frame:IsObjectType("Button")
        or frame:IsObjectType("EditBox")
        or frame:IsObjectType("Slider")
        or frame:IsObjectType("ScrollFrame")
        or frame:IsObjectType("ScrollingMessageFrame")
end

local function setTreeLevel(root, level, flat)
    if root:IsObjectType("ScrollFrame") then
        root:SetFrameLevel(level)
        local kids = { root:GetChildren() }
        for i = 1, #kids do
            setTreeLevel(kids[i], level + 1, false)
        end
        return
    end
    root:SetFrameLevel(level)
    local kids = { root:GetChildren() }
    for i = 1, #kids do
        local kid = kids[i]
        if flat or not isControl(kid) then
            setTreeLevel(kid, level, flat)
        else
            setTreeLevel(kid, level + 1, false)
        end
    end
    if not flat and (root:IsObjectType("Button") or root:IsObjectType("EditBox")) then
        if root.EnableMouse then root:EnableMouse(true) end
        if root.EnableMouseMotion then root:EnableMouseMotion(true) end
        for i = 1, #kids do
            local kid = kids[i]
            if not isControl(kid) then
                kid:SetFrameLevel(level)
                if kid.EnableMouse then kid:EnableMouse(false) end
                if kid.EnableMouseMotion then kid:EnableMouseMotion(false) end
            end
        end
    end
end

local function raiseWindow(win)
    if topWin == win then return end
    topWin = win
    nextBand = nextBand + 20
    if nextBand > 9000 then
        nextBand = 40
    end
    setTreeLevel(win, nextBand)
    if win.wwReflow then
        win.wwReflow()
    end
end

local function watchClicks(win, node)
    node:HookScript("OnMouseDown", function()
        if topWin == win then return end
        C_Timer.After(0, function()
            raiseWindow(win)
        end)
    end)
    local kids = { node:GetChildren() }
    for i = 1, #kids do
        watchClicks(win, kids[i])
    end
end

local function clamp(n, lo, hi, fallback)
    if type(n) ~= "number" then n = fallback end
    if n < lo then n = lo end
    if n > hi then n = hi end
    return n
end

local function separate()
    return ns.Setting("windows") == "separate"
end

local function makeLogo(parent)
    local plate = CreateFrame("Frame", nil, parent)
    plate:SetSize(22, 22)
    local bg = plate:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.08, 0.08, 0.09, 0.95)
    local tex = plate:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 2, -2)
    tex:SetPoint("BOTTOMRIGHT", -2, 2)
    tex:SetTexture(LOGO)
    return plate
end

local function query()
    if not search then return "" end
    local text = search:GetText() or ""
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    return string.lower(text)
end

local function lineHit(c, q)
    if q == "" then return nil end
    for i = #c.msgs, 1, -1 do
        local line = c.msgs[i]
        local text = line and line.text
        if type(text) == "string" and string.find(string.lower(text), q, 1, true) then
            return line
        end
    end
    return nil
end

local function matches(c, q)
    if q == "" then return true end
    local who = string.lower((ns.DisplayName(c) or "") .. " " .. (c.name or "") .. " " .. (c.tag or ""))
    local note = ns.Note(c)
    if type(note) == "string" then
        who = who .. " " .. string.lower(note)
    end
    if string.find(who, q, 1, true) then
        return true
    end
    return lineHit(c, q) ~= nil
end

local function makeRow(parent)
    local button = CreateFrame("Button", nil, parent)
    button:SetHeight(40)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:EnableMouse(true)
    if button.EnableMouseMotion then
        button:EnableMouseMotion(true)
    end
    button:SetFrameLevel(parent:GetFrameLevel() + 1)
    button:EnableMouseWheel(true)
    button:SetScript("OnMouseWheel", function(_, delta)
        if frame and frame.scroll then
            local wheel = frame.scroll:GetScript("OnMouseWheel")
            if wheel then
                wheel(frame.scroll, delta)
            end
        end
    end)
    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, 0)
    button.bg = bg
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("LEFT", button, "LEFT", 8, 0)
    icon:Hide()
    button.icon = icon
    local name = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("TOPLEFT", 8, -4)
    name:SetPoint("RIGHT", button, "RIGHT", -36, 0)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    button.name = name
    ns.TrackFont(name, "name")
    local sub = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    sub:SetPoint("BOTTOMLEFT", 8, 4)
    sub:SetPoint("RIGHT", button, "RIGHT", -8, 0)
    sub:SetJustifyH("LEFT")
    sub:SetWordWrap(false)
    button.sub = sub
    ns.TrackFont(sub, "message")
    local pin = button:CreateTexture(nil, "ARTWORK")
    pin:SetSize(14, 14)
    pin:SetPoint("RIGHT", button, "RIGHT", -8, 0)
    pin:Hide()
    button.pin = pin
    local badge = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    badge:SetPoint("TOPRIGHT", -6, -4)
    button.badge = badge
    ns.TrackFont(badge, "message")
    button:SetScript("OnClick", function(self, mouseButton)
        if not self.convo then return end
        if mouseButton == "RightButton" then
            ns.OpenMenu(self, self.convo)
        else
            picked = self.convo.key
            thread:SetKey(picked)
            ns.Hub.Render()
        end
    end)
    button:SetScript("OnEnter", function(self)
        if self.convo then
            ns.ShowTip(self, self.convo)
        end
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    return button
end

local function place()
    if not frame then return end
    frame:ClearAllPoints()
    local x, y = ns.Setting("hubX"), ns.Setting("hubY")
    if type(x) == "number" and type(y) == "number" then
        frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    end
end

local function saveSpot()
    if not frame then return end
    local cx, cy = frame:GetCenter()
    local ux, uy = UIParent:GetCenter()
    local s, u = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not cx or not ux or not s or not u or u <= 0 then return end
    ns.SetSetting("hubX", cx * s / u - ux, true)
    ns.SetSetting("hubY", cy * s / u - uy, true)
end

local function build()
    frame = CreateFrame("Frame", "WhisperwellHub", UIParent)
    frame:SetSize(640, 440)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:Hide()
    ns.RegisterWindow(frame)

    local logoPlate = makeLogo(frame)
    logoPlate:SetPoint("TOPLEFT", 8, -4)
    frame.logoPlate = logoPlate

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("LEFT", logoPlate, "RIGHT", 6, 0)
    ns.TrackFont(title, "name")
    title:SetText("Whisperwell")
    frame.title = title

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -6, -4)
    close:SetScript("OnClick", function()
        ns.Hub.Close()
    end)
    ns.TrackClose(close)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    closeLabel:SetPoint("CENTER")
    close.label = closeLabel
    ns.TrackFont(closeLabel, "name")
    closeLabel:SetText("x")

    local drag = CreateFrame("Button", nil, frame)
    drag:SetPoint("TOPLEFT", 0, 0)
    drag:SetPoint("TOPRIGHT", close, "TOPLEFT", 0, 0)
    drag:SetHeight(28)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function()
        if InCombatLockdown() then return end
        frame:StartMoving()
    end)
    drag:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        saveSpot()
    end)

    frame:EnableKeyboard(true)
    frame:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" then
            self:SetPropagateKeyboardInput(false)
            ns.Hub.Close()
        else
            self:SetPropagateKeyboardInput(true)
        end
    end)

    local left = CreateFrame("Frame", nil, frame)
    left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -28)
    left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    left:SetWidth(220)
    frame.left = left

    search = CreateFrame("EditBox", nil, left)
    search:SetFontObject("GameFontHighlight")
    search:SetAutoFocus(false)
    search:SetHeight(22)
    search:SetPoint("TOPLEFT", 10, -8)
    search:SetPoint("TOPRIGHT", -10, -8)
    search:SetMaxLetters(64)
    search:SetTextInsets(8, 6, 0, 0)
    local hintHold = CreateFrame("Frame", nil, search)
    hintHold:SetPoint("TOPLEFT", search, "TOPLEFT", 8, 0)
    hintHold:SetPoint("BOTTOMRIGHT", search, "BOTTOMRIGHT", -6, 0)
    hintHold:EnableMouse(false)
    if hintHold.EnableMouseMotion then
        hintHold:EnableMouseMotion(false)
    end
    local hint = hintHold:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    hint:SetAllPoints()
    hint:SetJustifyH("LEFT")
    hint:SetJustifyV("MIDDLE")
    ns.TrackFont(hint, "message")
    hint:SetText("Search")
    hint:SetTextColor(0.75, 0.75, 0.75)
    search.hint = hint
    search.hintHold = hintHold
    local function refreshHint(self)
        self.hint:SetShown((self:GetText() or "") == "")
    end
    search:SetScript("OnTextChanged", function(self)
        refreshHint(self)
        ns.Hub.Render()
    end)
    search:SetScript("OnEditFocusGained", refreshHint)
    search:SetScript("OnEditFocusLost", refreshHint)
    search:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    ns.TrackEdit(search)
    refreshHint(search)

    clearBtn = CreateFrame("Button", nil, left)
    clearBtn:SetHeight(22)
    clearBtn:SetPoint("BOTTOMLEFT", 10, 10)
    clearBtn:SetPoint("BOTTOMRIGHT", -10, 10)
    local clearLabel = clearBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    clearLabel:SetPoint("CENTER")
    clearBtn.label = clearLabel
    ns.TrackFont(clearLabel, "message")
    clearLabel:SetText("Clear all")
    ns.TrackButton(clearBtn)
    clearBtn:SetScript("OnClick", function()
        local now = GetTime()
        if now - confirmClear > 3 then
            confirmClear = now
            clearBtn.label:SetText("Click again")
            C_Timer.After(3, function()
                if clearBtn.label:GetText() == "Click again" then
                    clearBtn.label:SetText("Clear all")
                end
            end)
            return
        end
        confirmClear = 0
        clearBtn.label:SetText("Clear all")
        ns.ForgetLoose()
    end)

    local gear = CreateFrame("Button", nil, left)
    gear:SetSize(22, 22)
    gear:SetPoint("BOTTOMRIGHT", -8, 10)
    local gearBg = gear:CreateTexture(nil, "BACKGROUND")
    gearBg:SetAllPoints()
    gearBg:SetColorTexture(0.1, 0.1, 0.11, 0.95)
    local gearIcon = gear:CreateTexture(nil, "ARTWORK")
    gearIcon:SetSize(16, 16)
    gearIcon:SetPoint("CENTER")
    gearIcon:SetTexture("Interface\\AddOns\\Whisperwell\\Media\\gear.png")
    gear.icon = gearIcon
    gear:SetScript("OnClick", function()
        ns.OpenSettings()
    end)
    gear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Whisperwell settings", 1, 1, 1, 1, true)
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    frame.gear = gear

    local scroll = CreateFrame("ScrollFrame", nil, left)
    scroll:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -6)
    scroll:SetPoint("BOTTOMRIGHT", clearBtn, "TOPRIGHT", 0, 6)
    scroll:EnableMouseWheel(true)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(200, 1)
    child:EnableMouse(false)
    if child.EnableMouseMotion then
        child:EnableMouseMotion(false)
    end
    scroll:SetScrollChild(child)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local nextScroll = self:GetVerticalScroll() - delta * 28
        if nextScroll < 0 then nextScroll = 0 end
        local range = self:GetVerticalScrollRange()
        if nextScroll > range then nextScroll = range end
        self:SetVerticalScroll(nextScroll)
    end)
    list = child
    frame.scroll = scroll

    empty = left:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    empty:SetPoint("CENTER", left, "CENTER", 0, 0)
    empty:SetWidth(180)
    ns.TrackFont(empty, "message")
    empty:SetText("No conversations yet.")

    local right = CreateFrame("Frame", nil, frame)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 1, 0)
    right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    thread = ns.Thread.New(right)

    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(frame:GetFrameLevel() + 20)
    grip:SetScript("OnMouseDown", function(self)
        if InCombatLockdown() then return end
        self:SetScript("OnUpdate", function()
            local scale = UIParent:GetEffectiveScale()
            if not scale or scale <= 0 then return end
            local x, y = GetCursorPosition()
            x, y = x / scale, y / scale
            local leftEdge = frame:GetLeft() or x
            local topEdge = frame:GetTop() or y
            local w = x - leftEdge
            local h = topEdge - y
            if w < 480 then w = 480 end
            if w > 1200 then w = 1200 end
            if h < 320 then h = 320 end
            if h > 900 then h = 900 end
            frame:SetSize(w, h)
        end)
    end)
    grip:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
        ns.SetSetting("hubW", math.floor(frame:GetWidth() + 0.5), true)
        ns.SetSetting("hubH", math.floor(frame:GetHeight() + 0.5))
    end)

    place()
    ns.PaintWindow(frame)
    ns.Restyle()
    frame.wwReflow = function()
        if thread and thread.key then
            thread:Refresh(true)
        end
    end
    watchClicks(frame, frame)
    frame:HookScript("OnShow", function(self)
        raiseWindow(self)
    end)
    raiseWindow(frame)
    ns.Hub.Apply()
end

function ns.Hub.Apply()
    if frame then
        local w = clamp(ns.Setting("hubW"), 480, 1200, 640)
        local h = clamp(ns.Setting("hubH"), 320, 900, 440)
        frame:SetSize(w, h)
        local lw = clamp(ns.Setting("listW"), 140, 420, 220)
        if lw > w - 200 then lw = w - 200 end
        frame.left:SetWidth(lw)
        local logoOn = ns.Setting("showLogo") ~= false
        frame.logoPlate:SetShown(logoOn)
        frame.title:ClearAllPoints()
        if logoOn then
            frame.title:SetPoint("LEFT", frame.logoPlate, "RIGHT", 6, 0)
        else
            frame.title:SetPoint("TOPLEFT", 12, -8)
        end
        local searchOn = ns.Setting("showSearch") ~= false
        local clearOn = ns.Setting("showClear") ~= false
        local gearOn = ns.Setting("showGear") ~= false
        search:SetShown(searchOn)
        clearBtn:SetShown(clearOn)
        frame.gear:SetShown(gearOn)
        clearBtn:ClearAllPoints()
        clearBtn:SetPoint("BOTTOMLEFT", 10, 10)
        if gearOn then
            clearBtn:SetPoint("BOTTOMRIGHT", frame.gear, "BOTTOMLEFT", -6, 0)
        else
            clearBtn:SetPoint("BOTTOMRIGHT", -10, 10)
        end
        frame.scroll:ClearAllPoints()
        if searchOn then
            frame.scroll:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -6)
        else
            frame.scroll:SetPoint("TOPLEFT", frame.left, "TOPLEFT", 10, -8)
        end
        if clearOn then
            frame.scroll:SetPoint("BOTTOMRIGHT", clearBtn, "TOPRIGHT", 0, 6)
        elseif gearOn then
            frame.scroll:SetPoint("BOTTOMRIGHT", frame.gear, "TOPRIGHT", 0, 6)
        else
            frame.scroll:SetPoint("BOTTOMRIGHT", frame.left, "BOTTOMRIGHT", -10, 10)
        end
        place()
    end
    local sw = clamp(ns.Setting("soloW"), 240, 700, 340)
    local sh = clamp(ns.Setting("soloH"), 220, 800, 380)
    for _, solo in pairs(solos) do
        solo.frame:SetSize(sw, sh)
        titleSolo(solo)
    end
end

local function soloPosTable()
    local t = ns.Setting("soloPos")
    if type(t) ~= "table" then
        t = {}
        ns.SetSetting("soloPos", t, true)
    end
    return t
end

local function tipButton(parent, text, width, tip, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, 16)
    local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetAllPoints()
    label:SetJustifyH("CENTER")
    button.label = label
    ns.TrackFont(label, "message")
    label:SetText(text)
    ns.TrackButton(button)
    button:SetScript("OnClick", onClick)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tip, 1, 1, 1, 1, true)
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    return button
end

titleSolo = function(solo)
    local c = ns.Get(solo.key)
    local logoOn = ns.Setting("showLogo") ~= false
    solo.plate:SetShown(logoOn)
    solo.noteBtn:SetShown(c and not c.bn and not c.demo)
    solo.pinBtn.label:SetText(c and c.pinned and "Unpin" or "Pin")
    solo.clearBtn:ClearAllPoints()
    solo.noteBtn:ClearAllPoints()
    solo.pinBtn:ClearAllPoints()
    solo.clearBtn:SetPoint("RIGHT", solo.close, "LEFT", -4, 0)
    if solo.noteBtn:IsShown() then
        solo.noteBtn:SetPoint("RIGHT", solo.clearBtn, "LEFT", -2, 0)
        solo.pinBtn:SetPoint("RIGHT", solo.noteBtn, "LEFT", -2, 0)
    else
        solo.pinBtn:SetPoint("RIGHT", solo.clearBtn, "LEFT", -2, 0)
    end
    solo.name:ClearAllPoints()
    solo.name:SetPoint("RIGHT", solo.pinBtn, "LEFT", -6, 0)
    solo.classIcon:ClearAllPoints()
    if c and ns.ApplyClassIcon(solo.classIcon, c.class) then
        if logoOn then
            solo.classIcon:SetPoint("LEFT", solo.plate, "RIGHT", 6, 0)
        else
            solo.classIcon:SetPoint("TOPLEFT", solo.frame, "TOPLEFT", 10, -6)
        end
        solo.name:SetPoint("LEFT", solo.classIcon, "RIGHT", 6, 0)
    else
        solo.classIcon:Hide()
        if logoOn then
            solo.name:SetPoint("LEFT", solo.plate, "RIGHT", 6, 0)
        else
            solo.name:SetPoint("LEFT", solo.frame, "TOPLEFT", 12, -15)
        end
    end
    solo.name:SetText(c and ns.DisplayName(c) or "Whisperwell")
    local r, g, b = ns.NameColor(c, false)
    solo.name:SetTextColor(r, g, b)
end

local function ensureSolo(key)
    local solo = solos[key]
    if solo then return solo end
    local win = CreateFrame("Frame", nil, UIParent)
    win:SetSize(340, 380)
    win:SetFrameStrata("HIGH")
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:Hide()
    ns.RegisterWindow(win)
    local plate = makeLogo(win)
    plate:SetPoint("TOPLEFT", 8, -4)
    local classIcon = win:CreateTexture(nil, "ARTWORK")
    classIcon:SetSize(18, 18)
    classIcon:Hide()
    local name = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    ns.TrackFont(name, "name")
    local close = CreateFrame("Button", nil, win)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -6, -4)
    close:SetScript("OnClick", function()
        win:Hide()
        if ns.Side and ns.Side.Refresh then ns.Side.Refresh() end
    end)
    close:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Close this window. The conversation stays on the strip.", 1, 1, 1, 1, true)
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    close:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    ns.TrackClose(close)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    closeLabel:SetPoint("CENTER")
    close.label = closeLabel
    ns.TrackFont(closeLabel, "name")
    closeLabel:SetText("x")
    local clearB = tipButton(win, "Clear", 40, "Deletes this conversation.", function()
        local c = ns.Get(key)
        if c then ns.Forget(c) end
    end)
    local noteB = tipButton(win, "Note", 36, "A private reminder. Only you see it.", function()
        local c = ns.Get(key)
        if c then ns.PromptNote(c) end
    end)
    local pinB = tipButton(win, "Pin", 44, "Keeps this conversation when older ones are removed.", function()
        local c = ns.Get(key)
        if c then ns.Pin(c, not c.pinned) end
    end)
    local drag = CreateFrame("Button", nil, win)
    drag:SetPoint("TOPLEFT", 0, 0)
    drag:SetPoint("TOPRIGHT", pinB, "TOPLEFT", 0, 0)
    drag:SetHeight(28)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function()
        if InCombatLockdown() then return end
        win:StartMoving()
    end)
    drag:SetScript("OnDragStop", function()
        win:StopMovingOrSizing()
        local cx, cy = win:GetCenter()
        local ux, uy = UIParent:GetCenter()
        local s, u = win:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if not cx or not ux or not s or not u or u <= 0 then return end
        local spots = soloPosTable()
        spots[key] = { x = cx * s / u - ux, y = cy * s / u - uy }
    end)
    win:EnableKeyboard(true)
    win:SetScript("OnKeyDown", function(self, pressed)
        if pressed == "ESCAPE" then
            self:SetPropagateKeyboardInput(false)
            self:Hide()
            if ns.Side and ns.Side.Refresh then ns.Side.Refresh() end
        else
            self:SetPropagateKeyboardInput(true)
        end
    end)
    local body = CreateFrame("Frame", nil, win)
    body:SetPoint("TOPLEFT", win, "TOPLEFT", 0, -28)
    body:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, 0)
    local grip = CreateFrame("Button", nil, win)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(win:GetFrameLevel() + 20)
    grip:SetScript("OnMouseDown", function(self)
        if InCombatLockdown() then return end
        self:SetScript("OnUpdate", function()
            local scale = UIParent:GetEffectiveScale()
            if not scale or scale <= 0 then return end
            local x, y = GetCursorPosition()
            x, y = x / scale, y / scale
            local leftEdge = win:GetLeft() or x
            local topEdge = win:GetTop() or y
            local w = x - leftEdge
            local h = topEdge - y
            if w < 240 then w = 240 end
            if w > 700 then w = 700 end
            if h < 220 then h = 220 end
            if h > 800 then h = 800 end
            win:SetSize(w, h)
        end)
    end)
    grip:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
        ns.SetSetting("soloW", math.floor(win:GetWidth() + 0.5), true)
        ns.SetSetting("soloH", math.floor(win:GetHeight() + 0.5))
    end)
    solo = {
        frame = win,
        plate = plate,
        classIcon = classIcon,
        name = name,
        close = close,
        pinBtn = pinB,
        noteBtn = noteB,
        clearBtn = clearB,
        key = key,
        thread = ns.Thread.New(body, false, true),
    }
    solos[key] = solo
    ns.PaintWindow(win)
    ns.Restyle()
    win.wwReflow = function()
        local item = solos[key]
        if item and item.thread and item.thread.key then
            item.thread:Refresh(true)
        end
    end
    watchClicks(win, win)
    win:HookScript("OnShow", function(self)
        raiseWindow(self)
        local item = solos[key]
        if item and item.thread and item.thread.key then
            item.thread:Refresh(true)
        end
    end)
    raiseWindow(win)
    return solo
end

local function placeSolo(solo)
    local win = solo.frame
    win:ClearAllPoints()
    local spots = soloPosTable()
    local spot = spots[solo.key]
    if type(spot) == "table" and type(spot.x) == "number" and type(spot.y) == "number" then
        win:SetPoint("CENTER", UIParent, "CENTER", spot.x, spot.y)
        return
    end
    local n = 0
    for other, item in pairs(solos) do
        if other ~= solo.key and item.frame:IsShown() then
            n = n + 1
        end
    end
    win:SetPoint("CENTER", UIParent, "CENTER", 24 * n, 40 - 24 * n)
end

function ns.Hub.CloseSolos()
    for _, solo in pairs(solos) do
        solo.frame:Hide()
    end
end

function ns.Hub.CloseOne(key)
    local solo = key and solos[key]
    if solo then
        solo.frame:Hide()
    end
    if ns.Side and ns.Side.Refresh then
        ns.Side.Refresh()
    end
end

function ns.Hub.OneShowing(key)
    return frame and frame:IsShown() and picked == key and true or false
end

function ns.Hub.OpenOne(key)
    if not key or not ns.Get(key) then return end
    if not frame then build() end
    ns.Hub.Apply()
    place()
    frame:Show()
    raiseWindow(frame)
    picked = key
    thread:SetKey(picked)
    ns.Hub.Render()
    if ns.Side and ns.Side.Refresh then ns.Side.Refresh() end
end

function ns.Hub.SoloShowing(key)
    local solo = key and solos[key]
    return solo and solo.frame:IsShown() and true or false
end

function ns.Hub.OpenSolo(key)
    if not key or not ns.Get(key) then return end
    local solo = ensureSolo(key)
    ns.Hub.Apply()
    if not solo.frame:IsShown() then
        placeSolo(solo)
    end
    solo.frame:Show()
    raiseWindow(solo.frame)
    solo.thread:SetKey(key)
    titleSolo(solo)
    if ns.Side and ns.Side.Refresh then ns.Side.Refresh() end
end

function ns.Hub.Showing(key)
    if separate() then
        local solo = key and solos[key]
        return solo and solo.frame:IsShown() and true or false
    end
    return frame and frame:IsShown() and picked == key
end

function ns.Hub.Render()
    if not frame or not frame:IsShown() then return end
    local q = query()
    local source = ns.List()
    local visible = {}
    for i = 1, #source do
        if matches(source[i], q) then
            visible[#visible + 1] = source[i]
        end
    end
    if picked and not ns.Get(picked) then
        picked = visible[1] and visible[1].key or nil
        thread:SetKey(picked)
    end
    while #rows < #visible do
        rows[#rows + 1] = makeRow(list)
    end
    for i = 1, #rows do
        local button = rows[i]
        local c = visible[i]
        if not c then
            button:Hide()
            button.convo = nil
        else
            button.convo = c
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -((i - 1) * 40))
            button:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, -((i - 1) * 40))
            local indent = 8
            if ns.ApplyClassIcon(button.icon, c.class) then
                button.icon:SetSize(18, 18)
                indent = 32
            end
            button.name:ClearAllPoints()
            button.name:SetPoint("TOPLEFT", indent, -4)
            local pinned = c.pinned and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Waypoint-MapPin-Untracked")
            if pinned then
                button.pin:SetAtlas("Waypoint-MapPin-Untracked", false)
                button.pin:SetSize(14, 14)
                button.pin:SetVertexColor(0.96, 0.8, 0.28)
                button.pin:Show()
            else
                button.pin:Hide()
            end
            local edge = pinned and 28 or 8
            button.name:SetPoint("RIGHT", button, "RIGHT", -36, 0)
            button.sub:ClearAllPoints()
            button.sub:SetPoint("BOTTOMLEFT", indent, 4)
            button.sub:SetPoint("RIGHT", button, "RIGHT", -edge, 0)
            button.name:SetText(ns.DisplayName(c))
            button.name:SetTextColor(ns.NameColor(c, false))
            local last = lineHit(c, q) or c.msgs[#c.msgs]
            local sub = last and last.text or ""
            if last and last.me then
                sub = "You: " .. sub
            end
            button.sub:SetText(sub)
            local br, bg, bb = ns.BodyColor()
            button.sub:SetTextColor(br, bg, bb)
            if (c.unread or 0) > 0 then
                button.badge:SetText(tostring(c.unread))
                local ur, ug, ub
                if ns.Setting("look") == "class" then
                    ur, ug, ub = ns.ClassColor(c.class)
                else
                    ur, ug, ub = ns.Accent()
                end
                button.badge:SetTextColor(ur, ug, ub)
                button.badge:Show()
            else
                button.badge:Hide()
            end
            if c.key == picked then
                local r, g, b = ns.Accent()
                button.bg:SetColorTexture(r, g, b, 0.18)
            else
                button.bg:SetColorTexture(1, 1, 1, 0.04)
            end
            button:SetFrameLevel(list:GetFrameLevel() + 1)
            button:Show()
        end
    end
    local scrollWidth = frame.scroll:GetWidth()
    if type(scrollWidth) == "number" and scrollWidth > 1 then
        list:SetWidth(scrollWidth)
    end
    list:SetHeight(math.max(1, #visible * 40))
    empty:SetShown(#visible == 0)
    empty:SetText(q ~= "" and "No conversations match." or "No conversations yet.")
end

function ns.Hub.Focus(key)
    if InCombatLockdown() then return end
    if not key or not ns.Get(key) then return end
    if separate() then
        local solo = ensureSolo(key)
        ns.Hub.Apply()
        if not solo.frame:IsShown() then
            placeSolo(solo)
        end
        solo.frame:Show()
        raiseWindow(solo.frame)
        solo.thread:SetKey(key)
        titleSolo(solo)
        if ns.Side and ns.Side.Refresh then ns.Side.Refresh() end
        return
    end
    if not frame then build() end
    ns.Hub.Apply()
    place()
    frame:Show()
    raiseWindow(frame)
    picked = key
    thread:SetKey(picked)
    ns.Hub.Render()
end

function ns.Hub.Open(key)
    if separate() then
        local listNow = ns.List()
        local which = key or (listNow[1] and listNow[1].key)
        if not which then return end
        local solo = ensureSolo(which)
        ns.Hub.Apply()
        placeSolo(solo)
        solo.frame:Show()
        solo.thread:SetKey(which)
        titleSolo(solo)
        if ns.Side and ns.Side.Refresh then ns.Side.Refresh() end
        return
    end
    if not frame then build() end
    ns.Hub.Apply()
    place()
    frame:Show()
    local listNow = ns.List()
    picked = key or picked or (listNow[1] and listNow[1].key)
    thread:SetKey(picked)
    ns.Hub.Render()
end

function ns.Hub.Close()
    if frame then
        frame:Hide()
    end
    if ns.Side and ns.Side.Refresh then
        ns.Side.Refresh()
    end
end

function ns.Hub.Toggle()
    if separate() then
        local any = false
        for _, solo in pairs(solos) do
            if solo.frame:IsShown() then
                any = true
                break
            end
        end
        if any then
            ns.Hub.CloseSolos()
            if ns.Side and ns.Side.Refresh then ns.Side.Refresh() end
        else
            ns.Hub.Open()
        end
        return
    end
    if frame and frame:IsShown() then
        ns.Hub.Close()
    else
        ns.Hub.Open()
    end
end

ns.OnChange(function(key, what)
    if what == "settings" then
        if separate() then
            if frame and frame:IsShown() then
                frame:Hide()
            end
        else
            ns.Hub.CloseSolos()
        end
        ns.Hub.Apply()
    end
    if what == "forget" then
        if key then
            ns.Hub.CloseOne(key)
        else
            ns.Hub.CloseSolos()
        end
    end
    local solo = key and solos[key]
    if solo and solo.frame:IsShown() then
        if not ns.Get(key) then
            solo.frame:Hide()
        else
            solo.thread:Refresh(what == "heard" or what == "sent" or what == "settings")
            titleSolo(solo)
            if what == "heard" or what == "sent" then
                ns.Read(ns.Get(key))
            end
        end
    end
    if not frame or not frame:IsShown() then return end
    if picked and not ns.Get(picked) then
        local listNow = ns.List()
        picked = listNow[1] and listNow[1].key or nil
        thread:SetKey(picked)
    elseif thread and (what == "settings" or key == nil or key == picked) then
        thread:Refresh(what == "heard" or what == "sent")
        if (what == "heard" or what == "sent") and picked then
            ns.Read(ns.Get(picked))
        end
    end
    ns.Hub.Render()
end)

SLASH_WHISPERWELL1 = "/ww"
SLASH_WHISPERWELL2 = "/whisperwell"
SlashCmdList.WHISPERWELL = function(msg)
    if not ns.RequireChat() then
        return
    end
    msg = msg or ""
    local cmd, rest = string.match(msg, "^%s*(%S+)%s*(.-)%s*$")
    if cmd then
        cmd = string.lower(cmd)
    end
    if cmd == "away" then
        if rest and rest ~= "" then
            ns.SetSetting("awayText", rest)
            ns.SetSetting("awayOn", true)
            print("|cff0cd29fWhisperwell:|r Away reply on.")
        else
            local on = not ns.Setting("awayOn")
            ns.SetSetting("awayOn", on)
            print("|cff0cd29fWhisperwell:|r Away reply " .. (on and "on." or "off."))
        end
        return
    end
    if cmd == "demo" then
        local which = rest and string.lower(rest) or ""
        if which == "off" or which == "clear" or which == "stop" then
            if ns.ClearDemo() then
                print("|cff0cd29fWhisperwell:|r Demo cleared.")
            end
        else
            ns.PlayDemo()
        end
        return
    end
    if cmd == "options" or cmd == "config" then
        ns.OpenSettings()
        return
    end
    ns.Hub.Toggle()
end
