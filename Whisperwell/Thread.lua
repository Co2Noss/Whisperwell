local _, ns = ...

ns.Thread = {}

local function clock(stamp)
    local mode = ns.Setting("clock") or "24"
    if mode == "off" or type(stamp) ~= "number" then
        return ""
    end
    if mode == "12" then
        local hour = tonumber(date("%I", stamp))
        local minute = date("%M", stamp)
        local ampm = date("%p", stamp)
        if hour and type(minute) == "string" then
            return hour .. ":" .. minute .. " " .. (ampm or "")
        end
        return date("%I:%M %p", stamp)
    end
    return date("%H:%M", stamp)
end

function ns.Thread.New(parent, underBar, bare)
    local thread = {}
    thread.bare = bare and true or false
    local host = CreateFrame("Frame", nil, parent)
    host:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    host:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    ns.RegisterInset(host)

    local header = CreateFrame("Frame", nil, host)
    header:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, 0)
    header:SetHeight(28)

    local icon = header:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("LEFT", header, "LEFT", 8, -2)
    icon:Hide()

    local name = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("LEFT", header, "LEFT", 10, -2)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    ns.TrackFont(name, "name")

    local function link(text, handler, tip)
        local button = CreateFrame("Button", nil, header)
        button:SetSize(44, 18)
        local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetAllPoints()
        label:SetJustifyH("CENTER")
        button.label = label
        ns.TrackFont(label, "message")
        label:SetText(text)
        ns.TrackButton(button)
        button:SetScript("OnClick", function()
            if thread.key and handler then
                handler(ns.Get(thread.key))
            end
        end)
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

    local clearBtn = link("Clear", function(c)
        if c then ns.Forget(c) end
    end, "Deletes this conversation.")
    clearBtn:SetPoint("RIGHT", header, "RIGHT", -8, -2)
    local noteBtn = link("Note", function(c)
        if c then ns.PromptNote(c) end
    end, "A private reminder. Only you see it.")
    noteBtn:SetPoint("RIGHT", clearBtn, "LEFT", -4, 0)
    local pinBtn = link("Pin", function(c)
        if c then ns.Pin(c, not c.pinned) end
    end, "Keeps this conversation when older ones are removed.")
    pinBtn:SetPoint("RIGHT", noteBtn, "LEFT", -4, 0)
    name:SetPoint("RIGHT", pinBtn, "LEFT", -8, 0)

    local input = CreateFrame("EditBox", nil, host)
    input:SetFontObject("GameFontHighlight")
    input:SetAutoFocus(false)
    input:SetHeight(22)
    input:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 8, 8)
    input:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -8, 8)
    input:SetMaxLetters(255)
    input:SetScript("OnEnterPressed", function(self)
        local c = thread.key and ns.Get(thread.key)
        if c and ns.Send(c, self:GetText() or "") then
            self:SetText("")
        end
    end)
    input:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    ns.TrackEdit(input)

    local empty = host:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    empty:SetPoint("CENTER", host, "CENTER", 0, 8)
    ns.TrackFont(empty, "message")
    empty:SetText("No conversation yet.")

    local log = CreateFrame("ScrollingMessageFrame", nil, host)
    log:SetFontObject("GameFontHighlight")
    if bare then
        header:Hide()
        log:SetPoint("TOPLEFT", host, "TOPLEFT", 8, -4)
    else
        log:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 8, -4)
    end
    log:SetPoint("BOTTOMRIGHT", input, "TOPRIGHT", 0, 6)
    log:SetJustifyH("LEFT")
    log:SetFading(false)
    log:SetMaxLines(80)
    log:SetIndentedWordWrap(true)
    log:SetHyperlinksEnabled(true)
    log:EnableMouseWheel(true)
    log:SetScript("OnMouseWheel", function(self, delta)
        if delta > 0 then
            self:ScrollUp()
        else
            self:ScrollDown()
        end
    end)
    log:SetScript("OnHyperlinkClick", function(_, link, text, button)
        SetItemRef(link, text, button)
    end)
    ns.TrackFont(log, "message")

    thread.host = host
    thread.header = header
    thread.icon = icon
    thread.name = name
    thread.pinBtn = pinBtn
    thread.noteBtn = noteBtn
    thread.input = input
    thread.log = log
    thread.empty = empty

    function thread:SetKey(key)
        self.key = key
        local c = key and ns.Get(key)
        if c then
            ns.Read(c)
        end
        self:Refresh(true)
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if self.key == key and self.host:IsShown() then
                    self:Refresh(true)
                end
            end)
        end
    end

    function thread:Refresh(scroll)
        local c = self.key and ns.Get(self.key)
        local pad = ns.Pad()
        local top = (underBar and ns.SkinEnabled()) and 25 or 0
        self.host:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -top)
        self.header:SetShown(not self.bare)
        self.header:SetHeight(self.bare and 1 or (ns.Setting("look") == "compact" and 22 or 28))
        self.input:SetPoint("BOTTOMLEFT", self.host, "BOTTOMLEFT", pad, pad)
        self.input:SetPoint("BOTTOMRIGHT", self.host, "BOTTOMRIGHT", -pad, pad)
        if self.bare then
            self.log:SetPoint("TOPLEFT", self.host, "TOPLEFT", pad, -4)
        else
            self.log:SetPoint("TOPLEFT", self.header, "BOTTOMLEFT", pad, -4)
        end
        self.log:SetFrameLevel(self.host:GetFrameLevel() + 4)
        if not c then
            self.icon:Hide()
            self.name:ClearAllPoints()
            self.name:SetPoint("LEFT", self.header, "LEFT", 10, -2)
            self.name:SetPoint("RIGHT", self.pinBtn, "LEFT", -8, 0)
            self.name:SetText("Whispers")
            self.name:SetTextColor(ns.NameColor(nil, false))
            self.pinBtn.label:SetText("Pin")
            self.log:Clear()
            self.empty:Show()
            self.input:Hide()
            return
        end
        self.input:Show()
        self.empty:Hide()
        self.name:ClearAllPoints()
        self.name:SetPoint("RIGHT", self.pinBtn, "LEFT", -8, 0)
        if ns.ApplyClassIcon(self.icon, c.class) then
            self.icon:SetSize(18, 18)
            self.name:SetPoint("LEFT", self.icon, "RIGHT", 6, 0)
        else
            self.name:SetPoint("LEFT", self.header, "LEFT", 10, -2)
        end
        self.name:SetText(ns.DisplayName(c))
        self.name:SetTextColor(ns.NameColor(c, false))
        self.pinBtn.label:SetText(c.pinned and "Unpin" or "Pin")
        self.noteBtn:SetShown(not c.bn)
        local br, bg, bb = ns.BodyColor()
        self.log:Clear()
        local cap = ns.Setting("maxLines") or 80
        self.log:SetMaxLines(cap)
        ns.ApplyFont(self.log, ns.Setting("messageSize"))
        local startAt = 1
        if #c.msgs > cap then
            startAt = #c.msgs - cap + 1
        end
        for i = startAt, #c.msgs do
            local line = c.msgs[i]
            local nr, ng, nb
            local lr, lg, lb
            if line.hist then
                nr, ng, nb = 0.54, 0.54, 0.54
                lr, lg, lb = 0.42, 0.42, 0.42
            else
                nr, ng, nb = ns.NameColor(c, line.me)
                lr, lg, lb = br, bg, bb
            end
            local who = line.me and "You" or ns.DisplayName(c)
            local stamp = clock(line.t)
            local when = stamp ~= "" and ("|cff8a8a8a" .. stamp .. "|r ") or ""
            self.log:AddMessage(when .. string.format(
                "|cff%s%s|r |cff%s%s|r",
                ns.Hex(nr, ng, nb), who, ns.Hex(lr, lg, lb), ns.Emote(line.text or "")
            ))
        end
        if scroll then
            self.log:ScrollToBottom()
        end
    end

    return thread
end
