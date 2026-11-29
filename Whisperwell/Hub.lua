local _, ns = ...

ns.Hub = {}

local frame, list, search, thread, empty, clearBtn
local rows = {}
local picked
local confirmClear = 0

local function query()
    if not search then return "" end
    local text = search:GetText() or ""
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    return string.lower(text)
end

local function matches(c, q)
    if q == "" then return true end
    local hay = string.lower(ns.DisplayName(c) or "")
    local note = ns.Note(c)
    if type(note) == "string" then
        hay = hay .. " " .. string.lower(note)
    end
    for i = 1, #c.msgs do
        local line = c.msgs[i].text
        if type(line) == "string" then
            hay = hay .. " " .. string.lower(line)
        end
    end
    return string.find(hay, q, 1, true) ~= nil
end

local function makeRow(parent)
    local button = CreateFrame("Button", nil, parent)
    button:SetHeight(40)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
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

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 12, -8)
    ns.TrackFont(title, "name")
    title:SetText("Whisperwell")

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

    search = CreateFrame("EditBox", nil, left)
    search:SetFontObject("GameFontHighlight")
    search:SetAutoFocus(false)
    search:SetHeight(22)
    search:SetPoint("TOPLEFT", 10, -8)
    search:SetPoint("TOPRIGHT", -10, -8)
    search:SetMaxLetters(64)
    search:SetScript("OnTextChanged", function()
        ns.Hub.Render()
    end)
    search:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    ns.TrackEdit(search)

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

    local scroll = CreateFrame("ScrollFrame", nil, left)
    scroll:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -6)
    scroll:SetPoint("BOTTOMRIGHT", clearBtn, "TOPRIGHT", 0, 6)
    scroll:EnableMouseWheel(true)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(200, 1)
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

    place()
    ns.PaintWindow(frame)
    ns.Restyle()
end

function ns.Hub.Showing(key)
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
            button.name:SetPoint("RIGHT", button, "RIGHT", -36, 0)
            button.sub:ClearAllPoints()
            button.sub:SetPoint("BOTTOMLEFT", indent, 4)
            button.sub:SetPoint("RIGHT", button, "RIGHT", -8, 0)
            button.name:SetText(ns.DisplayName(c))
            button.name:SetTextColor(ns.NameColor(c, false))
            local last = c.msgs[#c.msgs]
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

function ns.Hub.Open(key)
    if not frame then build() end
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
    if frame and frame:IsShown() then
        ns.Hub.Close()
    else
        ns.Hub.Open()
    end
end

ns.OnChange(function(key, what)
    if not frame or not frame:IsShown() then return end
    if what == "settings" then
        place()
    end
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
        local host = ns.Host()
        if host and host.OpenPlugin then
            host.OpenPlugin("Whisperwell")
        end
        return
    end
    ns.Hub.Toggle()
end
