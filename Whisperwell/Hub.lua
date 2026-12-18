local _, ns = ...

ns.Hub = {}

local frame, list, search, thread, empty, emptyPanel, emptyClearBtn, clearBtn, unreadBtn, requestsBtn, newChatBtn
local newWhisperFrame
local filterMode = "all"
local rows = {}
local picked
local confirmClear = 0
local unreadOnly = false
local solos = {}
local titleSolo, placeSolo
local LOGO = "Interface\\AddOns\\Whisperwell\\Media\\logo-ui.png"
local nextBand = 40
local topWin
local hubDirty = false
local whoFrame, whoRows = nil, {}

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

local raiseSeq = 0

local function raiseWindow(win)
    raiseSeq = raiseSeq + 1
    win.wwRaiseOrder = raiseSeq
    if topWin == win then return end
    topWin = win
    nextBand = nextBand + 20
    if nextBand > 9000 then
        nextBand = 40
    end
    setTreeLevel(win, nextBand)
    if ns.StackChrome then
        ns.StackChrome(win)
    end
    if win.wwReflow then
        win.wwReflow()
    end
end

-- Single UISpecialFrames proxy so Escape closes the one window, or closes separate
-- windows one at a time (most recently focused first), without combat keyboard taint.
local escapeProxy
local syncingEscape = false

local function isWindowOpen(win)
    return win and win:IsShown() and not win.wwClosing
end

local function topSoloWindow()
    local best, bestOrder
    for _, solo in pairs(solos) do
        local win = solo and solo.frame
        if isWindowOpen(win) then
            local order = win.wwRaiseOrder or 0
            if not best or order > bestOrder then
                best = win
                bestOrder = order
            end
        end
    end
    return best
end

local function hasAnyOpenWindow()
    if isWindowOpen(whoFrame) then
        return true
    end
    if isWindowOpen(frame) then
        return true
    end
    if topSoloWindow() then
        return true
    end
    if ns.Side and ns.Side.IsOpen and ns.Side.IsOpen() then
        return true
    end
    return false
end

local function ensureEscapeProxy()
    if escapeProxy then
        return escapeProxy
    end
    escapeProxy = CreateFrame("Frame", "WhisperwellEscapeProxy", UIParent)
    escapeProxy:SetSize(1, 1)
    escapeProxy:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
    if escapeProxy.EnableMouse then escapeProxy:EnableMouse(false) end
    escapeProxy:Hide()
    escapeProxy:SetScript("OnHide", function()
        if syncingEscape then return end
        ns.Hub.CloseTopWindow()
    end)
    if type(UISpecialFrames) == "table" then
        local present = false
        for i = 1, #UISpecialFrames do
            if UISpecialFrames[i] == "WhisperwellEscapeProxy" then
                present = true
                break
            end
        end
        if not present then
            table.insert(UISpecialFrames, "WhisperwellEscapeProxy")
        end
    end
    return escapeProxy
end

function ns.Hub.SyncEscape()
    local proxy = ensureEscapeProxy()
    local want = hasAnyOpenWindow()
    syncingEscape = true
    if want then
        if not proxy:IsShown() then
            proxy:Show()
        end
    else
        if proxy:IsShown() then
            proxy:Hide()
        end
    end
    syncingEscape = false
    if ns.GamePad and ns.GamePad.Sync then
        ns.GamePad.Sync()
    end
end

function ns.Hub.CloseTopWindow()
    if isWindowOpen(whoFrame) then
        whoFrame.wwClosing = true
        ns.FadeHide(whoFrame, function()
            whoFrame.wwClosing = nil
            ns.Hub.SyncEscape()
        end)
        ns.Hub.SyncEscape()
        return true
    end
    if isWindowOpen(frame) then
        frame.wwClosing = true
        ns.Hub.Close()
        ns.Hub.SyncEscape()
        return true
    end
    local best = topSoloWindow()
    if best then
        best.wwClosing = true
        ns.FadeHide(best, function()
            best.wwClosing = nil
            if ns.Side and ns.Side.Refresh then ns.Side.Refresh() end
            ns.Hub.SyncEscape()
        end)
        ns.Hub.SyncEscape()
        return true
    end
    if ns.Side and ns.Side.IsOpen and ns.Side.IsOpen() then
        ns.Side.Close()
        ns.Hub.SyncEscape()
        return true
    end
    ns.Hub.SyncEscape()
    return false
end

local function watchClicks(win, node)
    if node.wwNoClick then return end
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

local function frameCenter(win)
    local cx, cy = win:GetCenter()
    local ux, uy = UIParent:GetCenter()
    local s, u = win:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not cx or not ux or not s or not u or u <= 0 then
        return nil
    end
    return cx * s / u - ux, cy * s / u - uy
end

local function restoreCenter(win, x, y)
    if type(x) ~= "number" or type(y) ~= "number" then
        return
    end
    local s = win.GetEffectiveScale and win:GetEffectiveScale()
    local u = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
    win:ClearAllPoints()
    if s and u and s > 0 and u > 0 then
        win:SetPoint("CENTER", UIParent, "CENTER", x * u / s, y * u / s)
    else
        win:SetPoint("CENTER", UIParent, "CENTER", x, y)
    end
end

local function stopWindowDrag(win)
    local state = win and win.wwDragState
    if not state then return end
    win.wwDragState = nil
    if win.wwDragDriver then
        win.wwDragDriver:SetScript("OnUpdate", nil)
    end
    if state.onStop then
        state.onStop()
    end
end

local function startWindowDrag(win, onStop)
    if not win or InCombatLockdown() then return end
    if win.wwDragState then
        stopWindowDrag(win)
    end
    local cx, cy = win:GetCenter()
    local ux, uy = UIParent:GetCenter()
    local s, u = win:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not cx or not cy or not ux or not uy or not s or not u or s <= 0 or u <= 0 then
        return
    end
    local mx, my = GetCursorPosition()
    if type(mx) ~= "number" or type(my) ~= "number" then
        return
    end
    -- Track in UIParent coordinate space so non-100% scale never causes StartMoving jumps.
    local wx, wy = cx * s / u, cy * s / u
    local offX = wx - (mx / u)
    local offY = wy - (my / u)
    local driver = win.wwDragDriver
    if not driver then
        driver = CreateFrame("Frame", nil, win)
        driver.wwNoClick = true
        win.wwDragDriver = driver
    end
    local state = {
        onStop = onStop,
    }
    win.wwDragState = state
    driver:SetScript("OnUpdate", function()
        if win.wwDragState ~= state then
            driver:SetScript("OnUpdate", nil)
            return
        end
        if InCombatLockdown() or not win:IsShown()
            or (type(IsMouseButtonDown) == "function" and not IsMouseButtonDown("LeftButton")) then
            stopWindowDrag(win)
            return
        end
        local curS, curU = win:GetEffectiveScale(), UIParent:GetEffectiveScale()
        local curUx, curUy = UIParent:GetCenter()
        if not curS or not curU or curS <= 0 or curU <= 0 or not curUx or not curUy then
            return
        end
        local nx, ny = GetCursorPosition()
        if type(nx) ~= "number" or type(ny) ~= "number" then
            return
        end
        local tx = nx / curU + offX
        local ty = ny / curU + offY
        local uiW, uiH = UIParent:GetWidth(), UIParent:GetHeight()
        local winW, winH = win:GetWidth(), win:GetHeight()
        if type(uiW) == "number" and type(uiH) == "number" and uiW > 0 and uiH > 0
            and type(winW) == "number" and type(winH) == "number" then
            local hw = (winW * curS / curU) * 0.5
            local hh = (winH * curS / curU) * 0.5
            if hw * 2 <= uiW then
                if tx < hw then tx = hw elseif tx > uiW - hw then tx = uiW - hw end
            else
                tx = uiW * 0.5
            end
            if hh * 2 <= uiH then
                if ty < hh then ty = hh elseif ty > uiH - hh then ty = uiH - hh end
            else
                ty = uiH * 0.5
            end
        end
        restoreCenter(win, tx - curUx, ty - curUy)
    end)
end

local function wireBodyDrag(win, nodes, onStop)
    for i = 1, #nodes do
        local node = nodes[i]
        if node and node.RegisterForDrag and node.HookScript then
            if node.EnableMouse then
                node:EnableMouse(true)
            end
            node:RegisterForDrag("LeftButton")
            node:HookScript("OnDragStart", function()
                if not ns.Setting("dragAnywhere") or InCombatLockdown() then return end
                startWindowDrag(win, onStop)
            end)
            node:HookScript("OnDragStop", function()
                stopWindowDrag(win)
            end)
        end
    end
end

local function clamp(n, lo, hi, fallback)
    if type(n) ~= "number" then n = fallback end
    if n < lo then n = lo end
    if n > hi then n = hi end
    return n
end

local function listLimit(windowW)
    local maxList = (windowW or 640) - 180
    if maxList > 420 then maxList = 420 end
    if maxList < 56 then maxList = 56 end
    return maxList
end

local function listWidth(windowW)
    local lw = clamp(ns.Setting("listW"), 56, 420, 220)
    local maxList = listLimit(windowW)
    if lw > maxList then lw = maxList end
    return lw
end

local function pinTopLeft(win)
    local s = win:GetEffectiveScale()
    local left, top = win:GetLeft(), win:GetTop()
    if not s or s <= 0 or not left or not top then
        return nil
    end
    win:ClearAllPoints()
    win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    return left, top
end

local function dressGrip(parent, minW, minH, maxW, maxH, onSize, onDone)
    local grip = CreateFrame("Button", nil, parent)
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(parent:GetFrameLevel() + 20)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:RegisterForDrag("LeftButton")
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L("Drag to resize."), 1, 1, 1, 1, true)
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    grip:SetScript("OnDragStart", function(self)
        if InCombatLockdown() then return end
        GameTooltip:Hide()
        local left, top = pinTopLeft(parent)
        if not left then return end
        self:SetScript("OnUpdate", function()
            local s = parent:GetEffectiveScale()
            if not s or s <= 0 then return end
            local x, y = GetCursorPosition()
            x, y = x / s, y / s
            local w = x - left
            local h = top - y
            if w < minW then w = minW end
            if w > maxW then w = maxW end
            if h < minH then h = minH end
            if h > maxH then h = maxH end
            parent:SetSize(w, h)
            if onSize then onSize(w, h) end
        end)
    end)
    grip:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        if onDone then onDone() end
    end)
    parent.wwGrip = grip
    return grip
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
    tex:SetPoint("TOPLEFT", 1, -1)
    tex:SetPoint("BOTTOMRIGHT", -1, 1)
    tex:SetTexture(LOGO)
    return plate
end

-- True when the search row (and so the unread toggle) is on screen.
local function searchVisible()
    if not frame or not frame.left then return false end
    local compact = (frame.left:GetWidth() or 220) < 118
    return (not compact) and ns.Setting("showSearch") ~= false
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
    local rows = ns.ShownLines and ns.ShownLines(c) or nil
    if type(rows) == "table" then
        for i = #rows, 1, -1 do
            local line = rows[i] and rows[i].line
            local text = line and line.text
            if type(text) == "string" and string.find(string.lower(text), q, 1, true) then
                return line
            end
        end
        return nil
    end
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

local function isLive(key)
    local c = key and ns.Get(key)
    return c ~= nil and not c.closed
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
    local char = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    char:SetJustifyH("LEFT")
    char:SetWordWrap(false)
    char:SetTextColor(0.62, 0.62, 0.66)
    char:Hide()
    button.char = char
    ns.TrackFont(char, "message")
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
    local dot = button:CreateTexture(nil, "OVERLAY")
    dot:SetSize(6, 6)
    dot:SetPoint("TOPLEFT", button, "TOPLEFT", 3, -6)
    dot:Hide()
    button.dot = dot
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
    if not frame or frame.wwDragState then return end
    local x, y = ns.Setting("hubX"), ns.Setting("hubY")
    if type(x) == "number" and type(y) == "number" then
        restoreCenter(frame, x, y)
    else
        restoreCenter(frame, 0, 40)
    end
end

local function saveSpot()
    if not frame then return end
    local x, y = frameCenter(frame)
    if not x or not y then return end
    ns.SetSetting("hubX", x, true)
    ns.SetSetting("hubY", y, true)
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

    local versionTag = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    versionTag:SetPoint("LEFT", title, "RIGHT", 6, 0)
    versionTag:SetText("v" .. ns.Version())
    frame.versionTag = versionTag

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
        startWindowDrag(frame, saveSpot)
    end)
    drag:SetScript("OnDragStop", function()
        stopWindowDrag(frame)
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
    search:SetPoint("TOPRIGHT", -74, -8)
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
    hint:SetText(ns.L("Search"))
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

    -- Beside the search box. Lit when the list shows only conversations with unread messages.
    unreadBtn = CreateFrame("Button", nil, left)
    unreadBtn:SetSize(60, 22)
    unreadBtn:SetPoint("TOPRIGHT", -10, -8)
    local unreadLabel = unreadBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    unreadLabel:SetPoint("CENTER")
    unreadBtn.label = unreadLabel
    ns.TrackFont(unreadLabel, "message")
    unreadLabel:SetText(ns.L("Unread"))
    ns.TrackButton(unreadBtn)
    unreadBtn:SetScript("OnClick", function()
        if filterMode == "unread" then
            filterMode = "all"
            unreadOnly = false
        else
            filterMode = "unread"
            unreadOnly = true
        end
        ns.Hub.Render()
    end)
    unreadBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns.L("Show only conversations with unread messages."), 1, 1, 1, 1, true)
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    unreadBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    requestsBtn = CreateFrame("Button", nil, left)
    requestsBtn:SetSize(84, 20)
    requestsBtn:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -4)
    local reqLabel = requestsBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    reqLabel:SetPoint("CENTER")
    requestsBtn.label = reqLabel
    ns.TrackFont(reqLabel, "message")
    reqLabel:SetText(ns.L("Requests"))
    ns.TrackButton(requestsBtn)
    requestsBtn:SetScript("OnClick", function()
        if filterMode == "requests" then
            filterMode = "all"
        else
            filterMode = "requests"
            unreadOnly = false
        end
        ns.Hub.Render()
    end)
    requestsBtn:Hide()

    clearBtn = CreateFrame("Button", nil, left)
    clearBtn:SetHeight(22)
    clearBtn:SetPoint("BOTTOMLEFT", 10, 10)
    clearBtn:SetPoint("BOTTOMRIGHT", -10, 10)
    local clearLabel = clearBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    clearLabel:SetPoint("CENTER")
    clearBtn.label = clearLabel
    ns.TrackFont(clearLabel, "message")
    clearLabel:SetText(ns.L("Clear all"))
    ns.TrackButton(clearBtn)
    clearBtn:SetScript("OnClick", function()
        local now = GetTime()
        if now - confirmClear > 3 then
            confirmClear = now
            clearBtn.label:SetText(ns.L("Click again"))
            C_Timer.After(3, function()
                if clearBtn.label:GetText() == ns.L("Click again") then
                    clearBtn.label:SetText(ns.L("Clear all"))
                end
            end)
            return
        end
        confirmClear = 0
        clearBtn.label:SetText(ns.L("Clear all"))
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
        GameTooltip:SetText(ns.L("Whisperwell settings"), 1, 1, 1, 1, true)
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    frame.gear = gear

    -- Footer left of gear: Clear | + (new whisper) | gear
    newChatBtn = CreateFrame("Button", nil, left)
    frame.newChatBtn = newChatBtn
    newChatBtn:SetSize(22, 22)
    newChatBtn:SetPoint("RIGHT", gear, "LEFT", -6, 0)
    local newChatBg = newChatBtn:CreateTexture(nil, "BACKGROUND")
    newChatBg:SetAllPoints()
    newChatBg:SetColorTexture(0.1, 0.1, 0.11, 0.95)
    local newChatLabel = newChatBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    newChatLabel:SetPoint("CENTER")
    newChatLabel:SetText("+")
    newChatLabel:SetTextColor(0.90, 0.75, 0.44, 1)
    if ns.TrackFont then ns.TrackFont(newChatLabel, "message") end
    if ns.TrackButton then ns.TrackButton(newChatBtn) end
    newChatBtn:SetScript("OnClick", function()
        if ns.Hub.PromptNewWhisper then
            ns.Hub.PromptNewWhisper()
        end
    end)
    newChatBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L("New whisper"), 1, 1, 1, 1, true)
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    newChatBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    clearBtn:SetPoint("BOTTOMRIGHT", newChatBtn, "BOTTOMLEFT", -6, 0)
    local baseLevel = left:GetFrameLevel()
    clearBtn:SetFrameLevel(baseLevel + 2)
    newChatBtn:SetFrameLevel(baseLevel + 4)
    gear:SetFrameLevel(baseLevel + 4)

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

    -- Left list stays blank when there are no conversations. Search-no-match
    -- keeps a short line and Clear search; start actions live on the right pane.
    emptyPanel = CreateFrame("Frame", nil, left)
    emptyPanel:SetPoint("TOPLEFT", left, "TOPLEFT", 8, -40)
    emptyPanel:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -8, 40)
    emptyPanel:Hide()

    empty = emptyPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    empty:SetPoint("TOP", emptyPanel, "TOP", 0, -24)
    empty:SetWidth(160)
    empty:SetJustifyH("CENTER")
    empty:SetWordWrap(true)
    ns.TrackFont(empty, "message")
    empty:SetText("")

    emptyClearBtn = CreateFrame("Button", nil, emptyPanel)
    emptyClearBtn:SetHeight(22)
    emptyClearBtn:SetPoint("TOPLEFT", empty, "BOTTOMLEFT", 0, -10)
    emptyClearBtn:SetPoint("TOPRIGHT", empty, "BOTTOMRIGHT", 0, -10)
    local clearBg = emptyClearBtn:CreateTexture(nil, "BACKGROUND")
    clearBg:SetAllPoints()
    clearBg:SetColorTexture(0.14, 0.16, 0.18, 0.95)
    local clearLbl = emptyClearBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    clearLbl:SetPoint("CENTER")
    clearLbl:SetText(ns.L("Clear search"))
    emptyClearBtn.label = clearLbl
    if ns.TrackFont then ns.TrackFont(clearLbl, "message") end
    if ns.TrackButton then ns.TrackButton(emptyClearBtn) end
    emptyClearBtn:SetScript("OnClick", function()
        if search then
            search:SetText("")
            ns.Hub.Render()
        end
    end)
    emptyClearBtn:Hide()

    local right = CreateFrame("Frame", nil, frame)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    thread = ns.Thread.New(right)
    wireBodyDrag(frame, { frame, left, right, thread.host, thread.log }, saveSpot)

    local split = CreateFrame("Button", nil, frame)
    split:SetWidth(6)
    split:SetPoint("TOP", left, "TOPRIGHT", 0, 0)
    split:SetPoint("BOTTOM", left, "BOTTOMRIGHT", 0, 0)
    split:SetFrameLevel(frame:GetFrameLevel() + 15)
    split:EnableMouse(true)
    local splitLine = split:CreateTexture(nil, "ARTWORK")
    splitLine:SetWidth(2)
    splitLine:SetPoint("TOP", split, "TOP", 0, -8)
    splitLine:SetPoint("BOTTOM", split, "BOTTOM", 0, 8)
    splitLine:SetColorTexture(1, 0.82, 0, 0.45)
    split:SetScript("OnEnter", function(self)
        splitLine:SetColorTexture(1, 0.82, 0, 0.9)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L("Drag to resize the conversation list."), 1, 1, 1, 1, true)
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    split:SetScript("OnLeave", function()
        splitLine:SetColorTexture(1, 0.82, 0, 0.45)
        GameTooltip:Hide()
    end)
    split:SetScript("OnMouseDown", function(self)
        if InCombatLockdown() then return end
        GameTooltip:Hide()
        self:SetScript("OnUpdate", function()
            local scale = frame:GetEffectiveScale()
            if not scale or scale <= 0 then return end
            local x = GetCursorPosition()
            x = x / scale
            local leftEdge = frame:GetLeft() or x
            local w = listWidth(frame:GetWidth() or 640)
            local nextW = x - leftEdge
            local maxList = listLimit(frame:GetWidth() or 640)
            if nextW < 56 then nextW = 56 end
            if nextW > maxList then nextW = maxList end
            if math.abs(nextW - w) < 1 then return end
            ns.SetSetting("listW", math.floor(nextW + 0.5), true)
            left:SetWidth(nextW)
            ns.Hub.Render()
        end)
    end)
    split:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
        ns.SetSetting("listW", math.floor(left:GetWidth() + 0.5), true)
        ns.Hub.Render()
    end)
    frame.wwSplit = split

    dressGrip(frame, 480, 320, 1200, 900, function(w)
        left:SetWidth(listWidth(w))
    end, function()
        local x, y = frameCenter(frame)
        if x then
            ns.SetSetting("hubX", x, true)
            ns.SetSetting("hubY", y, true)
        end
        ns.SetSetting("hubW", math.floor(frame:GetWidth() + 0.5), true)
        ns.SetSetting("hubH", math.floor(frame:GetHeight() + 0.5), true)
        restoreCenter(frame, x, y)
        left:SetWidth(listWidth(frame:GetWidth()))
        if thread and thread.key then
            thread:Refresh(true)
        end
        ns.Hub.Render()
    end)

    place()
    ns.PaintWindow(frame)
    if ns.GamePad and ns.GamePad.RegisterConsolePort then
        ns.GamePad.RegisterConsolePort(frame)
    end
    ns.Restyle()
    frame.wwReflow = function()
        if thread and thread.key then
            thread:Refresh(true)
        end
    end
    watchClicks(frame, frame)
    frame:HookScript("OnShow", function(self)
        self.wwClosing = nil
        raiseWindow(self)
        if hubDirty then
            ns.Hub.Render()
        end
        ns.Hub.SyncEscape()
    end)
    frame:HookScript("OnHide", function(self)
        stopWindowDrag(self)
        self.wwClosing = nil
        ns.Hub.SyncEscape()
    end)
    raiseWindow(frame)
    ns.Hub.Apply()
    ns.Hub.SyncEscape()
end

local function fitList()
    if not frame or not frame.left then
        return
    end
    local left = frame.left
    local w = left:GetWidth() or 220
    local compact = w < 118
    local searchOn = (not compact) and ns.Setting("showSearch") ~= false
    local clearOn = (not compact) and ns.Setting("showClear") ~= false
    local gearOn = ns.Setting("showGear") ~= false
    search:SetShown(searchOn)
    unreadBtn:SetShown(searchOn)
    local hasRequests = false
    if ns.Setting("requestsOn") == true then
        hasRequests = true
    else
        local allList = ns.List()
        for i = 1, #allList do
            if allList[i].request then
                hasRequests = true
                break
            end
        end
    end
    local showReqPill = searchOn and hasRequests
    if requestsBtn then
        requestsBtn:SetShown(showReqPill)
    end
    local pillsOn = showReqPill
    clearBtn:SetShown(clearOn)
    frame.gear:SetShown(gearOn)
    if newChatBtn then
        newChatBtn:SetShown(not compact)
    end
    frame.gear:ClearAllPoints()
    clearBtn:ClearAllPoints()
    if newChatBtn then
        newChatBtn:ClearAllPoints()
    end
    local gearH = 22
    if compact then
        if w < 40 then
            gearH = math.max(16, w - 6)
        end
        frame.gear:SetSize(gearH, gearH)
        frame.gear.icon:SetSize(gearH - 6, gearH - 6)
        if gearOn then
            frame.gear:SetPoint("BOTTOM", left, "BOTTOM", 0, 4)
        end
    else
        frame.gear:SetSize(22, 22)
        frame.gear.icon:SetSize(16, 16)
        if gearOn then
            frame.gear:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -8, 8)
        end
        if newChatBtn then
            newChatBtn:SetSize(22, 22)
            if gearOn then
                newChatBtn:SetPoint("RIGHT", frame.gear, "LEFT", -6, 0)
            else
                newChatBtn:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -8, 8)
            end
        end
        clearBtn:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", 8, 8)
        if newChatBtn and newChatBtn:IsShown() then
            clearBtn:SetPoint("BOTTOMRIGHT", newChatBtn, "BOTTOMLEFT", -6, 0)
        elseif gearOn then
            clearBtn:SetPoint("BOTTOMRIGHT", frame.gear, "BOTTOMLEFT", -6, 0)
        else
            clearBtn:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -8, 8)
        end
        local baseLevel = left:GetFrameLevel()
        clearBtn:SetFrameLevel(baseLevel + 2)
        if newChatBtn then
            newChatBtn:SetFrameLevel(baseLevel + 4)
        end
        frame.gear:SetFrameLevel(baseLevel + 4)
    end
    frame.scroll:ClearAllPoints()
    if compact then
        frame.scroll:SetPoint("TOPLEFT", left, "TOPLEFT", 2, -2)
        if gearOn then
            frame.scroll:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -2, 8 + gearH)
        else
            frame.scroll:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -2, 2)
        end
    else
        if searchOn then
            local topOff = pillsOn and -28 or -6
            frame.scroll:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, topOff)
            frame.scroll:SetPoint("TOPRIGHT", unreadBtn, "BOTTOMRIGHT", 0, topOff)
        else
            frame.scroll:SetPoint("TOPLEFT", left, "TOPLEFT", 8, -8)
            frame.scroll:SetPoint("TOPRIGHT", left, "TOPRIGHT", -8, -8)
        end
        local bottom = 8
        if clearOn or gearOn or (newChatBtn and newChatBtn:IsShown()) then
            bottom = 36
        end
        frame.scroll:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", searchOn and -10 or -8, bottom)
    end
end

function ns.Hub.Apply()
    local sc = clamp(ns.Setting("windowScale"), 75, 150, 100) / 100
    if frame then
        if frame.SetScale then frame:SetScale(sc) end
        local w = clamp(ns.Setting("hubW"), 480, 1200, 640)
        local h = clamp(ns.Setting("hubH"), 320, 900, 440)
        frame:SetSize(w, h)
        frame.left:SetWidth(listWidth(w))
        local logoOn = ns.Setting("showLogo") ~= false
        frame.logoPlate:SetShown(logoOn)
        frame.title:ClearAllPoints()
        if logoOn then
            frame.title:SetPoint("LEFT", frame.logoPlate, "RIGHT", 6, 0)
        else
            frame.title:SetPoint("TOPLEFT", 12, -8)
        end
        fitList()
        place()
    end
    local sw = clamp(ns.Setting("soloW"), 240, 700, 340)
    local sh = clamp(ns.Setting("soloH"), 220, 800, 380)
    for _, solo in pairs(solos) do
        if solo.frame.SetScale then solo.frame:SetScale(sc) end
        solo.frame:SetSize(sw, sh)
        titleSolo(solo)
        if solo.frame:IsShown() and not solo.frame.wwDragState then
            placeSolo(solo)
        end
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
    solo.historyBtn:SetShown(c and not c.demo)
    solo.clearBtn:ClearAllPoints()
    solo.historyBtn:ClearAllPoints()
    solo.pinBtn:ClearAllPoints()
    solo.clearBtn:SetPoint("RIGHT", solo.close, "LEFT", -6, 0)
    if solo.historyBtn:IsShown() then
        solo.historyBtn:SetPoint("RIGHT", solo.clearBtn, "LEFT", -4, 0)
        solo.pinBtn:SetPoint("RIGHT", solo.historyBtn, "LEFT", -4, 0)
    else
        solo.pinBtn:SetPoint("RIGHT", solo.clearBtn, "LEFT", -4, 0)
    end
    solo.head:ClearAllPoints()
    solo.head:SetHeight(20)
    if logoOn then
        solo.head:SetPoint("LEFT", solo.plate, "RIGHT", 6, 0)
    else
        solo.head:SetPoint("LEFT", solo.frame, "TOPLEFT", 12, -15)
    end
    local icons = solo.icons
    if icons then
        icons.who:ClearAllPoints()
        icons.who:SetPoint("RIGHT", solo.pinBtn, "LEFT", -8, 0)
        icons.guild:ClearAllPoints()
        icons.guild:SetPoint("RIGHT", icons.who, "LEFT", -4, 0)
        icons.invite:ClearAllPoints()
        icons.invite:SetPoint("RIGHT", icons.guild, "LEFT", -4, 0)
        icons.copy:ClearAllPoints()
        icons.copy:SetPoint("RIGHT", icons.invite, "LEFT", -4, 0)
        ns.SetActionIcons(icons, c)
    end
    solo.head:SetPoint("RIGHT", icons and icons.copy or solo.pinBtn, "LEFT", -6, 0)
    solo.name:ClearAllPoints()
    solo.name:SetPoint("RIGHT", solo.head, "RIGHT", 0, 0)
    solo.classIcon:ClearAllPoints()
    if c and ns.ConvoIcon(solo.classIcon, c) then
        solo.classIcon:SetPoint("LEFT", solo.head, "LEFT", 0, 0)
        solo.name:SetPoint("LEFT", solo.classIcon, "RIGHT", 6, 0)
    else
        solo.classIcon:Hide()
        solo.name:SetPoint("LEFT", solo.head, "LEFT", 0, 0)
    end
    solo.name:SetText(c and ns.DisplayName(c) or "Whisperwell")
    local r, g, b = ns.NameColor(c, false)
    solo.name:SetTextColor(r, g, b)
    if ns.StackChrome then
        ns.StackChrome(solo.frame)
    end
end

local function ensureSolo(key)
    local solo = solos[key]
    if solo then return solo end
    local win = CreateFrame("Frame", nil, UIParent)
    win:SetSize(340, 380)
    -- Opened from the settings panel, so keep it above the host options window.
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:Hide()
    ns.RegisterWindow(win)
    local plate = makeLogo(win)
    plate:SetPoint("TOPLEFT", 8, -4)
    local close = CreateFrame("Button", nil, win)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -6, -4)
    close:SetScript("OnClick", function()
        ns.FadeHide(win, function()
            if ns.Side and ns.Side.Refresh then ns.Side.Refresh() end
        end)
    end)
    close:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L("Close this window. The conversation stays on the strip."), 1, 1, 1, 1, true)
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
    local function soloIcon(file, tip, fn)
        return ns.ActionIcon(win, file, tip, function(button)
            local c = ns.Get(key)
            if c then
                fn(c, button)
            end
        end)
    end
    local clearB = soloIcon("clear.tga", "Closes this conversation. History is kept.", function(c)
        if c.group and ns.Peer and ns.Peer.LeaveGroup then
            ns.Peer.LeaveGroup(c)
        else
            ns.CloseConvo(c)
        end
    end)
    local historyB = soloIcon("note.tga", "Open whisper history.", function(c)
        if ns.History and ns.History.Open then
            ns.History.Open(c)
        end
    end)
    local pinB = soloIcon("pin.tga", "Keeps this conversation when older ones are removed.", function(c)
        ns.Pin(c, not c.pinned)
    end)
    local head = CreateFrame("Frame", nil, win)
    head:SetHeight(20)
    head:EnableMouse(false)
    if head.SetMouseClickEnabled then
        head:SetMouseClickEnabled(false)
    end
    win.wwHead = head
    local classIcon = head:CreateTexture(nil, "ARTWORK")
    classIcon:SetSize(18, 18)
    classIcon:Hide()
    local name = head:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    ns.TrackFont(name, "name")
    local whoI = soloIcon("who.tga", "Who", function(c, button)
        ns.Who(button, c)
    end)
    local guildI = soloIcon("guild.tga", "Invite to guild", function(c)
        ns.GuildInvite(c)
    end)
    local inviteI = soloIcon("invite.tga", "Invite to group", function(c)
        ns.Invite(c)
    end)
    local copyI = soloIcon("copy.tga", "Copy conversation", function(c)
        ns.CopyConversation(c)
    end)
    local function saveSoloSpot()
        local x, y = frameCenter(win)
        if not x or not y then return end
        local spots = soloPosTable()
        spots[key] = { x = x, y = y }
    end
    -- Stop left of the action icons so dragging never steals their hovers or clicks.
    local drag = CreateFrame("Button", nil, win)
    drag:SetPoint("TOPLEFT", 0, 0)
    drag:SetPoint("TOPRIGHT", copyI, "TOPLEFT", -2, 0)
    drag:SetHeight(28)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function()
        startWindowDrag(win, saveSoloSpot)
    end)
    drag:SetScript("OnDragStop", function()
        stopWindowDrag(win)
    end)
    win.wwTitleButtons = { close, clearB, historyB, pinB, whoI, guildI, inviteI, copyI }
    local body = CreateFrame("Frame", nil, win)
    body:SetPoint("TOPLEFT", win, "TOPLEFT", 0, -28)
    body:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, 0)
    dressGrip(win, 240, 220, 700, 800, nil, function()
        local x, y = frameCenter(win)
        if x then
            local spots = soloPosTable()
            spots[key] = { x = x, y = y }
        end
        ns.SetSetting("soloW", math.floor(win:GetWidth() + 0.5), true)
        ns.SetSetting("soloH", math.floor(win:GetHeight() + 0.5), true)
        restoreCenter(win, x, y)
        local item = solos[key]
        if item and item.thread and item.thread.key then
            item.thread:Refresh(true)
        end
    end)
    solo = {
        frame = win,
        plate = plate,
        head = head,
        classIcon = classIcon,
        name = name,
        close = close,
        pinBtn = pinB,
        historyBtn = historyB,
        clearBtn = clearB,
        icons = {
            copy = copyI,
            invite = inviteI,
            guild = guildI,
            who = whoI,
            pin = pinB,
            history = historyB,
            clear = clearB,
        },
        key = key,
        thread = ns.Thread.New(body, false, true),
    }
    solos[key] = solo
    ns.PaintWindow(win)
    if ns.GamePad and ns.GamePad.RegisterConsolePort then
        ns.GamePad.RegisterConsolePort(win)
    end
    ns.Restyle()
    win.wwReflow = function()
        local item = solos[key]
        if item and item.thread and item.thread.key then
            item.thread:Refresh(true)
        end
    end
    watchClicks(win, win)
    wireBodyDrag(win, { win, body, solo.thread.host, solo.thread.log }, saveSoloSpot)
    win:HookScript("OnShow", function(self)
        self.wwClosing = nil
        raiseWindow(self)
        local item = solos[key]
        if item and item.thread and item.thread.key then
            item.thread:Refresh(true)
        end
        ns.Hub.SyncEscape()
    end)
    win:HookScript("OnHide", function(self)
        stopWindowDrag(self)
        self.wwClosing = nil
        ns.Hub.SyncEscape()
    end)
    raiseWindow(win)
    ns.Hub.SyncEscape()
    return solo
end

placeSolo = function(solo)
    local win = solo.frame
    if win.wwDragState then return end
    local spots = soloPosTable()
    local spot = spots[solo.key]
    if type(spot) == "table" and type(spot.x) == "number" and type(spot.y) == "number" then
        restoreCenter(win, spot.x, spot.y)
        return
    end
    local n = 0
    for other, item in pairs(solos) do
        if other ~= solo.key and item.frame:IsShown() then
            n = n + 1
        end
    end
    restoreCenter(win, 24 * n, 40 - 24 * n)
end

function ns.Hub.CloseSolos()
    for _, solo in pairs(solos) do
        ns.FadeHide(solo.frame)
    end
end

function ns.Hub.CloseOne(key)
    local solo = key and solos[key]
    if solo then
        ns.FadeHide(solo.frame)
    end
    if ns.Side and ns.Side.Refresh then
        ns.Side.Refresh()
    end
end

function ns.Hub.OneShowing(key)
    local view = ns.ViewKey and ns.ViewKey(key) or key
    return frame and frame:IsShown() and (picked == key or picked == view) and true or false
end

function ns.Hub.OpenOne(key)
    key = ns.OpenKey and ns.OpenKey(key) or key
    if not key or not ns.Get(key) then return end
    if not frame then build() end
    ns.Hub.Apply()
    place()
    hubDirty = false
    ns.FadeShow(frame)
    raiseWindow(frame)
    picked = key
    thread:SetKey(picked)
    ns.Hub.Render()
    if ns.Side and ns.Side.Refresh then ns.Side.Refresh() end
end

function ns.Hub.SoloShowing(key)
    local view = ns.ViewKey and ns.ViewKey(key) or key
    local solo = (view and solos[view]) or (key and solos[key])
    return solo and solo.frame:IsShown() and true or false
end

function ns.Hub.OpenSolo(key)
    key = ns.OpenKey and ns.OpenKey(key) or key
    if not key or not ns.Get(key) then return end
    local solo = ensureSolo(key)
    ns.Hub.Apply()
    if not solo.frame:IsShown() then
        placeSolo(solo)
    end
    ns.FadeShow(solo.frame)
    raiseWindow(solo.frame)
    solo.thread:SetKey(key)
    titleSolo(solo)
    if ns.Side and ns.Side.Refresh then ns.Side.Refresh() end
end

function ns.Hub.Showing(key)
    local view = ns.ViewKey and ns.ViewKey(key) or key
    if separate() then
        local solo = (view and solos[view]) or (key and solos[key])
        return solo and solo.frame:IsShown() and true or false
    end
    return frame and frame:IsShown() and (picked == key or picked == view)
end

-- Combined hub frame (nil before first Open / build). Used by the welcome tour spotlight.
function ns.Hub.MainFrame()
    return frame
end

-- Footer + / gear buttons for the welcome tour spotlight (nil before build).
function ns.Hub.FooterControls()
    if not frame then
        return nil, nil
    end
    return frame.newChatBtn, frame.gear
end

-- Selected Hub list row for the welcome tour (nil if Hub closed / nothing picked).
function ns.Hub.SelectedRow()
    if not frame or not frame:IsShown() or not picked then
        return nil
    end
    local want = ns.ViewKey and ns.ViewKey(picked) or picked
    for i = 1, #rows do
        local button = rows[i]
        local c = button and button.convo
        if c and button:IsShown() then
            local key = c.key
            local view = ns.ViewKey and ns.ViewKey(key) or key
            if key == picked or key == want or view == picked or view == want then
                return button
            end
        end
    end
    return nil
end

-- Thread pane host inside the Hub (nil before build).
function ns.Hub.ThreadHost()
    return thread and thread.host or nil
end

function ns.Hub.Render()
    if not frame or not frame:IsShown() then
        hubDirty = true
        return
    end
    hubDirty = false
    fitList()
    local q = query()
    local source = ns.List()
    local reqCount = 0
    for i = 1, #source do
        if source[i].request then
            reqCount = reqCount + 1
        end
    end
    if filterMode == "requests" and reqCount == 0 and ns.Setting("requestsOn") ~= true then
        filterMode = "all"
    end
    -- The unread filter lives on the search row, so it only applies while that row is shown.
    local onlyUnread = (filterMode == "unread" or unreadOnly) and searchVisible()
    local showRequests = (filterMode == "requests") and searchVisible()
    if unreadBtn then
        local r, g, b = 1, 1, 1
        if onlyUnread then
            r, g, b = 0.96, 0.8, 0.28
        end
        unreadBtn.label:SetTextColor(r, g, b)
    end
    if requestsBtn then
        if reqCount > 0 then
            requestsBtn.label:SetText(ns.L("Requests") .. " (" .. tostring(reqCount) .. ")")
        else
            requestsBtn.label:SetText(ns.L("Requests"))
        end
        local r, g, b = 1, 1, 1
        if showRequests then
            r, g, b = 0.96, 0.8, 0.28
        end
        requestsBtn.label:SetTextColor(r, g, b)
    end
    local visible = {}
    for i = 1, #source do
        local c = source[i]
        local inBucket = showRequests and (c.request == true) or (not showRequests and not c.request)
        local unread = ns.ShownUnread and ns.ShownUnread(c) or (c.unread or 0)
        if inBucket and matches(c, q) and (not onlyUnread or unread > 0) then
            visible[#visible + 1] = c
        end
    end
    if picked and ns.OpenKey then
        local view = ns.OpenKey(picked)
        if view and view ~= picked and ns.Get(view) then
            picked = view
            thread:SetKey(picked)
        end
    end
    if picked and not isLive(picked) then
        picked = visible[1] and visible[1].key or nil
        thread:SetKey(picked)
    end
    while #rows < #visible do
        rows[#rows + 1] = makeRow(list)
    end
    local listW = frame.left:GetWidth() or 220
    local compact = listW < 118
    local yOff = 0
    for i = 1, #rows do
        local button = rows[i]
        local c = visible[i]
        if not c then
            button:Hide()
            button.convo = nil
        else
            button.convo = c
            local nickOn = (not compact and not c.group and not c.demo and ns.Nickname and ns.Nickname(c)) and true or false
            local rowH = compact and (listW - 4) or (nickOn and 48 or 40)
            button:SetHeight(rowH)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -yOff)
            button:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, -yOff)
            yOff = yOff + rowH
            local indent = 8
            local hasIcon = ns.ConvoIcon(button.icon, c)
            button.icon:ClearAllPoints()
            if hasIcon and compact then
                local size = rowH - 4
                if size < 16 then size = 16 end
                button.icon:SetSize(size, size)
                button.icon:SetPoint("CENTER", button, "CENTER", 0, 0)
            elseif hasIcon then
                button.icon:SetSize(18, 18)
                button.icon:SetPoint("LEFT", button, "LEFT", 8, 0)
                indent = 32
            end
            button.name:ClearAllPoints()
            local pinned = (not compact) and (ns.ShownPinned and ns.ShownPinned(c) or c.pinned) and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Waypoint-MapPin-Untracked")
            if pinned then
                button.pin:SetAtlas("Waypoint-MapPin-Untracked", false)
                button.pin:SetSize(14, 14)
                button.pin:SetVertexColor(0.96, 0.8, 0.28)
                button.pin:Show()
            else
                button.pin:Hide()
            end
            local edge = pinned and 28 or 8
            button.badge:ClearAllPoints()
            if compact then
                button.name:Hide()
                if button.char then button.char:Hide() end
                button.sub:Hide()
                button.badge:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 3)
            else
                button.name:Show()
                button.name:SetPoint("TOPLEFT", indent, nickOn and -2 or -4)
                button.name:SetPoint("RIGHT", button, "RIGHT", -36, 0)
                button.name:SetText(ns.DisplayName(c))
                if nickOn and button.char then
                    button.char:ClearAllPoints()
                    button.char:SetPoint("TOPLEFT", button.name, "BOTTOMLEFT", 0, 0)
                    button.char:SetPoint("RIGHT", button, "RIGHT", -edge, 0)
                    button.char:SetText(ns.RealName(c) or "")
                    button.char:Show()
                elseif button.char then
                    button.char:Hide()
                end
                button.sub:ClearAllPoints()
                button.sub:SetPoint("BOTTOMLEFT", indent, 3)
                button.sub:SetPoint("RIGHT", button, "RIGHT", -edge, 0)
                button.sub:Show()
                button.badge:SetPoint("TOPRIGHT", -6, -4)
            end
            button.name:SetTextColor(ns.NameColor(c, false))
            local last, lastRow = nil, nil
            if ns.ShownLast then
                last, lastRow = ns.ShownLast(c)
            end
            last = lineHit(c, q) or last or (c.msgs and c.msgs[#c.msgs])
            local sub = last and last.text or ""
            if last and last.me then
                sub = ns.NameJoin(ns.L("You"), sub)
            end
            local subBn = c.bn and true or false
            if lastRow and last == lastRow.line then
                subBn = lastRow.bn and true or false
            end
            button.sub:SetText(ns.Emote(sub, subBn))
            local br, bg, bb = ns.BodyColor()
            button.sub:SetTextColor(br, bg, bb)
            local unread = ns.ShownUnread and ns.ShownUnread(c) or (c.unread or 0)
            if unread > 0 then
                button.badge:SetText(tostring(unread))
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
            if button.dot then
                local pinfo = (not c.group and not c.demo and ns.Presence and ns.Presence.Get) and ns.Presence.Get(c) or nil
                if pinfo and ns.Presence.StatusColor then
                    local dr, dg, db = ns.Presence.StatusColor(pinfo.status)
                    button.dot:SetColorTexture(dr, dg, db, 1)
                    button.dot:Show()
                else
                    button.dot:Hide()
                end
            end
            button:SetFrameLevel(list:GetFrameLevel() + 1)
            button:Show()
        end
    end
    local scrollWidth = frame.scroll:GetWidth()
    if type(scrollWidth) == "number" and scrollWidth > 1 then
        list:SetWidth(scrollWidth)
    end
    local isEmpty = #visible == 0
    local hasSearch = q ~= ""
    -- Truly empty inbox: leave the list blank. Only show copy for a failed search.
    local showEmptyChrome = isEmpty and hasSearch
    if listW < 118 then
        empty:SetText(hasSearch and ns.L("No match") or "")
        if emptyClearBtn then emptyClearBtn:Hide() end
        showEmptyChrome = isEmpty and hasSearch
    else
        if hasSearch then
            empty:SetText(ns.HubEmptyCopy and ns.HubEmptyCopy(true) or ns.L("Nothing matches that search."))
            if emptyClearBtn then emptyClearBtn:Show() end
        else
            empty:SetText("")
            if emptyClearBtn then emptyClearBtn:Hide() end
        end
    end
    empty:SetWidth(math.max(20, listW - 24))
    list:SetHeight(math.max(1, yOff))
    if emptyPanel then
        emptyPanel:SetShown(showEmptyChrome)
    else
        empty:SetShown(showEmptyChrome)
    end
end

function ns.Hub.SelectedKey()
    return picked
end

function ns.Hub.IsWhoOpen()
    return whoFrame and whoFrame:IsShown() and true or false
end

function ns.Hub.FocusInput()
    if thread and thread.input and thread.input.SetFocus then
        thread.input:SetFocus()
        return true
    end
    return false
end

function ns.Hub.ScrollActive(delta)
    if not (thread and thread.log) then
        return false
    end
    local steps = math.abs(delta or 1)
    if (delta or 0) > 0 and thread.log.ScrollUp then
        for _ = 1, steps do thread.log:ScrollUp() end
        return true
    elseif (delta or 0) < 0 and thread.log.ScrollDown then
        for _ = 1, steps do thread.log:ScrollDown() end
        return true
    end
    return false
end

function ns.Hub.OpenQuickReplies()
    if thread and thread.quickBtn and thread.quickBtn.Click then
        thread.quickBtn:Click()
        return true
    end
    return false
end

function ns.Hub.Focus(key)
    if InCombatLockdown() then return end
    key = ns.OpenKey and ns.OpenKey(key) or key
    if not key or not ns.Get(key) then return end
    if separate() then
        local solo = ensureSolo(key)
        ns.Hub.Apply()
        if not solo.frame:IsShown() then
            placeSolo(solo)
        end
        ns.FadeShow(solo.frame)
        raiseWindow(solo.frame)
        solo.thread:SetKey(key)
        titleSolo(solo)
        if ns.Side and ns.Side.Refresh then ns.Side.Refresh() end
        return
    end
    if not frame then build() end
    ns.Hub.Apply()
    place()
    hubDirty = false
    ns.FadeShow(frame)
    raiseWindow(frame)
    picked = key
    thread:SetKey(picked)
    ns.Hub.Render()
end

function ns.Hub.Open(key)
    if separate() then
        local listNow = ns.List()
        local which = key and (ns.OpenKey and ns.OpenKey(key) or key) or (listNow[1] and listNow[1].key)
        if not which then return end
        local solo = ensureSolo(which)
        ns.Hub.Apply()
        placeSolo(solo)
        ns.FadeShow(solo.frame)
        solo.thread:SetKey(which)
        titleSolo(solo)
        if ns.Side and ns.Side.Refresh then ns.Side.Refresh() end
        return
    end
    if not frame then build() end
    ns.Hub.Apply()
    place()
    hubDirty = false
    ns.FadeShow(frame)
    local listNow = ns.List()
    if picked and not isLive(picked) then
        picked = nil
    end
    if key and ns.OpenKey then
        key = ns.OpenKey(key)
    end
    picked = key or picked or (listNow[1] and listNow[1].key)
    thread:SetKey(picked)
    ns.Hub.Render()
end

function ns.Hub.Close()
    if frame then
        ns.FadeHide(frame)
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

local function classLabel(token)
    if type(token) ~= "string" or token == "" then
        return "?"
    end
    if type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE[token] then
        return LOCALIZED_CLASS_NAMES_MALE[token]
    end
    if type(LOCALIZED_CLASS_NAMES_FEMALE) == "table" and LOCALIZED_CLASS_NAMES_FEMALE[token] then
        return LOCALIZED_CLASS_NAMES_FEMALE[token]
    end
    return token
end

-- Channel announce + query from Open Who / Refresh. Shared cooldown so reopen
-- and the button cannot spam WhisperwellDiscovery.
local WHO_REFRESH_GAP = 30
local lastWhoRefreshAt = nil
local renderWhoWindow
local refreshWhoList
local updateWhoRefreshButton

local function whoNow()
    if type(GetTime) == "function" then
        return GetTime()
    end
    if type(time) == "function" then
        return time()
    end
    return 0
end

local function whoRefreshWait()
    if type(lastWhoRefreshAt) ~= "number" then
        return 0
    end
    local left = WHO_REFRESH_GAP - (whoNow() - lastWhoRefreshAt)
    if left <= 0 then
        return 0
    end
    return math.ceil(left)
end

updateWhoRefreshButton = function()
    if not whoFrame or not whoFrame.wwRefresh then
        return
    end
    local btn = whoFrame.wwRefresh
    local wait = whoRefreshWait()
    local enabled = ns.Discovery and ns.Discovery.IsEnabled and ns.Discovery.IsEnabled()
    if btn.tex then
        if not enabled then
            btn.tex:SetVertexColor(0.40, 0.40, 0.40)
        elseif wait > 0 then
            btn.tex:SetVertexColor(0.55, 0.55, 0.55)
        else
            btn.tex:SetVertexColor(0.92, 0.92, 0.92)
        end
    end
    btn.wwWait = wait
    btn.wwEnabled = enabled and true or false
end

refreshWhoList = function(force)
    if InCombatLockdown and InCombatLockdown() then
        return false
    end
    local didNet = false
    local enabled = ns.Discovery and ns.Discovery.IsEnabled and ns.Discovery.IsEnabled()
    if enabled and (force or whoRefreshWait() <= 0) then
        if ns.Discovery.EnsureChannel then
            ns.Discovery.EnsureChannel()
        end
        if ns.Discovery.Announce then
            ns.Discovery.Announce(true)
        end
        if ns.Discovery.QueryChannel then
            ns.Discovery.QueryChannel()
        end
        lastWhoRefreshAt = whoNow()
        didNet = true
    end
    if whoFrame then
        renderWhoWindow()
        updateWhoRefreshButton()
    end
    return didNet
end

function ns.Hub.RefreshWho(force)
    return refreshWhoList(force == true)
end

function ns.Hub.WhoRefreshGap()
    return WHO_REFRESH_GAP
end

function ns.Hub.WhoRefreshWait()
    return whoRefreshWait()
end

function ns.Hub.ResetWhoRefreshForTest()
    lastWhoRefreshAt = nil
end

function ns.Hub.StartWhisper(name, classToken)
    if InCombatLockdown and InCombatLockdown() then
        return false
    end
    if type(name) ~= "string" or name == "" then
        return false
    end
    local me = ns.PlayerKey and ns.PlayerKey()
    local key = ns.ToonKey and ns.ToonKey(name)
    if me and key and string.lower(me) == string.lower(key) then
        return false
    end
    if ns.EnsureCharacter then
        local c = ns.EnsureCharacter(name, classToken)
        if c and ns.Hub.Focus then
            ns.Hub.Focus(c.key)
            return true
        end
    end
    -- Fallback only if Whisperwell could not open a thread. Forever needs the
    -- spaced First Last form; retail keeps Name-Realm.
    local tellName = name
    if ns.FriendName then
        tellName = ns.FriendName({ name = name }) or name
    elseif ns.IsForever and ns.IsForever() and ns.RealName then
        tellName = ns.RealName({ name = name }) or name
    end
    if ChatFrame_SendTell then
        ChatFrame_SendTell(tellName)
        return true
    end
    return false
end

local function ensureNewWhisperDialog()
    if newWhisperFrame then
        return newWhisperFrame
    end
    local dlg = CreateFrame("Frame", "WhisperwellNewWhisper", UIParent)
    dlg:SetSize(360, 140)
    dlg:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    dlg:SetFrameStrata("FULLSCREEN_DIALOG")
    dlg:EnableMouse(true)
    if dlg.SetClampedToScreen then
        dlg:SetClampedToScreen(true)
    end
    dlg:Hide()

    local title = dlg:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText(ns.L("New whisper"))
    if ns.TrackFont then ns.TrackFont(title, "name") end
    dlg.title = title

    local hint = dlg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 14, -36)
    hint:SetPoint("RIGHT", dlg, "RIGHT", -14, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText(ns.L("Type a character name. Same realm can be just the name; other realms need Name-Realm."))
    hint:SetTextColor(0.72, 0.76, 0.80)
    if ns.TrackFont then ns.TrackFont(hint, "message") end

    local edit = CreateFrame("EditBox", nil, dlg)
    edit:SetFontObject("GameFontHighlight")
    edit:SetAutoFocus(false)
    edit:SetHeight(24)
    edit:SetPoint("TOPLEFT", 14, -72)
    edit:SetPoint("RIGHT", dlg, "RIGHT", -14, 0)
    edit:SetMaxLetters(64)
    if edit.SetTextInsets then edit:SetTextInsets(6, 6, 0, 0) end
    if ns.TrackEdit then ns.TrackEdit(edit) end
    if ns.SkinEdit then ns.SkinEdit(edit) end
    dlg.edit = edit

    local function submit()
        local name = edit:GetText() or ""
        name = string.match(name, "^%s*(.-)%s*$") or ""
        if name == "" then
            return
        end
        dlg:Hide()
        ns.Hub.StartWhisper(name)
    end

    edit:SetScript("OnEnterPressed", function(self)
        submit()
        self:ClearFocus()
    end)
    edit:SetScript("OnEscapePressed", function()
        dlg:Hide()
    end)

    local openBtn = CreateFrame("Button", nil, dlg)
    openBtn:SetSize(72, 22)
    openBtn:SetPoint("BOTTOMRIGHT", -12, 12)
    local openBg = openBtn:CreateTexture(nil, "BACKGROUND")
    openBg:SetAllPoints()
    openBg:SetColorTexture(0.14, 0.16, 0.18, 0.95)
    local openLbl = openBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    openLbl:SetPoint("CENTER")
    openLbl:SetText(ns.L("Open"))
    if ns.TrackFont then ns.TrackFont(openLbl, "message") end
    if ns.TrackButton then ns.TrackButton(openBtn) end
    openBtn:SetScript("OnClick", submit)

    local closeBtn = CreateFrame("Button", nil, dlg)
    closeBtn:SetSize(72, 22)
    closeBtn:SetPoint("RIGHT", openBtn, "LEFT", -8, 0)
    local closeBg = closeBtn:CreateTexture(nil, "BACKGROUND")
    closeBg:SetAllPoints()
    closeBg:SetColorTexture(0.14, 0.16, 0.18, 0.95)
    local closeLbl = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    closeLbl:SetPoint("CENTER")
    closeLbl:SetText(ns.L("Close"))
    if ns.TrackFont then ns.TrackFont(closeLbl, "message") end
    if ns.TrackButton then ns.TrackButton(closeBtn) end
    closeBtn:SetScript("OnClick", function()
        dlg:Hide()
    end)

    if ns.PaintWindow then
        ns.PaintWindow(dlg)
    elseif ns.RegisterWindow then
        ns.RegisterWindow(dlg)
    end
    dlg:SetScript("OnShow", function(self)
        if ns.PaintWindow then
            ns.PaintWindow(self)
        end
        if ns.Restyle then
            ns.Restyle()
        end
    end)
    dlg:SetScript("OnHide", function(self)
        if self.edit then
            self.edit:ClearFocus()
            self.edit:SetText("")
        end
    end)

    if type(UISpecialFrames) == "table" then
        local found = false
        for i = 1, #UISpecialFrames do
            if UISpecialFrames[i] == "WhisperwellNewWhisper" then
                found = true
                break
            end
        end
        if not found then
            UISpecialFrames[#UISpecialFrames + 1] = "WhisperwellNewWhisper"
        end
    end

    newWhisperFrame = dlg
    return dlg
end

function ns.Hub.PromptNewWhisper()
    if InCombatLockdown and InCombatLockdown() then
        return false
    end
    local dlg = ensureNewWhisperDialog()
    dlg.edit:SetText("")
    dlg:Show()
    if dlg.Raise then
        dlg:Raise()
    end
    dlg.edit:SetFocus()
    return true
end

local function whoColWidths(win)
    local total = (win and win:GetWidth() or 560) - 20
    if total < 440 then total = 440 end
    local verW = 56
    local langW = 48
    local classW = 96
    local fixed = 22 + classW + langW + verW + 32
    local flex = math.max(160, total - fixed)
    local userW = math.floor(flex * 0.57 + 0.5)
    local locW = flex - userW
    return total, userW, classW, locW, langW, verW
end

local function layoutWhoColumns(win)
    if not win or not win.hUser then return end
    local total, userW, classW, locW, langW, verW = whoColWidths(win)
    win.hUser:SetWidth(userW)
    win.hClass:SetWidth(classW)
    win.hLoc:SetWidth(locW)
    if win.hLang then
        win.hLang:SetWidth(langW)
    end
    win.hVer:SetWidth(verW)
    if win.child then
        win.child:SetWidth(total)
    end
    for i = 1, #whoRows do
        local row = whoRows[i]
        if row and row.name then
            row.name:SetWidth(userW)
            row.class:SetWidth(classW)
            row.zone:SetWidth(locW)
            if row.lang then
                row.lang:SetWidth(langW)
            end
            row.ver:SetWidth(verW)
        end
    end
end

local function ensureWhoWindow()
    if whoFrame then
        return whoFrame
    end
    local win = CreateFrame("Frame", "WhisperwellWho", UIParent)
    local initW = tonumber(ns.Setting and ns.Setting("whoW")) or 560
    local initH = tonumber(ns.Setting and ns.Setting("whoH")) or 420
    if initW < 440 then initW = 440 elseif initW > 960 then initW = 960 end
    if initH < 240 then initH = 240 elseif initH > 760 then initH = 760 end
    win:SetSize(initW, initH)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:Hide()
    ns.RegisterWindow(win)

    -- Explicit dark fill so this window is never transparent while styling loads.
    local solid = win:CreateTexture(nil, "BACKGROUND")
    solid:SetAllPoints()
    solid:SetColorTexture(0.05, 0.05, 0.06, 0.96)
    win.wwSolid = solid

    local title = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 12, -9)
    title:SetText(ns.L("Who is using Whisperwell"))
    ns.TrackFont(title, "name")
    win.title = title

    -- One Whisperwell close button (same pattern as History). Host skins may also
    -- inject a CloseButton; those extras are hidden after paint/restyle.
    local close = CreateFrame("Button", nil, win)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -6, -4)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    closeLabel:SetPoint("CENTER")
    closeLabel:SetText("x")
    close.label = closeLabel
    ns.TrackFont(closeLabel, "name")
    ns.TrackClose(close)
    close:SetScript("OnClick", function()
        ns.FadeHide(win)
    end)
    win.wwClose = close
    if close.SetFrameLevel then
        close:SetFrameLevel((win:GetFrameLevel() or 1) + 20)
    end

    local refresh = CreateFrame("Button", nil, win)
    refresh:SetSize(20, 20)
    refresh:SetPoint("TOPRIGHT", close, "TOPLEFT", -4, -1)
    local refreshTex = refresh:CreateTexture(nil, "ARTWORK")
    refreshTex:SetAllPoints()
    refreshTex:SetTexture("Interface\\Buttons\\UI-RefreshButton")
    refreshTex:SetVertexColor(0.92, 0.92, 0.92)
    refresh.tex = refreshTex
    refresh:SetScript("OnClick", function()
        refreshWhoList(false)
    end)
    refresh:SetScript("OnEnter", function(self)
        updateWhoRefreshButton()
        if self.tex and self.wwEnabled and (self.wwWait or 0) <= 0 then
            self.tex:SetVertexColor(1, 1, 1)
        end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(ns.L("Refresh"), 1, 0.82, 0.2)
        if not self.wwEnabled then
            GameTooltip:AddLine(ns.L("User Discovery is off."), 0.82, 0.82, 0.86, true)
        elseif (self.wwWait or 0) > 0 then
            GameTooltip:AddLine(ns.Lf("Wait %d seconds.", self.wwWait), 0.82, 0.82, 0.86, true)
        else
            GameTooltip:AddLine(ns.L("Ask WhisperwellDiscovery again. Available every 30 seconds."), 0.82, 0.82, 0.86, true)
        end
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    refresh:SetScript("OnLeave", function(self)
        updateWhoRefreshButton()
        GameTooltip:Hide()
    end)
    win.wwRefresh = refresh
    if refresh.SetFrameLevel then
        refresh:SetFrameLevel((win:GetFrameLevel() or 1) + 20)
    end

    local function hideExtraCloseButtons()
        local keep = win.wwClose
        if keep and keep.Show then
            keep:Show()
        end
        local candidates = {
            win.CloseButton,
            win.closeButton,
            win.TitleCloseButton,
            win.titleCloseButton,
        }
        for i = 1, #candidates do
            local btn = candidates[i]
            if btn and btn ~= keep and btn.Hide then
                btn:Hide()
                if btn.EnableMouse then
                    btn:EnableMouse(false)
                end
            end
        end
        local kids = { win:GetChildren() }
        for i = 1, #kids do
            local kid = kids[i]
            if kid and kid ~= keep and kid ~= win.wwRefresh and kid.IsObjectType and kid:IsObjectType("Button") then
                local name = kid.GetName and kid:GetName() or ""
                if type(name) == "string" and string.find(string.lower(name), "close", 1, true) then
                    kid:Hide()
                    if kid.EnableMouse then
                        kid:EnableMouse(false)
                    end
                end
            end
        end
    end

    local drag = CreateFrame("Button", nil, win)
    drag:SetPoint("TOPLEFT", 0, 0)
    drag:SetPoint("TOPRIGHT", refresh, "TOPLEFT", 0, 0)
    drag:SetHeight(28)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() startWindowDrag(win) end)
    drag:SetScript("OnDragStop", function() stopWindowDrag(win) end)

    local head = CreateFrame("Frame", nil, win)
    head:SetPoint("TOPLEFT", win, "TOPLEFT", 10, -34)
    head:SetPoint("TOPRIGHT", win, "TOPRIGHT", -10, -34)
    head:SetHeight(20)
    win.head = head

    local hUser = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    -- Leave room for the per-row whisper button to the left of names.
    hUser:SetPoint("LEFT", head, "LEFT", 22, 0)
    hUser:SetWidth(198)
    hUser:SetJustifyH("LEFT")
    hUser:SetText(ns.L("User"))
    local hClass = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hClass:SetPoint("LEFT", hUser, "RIGHT", 8, 0)
    hClass:SetWidth(100)
    hClass:SetJustifyH("LEFT")
    hClass:SetText(ns.L("Class"))
    local hLoc = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hLoc:SetPoint("LEFT", hClass, "RIGHT", 8, 0)
    hLoc:SetWidth(150)
    hLoc:SetJustifyH("LEFT")
    hLoc:SetText(ns.L("Location"))
    local hLang = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hLang:SetPoint("LEFT", hLoc, "RIGHT", 8, 0)
    hLang:SetWidth(48)
    hLang:SetJustifyH("LEFT")
    hLang:SetText(ns.L("Language"))
    local hVer = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hVer:SetPoint("LEFT", hLang, "RIGHT", 8, 0)
    hVer:SetWidth(56)
    hVer:SetJustifyH("LEFT")
    hVer:SetText(ns.L("Version"))
    ns.TrackFont(hUser, "message")
    ns.TrackFont(hClass, "message")
    ns.TrackFont(hLoc, "message")
    ns.TrackFont(hLang, "message")
    ns.TrackFont(hVer, "message")
    win.hUser = hUser
    win.hClass = hClass
    win.hLoc = hLoc
    win.hLang = hLang
    win.hVer = hVer

    local footnote = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    footnote:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 12, 10)
    footnote:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -28, 10)
    footnote:SetJustifyH("LEFT")
    footnote:SetJustifyV("BOTTOM")
    footnote:SetWordWrap(true)
    footnote:SetText(ns.L("For meeting other Whisperwell players and enjoying Peer Link together - not for spam or misuse."))
    footnote:SetTextColor(0.55, 0.55, 0.58)
    ns.TrackFont(footnote, "message")
    win.footnote = footnote
    local footHit = CreateFrame("Button", nil, win)
    footHit:SetPoint("BOTTOMLEFT", footnote, "BOTTOMLEFT", -2, -2)
    footHit:SetPoint("TOPRIGHT", footnote, "TOPRIGHT", 2, 2)
    footHit:SetScript("OnEnter", function(self)
        footnote:SetTextColor(0.78, 0.78, 0.82)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(ns.L("Play nice at the well"), 1, 0.82, 0.2)
        GameTooltip:AddLine(ns.L("Who is for finding fellow Whisperwell players and trying Peer Link - say hi, don't spam."), 0.82, 0.82, 0.86, true)
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    footHit:SetScript("OnLeave", function()
        footnote:SetTextColor(0.55, 0.55, 0.58)
        GameTooltip:Hide()
    end)
    win.footnoteHit = footHit

    local scroll = CreateFrame("ScrollFrame", nil, win)
    scroll:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -4)
    scroll:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -10, 36)
    scroll:EnableMouseWheel(true)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(520, 1)
    scroll:SetScrollChild(child)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local nextScroll = self:GetVerticalScroll() - delta * 22
        if nextScroll < 0 then nextScroll = 0 end
        local range = self:GetVerticalScrollRange()
        if nextScroll > range then nextScroll = range end
        self:SetVerticalScroll(nextScroll)
    end)
    win.scroll = scroll
    win.child = child

    local emptyLbl = child:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    emptyLbl:SetPoint("TOPLEFT", 0, -8)
    emptyLbl:SetPoint("TOPRIGHT", 0, -8)
    emptyLbl:SetJustifyH("LEFT")
    emptyLbl:SetText(ns.L("No discovery users yet."))
    emptyLbl:SetTextColor(0.72, 0.72, 0.72)
    ns.TrackFont(emptyLbl, "message")
    win.emptyLbl = emptyLbl

    ns.PaintWindow(win)
    if ns.GamePad and ns.GamePad.RegisterConsolePort then
        ns.GamePad.RegisterConsolePort(win)
    end
    hideExtraCloseButtons()
    dressGrip(win, 440, 240, 960, 760, function()
        layoutWhoColumns(win)
    end, function()
        ns.SetSetting("whoW", math.floor((win:GetWidth() or 560) + 0.5), true)
        ns.SetSetting("whoH", math.floor((win:GetHeight() or 420) + 0.5), true)
    end)
    layoutWhoColumns(win)
    ns.Restyle()
    watchClicks(win, win)
    -- Escape closes via Hub.SyncEscape / UISpecialFrames. Do not EnableKeyboard or
    -- SetPropagateKeyboardInput here: both are unsafe in combat and ate ability keys.
    win:HookScript("OnShow", function(self)
        hideExtraCloseButtons()
        updateWhoRefreshButton()
        ns.Hub.SyncEscape()
    end)
    win:HookScript("OnHide", function(self)
        stopWindowDrag(self)
        self.wwClosing = nil
        ns.Hub.SyncEscape()
    end)
    win:HookScript("OnUpdate", function(self, elapsed)
        local left = whoRefreshWait()
        if left <= 0 and not self._whoWasCooling then
            return
        end
        self._whoRefreshTick = (self._whoRefreshTick or 0) + (elapsed or 0)
        if self._whoRefreshTick < 0.5 then
            return
        end
        self._whoRefreshTick = 0
        self._whoWasCooling = left > 0
        updateWhoRefreshButton()
    end)

    whoFrame = win
    return whoFrame
end

local function whoSeenText(lastSeen)
    if type(lastSeen) ~= "number" or lastSeen <= 0 then
        return nil
    end
    local now = (type(time) == "function" and time()) or 0
    local ago = math.max(0, now - lastSeen)
    if ago < 60 then
        return ns.Lf("%ds ago", ago)
    end
    if ago < 3600 then
        return ns.Lf("%dm ago", math.floor(ago / 60))
    end
    return ns.Lf("%dm ago", math.floor(ago / 60))
end

local function whoSourceBlurb(u)
    if not u then
        return ns.L("Spotted on WhisperwellDiscovery.")
    end
    if u.source == "self" then
        return ns.L("That's you - looking good.")
    end
    if u.source == "peer" or u.kind == "peer" then
        return ns.L("Caught through Peer Link - already in your orbit.")
    end
    if u.kind == "R" then
        return ns.L("Answered your Who ping with their own build.")
    end
    if u.source == "friend" then
        return ns.L("Arrived on a friend path.")
    end
    if u.source == "guild" then
        return ns.L("Heard from the guild side.")
    end
    if u.source == "group" then
        return ns.L("Pinged in from your group.")
    end
    return ns.L("Spotted on WhisperwellDiscovery.")
end

local function showWhoRowTip(owner)
    if not owner or not owner.userName then
        return
    end
    local u = owner.whoData or {}
    local title = owner.displayName or owner.userName
    local cr, cg, cb = 1, 0.82, 0.2
    if owner.userClass and owner.userClass ~= "" and ns.ClassColor then
        cr, cg, cb = ns.ClassColor(owner.userClass)
    end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(title, cr, cg, cb)
    local classText = (owner.userClass and owner.userClass ~= "") and classLabel(owner.userClass) or ns.L("Class unknown")
    local zoneText = (u.zone and u.zone ~= "") and u.zone or ns.L("Somewhere in Azeroth")
    GameTooltip:AddLine(classText .. "  ·  " .. zoneText, 0.82, 0.82, 0.86, true)
    local lang = (type(u.locale) == "string" and u.locale ~= "") and u.locale or nil
    if lang then
        GameTooltip:AddLine(ns.Lf("Client language: %s", lang), 0.82, 0.82, 0.86, true)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(whoSourceBlurb(u), 0.70, 0.85, 1.0, true)
    local ver = tostring(u.version or "?")
    if owner.isSelf then
        GameTooltip:AddLine(ns.Lf("Your build: v%s", ver), 0.55, 0.95, 0.70, true)
    else
        GameTooltip:AddLine(ns.Lf("They reported v%s.", ver), 0.55, 0.95, 0.70, true)
        GameTooltip:AddLine(ns.L("Version comes from their announce - not copied from you."), 0.55, 0.55, 0.58, true)
    end
    local seen = whoSeenText(u.lastSeen)
    if seen then
        GameTooltip:AddLine(ns.Lf("Last seen %s.", seen), 0.72, 0.72, 0.76, true)
    end
    if not owner.isSelf then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(ns.L("Click to whisper. Right-click to hide from Who."), 1, 0.82, 0.2, true)
    end
    GameTooltip:SetFrameStrata("TOOLTIP")
    GameTooltip:Show()
end

local function setWhoRowHot(row, on)
    if not row then
        return
    end
    if not row.hot then
        local hot = row:CreateTexture(nil, "BACKGROUND")
        hot:SetAllPoints()
        hot:SetColorTexture(0.20, 0.55, 0.75, 0.18)
        row.hot = hot
    end
    row.hot:SetShown(on and true or false)
end

renderWhoWindow = function()
    if not whoFrame then return end
    local data = ns.Discovery and ns.Discovery.List and ns.Discovery.List() or {}
    local me = ns.Discovery and ns.Discovery.Self and ns.Discovery.Self() or nil
    if me then
        local merged = { me }
        for i = 1, #data do
            merged[#merged + 1] = data[i]
        end
        data = merged
    end
    local rowH = 22
    while #whoRows < #data do
        local row = CreateFrame("Button", nil, whoFrame.child)
        row:SetHeight(rowH)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local whisper = CreateFrame("Button", nil, row)
        whisper:SetSize(16, 16)
        whisper:SetPoint("LEFT", row, "LEFT", 2, 0)
        local wTex = whisper:CreateTexture(nil, "ARTWORK")
        wTex:SetAllPoints()
        wTex:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Up")
        wTex:SetVertexColor(0.92, 0.92, 0.92)
        whisper.tex = wTex
        whisper:SetScript("OnClick", function(self)
            local parent = self:GetParent()
            if not parent or not parent.userName or parent.isSelf then
                return
            end
            ns.Hub.StartWhisper(parent.userName, parent.userClass)
        end)
        whisper:SetScript("OnEnter", function(self)
            local parent = self:GetParent()
            if parent then
                setWhoRowHot(parent, true)
            end
            if self.tex then
                self.tex:SetVertexColor(1, 1, 1)
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(ns.L("Whisper"), 1, 0.82, 0.2)
            GameTooltip:AddLine(ns.L("Open a Whisperwell chat with this player."), 0.82, 0.82, 0.86, true)
            GameTooltip:SetFrameStrata("TOOLTIP")
            GameTooltip:Show()
        end)
        whisper:SetScript("OnLeave", function(self)
            local parent = self:GetParent()
            if parent and not parent:IsMouseOver() then
                setWhoRowHot(parent, false)
            end
            if self.tex then
                self.tex:SetVertexColor(0.92, 0.92, 0.92)
            end
            GameTooltip:Hide()
        end)
        row.whisper = whisper
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("LEFT", whisper, "RIGHT", 4, 0)
        row.name:SetWidth(198)
        row.name:SetJustifyH("LEFT")
        row.class = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.class:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
        row.class:SetWidth(100)
        row.class:SetJustifyH("LEFT")
        row.zone = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.zone:SetPoint("LEFT", row.class, "RIGHT", 8, 0)
        row.zone:SetWidth(150)
        row.zone:SetJustifyH("LEFT")
        row.lang = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.lang:SetPoint("LEFT", row.zone, "RIGHT", 8, 0)
        row.lang:SetWidth(48)
        row.lang:SetJustifyH("LEFT")
        row.ver = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.ver:SetPoint("LEFT", row.lang, "RIGHT", 8, 0)
        row.ver:SetWidth(56)
        row.ver:SetJustifyH("LEFT")
        ns.TrackFont(row.name, "message")
        ns.TrackFont(row.class, "message")
        ns.TrackFont(row.zone, "message")
        ns.TrackFont(row.lang, "message")
        ns.TrackFont(row.ver, "message")
        row:SetScript("OnEnter", function(self)
            setWhoRowHot(self, true)
            showWhoRowTip(self)
        end)
        row:SetScript("OnLeave", function(self)
            if self.whisper and self.whisper:IsMouseOver() then
                return
            end
            setWhoRowHot(self, false)
            GameTooltip:Hide()
        end)
        row:SetScript("OnClick", function(self, button)
            if not self.userName then return end
            if button == "RightButton" and ns.Discovery and ns.Discovery.Hide then
                ns.Discovery.Hide(self.userName)
                renderWhoWindow()
                return
            end
            if self.isSelf then
                return
            end
            ns.Hub.StartWhisper(self.userName, self.userClass)
        end)
        whoRows[#whoRows + 1] = row
    end

    if #data == 0 then
        if whoFrame.emptyLbl then
            whoFrame.emptyLbl:SetText(ns.WhoEmptyCopy and ns.WhoEmptyCopy() or ns.L("No discovery users yet."))
            whoFrame.emptyLbl:Show()
        end
    elseif whoFrame.emptyLbl then
        whoFrame.emptyLbl:Hide()
    end
    for i = 1, #whoRows do
        local row = whoRows[i]
        local u = data[i]
        if not u then
            row:Hide()
        else
            row.userName = u.name
            row.userClass = u.class
            row.whoData = u
            row.isSelf = u.source == "self"
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", whoFrame.child, "TOPLEFT", 0, -((i - 1) * rowH))
            row:SetPoint("TOPRIGHT", whoFrame.child, "TOPRIGHT", 0, -((i - 1) * rowH))
            -- Forever stores First-Last; show First Last like the rest of the UI.
            local nameText = (ns.RealName and ns.RealName({ name = u.name })) or (u.name or "")
            if row.isSelf then
                nameText = ns.Lf("%s (You)", nameText)
            end
            row.displayName = nameText
            row.name:SetText(nameText)
            if row.whisper then
                row.whisper:SetShown(not row.isSelf)
            end
            setWhoRowHot(row, false)
            if u.class and u.class ~= "" then
                local cr, cg, cb = ns.ClassColor(u.class)
                row.class:SetText(classLabel(u.class))
                row.class:SetTextColor(cr, cg, cb)
            else
                row.class:SetText("?")
                row.class:SetTextColor(0.72, 0.72, 0.72)
            end
            row.zone:SetText((u.zone and u.zone ~= "") and u.zone or "?")
            row.zone:SetTextColor(0.82, 0.82, 0.82)
            if row.lang then
                if type(u.locale) == "string" and u.locale ~= "" then
                    row.lang:SetText(u.locale)
                    row.lang:SetTextColor(0.82, 0.88, 0.94)
                else
                    row.lang:SetText("?")
                    row.lang:SetTextColor(0.72, 0.72, 0.72)
                end
            end
            row.ver:SetText("v" .. tostring(u.version or "?"))
            row.ver:SetTextColor(0.85, 0.92, 1.0)
            row:Show()
        end
    end
    whoFrame.child:SetHeight(math.max(1, #data * rowH + 2))
    layoutWhoColumns(whoFrame)
end

function ns.Hub.CloseWho()
    if not isWindowOpen(whoFrame) then
        return false
    end
    whoFrame.wwClosing = true
    whoFrame:Hide()
    whoFrame.wwClosing = nil
    ns.Hub.SyncEscape()
    return true
end

local whoCombatWatch
local whoReopenPending = false
local function ensureWhoCombatWatch()
    if whoCombatWatch then
        return
    end
    whoCombatWatch = CreateFrame("Frame")
    whoCombatWatch:RegisterEvent("PLAYER_REGEN_DISABLED")
    whoCombatWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
    whoCombatWatch:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            if whoFrame and whoFrame:IsShown() then
                whoReopenPending = ns.Setting("whoReopenAfterCombat") ~= false
                ns.Hub.CloseWho()
            else
                whoReopenPending = false
            end
        elseif event == "PLAYER_REGEN_ENABLED" then
            if whoReopenPending then
                whoReopenPending = false
                if ns.Setting("whoReopenAfterCombat") ~= false then
                    ns.Hub.OpenWho()
                end
            end
        end
    end)
end

function ns.Hub.OpenWho()
    if InCombatLockdown and InCombatLockdown() then
        return
    end
    ensureWhoCombatWatch()
    local win = ensureWhoWindow()
    -- Refresh only on WhisperwellDiscovery (shared rate limit with the Refresh button).
    -- Never whisper-query contact lists: offline names spam "No player named ..." in chat.
    refreshWhoList(false)
    if not win:IsShown() then
        restoreCenter(win, 0, 30)
    end
    ns.FadeShow(win)
    raiseWindow(win)
    ns.Hub.SyncEscape()
end

ns.OnChange(function(key, what)
    if what == "settings" then
        if separate() then
            if frame and frame:IsShown() then
                ns.FadeHide(frame)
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
        if not isLive(key) then
            ns.FadeHide(solo.frame)
        else
            solo.thread:Refresh(what == "heard" or what == "sent" or what == "settings", what == "settings")
            titleSolo(solo)
            if what == "heard" or what == "sent" then
                ns.Read(ns.Get(key))
            end
        end
    end
    if whoFrame and whoFrame:IsShown() and (what == "discovery" or what == "settings") then
        renderWhoWindow()
    end
    if not frame or not frame:IsShown() then
        hubDirty = true
        return
    end
    -- Presence: update dots/zone only — full Render was rebuilding the list on every friend event.
    if what == "presence" then
        if thread and picked then
            thread:Refresh(false, false)
        end
        for i = 1, #rows do
            local button = rows[i]
            local c = button and button.convo
            if button and button:IsShown() and button.dot and c then
                local pinfo = (not c.group and not c.demo and ns.Presence and ns.Presence.Get) and ns.Presence.Get(c) or nil
                if pinfo and ns.Presence.StatusColor then
                    local dr, dg, db = ns.Presence.StatusColor(pinfo.status)
                    button.dot:SetColorTexture(dr, dg, db, 1)
                    button.dot:Show()
                else
                    button.dot:Hide()
                end
            end
        end
        return
    end
    if picked and not isLive(picked) then
        local listNow = ns.List()
        picked = listNow[1] and listNow[1].key or nil
        thread:SetKey(picked)
    elseif thread and (what == "settings" or key == nil or key == picked or (key and ns.ViewKey and ns.ViewKey(key) == picked)) then
        thread:Refresh(what == "heard" or what == "sent", what == "settings")
        if (what == "heard" or what == "sent") and picked then
            ns.Read(ns.Get(picked))
        end
    end
    ns.Hub.Render()
end)

SLASH_WHISPERWELL1 = "/ww"
SLASH_WHISPERWELL2 = "/whisperwell"
SlashCmdList.WHISPERWELL = function(msg)
    msg = msg or ""
    local cmd, rest = string.match(msg, "^%s*(%S+)%s*(.-)%s*$")
    if cmd then
        cmd = string.lower(cmd)
    end
    if cmd == "help" or cmd == "?" then
        if ns.PrintSlashHelp then
            ns.PrintSlashHelp()
        end
        return
    end
    if cmd == "debug" then
        ns.ShowDebug()
        return
    end
    if cmd == "history" then
        if ns.History and ns.History.Open then
            ns.History.Open()
        end
        return
    end
    if cmd == "group" then
        if ns.Peer and ns.Peer.CreateGroup then
            local g = ns.Peer.CreateGroup(rest and rest ~= "" and rest or "Whisperwell Group")
            if g and ns.OpenConversation then
                ns.OpenConversation(g)
            end
        end
        return
    end
    if cmd == "who" then
        ns.Hub.OpenWho()
        return
    end
    if not ns.RequireChat() then
        return
    end
    if cmd == "away" then
        if rest and rest ~= "" then
            ns.SetSetting("awayText", rest)
            ns.SetSetting("awayOn", true)
            ns.Print("Away reply on.")
        else
            local on = not ns.Setting("awayOn")
            ns.SetSetting("awayOn", on)
            if on then
                ns.Print("Away reply on.")
            else
                ns.Print("Away reply off.")
            end
        end
        return
    end
    if cmd == "demo" then
        local which = rest and string.lower(rest) or ""
        if which == "off" or which == "clear" or which == "stop" then
            if ns.ClearDemo() then
                ns.Print("Demo cleared.")
            end
        else
            ns.PlayDemo()
        end
        return
    end
    if cmd == "tutorial" or cmd == "tour" then
        if not ns.Tutorial then
            return
        end
        local which = rest and string.lower(rest) or ""
        if which == "reset" or which == "clear" then
            ns.Tutorial.Reset()
            ns.Tutorial.SetNever(false)
            ns.Print("Tutorial reset. Open /ww or wait a moment for the welcome tour.")
        else
            if ns.Tutorial.Replay then
                ns.Tutorial.Replay()
            end
        end
        return
    end
    if cmd == "options" or cmd == "config" then
        ns.OpenSettings()
        return
    end
    ns.Hub.Toggle()
end
