local _, ns = ...

ns.Thread = {}

local ACTIONS = "Interface\\AddOns\\Whisperwell\\Media\\Actions\\"

-- Which header icon actions apply to this conversation right now.
local function actionsFor(c)
    if not c or c.demo then
        return false, false, false
    end
    local group = true
    if c.bn then
        local gameId = ns.GameAccountId(c.bn)
        group = gameId and type(BNInviteFriend) == "function" and true or false
    end
    local guild = ns.ShowGuildInvite(c) and true or false
    local who = not c.bn
    return group, guild, who
end
ns.ActionsFor = actionsFor

-- A 16px icon button for the chat title bars. onClick(button) runs only while it is enabled.
function ns.ActionIcon(parent, file, tip, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(16, 16)
    button:EnableMouse(true)
    local tex = button:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    tex:SetTexture(ACTIONS .. file)
    tex:SetVertexColor(0.92, 0.92, 0.92)
    button.tex = tex
    button.wwTip = tip
    button:SetScript("OnClick", function(self)
        if self.wwEnabled and onClick then
            if ns.SafeCall then
                ns.SafeCall("ActionIcon:" .. tostring(self.wwTip or tip), onClick, self)
            else
                onClick(self)
            end
        end
    end)
    button:SetScript("OnEnter", function(self)
        if self.wwEnabled then
            tex:SetVertexColor(1, 1, 1)
        end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns.L(self.wwTip or tip), 1, 1, 1, 1, true)
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self)
        local t = self.wwTint
        if t then
            tex:SetVertexColor(t[1], t[2], t[3])
        else
            tex:SetVertexColor(0.92, 0.92, 0.92)
        end
        GameTooltip:Hide()
    end)
    return button
end

-- Dims the icons that do not apply to conversation c (or nil).
-- icons = { copy, invite, guild, who, pin, history, clear }.
function ns.SetActionIcons(icons, c)
    if not icons then return end
    local group, guild, who = actionsFor(c)
    local function apply(button, on, tint, tip)
        if button then
            button.wwEnabled = on
            button.wwTint = tint
            if tip then
                button.wwTip = tip
            end
            if button.tex then
                if tint then
                    button.tex:SetVertexColor(tint[1], tint[2], tint[3])
                else
                    button.tex:SetVertexColor(0.92, 0.92, 0.92)
                end
            end
            button:SetAlpha(on and 1 or 0.3)
        end
    end
    apply(icons.invite, group)
    apply(icons.guild, guild)
    apply(icons.who, who)
    apply(icons.copy, ns.CanCopy(c))
    local pinned = c ~= nil and c.pinned and true or false
    apply(icons.pin, c ~= nil, pinned and { 1, 0.82, 0 } or nil,
        pinned and "Unpin" or "Keeps this conversation when older ones are removed.")
    apply(icons.history, c ~= nil and not c.bn and not c.demo)
    apply(icons.clear, c ~= nil)
end

-- True when conversation c has lines that Copy conversation can put on the clipboard.
function ns.CanCopy(c)
    return c ~= nil and not c.demo and type(c.msgs) == "table" and #c.msgs > 0
end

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

local function paintGradient(tex, r, g, b, topA, botA)
    if type(CreateColor) == "function" and type(tex.SetGradient) == "function" then
        tex:SetColorTexture(1, 1, 1, 1)
        tex:SetGradient("VERTICAL", CreateColor(r, g, b, botA), CreateColor(r, g, b, topA))
    else
        tex:SetColorTexture(r, g, b, (topA + botA) * 0.5)
    end
end

function ns.Thread.New(parent, underBar, bare)
    local thread = {}
    thread.bare = bare and true or false
    local host = CreateFrame("Frame", nil, parent)
    host:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    host:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    ns.RegisterInset(host)

    local peerLayer = CreateFrame("Frame", nil, host)
    peerLayer:SetAllPoints(host)
    if peerLayer.EnableMouse then peerLayer:EnableMouse(false) end
    peerLayer.wwNoClick = true
    thread.peerLayer = peerLayer

    local peerTint = peerLayer:CreateTexture(nil, "BACKGROUND")
    peerTint:SetAllPoints()
    peerTint:SetColorTexture(1, 0.82, 0, 0.24)
    peerTint:Hide()
    thread.peerTint = peerTint

    local peerGlow = peerLayer:CreateTexture(nil, "BORDER")
    peerGlow:SetHeight(42)
    peerGlow:SetPoint("TOPLEFT", peerLayer, "TOPLEFT", 2, -2)
    peerGlow:SetPoint("TOPRIGHT", peerLayer, "TOPRIGHT", -2, -2)
    peerGlow:SetColorTexture(1, 0.82, 0, 0.35)
    peerGlow:Hide()
    thread.peerGlow = peerGlow

    local peerBar = peerLayer:CreateTexture(nil, "OVERLAY")
    peerBar:SetHeight(3)
    peerBar:SetPoint("TOPLEFT", peerLayer, "TOPLEFT", 1, -1)
    peerBar:SetPoint("TOPRIGHT", peerLayer, "TOPRIGHT", -1, -1)
    peerBar:SetColorTexture(1, 0.82, 0, 1)
    peerBar:Hide()
    thread.peerBar = peerBar

    local peerEdge = peerLayer:CreateTexture(nil, "OVERLAY")
    peerEdge:SetHeight(2)
    peerEdge:SetPoint("BOTTOMLEFT", peerLayer, "BOTTOMLEFT", 1, 1)
    peerEdge:SetPoint("BOTTOMRIGHT", peerLayer, "BOTTOMRIGHT", -1, 1)
    peerEdge:SetColorTexture(1, 0.82, 0, 0.75)
    peerEdge:Hide()
    thread.peerEdge = peerEdge

    local peerLeft = peerLayer:CreateTexture(nil, "OVERLAY")
    peerLeft:SetWidth(2)
    peerLeft:SetPoint("TOPLEFT", peerLayer, "TOPLEFT", 1, -4)
    peerLeft:SetPoint("BOTTOMLEFT", peerLayer, "BOTTOMLEFT", 1, 3)
    peerLeft:SetColorTexture(1, 0.82, 0, 0.65)
    peerLeft:Hide()
    thread.peerLeft = peerLeft

    local peerRight = peerLayer:CreateTexture(nil, "OVERLAY")
    peerRight:SetWidth(2)
    peerRight:SetPoint("TOPRIGHT", peerLayer, "TOPRIGHT", -1, -4)
    peerRight:SetPoint("BOTTOMRIGHT", peerLayer, "BOTTOMRIGHT", -1, 3)
    peerRight:SetColorTexture(1, 0.82, 0, 0.65)
    peerRight:Hide()
    thread.peerRight = peerRight

    local peerDivider = peerLayer:CreateTexture(nil, "ARTWORK")
    peerDivider:SetHeight(1)
    peerDivider:SetPoint("TOPLEFT", peerLayer, "TOPLEFT", 6, -28)
    peerDivider:SetPoint("TOPRIGHT", peerLayer, "TOPRIGHT", -6, -28)
    peerDivider:SetColorTexture(1, 0.82, 0, 0.65)
    peerDivider:Hide()
    thread.peerDivider = peerDivider

    local peerInputLine = peerLayer:CreateTexture(nil, "OVERLAY")
    peerInputLine:SetHeight(2)
    peerInputLine:SetPoint("BOTTOMLEFT", peerLayer, "BOTTOMLEFT", 8, 6)
    peerInputLine:SetPoint("BOTTOMRIGHT", peerLayer, "BOTTOMRIGHT", -34, 6)
    peerInputLine:SetColorTexture(1, 0.82, 0, 0.85)
    peerInputLine:Hide()
    thread.peerInputLine = peerInputLine

    thread.peerTextures = {
        peerTint, peerGlow, peerBar, peerEdge, peerLeft, peerRight, peerDivider, peerInputLine,
    }

    local header = CreateFrame("Frame", nil, host)
    header:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, 0)
    header:SetHeight(28)

    local icon = header:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("LEFT", header, "LEFT", 8, -2)
    icon:Hide()

    local peerBadge = CreateFrame("Button", nil, header)
    peerBadge:SetSize(14, 14)
    peerBadge:EnableMouse(true)
    peerBadge:Hide()
    local badgeTex = peerBadge:CreateTexture(nil, "ARTWORK")
    badgeTex:SetAllPoints()
    badgeTex:SetTexture("Interface\\AddOns\\Whisperwell\\Media\\logo-ui.tga")
    peerBadge:SetScript("OnClick", function(self)
        local c = thread.key and ns.Get(thread.key)
        if c and ns.OpenMenu then
            ns.OpenMenu(self, c)
        end
    end)
    peerBadge:SetScript("OnEnter", function(self)
        local c = thread.key and ns.Get(thread.key)
        local info = c and ns.Peer and ns.Peer.Info(c)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns.L("Whisperwell Link"), 1, 0.82, 0, 1, true)
        if info and type(info.mood) == "string" and info.mood ~= "" then
            GameTooltip:AddLine(info.mood, 0.9, 0.9, 0.9, true)
        end
        GameTooltip:AddLine(ns.L("Click for room theme and nudge."), 0.65, 0.65, 0.65, true)
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    peerBadge:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    thread.peerBadge = peerBadge

    local name = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("LEFT", header, "LEFT", 10, -2)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    ns.TrackFont(name, "name")

    -- Header action icons. They dim when they do not apply to this conversation.
    local function keyed(fn)
        return function(button)
            local c = thread.key and ns.Get(thread.key)
            if c then
                fn(c, button)
            end
        end
    end
    local clearBtn = ns.ActionIcon(header, "clear.tga", "Closes this conversation. History is kept.", keyed(function(c)
        if c.group and ns.Peer and ns.Peer.LeaveGroup then
            ns.Peer.LeaveGroup(c)
        else
            ns.CloseConvo(c)
        end
    end))
    clearBtn:SetPoint("RIGHT", header, "RIGHT", -8, -2)
    local historyBtn = ns.ActionIcon(header, "note.tga", "Open whisper history.", keyed(function(c)
        if ns.History and ns.History.Open then
            ns.History.Open(c)
        end
    end))
    historyBtn:SetPoint("RIGHT", clearBtn, "LEFT", -4, 0)
    local pinBtn = ns.ActionIcon(header, "pin.tga", "Keeps this conversation when older ones are removed.", keyed(function(c)
        ns.Pin(c, not c.pinned)
    end))
    pinBtn:SetPoint("RIGHT", historyBtn, "LEFT", -4, 0)

    local whoBtn = ns.ActionIcon(header, "who.tga", "Who", keyed(function(c, button)
        ns.Who(button, c)
    end))
    whoBtn:SetPoint("RIGHT", pinBtn, "LEFT", -8, 0)
    local guildBtn = ns.ActionIcon(header, "guild.tga", "Invite to guild", keyed(function(c)
        ns.GuildInvite(c)
    end))
    guildBtn:SetPoint("RIGHT", whoBtn, "LEFT", -4, 0)
    local inviteBtn = ns.ActionIcon(header, "invite.tga", "Invite to group", keyed(function(c)
        ns.Invite(c)
    end))
    inviteBtn:SetPoint("RIGHT", guildBtn, "LEFT", -4, 0)
    local copyBtn = ns.ActionIcon(header, "copy.tga", "Copy conversation", keyed(function(c)
        ns.CopyConversation(c)
    end))
    copyBtn:SetPoint("RIGHT", inviteBtn, "LEFT", -4, 0)
    thread.icons = {
        copy = copyBtn,
        invite = inviteBtn,
        guild = guildBtn,
        who = whoBtn,
        pin = pinBtn,
        history = historyBtn,
        clear = clearBtn,
    }
    name:SetPoint("RIGHT", copyBtn, "LEFT", -8, 0)

    local input = CreateFrame("EditBox", nil, host)
    input:SetFontObject("GameFontHighlight")
    input:SetAutoFocus(false)
    input:SetHeight(22)
    input:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 8, 8)
    input:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -34, 8)
    input:SetMaxLetters(255)
    input:SetScript("OnEnterPressed", function(self)
        local c = thread.key and ns.Get(thread.key)
        if c and ns.Send(c, self:GetText() or "") then
            if ns.Peer and ns.Peer.NotifyTyping then
                ns.Peer.NotifyTyping(c, false)
            end
            self:SetText("")
        end
    end)
    input:SetScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        local c = thread.key and ns.Get(thread.key)
        if c and ns.Peer and ns.Peer.NotifyTyping then
            local txt = self:GetText()
            ns.Peer.NotifyTyping(c, type(txt) == "string" and txt ~= "")
        end
    end)
    input:SetScript("OnEscapePressed", function(self)
        if thread.emojiCatch then
            if thread.emojiCatch.wwDismiss then
                thread.emojiCatch.wwDismiss()
            else
                thread.emojiCatch:Hide()
            end
        end
        self:ClearFocus()
    end)
    ns.TrackEdit(input)

    local emojiBtn = CreateFrame("Button", nil, host)
    emojiBtn:SetSize(22, 22)
    emojiBtn:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -8, 8)
    emojiBtn:Hide()
    local emojiIcon = emojiBtn:CreateTexture(nil, "ARTWORK")
    emojiIcon:SetAllPoints()
    emojiIcon:SetTexture("Interface\\AddOns\\Whisperwell\\Media\\Emoji\\smile.tga")
    emojiBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L("Emoji"), 1, 1, 1, 1, true)
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    emojiBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local emojiCatch = CreateFrame("Button", nil, UIParent)
    emojiCatch:SetAllPoints(UIParent)
    emojiCatch:SetFrameStrata("FULLSCREEN_DIALOG")
    emojiCatch:Hide()
    local shade = emojiCatch:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    if shade.SetColorTexture then
        shade:SetColorTexture(0, 0, 0, 0.2)
    end
    emojiCatch:SetScript("OnClick", function(self)
        if self.wwDismiss then
            self.wwDismiss()
        else
            self:Hide()
        end
    end)
    if emojiCatch.SetPropagateKeyboardInput then
        emojiCatch:EnableKeyboard(true)
        emojiCatch:SetScript("OnKeyDown", function(self, key)
            if key == "ESCAPE" then
                self:SetPropagateKeyboardInput(false)
                if self.wwDismiss then
                    self.wwDismiss()
                else
                    self:Hide()
                end
            else
                self:SetPropagateKeyboardInput(true)
            end
        end)
    end
    local emojiPop = CreateFrame("Frame", nil, emojiCatch)
    emojiPop:SetFrameStrata("FULLSCREEN_DIALOG")
    emojiPop:SetClampedToScreen(true)
    local emojiBg = emojiPop:CreateTexture(nil, "BACKGROUND")
    emojiBg:SetAllPoints()
    if emojiBg.SetColorTexture then
        emojiBg:SetColorTexture(0.09, 0.08, 0.07, 0.96)
    end
    local cols = 6
    local cell = 26
    local popPad = 6
    local choices = ns.Emoji or {}
    local rows = math.ceil(#choices / cols)
    if rows < 1 then
        rows = 1
    end
    emojiPop:SetSize(popPad * 2 + cols * cell, popPad * 2 + rows * cell)
    emojiPop:SetScript("OnShow", function(self)
        self:SetFrameLevel(emojiCatch:GetFrameLevel() + 10)
    end)
    if emojiBg.Hide then
        emojiBg:Hide()
    end
    ns.RegisterRound(emojiPop, { 0.09, 0.08, 0.07, 0.96 }, { 0.32, 0.28, 0.22, 1 })
    local function dropEmoji()
        if ns.FadeStop then
            ns.FadeStop(emojiPop)
        end
        emojiPop:Hide()
        emojiPop:SetAlpha(1)
        emojiCatch:Hide()
    end
    local function dismissEmoji()
        ns.FadeHide(emojiPop, function()
            emojiCatch:Hide()
        end)
    end
    local function showEmoji()
        emojiCatch:SetAlpha(1)
        emojiCatch:Show()
        ns.FadeShow(emojiPop)
    end
    emojiCatch.wwDismiss = dismissEmoji
    emojiCatch.wwDrop = dropEmoji
    for i = 1, #choices do
        local file = choices[i][1]
        local token = choices[i][2]
        local pick = CreateFrame("Button", nil, emojiPop)
        pick:SetSize(cell - 2, cell - 2)
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)
        pick:SetPoint("TOPLEFT", emojiPop, "TOPLEFT", popPad + col * cell + 1, -(popPad + row * cell + 1))
        local face = pick:CreateTexture(nil, "ARTWORK")
        face:SetAllPoints()
        face:SetTexture("Interface\\AddOns\\Whisperwell\\Media\\Emoji\\" .. file .. ".tga")
        pick:SetScript("OnClick", function()
            local c = thread.key and ns.Get(thread.key)
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and c and ns.Peer and ns.Peer.IsLinked(c) then
                ns.Peer.SendStamp(c, file)
                dismissEmoji()
                return
            end
            local edit = thread.input
            edit:SetFocus()
            local current = edit:GetText() or ""
            local insert = token
            if current ~= "" and not string.match(string.sub(current, -1), "%s") then
                insert = " " .. insert
            end
            edit:Insert(insert .. " ")
            dismissEmoji()
        end)
        pick:SetScript("OnEnter", function(self)
            face:SetVertexColor(1, 1, 1)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(token, 1, 1, 1, 1, true)
            GameTooltip:SetFrameStrata("TOOLTIP")
            GameTooltip:Show()
        end)
        pick:SetScript("OnLeave", function()
            face:SetVertexColor(0.92, 0.92, 0.92)
            GameTooltip:Hide()
        end)
    end
    emojiBtn:SetScript("OnClick", function()
        if emojiCatch:IsShown() then
            dismissEmoji()
            return
        end
        emojiPop:ClearAllPoints()
        emojiPop:SetPoint("BOTTOMRIGHT", emojiBtn, "TOPRIGHT", 0, 6)
        showEmoji()
    end)
    host:SetScript("OnHide", function()
        dropEmoji()
    end)
    thread.emojiBtn = emojiBtn
    thread.emojiCatch = emojiCatch

    local empty = host:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    empty:SetPoint("CENTER", host, "CENTER", 0, 8)
    ns.TrackFont(empty, "message")
    empty:SetText(ns.L("No conversation yet."))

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
    local statusLeft = host:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusLeft:SetJustifyH("LEFT")
    statusLeft:SetWordWrap(false)
    statusLeft:SetTextColor(0.7, 0.85, 0.9)
    statusLeft:Hide()
    ns.TrackFont(statusLeft, "message")
    thread.statusLeft = statusLeft

    local statusRight = host:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusRight:SetJustifyH("RIGHT")
    statusRight:SetWordWrap(false)
    statusRight:SetTextColor(0.65, 0.65, 0.7)
    statusRight:Hide()
    ns.TrackFont(statusRight, "message")
    thread.statusRight = statusRight

    -- Compact 6-emoji quick-reaction popup for linked peers.
    local reactPop = CreateFrame("Frame", nil, UIParent)
    reactPop:SetSize(6 * 24 + 8, 28)
    reactPop:SetFrameStrata("TOOLTIP")
    reactPop:EnableMouse(true)
    reactPop:Hide()
    if ns.RegisterPlate then ns.RegisterPlate(reactPop) end
    local reactSeq = nil
    local quickList = (ns.Peer and ns.Peer.QUICK_REACTIONS) or { "smile", "laugh", "heart", "thumbsup", "cry", "fire" }
    for i = 1, #quickList do
        local emojiKey = quickList[i]
        local rb = CreateFrame("Button", nil, reactPop)
        rb:SetSize(20, 20)
        rb:SetPoint("LEFT", reactPop, "LEFT", 4 + (i - 1) * 24, 0)
        local rtex = rb:CreateTexture(nil, "ARTWORK")
        rtex:SetAllPoints()
        rtex:SetTexture("Interface\\AddOns\\Whisperwell\\Media\\Emoji\\" .. emojiKey .. ".tga")
        rb:SetScript("OnClick", function()
            local c = thread.key and ns.Get(thread.key)
            if c and reactSeq and ns.Peer and ns.Peer.ToggleReaction then
                ns.Peer.ToggleReaction(c, reactSeq, emojiKey)
            end
            reactPop:Hide()
        end)
    end
    thread.reactPop = reactPop

    -- Only our own web-address and peer-reaction links exist in this log (incoming pipes are escaped),
    -- so nothing else is passed to SetItemRef.
    log:SetScript("OnHyperlinkEnter", function(self, link)
        if type(link) == "string" and string.sub(link, 1, 18) == "whisperwell:react:" then
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            GameTooltip:SetText(ns.L("Click to react."), 1, 1, 1, 1, true)
            GameTooltip:SetFrameStrata("TOOLTIP")
            GameTooltip:Show()
            return
        end
        if not ns.LinkUrl(link) then
            return
        end
        local trusted = ns.IsTrustedPeer(thread.key and ns.Get(thread.key))
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        if not trusted then
            GameTooltip:SetText(ns.L("Link from someone not on your friends list. Check it first."), 1, 0.7, 0.3, 1, true)
            GameTooltip:AddLine(ns.L("Click to copy this link."), 0.6, 0.6, 0.6, true)
        else
            GameTooltip:SetText(ns.L("Click to copy this link."), 1, 1, 1, 1, true)
        end
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    log:SetScript("OnHyperlinkLeave", function()
        GameTooltip:Hide()
    end)
    log:SetScript("OnHyperlinkClick", function(_, link)
        if type(link) == "string" and string.sub(link, 1, 18) == "whisperwell:react:" then
            local seq = tonumber(string.sub(link, 19))
            if seq then
                reactSeq = seq
                if ns.PaintPlate then ns.PaintPlate(reactPop) end
                reactPop:ClearAllPoints()
                local x, y = GetCursorPosition()
                local s = UIParent:GetEffectiveScale()
                if type(x) == "number" and type(y) == "number" and type(s) == "number" and s > 0 then
                    reactPop:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / s, y / s + 6)
                else
                    reactPop:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
                end
                reactPop:Show()
            end
            return
        end
        local url = ns.LinkUrl(link)
        if not url then
            return
        end
        ns.ShowLink(url, ns.IsTrustedPeer(thread.key and ns.Get(thread.key)))
    end)
    ns.TrackFont(log, "message")

    thread.host = host
    thread.header = header
    thread.icon = icon
    thread.name = name
    thread.pinBtn = pinBtn
    thread.historyBtn = historyBtn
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

    function thread:RefreshStatus(c, linked, peerInfo)
        if c == nil then
            c = self.key and ns.Get(self.key)
        end
        if not c then
            self.log:SetPoint("BOTTOMRIGHT", self.input, "TOPRIGHT", 0, 6)
            self.statusLeft:Hide()
            self.statusRight:Hide()
            return
        end
        if linked == nil then
            linked = ns.Peer and ns.Peer.IsLinked(c) and true or false
        end
        if linked and peerInfo == nil then
            peerInfo = ns.Peer.Info(c)
        end
        -- Slim 14px status bar between log and input for linked peers.
        if linked then
            self.log:SetPoint("BOTTOMRIGHT", self.input, "TOPRIGHT", 0, 20)
            self.statusLeft:ClearAllPoints()
            self.statusLeft:SetPoint("BOTTOMLEFT", self.input, "TOPLEFT", 2, 3)
            self.statusLeft:SetPoint("BOTTOMRIGHT", self.input, "TOPRIGHT", -70, 3)
            self.statusRight:ClearAllPoints()
            self.statusRight:SetPoint("BOTTOMRIGHT", self.input, "TOPRIGHT", -2, 3)
            local typing = ns.Peer.IsTyping(c)
            if typing then
                self.statusLeft:SetText(ns.Lf("%1$s is typing...", ns.DisplayName(c)))
            else
                self.statusLeft:SetText("")
            end
            self.statusLeft:SetShown(typing)
            local rightText = ""
            if peerInfo and type(peerInfo.seenSeq) == "number" and peerInfo.seenSeq > 0 then
                rightText = ns.L("Seen")
            elseif peerInfo and type(peerInfo.mood) == "string" and peerInfo.mood ~= "" then
                rightText = peerInfo.mood
            end
            self.statusRight:SetText(rightText)
            self.statusRight:SetShown(rightText ~= "")
        else
            self.log:SetPoint("BOTTOMRIGHT", self.input, "TOPRIGHT", 0, 6)
            self.statusLeft:Hide()
            self.statusRight:Hide()
        end
    end

    function thread:Refresh(scroll, force)
        local c = self.key and ns.Get(self.key)
        local pad = ns.Pad()
        local top = (underBar and ns.SkinEnabled()) and 25 or 0
        self.host:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -top)
        self.header:SetShown(not self.bare)
        self.header:SetHeight(self.bare and 1 or (ns.Setting("look") == "compact" and 22 or 28))
        self.input:SetPoint("BOTTOMLEFT", self.host, "BOTTOMLEFT", pad, pad)
        self.input:SetPoint("BOTTOMRIGHT", self.host, "BOTTOMRIGHT", -(pad + 26), pad)
        self.emojiBtn:SetPoint("BOTTOMRIGHT", self.host, "BOTTOMRIGHT", -pad, pad)
        if self.bare then
            self.log:SetPoint("TOPLEFT", self.host, "TOPLEFT", pad, -4)
        else
            self.log:SetPoint("TOPLEFT", self.header, "BOTTOMLEFT", pad, -4)
        end
        local baseLevel = self.host:GetFrameLevel()
        if self.peerLayer then
            self.peerLayer:SetFrameLevel(baseLevel + 2)
        end
        if self.header and self.header.SetFrameLevel then
            self.header:SetFrameLevel(baseLevel + 3)
        end
        self.log:SetFrameLevel(baseLevel + 4)
        if self.input and self.input.SetFrameLevel then
            self.input:SetFrameLevel(baseLevel + 4)
        end
        if self.emojiBtn and self.emojiBtn.SetFrameLevel then
            self.emojiBtn:SetFrameLevel(baseLevel + 4)
        end
        if not c then
            if self.peerTextures then
                for i = 1, #self.peerTextures do
                    self.peerTextures[i]:Hide()
                end
            end
            self.icon:Hide()
            self.name:ClearAllPoints()
            self.name:SetPoint("LEFT", self.header, "LEFT", 10, -2)
            self.name:SetPoint("RIGHT", self.icons.copy, "LEFT", -8, 0)
            self.name:SetText(ns.L("Whispers"))
            self.name:SetTextColor(ns.NameColor(nil, false))
            ns.SetActionIcons(self.icons, nil)
            self.renderedKey = nil
            self.renderedRev = nil
            self.renderedCount = nil
            self.log:Clear()
            self:RefreshStatus(nil, false, nil)
            self.empty:Show()
            self.input:Hide()
            self.emojiBtn:Hide()
            if self.emojiCatch.wwDrop then
                self.emojiCatch.wwDrop()
            else
                self.emojiCatch:Hide()
            end
            return
        end
        self.input:Show()
        self.emojiBtn:Show()
        self.empty:Hide()
        local linked = ns.Peer and ns.Peer.IsLinked(c) and true or false
        local peerInfo = linked and ns.Peer.Info(c) or nil
        local tr, tg, tb
        if ns.Peer and ns.Peer.ThemeColor then
            tr, tg, tb = ns.Peer.ThemeColor(c)
        end
        if tr and tg and tb then
            paintGradient(self.peerTint, tr, tg, tb, 0.34, 0.14)
            self.peerTint:Show()
            if self.peerGlow then
                paintGradient(self.peerGlow, tr, tg, tb, 0.42, 0.0)
                self.peerGlow:Show()
            end
            self.peerBar:SetColorTexture(tr, tg, tb, 1.0)
            self.peerBar:Show()
            if self.peerEdge then
                self.peerEdge:SetColorTexture(tr, tg, tb, 0.75)
                self.peerEdge:Show()
            end
            if self.peerLeft then
                self.peerLeft:SetColorTexture(tr, tg, tb, 0.65)
                self.peerLeft:Show()
            end
            if self.peerRight then
                self.peerRight:SetColorTexture(tr, tg, tb, 0.65)
                self.peerRight:Show()
            end
            if self.peerDivider then
                self.peerDivider:SetColorTexture(tr, tg, tb, 0.65)
                self.peerDivider:SetShown(not self.bare)
            end
            if self.peerInputLine then
                self.peerInputLine:SetColorTexture(tr, tg, tb, 0.85)
                self.peerInputLine:Show()
            end
        else
            if self.peerTextures then
                for i = 1, #self.peerTextures do
                    self.peerTextures[i]:Hide()
                end
            end
        end
        self.name:ClearAllPoints()
        if linked and self.peerBadge then
            self.peerBadge:ClearAllPoints()
            self.peerBadge:SetPoint("RIGHT", self.icons.copy, "LEFT", -6, 0)
            self.peerBadge:Show()
            self.name:SetPoint("RIGHT", self.peerBadge, "LEFT", -4, 0)
        else
            if self.peerBadge then self.peerBadge:Hide() end
            self.name:SetPoint("RIGHT", self.icons.copy, "LEFT", -8, 0)
        end
        if ns.ConvoIcon(self.icon, c) then
            self.icon:SetSize(18, 18)
            self.name:SetPoint("LEFT", self.icon, "RIGHT", 6, 0)
        else
            self.name:SetPoint("LEFT", self.header, "LEFT", 10, -2)
        end
        self.name:SetText(ns.DisplayName(c))
        self.name:SetTextColor(ns.NameColor(c, false))
        ns.SetActionIcons(self.icons, c)
        self.historyBtn:SetShown(not c.demo)

        self:RefreshStatus(c, linked, peerInfo)

        local activeFont = c.myFont
        if (not activeFont or activeFont == "") and ns.Setting("peerApplyFont") ~= false then
            if peerInfo and peerInfo.font and peerInfo.font ~= "" then
                activeFont = peerInfo.font
            elseif c.group and c.groupFont and c.groupFont ~= "" then
                activeFont = c.groupFont
            end
        end
        if not activeFont or activeFont == "" then
            activeFont = ns.Setting("peerFont") or ""
        end
        local cap = ns.Setting("maxLines") or 80
        local msgRev = c.msgRev or 0
        local msgCount = type(c.msgs) == "table" and #c.msgs or 0
        local fontSetting = ns.Setting("font") or ""
        local themeSetting = (ns.CurrentTheme and ns.CurrentTheme()) or ns.Setting("theme") or ""
        local lookSetting = ns.Setting("look") or ""
        local clockSetting = ns.Setting("clock") or "24"
        local sizeSetting = ns.Setting("messageSize") or 12
        local outlineSetting = ns.Setting("outline") or ""
        local myHex = ns.Peer and ns.Peer.CleanHex(ns.Setting("peerColor") or "") or ""
        local peerHex = peerInfo and peerInfo.color or ""
        local trusted = ns.IsTrustedPeer(c) and true or false
        local peerTheme = c.peerTheme or "default"

        if not force
            and self.renderedKey == c.key
            and self.renderedRev == msgRev
            and self.renderedCount == msgCount
            and self.renderedFont == activeFont
            and self.renderedFontSetting == fontSetting
            and self.renderedTheme == themeSetting
            and self.renderedLook == lookSetting
            and self.renderedClock == clockSetting
            and self.renderedSize == sizeSetting
            and self.renderedOutline == outlineSetting
            and self.renderedMaxLines == cap
            and self.renderedMyHex == myHex
            and self.renderedPeerHex == peerHex
            and self.renderedTrusted == trusted
            and self.renderedLinked == linked
            and self.renderedPeerTheme == peerTheme then
            if scroll then
                self.log:ScrollToBottom()
            end
            return
        end

        self.renderedKey = c.key
        self.renderedRev = msgRev
        self.renderedCount = msgCount
        self.renderedFont = activeFont
        self.renderedFontSetting = fontSetting
        self.renderedTheme = themeSetting
        self.renderedLook = lookSetting
        self.renderedClock = clockSetting
        self.renderedSize = sizeSetting
        self.renderedOutline = outlineSetting
        self.renderedMaxLines = cap
        self.renderedMyHex = myHex
        self.renderedPeerHex = peerHex
        self.renderedTrusted = trusted
        self.renderedLinked = linked
        self.renderedPeerTheme = peerTheme

        local br, bg, bb = ns.BodyColor()
        self.log:Clear()
        self.log:SetMaxLines(cap)
        ns.ApplyFont(self.log, ns.Setting("messageSize"))
        ns.ApplyFont(self.input, ns.Setting("messageSize"))
        if activeFont ~= "" and ns.Peer and ns.Peer.FONTS then
            local fpath = ns.Peer.FONTS[activeFont]
            local sz = ns.Setting("messageSize") or 13
            local fl = ns.OutlineFlag and ns.OutlineFlag() or ""
            if fpath and self.log.SetFont then
                pcall(self.log.SetFont, self.log, fpath, sz, fl)
            end
            if fpath and self.input and self.input.SetFont then
                pcall(self.input.SetFont, self.input, fpath, sz, fl)
            end
        end
        local startAt = 1
        if #c.msgs > cap then
            startAt = #c.msgs - cap + 1
        end
        for i = startAt, #c.msgs do
            local line = c.msgs[i]
            local nr, ng, nb
            local lr, lg, lb
            if line.hist or line.notice then
                nr, ng, nb = 0.54, 0.54, 0.54
                lr, lg, lb = 0.42, 0.42, 0.42
            else
                nr, ng, nb = ns.NameColor(c, line.me)
                lr, lg, lb = br, bg, bb
            end
            local who
            if line.notice then
                who = ""
            elseif line.me then
                who = ns.L("You")
            elseif c.group and line.sender and line.sender ~= "" then
                who = line.sender
            else
                who = ns.DisplayName(c)
            end
            local stamp = clock(line.t)
            local when = stamp ~= "" and ("|cff8a8a8a" .. stamp .. "|r ") or ""
            local bodyHex = ns.Hex(lr, lg, lb)
            if not line.hist and not line.notice then
                if line.me and myHex ~= "" then
                    bodyHex = myHex
                elseif not line.me and peerHex ~= "" then
                    bodyHex = peerHex
                end
            end
            local body
            if line.stamp then
                body = "|TInterface\\AddOns\\Whisperwell\\Media\\Emoji\\" .. line.stamp .. ".tga:40:40|t"
            else
                body = ns.RenderLine(line.text or "", line.me or trusted)
            end
            local tail = ""
            if linked and not line.hist and type(line.seq) == "number" then
                tail = " |Hwhisperwell:react:" .. tostring(line.seq) .. "|h|cff888888[+]|r|h"
                if type(line.reactions) == "table" then
                    for emojiKey, whoReacted in pairs(line.reactions) do
                        if type(whoReacted) == "table" and (whoReacted.me or whoReacted.peer) then
                            tail = tail .. " |TInterface\\AddOns\\Whisperwell\\Media\\Emoji\\" .. emojiKey .. ".tga:14:14|t"
                        end
                    end
                end
            end
            self.log:AddMessage(when .. string.format(
                "|cff%s%s|r |cff%s%s|r%s",
                ns.Hex(nr, ng, nb), who, bodyHex, body, tail
            ))
        end
        if scroll then
            self.log:ScrollToBottom()
        end
    end

    return thread
end
