local _, ns = ...

ns.Thread = {}

-- Teal rail for Peer Link quote blocks inside ScrollingMessageFrame (ASCII-safe).
local QUOTE_RAIL = "|TInterface\\Buttons\\WHITE8X8:12:3:0:0:8:8:0:8:0:8:12:210:159|t "

local function quoteAuthorName(c, quote)
    if type(quote) ~= "table" then
        return nil
    end
    if type(quote.name) == "string" and quote.name ~= "" then
        return quote.name
    end
    local seq = tonumber(quote.seq)
    if not seq or not c or type(c.msgs) ~= "table" then
        return nil
    end
    for i = #c.msgs, 1, -1 do
        local m = c.msgs[i]
        if m and m.seq == seq then
            if m.me then
                return ns.L("You")
            end
            return m.from or ns.DisplayName(c)
        end
    end
    return nil
end

local function paintQuoteBlock(log, c, quote)
    if not log or type(quote) ~= "table" then
        return
    end
    local text = type(quote.text) == "string" and quote.text or ""
    if text == "" then
        return
    end
    local author = quoteAuthorName(c, quote)
    local head = author and ns.EscapePipes(author) or ns.L("Reply")
    log:AddMessage("  " .. QUOTE_RAIL .. "|cff6e7c85" .. head .. "|r")
    log:AddMessage("  " .. QUOTE_RAIL .. "|cffb7c4cc\"" .. ns.EscapePipes(text) .. "\"|r")
end

-- Track Whisperwell reply EditBoxes so Shift-clicking items/spells/quests/achievements
-- inserts the link into whichever Whisperwell box currently has focus.
local activeInputs = {}
local linkHooked = false
local lastFocusedInput = nil
local lastFocusLostAt = nil
local lastInsertTime = nil
local lastInsertText = nil

local function isBlizzardChatActive()
    if ChatFrameUtil and type(ChatFrameUtil.GetActiveWindow) == "function" then
        if ChatFrameUtil.GetActiveWindow() then
            return true
        end
    end
    if type(ChatEdit_GetActiveWindow) == "function" then
        if ChatEdit_GetActiveWindow() then
            return true
        end
    end
    return false
end

local function isTrackedInput(box)
    if not box then return false end
    for i = 1, #activeInputs do
        if activeInputs[i] == box then
            return true
        end
    end
    return false
end

local function boxVisible(box)
    if not box then return false end
    if box.IsVisible then
        return box:IsVisible() and true or false
    end
    if box.IsShown then
        return box:IsShown() and true or false
    end
    return true
end

local function installLinkHook()
    if linkHooked then return end
    linkHooked = true
    local function tryInsert(text)
        if type(text) ~= "string" or text == "" then
            return false
        end
        local now = type(GetTime) == "function" and GetTime() or nil
        if now and lastInsertTime == now and lastInsertText == text then
            return false
        end
        if isBlizzardChatActive() then
            return false
        end
        local target = nil
        local kbFocus = type(GetCurrentKeyBoardFocus) == "function" and GetCurrentKeyBoardFocus() or nil
        if kbFocus then
            if isTrackedInput(kbFocus) and boxVisible(kbFocus) and kbFocus.Insert then
                target = kbFocus
            else
                -- Another non-Whisperwell EditBox (e.g. search/macro/AH) has focus.
                return false
            end
        end
        if not target then
            for i = 1, #activeInputs do
                local box = activeInputs[i]
                if box and boxVisible(box) and box.HasFocus and box:HasFocus() and box.Insert then
                    target = box
                    break
                end
            end
        end
        if not target and lastFocusedInput and boxVisible(lastFocusedInput) and lastFocusedInput.Insert
            and now and lastFocusLostAt and (now - lastFocusLostAt) <= 0.25 then
            target = lastFocusedInput
            if target.SetFocus then
                target:SetFocus()
            end
        end
        if not target then
            return false
        end
        lastInsertTime = now
        lastInsertText = text
        target:Insert(text)
        if target.wwSaveDraft then
            target.wwSaveDraft(target)
        end
        return true
    end
    if type(hooksecurefunc) == "function" then
        if ChatFrameUtil and type(ChatFrameUtil.InsertLink) == "function" then
            hooksecurefunc(ChatFrameUtil, "InsertLink", tryInsert)
        end
        if type(ChatEdit_InsertLink) == "function" then
            hooksecurefunc("ChatEdit_InsertLink", tryInsert)
        end
        if type(HandleModifiedItemClick) == "function" then
            hooksecurefunc("HandleModifiedItemClick", function(link)
                if type(IsModifiedClick) == "function" and IsModifiedClick("CHATLINK") then
                    tryInsert(link)
                end
            end)
        end
    end
end

local function dateLabel(ts)
    if type(ts) ~= "number" or type(date) ~= "function" then
        return nil
    end
    local day = date("%Y-%m-%d", ts)
    local now = time()
    if day == date("%Y-%m-%d", now) then
        return ns.L("Today")
    elseif day == date("%Y-%m-%d", now - 86400) then
        return ns.L("Yesterday")
    end
    return date("%b %d, %Y", ts)
end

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
    if not c or c.demo then
        return false
    end
    if ns.ShownCount then
        return ns.ShownCount(c) > 0
    end
    return type(c.msgs) == "table" and #c.msgs > 0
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

-- Reuse ColorMixin objects — CreateColor every paint was a steady Lua alloc.
local gradBot, gradTop
local function paintGradient(tex, r, g, b, topA, botA)
    if type(CreateColor) == "function" and type(tex.SetGradient) == "function" then
        tex:SetColorTexture(1, 1, 1, 1)
        if not gradBot then
            gradBot = CreateColor(r, g, b, botA)
            gradTop = CreateColor(r, g, b, topA)
        else
            gradBot:SetRGBA(r, g, b, botA)
            gradTop:SetRGBA(r, g, b, topA)
        end
        tex:SetGradient("VERTICAL", gradBot, gradTop)
    else
        tex:SetColorTexture(r, g, b, (topA + botA) * 0.5)
    end
end

-- Untainted player-link overlay (matches WIM's InlineHyperlinkFrameTemplate
-- pattern): hovering a player or BNplayer link in the log places an invisible
-- InlineHyperlinkFrameTemplate copy of that line over it so clicks (right-click
-- menu / Guild Invite, Shift-click into /ginvite or /invite) land on Blizzard's
-- own untainted link handler instead of addon code.
local linkProxy = nil
local hoveredLine = {}

local function clearHoveredLine()
    hoveredLine.display, hoveredLine.region, hoveredLine.text = nil, nil, nil
end

local function isSecret(v)
    return type(issecretvalue) == "function" and issecretvalue(v)
end

local function linkProxyWanted()
    local display, region = hoveredLine.display, hoveredLine.region
    if not display or not region or not display:IsVisible() or not region:IsVisible() then
        return false
    end
    local text = region:GetText()
    return not isSecret(text) and text == hoveredLine.text
end

local function hideLinkProxy()
    if linkProxy then
        linkProxy:Hide()
    end
end

local function getLinkProxy()
    if linkProxy ~= nil then
        return linkProxy or nil
    end
    linkProxy = false
    if type(InlineHyperlinkFrame_OnClick) ~= "function" then
        return nil
    end
    local ok, frame = pcall(CreateFrame, "Frame", nil, UIParent, "InlineHyperlinkFrameTemplate")
    if not ok or not frame then
        return nil
    end
    frame:Hide()
    frame:EnableMouse(true)
    frame:SetAlpha(0)
    local noop = function() end
    frame.tooltipFrame = {
        SetOwner = noop, ClearAllPoints = noop, SetPoint = noop,
        SetHyperlink = noop, Hide = noop,
    }
    local highlight = frame:CreateTexture(nil, "BACKGROUND")
    highlight:SetAllPoints(frame)
    highlight:SetColorTexture(1, 1, 1, 0.08)
    frame.line = frame:CreateFontString(nil, "ARTWORK")
    frame.line:SetAllPoints(frame)
    frame.line:SetAlpha(0.01)
    frame:SetScript("OnHide", function()
        clearHoveredLine()
    end)
    frame:SetScript("OnHyperlinkLeave", function(self)
        self:Hide()
    end)
    linkProxy = frame
    return frame
end

local function copyHoveredLine(frame, display, region, text)
    text = string.gsub(text, "|H(B?N?player):([^:]+):(-%d+)|h", "|H%1:%2:0|h")
    local line = frame.line
    line:SetTextColor(region:GetTextColor())
    line:SetFontObject(region:GetFontObject() or ChatFontNormal)
    local font, size, flags = region:GetFont()
    if font then
        line:SetFont(font, size, flags or "")
    end
    line:SetJustifyH(region:GetJustifyH())
    line:SetJustifyV(region:GetJustifyV())
    if region.GetSpacing and line.SetSpacing then
        line:SetSpacing(region:GetSpacing())
    end
    if region.CanWordWrap and line.SetWordWrap then
        line:SetWordWrap(region:CanWordWrap())
    end
    if region.CanNonSpaceWrap and line.SetNonSpaceWrap then
        line:SetNonSpaceWrap(region:CanNonSpaceWrap())
    end
    if region.CanIndentedWordWrap and line.SetIndentedWordWrap then
        line:SetIndentedWordWrap(region:CanIndentedWordWrap())
    end
    if region.GetTextScale and line.SetTextScale then
        line:SetTextScale(region:GetTextScale())
    end
    line:SetText(text)
    frame:SetParent(display)
    frame:SetFrameStrata(display:GetFrameStrata())
    frame:SetFrameLevel(display:GetFrameLevel() + 50)
    frame:ClearAllPoints()
    frame:SetAllPoints(region)
end

local function showLinkProxy()
    if not linkProxyWanted() then
        hideLinkProxy()
        return
    end
    local frame = getLinkProxy()
    if not frame then
        return
    end
    if pcall(copyHoveredLine, frame, hoveredLine.display, hoveredLine.region, hoveredLine.text) then
        frame:Show()
    else
        frame:Hide()
    end
end

local function onPlayerLinkEnter(display, link, region)
    if not isSecret(link) and type(link) == "string"
        and (string.match(link, "^player:") or string.match(link, "^BNplayer:"))
        and type(region) == "table" and region.GetText then
        local lineText = region:GetText()
        if not isSecret(lineText) and type(lineText) == "string" then
            hoveredLine.display, hoveredLine.region, hoveredLine.text = display, region, lineText
            showLinkProxy()
            return true
        end
    end
    clearHoveredLine()
    hideLinkProxy()
    return false
end

local function onPlayerLinkLeave()
    if linkProxy and linkProxy:IsShown() and linkProxy:IsMouseOver() then
        return
    end
    clearHoveredLine()
    hideLinkProxy()
end

local linkProxyWatcher = CreateFrame("Frame")
if linkProxyWatcher and linkProxyWatcher.RegisterEvent then
    linkProxyWatcher:RegisterEvent("MODIFIER_STATE_CHANGED")
    linkProxyWatcher:SetScript("OnEvent", showLinkProxy)
end

local function formatPlayerLink(c, line, who)
    if not c or c.demo or not who or who == "" or line.me or line.notice then
        return who
    end
    if c.bn then
        if type(c.bn) == "number" and not string.find(who, "[|:]") then
            return "|HBNplayer:" .. who .. ":" .. tostring(c.bn) .. ":0|h" .. who .. "|h"
        end
        return who
    end
    local target
    if c.group and type(line.sender) == "string" and line.sender ~= "" then
        target = line.sender
    else
        target = ns.FriendName(c) or c.name
    end
    if type(target) == "string" and target ~= "" and not string.find(target, "[|:]") then
        return "|Hplayer:" .. target .. ":0|h" .. who .. "|h"
    end
    return who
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
    -- Real character name under a nickname (identity stays on c.name / FriendName).
    local nameSub = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nameSub:SetJustifyH("LEFT")
    nameSub:SetWordWrap(false)
    nameSub:SetTextColor(0.62, 0.62, 0.66)
    nameSub:Hide()
    ns.TrackFont(nameSub, "message")
    thread.nameSub = nameSub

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

    local whoBtn = ns.ActionIcon(header, "who.tga", "Blizzard /who for this player (not Whisperwell Discovery Who)", keyed(function(c, button)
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
    input:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -60, 8)
    input:SetMaxLetters(800)
    activeInputs[#activeInputs + 1] = input
    installLinkHook()

    -- Inline dimmed ghost text for Tab autocomplete + hidden width measurer.
    local measure = input:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    measure:SetPoint("LEFT", input, "LEFT", 0, 0)
    measure:Hide()
    local ghost = input:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ghost:SetPoint("LEFT", input, "LEFT", 8, 0)
    ghost:SetJustifyH("LEFT")
    ghost:SetTextColor(0.65, 0.72, 0.76, 0.45)
    ghost:Hide()
    local ghostSuffix = nil

    local charCount = host:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    charCount:SetPoint("BOTTOMRIGHT", input, "TOPRIGHT", -2, 2)
    charCount:SetTextColor(0.62, 0.68, 0.72, 0.9)
    charCount:Hide()

    local function syncGhostFont()
        if input.GetFont then
            local ok, f, s, fl = pcall(input.GetFont, input)
            if ok and f and s then
                if measure.SetFont then pcall(measure.SetFont, measure, f, s, fl) end
                if ghost.SetFont then pcall(ghost.SetFont, ghost, f, s, fl) end
            end
        end
    end

    local function clearGhost()
        ghostSuffix = nil
        ghost:SetText("")
        ghost:Hide()
    end

    local function updateGhost()
        local txt = input:GetText() or ""
        if #txt > 200 then
            charCount:SetText(tostring(#txt) .. " / 800")
            if #txt > 255 then
                charCount:SetTextColor(0.95, 0.75, 0.35, 0.95)
            else
                charCount:SetTextColor(0.62, 0.68, 0.72, 0.9)
            end
            charCount:Show()
        else
            charCount:Hide()
        end
        if not (ns.Complete and ns.Complete.Suggest) or ns.Setting("autocomplete") == false then
            clearGhost()
            return
        end
        local pos = input.GetCursorPosition and input:GetCursorPosition() or #txt
        if pos ~= #txt or #txt < 2 then
            clearGhost()
            return
        end
        local suffix = ns.Complete.Suggest(txt)
        if not suffix or suffix == "" then
            clearGhost()
            return
        end
        syncGhostFont()
        measure:SetText(txt)
        local w = measure.GetStringWidth and measure:GetStringWidth() or 0
        local maxW = (input.GetWidth and input:GetWidth() or 200) - 16
        if w + 12 >= maxW then
            clearGhost()
            return
        end
        ghostSuffix = suffix
        ghost:ClearAllPoints()
        ghost:SetPoint("LEFT", input, "LEFT", 8 + w, 0)
        ghost:SetPoint("RIGHT", input, "RIGHT", -6, 0)
        ghost:SetText(suffix)
        ghost:Show()
    end

    local quoteBar = CreateFrame("Frame", nil, host)
    quoteBar:SetHeight(28)
    quoteBar:Hide()
    local quoteBg = quoteBar:CreateTexture(nil, "BACKGROUND")
    quoteBg:SetAllPoints()
    quoteBg:SetColorTexture(0.08, 0.11, 0.13, 0.94)
    local quoteRail = quoteBar:CreateTexture(nil, "ARTWORK")
    quoteRail:SetWidth(3)
    quoteRail:SetPoint("TOPLEFT", quoteBar, "TOPLEFT", 0, 0)
    quoteRail:SetPoint("BOTTOMLEFT", quoteBar, "BOTTOMLEFT", 0, 0)
    quoteRail:SetColorTexture(0.05, 0.82, 0.62, 1)
    local quoteLabel = quoteBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    quoteLabel:SetPoint("TOPLEFT", quoteBar, "TOPLEFT", 10, -2)
    quoteLabel:SetPoint("TOPRIGHT", quoteBar, "TOPRIGHT", -22, -2)
    quoteLabel:SetJustifyH("LEFT")
    quoteLabel:SetWordWrap(false)
    quoteLabel:SetTextColor(0.43, 0.49, 0.54)
    local quoteText = quoteBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    quoteText:SetPoint("TOPLEFT", quoteLabel, "BOTTOMLEFT", 0, -1)
    quoteText:SetPoint("RIGHT", quoteBar, "RIGHT", -22, 0)
    quoteText:SetJustifyH("LEFT")
    quoteText:SetWordWrap(false)
    quoteText:SetTextColor(0.72, 0.77, 0.82)
    local quoteClose = CreateFrame("Button", nil, quoteBar)
    quoteClose:SetSize(16, 16)
    quoteClose:SetPoint("TOPRIGHT", quoteBar, "TOPRIGHT", -2, -2)
    local quoteCloseTxt = quoteClose:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    quoteCloseTxt:SetAllPoints()
    quoteCloseTxt:SetText("x")
    quoteCloseTxt:SetTextColor(0.7, 0.7, 0.7)
    quoteClose:SetScript("OnClick", function()
        thread.pendingQuote = nil
        quoteBar:Hide()
        thread:RefreshStatus()
    end)
    thread.quoteBar = quoteBar
    thread.quoteLabel = quoteLabel
    thread.quoteText = quoteText

    local requestBar = CreateFrame("Frame", nil, host)
    requestBar:SetHeight(24)
    requestBar:Hide()
    local reqBg = requestBar:CreateTexture(nil, "BACKGROUND")
    reqBg:SetAllPoints()
    reqBg:SetColorTexture(0.18, 0.14, 0.10, 0.90)
    local reqLabel = requestBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    reqLabel:SetPoint("LEFT", requestBar, "LEFT", 8, 0)
    reqLabel:SetText(ns.L("Message request"))
    reqLabel:SetTextColor(0.95, 0.82, 0.55)
    local function makeReqBtn(label, rightOf, onClick)
        local b = CreateFrame("Button", nil, requestBar)
        b:SetSize(52, 18)
        if rightOf then
            b:SetPoint("RIGHT", rightOf, "LEFT", -4, 0)
        else
            b:SetPoint("RIGHT", requestBar, "RIGHT", -6, 0)
        end
        local bg = b:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.24, 0.26, 0.30, 0.9)
        local t = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t:SetAllPoints()
        t:SetText(label)
        b:SetScript("OnClick", onClick)
        return b
    end
    local reqBlockBtn = makeReqBtn(ns.L("Block"), nil, function()
        local c = thread.key and ns.Get(thread.key)
        if c then
            ns.Block(c, 0)
            ns.Forget(c)
        end
    end)
    local reqDelBtn = makeReqBtn(ns.L("Delete"), reqBlockBtn, function()
        local c = thread.key and ns.Get(thread.key)
        if c then
            ns.Forget(c)
        end
    end)
    makeReqBtn(ns.L("Accept"), reqDelBtn, function()
        local c = thread.key and ns.Get(thread.key)
        if c and ns.AcceptRequest then
            ns.AcceptRequest(c)
        end
    end)
    thread.requestBar = requestBar

    input:SetScript("OnEnterPressed", function(self)
        local c = thread.key and ns.Get(thread.key)
        local rawText = self:GetText() or ""
        local q = thread.pendingQuote
        local peer = c and ns.PeerTarget and ns.PeerTarget(c) or c
        local linkedQuote = peer and q and rawText ~= ""
            and ns.Peer and ns.Peer.IsLinked and ns.Peer.IsLinked(peer)
        if linkedQuote and ns.Peer.HasCap and ns.Peer.HasCap(peer, "Q") then
            -- Wire the quote over Peer Link; keep the whisper body as the reply only.
            ns.Peer.SendQuote(peer, q.seq, q.excerpt)
        end
        if c and ns.Send(c, rawText) then
            if linkedQuote then
                local last, row = ns.ShownLast and ns.ShownLast(c)
                if not last and type(c.msgs) == "table" then
                    last = c.msgs[#c.msgs]
                end
                if last and last.me then
                    -- Always paint a quote block in Whisperwell for linked replies.
                    last.quote = { seq = q.seq, text = q.excerpt, name = q.name }
                    ns.BumpRev(row and row.owner or c)
                end
            end
            thread.pendingQuote = nil
            quoteBar:Hide()
            if ns.Peer and ns.Peer.NotifyTyping then
                ns.Peer.NotifyTyping(peer, false)
            end
            if ns.SetDraft then
                ns.SetDraft(c.key, "")
            end
            clearGhost()
            self:SetText("")
            thread:RefreshStatus()
        end
    end)
    input:SetScript("OnTabPressed", function(self)
        if ghostSuffix and ghostSuffix ~= "" then
            local nextText = (self:GetText() or "") .. ghostSuffix
            clearGhost()
            self:SetText(nextText)
            if self.SetCursorPosition then
                self:SetCursorPosition(#nextText)
            end
            if thread.key and ns.SetDraft then
                ns.SetDraft(thread.key, nextText)
            end
        end
    end)
    input:SetScript("OnTextChanged", function(self, userInput)
        updateGhost()
        if not userInput then return end
        local txt = self:GetText() or ""
        if thread.key and ns.SetDraft then
            ns.SetDraft(thread.key, txt)
        end
        local c = thread.key and ns.Get(thread.key)
        local peer = c and ns.PeerTarget and ns.PeerTarget(c) or c
        if peer and ns.Peer and ns.Peer.NotifyTyping then
            ns.Peer.NotifyTyping(peer, txt ~= "")
        end
    end)
    input.wwSaveDraft = function(self)
        local txt = self:GetText() or ""
        if thread.key and ns.SetDraft then
            ns.SetDraft(thread.key, txt)
        end
    end
    input:SetScript("OnCursorChanged", function()
        updateGhost()
    end)
    input:SetScript("OnEditFocusGained", function(self)
        lastFocusedInput = self
        lastFocusLostAt = nil
    end)
    input:SetScript("OnEditFocusLost", function(self)
        clearGhost()
        if lastFocusedInput == self then
            lastFocusLostAt = type(GetTime) == "function" and GetTime() or nil
        end
    end)
    input:SetScript("OnEscapePressed", function(self)
        clearGhost()
        if lastFocusedInput == self then
            lastFocusedInput = nil
            lastFocusLostAt = nil
        end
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

    local quickBtn = CreateFrame("Button", nil, host)
    quickBtn:SetSize(22, 22)
    quickBtn:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -34, 8)
    quickBtn:Hide()
    local quickLabel = quickBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    quickLabel:SetPoint("CENTER")
    quickLabel:SetText("+")
    quickLabel:SetTextColor(0.90, 0.75, 0.44, 1)
    quickBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L("Quick replies"), 1, 1, 1, 1, true)
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    quickBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    quickBtn:SetScript("OnClick", function(self)
        local c = thread.key and ns.Get(thread.key)
        if not c or not MenuUtil or not MenuUtil.CreateContextMenu then return end
        local list = ns.QuickReplies and ns.QuickReplies() or {}
        MenuUtil.CreateContextMenu(self, function(_, root)
            root:CreateTitle(ns.L("Quick replies"))
            for i = 1, #list do
                local snippet = list[i]
                root:CreateButton(snippet, function()
                    if IsShiftKeyDown and IsShiftKeyDown() then
                        input:SetText(snippet)
                        input:SetFocus()
                    else
                        ns.Send(c, snippet)
                    end
                end)
            end
        end)
    end)
    thread.quickBtn = quickBtn
    -- Settings toggle: show or hide the + button in an open conversation right away.
    ns.OnChange(function(_, what)
        if what == "settings" and thread.input and thread.input:IsShown() then
            quickBtn:SetShown(ns.Setting("quickRepliesOn") ~= false)
        end
    end)
    thread.clearGhost = clearGhost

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
                if ns.SetPropagate then ns.SetPropagate(self, false) end
                if self.wwDismiss then
                    self.wwDismiss()
                else
                    self:Hide()
                end
            else
                if ns.SetPropagate then ns.SetPropagate(self, true) end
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
            local peer = c and ns.PeerTarget and ns.PeerTarget(c) or c
            if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and peer and ns.Peer and ns.Peer.IsLinked(peer) then
                ns.Peer.SendStamp(peer, file)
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
        if lastFocusedInput == input then
            lastFocusedInput = nil
            lastFocusLostAt = nil
        end
        dropEmoji()
    end)
    thread.emojiBtn = emojiBtn
    thread.emojiCatch = emojiCatch

    local emptyPanel = CreateFrame("Frame", nil, host)
    emptyPanel:SetPoint("TOPLEFT", host, "TOPLEFT", 12, -40)
    emptyPanel:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -12, 40)
    emptyPanel:Hide()

    local emptyMark = emptyPanel:CreateTexture(nil, "ARTWORK")
    emptyMark:SetSize(48, 48)
    emptyMark:SetPoint("TOP", emptyPanel, "TOP", 0, -4)
    emptyMark:SetTexture("Interface\\AddOns\\Whisperwell\\Media\\logo-ui.png")

    local empty = emptyPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    empty:SetPoint("TOP", emptyMark, "BOTTOM", 0, -8)
    empty:SetWidth(280)
    empty:SetJustifyH("CENTER")
    empty:SetWordWrap(true)
    ns.TrackFont(empty, "message")
    empty:SetText(ns.L("Pick a conversation, or start a new whisper below."))

    local emptyDemoBtn = CreateFrame("Button", nil, emptyPanel)
    emptyDemoBtn:SetSize(100, 22)
    emptyDemoBtn:SetPoint("TOP", empty, "BOTTOM", -56, -10)
    local emptyDemoBg = emptyDemoBtn:CreateTexture(nil, "BACKGROUND")
    emptyDemoBg:SetAllPoints()
    emptyDemoBg:SetColorTexture(0.14, 0.16, 0.18, 0.95)
    local emptyDemoLbl = emptyDemoBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    emptyDemoLbl:SetPoint("CENTER")
    emptyDemoLbl:SetText(ns.L("Play demo"))
    if ns.TrackFont then ns.TrackFont(emptyDemoLbl, "message") end
    if ns.TrackButton then ns.TrackButton(emptyDemoBtn) end
    emptyDemoBtn:SetScript("OnClick", function()
        if ns.PlayDemo then ns.PlayDemo() end
    end)

    local emptyWhoBtn = CreateFrame("Button", nil, emptyPanel)
    emptyWhoBtn:SetSize(100, 22)
    emptyWhoBtn:SetPoint("LEFT", emptyDemoBtn, "RIGHT", 12, 0)
    local emptyWhoBg = emptyWhoBtn:CreateTexture(nil, "BACKGROUND")
    emptyWhoBg:SetAllPoints()
    emptyWhoBg:SetColorTexture(0.14, 0.16, 0.18, 0.95)
    local emptyWhoLbl = emptyWhoBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    emptyWhoLbl:SetPoint("CENTER")
    emptyWhoLbl:SetText(ns.L("Open Who"))
    if ns.TrackFont then ns.TrackFont(emptyWhoLbl, "message") end
    if ns.TrackButton then ns.TrackButton(emptyWhoBtn) end
    emptyWhoBtn:SetScript("OnClick", function()
        if ns.Hub and ns.Hub.OpenWho then ns.Hub.OpenWho() end
    end)

    local startLbl = emptyPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    startLbl:SetPoint("TOP", emptyDemoBtn, "BOTTOM", 56, -16)
    startLbl:SetText(ns.L("Start a whisper"))
    startLbl:SetTextColor(0.75, 0.78, 0.80)
    if ns.TrackFont then ns.TrackFont(startLbl, "message") end

    local startEdit = CreateFrame("EditBox", nil, emptyPanel)
    startEdit:SetFontObject("GameFontHighlight")
    startEdit:SetAutoFocus(false)
    startEdit:SetHeight(22)
    startEdit:SetWidth(200)
    startEdit:SetPoint("TOP", startLbl, "BOTTOM", -30, -6)
    startEdit:SetMaxLetters(64)
    if startEdit.SetTextInsets then startEdit:SetTextInsets(6, 6, 0, 0) end
    if ns.TrackEdit then ns.TrackEdit(startEdit) end

    local startGo = CreateFrame("Button", nil, emptyPanel)
    startGo:SetSize(52, 22)
    startGo:SetPoint("LEFT", startEdit, "RIGHT", 6, 0)
    local startGoBg = startGo:CreateTexture(nil, "BACKGROUND")
    startGoBg:SetAllPoints()
    startGoBg:SetColorTexture(0.14, 0.16, 0.18, 0.95)
    local startGoLbl = startGo:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    startGoLbl:SetPoint("CENTER")
    startGoLbl:SetText(ns.L("Open"))
    if ns.TrackFont then ns.TrackFont(startGoLbl, "message") end
    if ns.TrackButton then ns.TrackButton(startGo) end
    local function startWhisperFromEmpty()
        local name = startEdit:GetText() or ""
        name = string.match(name, "^%s*(.-)%s*$") or ""
        if name == "" then return end
        if ns.Hub and ns.Hub.StartWhisper then
            ns.Hub.StartWhisper(name)
            startEdit:SetText("")
        end
    end
    startGo:SetScript("OnClick", startWhisperFromEmpty)
    startEdit:SetScript("OnEnterPressed", function(self)
        startWhisperFromEmpty()
        self:ClearFocus()
    end)
    startEdit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    local friendsLbl = emptyPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    friendsLbl:SetPoint("TOP", startEdit, "BOTTOM", 30, -14)
    friendsLbl:SetText(ns.L("Online friends"))
    friendsLbl:SetTextColor(0.75, 0.78, 0.80)
    if ns.TrackFont then ns.TrackFont(friendsLbl, "message") end

    local friendsRow = CreateFrame("Frame", nil, emptyPanel)
    friendsRow:SetPoint("TOP", friendsLbl, "BOTTOM", 0, -6)
    friendsRow:SetSize(280, 36)
    local friendTiles = {}
    for i = 1, 8 do
        local tile = CreateFrame("Button", nil, friendsRow)
        tile:SetSize(32, 32)
        tile:SetPoint("LEFT", friendsRow, "LEFT", (i - 1) * 36, 0)
        local icon = tile:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", 2, -2)
        icon:SetPoint("BOTTOMRIGHT", -2, 2)
        tile.icon = icon
        local initials = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        initials:SetPoint("CENTER")
        tile.initials = initials
        if ns.TrackFont then ns.TrackFont(initials, "message") end
        local dot = tile:CreateTexture(nil, "OVERLAY")
        dot:SetSize(7, 7)
        dot:SetPoint("BOTTOMRIGHT", -1, 1)
        tile.dot = dot
        tile:Hide()
        tile:SetScript("OnClick", function(self)
            if self.friendName and ns.Hub and ns.Hub.StartWhisper then
                ns.Hub.StartWhisper(self.friendName, self.friendClass)
            end
        end)
        tile:SetScript("OnEnter", function(self)
            if not self.friendName then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.friendName, 1, 1, 1, 1, true)
            GameTooltip:SetFrameStrata("TOOLTIP")
            GameTooltip:Show()
        end)
        tile:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        friendTiles[i] = tile
    end

    local function refreshEmptyFriends()
        local list = (ns.Presence and ns.Presence.ListOnlineFriends and ns.Presence.ListOnlineFriends(8)) or {}
        friendsLbl:SetShown(#list > 0)
        friendsRow:SetShown(#list > 0)
        for i = 1, #friendTiles do
            local tile = friendTiles[i]
            local f = list[i]
            if not f then
                tile:Hide()
            else
                tile.friendName = f.name
                tile.friendClass = f.class
                local shown = ns.ApplyClassIcon and ns.ApplyClassIcon(tile.icon, f.class)
                if shown then
                    tile.initials:Hide()
                else
                    tile.icon:Hide()
                    local base = string.match(f.name, "^([^-]+)") or f.name
                    tile.initials:SetText(string.upper(string.sub(base, 1, 2)))
                    tile.initials:Show()
                end
                if ns.Presence and ns.Presence.StatusColor then
                    local r, g, b = ns.Presence.StatusColor(f.status)
                    tile.dot:SetColorTexture(r, g, b, 1)
                    tile.dot:Show()
                else
                    tile.dot:Hide()
                end
                tile:Show()
            end
        end
    end
    emptyPanel.refreshFriends = refreshEmptyFriends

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
            local owner = c and ns.OwnerOfSeq and ns.OwnerOfSeq(c, reactSeq) or c
            if owner and reactSeq and ns.Peer and ns.Peer.ToggleReaction then
                ns.Peer.ToggleReaction(owner, reactSeq, emojiKey)
            end
            reactPop:Hide()
        end)
    end
    thread.reactPop = reactPop

    -- Handle player links (via untainted proxy), peer-reaction links, safe WoW game hyperlinks, and web-address links.
    log:SetScript("OnHyperlinkEnter", function(self, link, _, region)
        if onPlayerLinkEnter(self, link, region) then
            return
        end
        if type(link) == "string" and string.sub(link, 1, 18) == "whisperwell:react:" then
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            GameTooltip:SetText(ns.L("Click to react."), 1, 1, 1, 1, true)
            GameTooltip:SetFrameStrata("TOOLTIP")
            GameTooltip:Show()
            return
        end
        if ns.IsGameLink and ns.IsGameLink(link) then
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            GameTooltip:SetFrameStrata("TOOLTIP")
            local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, link)
            if ok then
                GameTooltip:Show()
            else
                GameTooltip:Hide()
            end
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
        onPlayerLinkLeave()
        GameTooltip:Hide()
    end)
    log:SetScript("OnHyperlinkClick", function(_, link, text, button)
        if type(link) == "string" and string.sub(link, 1, 18) == "whisperwell:quote:" then
            local seq = tonumber(string.sub(link, 19))
            local c = thread.key and ns.Get(thread.key)
            local owner = c and ns.OwnerOfSeq and ns.OwnerOfSeq(c, seq) or c
            if seq and owner and ns.Peer and ns.Peer.IsLinked and ns.Peer.IsLinked(owner) and type(owner.msgs) == "table" then
                for i = #owner.msgs, 1, -1 do
                    local m = owner.msgs[i]
                    if m and m.seq == seq and not m.me and not m.hist and not m.notice then
                        local who = m.from or ns.DisplayName(owner)
                        local ex = tostring(m.text or "")
                        ex = string.gsub(ex, "[|\r\n]", " ")
                        ex = string.match(ex, "^%s*(.-)%s*$") or ""
                        if #ex > 60 then
                            ex = string.sub(ex, 1, 57) .. "..."
                        end
                        thread.pendingQuote = { seq = seq, name = who, excerpt = ex }
                        if quoteLabel then
                            quoteLabel:SetText(ns.Lf("Replying to %s", who))
                        end
                        quoteText:SetText('"' .. ex .. '"')
                        quoteBar:Show()
                        thread:RefreshStatus(c)
                        if input and input.SetFocus then
                            input:SetFocus()
                        end
                        break
                    end
                end
            end
            return
        end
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
        if ns.IsGameLink and ns.IsGameLink(link) then
            if type(SetItemRef) == "function" then
                pcall(SetItemRef, link, text, button)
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
    thread.emptyPanel = emptyPanel

    function thread:SetKey(key)
        if self.key ~= key then
            self.pendingQuote = nil
            if self.quoteBar then self.quoteBar:Hide() end
        end
        self.key = key
        if self.clearGhost then
            self.clearGhost()
        end
        if self.input and ns.GetDraft then
            self.input:SetText(key and ns.GetDraft(key) or "")
        end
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
        local peer = ns.PeerTarget and ns.PeerTarget(c) or c
        if linked == nil then
            linked = ns.Peer and ns.Peer.IsLinked(peer) and true or false
        end
        if linked and peerInfo == nil then
            peerInfo = ns.Peer.Info(peer)
        end
        if not linked and (self.pendingQuote or (self.quoteBar and self.quoteBar:IsShown())) then
            self.pendingQuote = nil
            if self.quoteBar then
                self.quoteBar:Hide()
            end
        end
        local quoteH = (linked and self.pendingQuote and self.quoteBar and self.quoteBar:IsShown()) and 30 or 0
        if self.quoteBar and quoteH > 0 then
            self.quoteBar:ClearAllPoints()
            self.quoteBar:SetPoint("BOTTOMLEFT", self.input, "TOPLEFT", 0, 2)
            self.quoteBar:SetPoint("BOTTOMRIGHT", self.host, "BOTTOMRIGHT", -ns.Pad(), 2)
        end
        -- Slim 14px status bar between log and input for linked peers.
        if linked then
            self.log:SetPoint("BOTTOMRIGHT", self.input, "TOPRIGHT", 0, 20 + quoteH)
            self.statusLeft:ClearAllPoints()
            self.statusLeft:SetPoint("BOTTOMLEFT", self.input, "TOPLEFT", 2, 3 + quoteH)
            self.statusLeft:SetPoint("BOTTOMRIGHT", self.input, "TOPRIGHT", -70, 3 + quoteH)
            self.statusRight:ClearAllPoints()
            self.statusRight:SetPoint("BOTTOMRIGHT", self.input, "TOPRIGHT", -2, 3 + quoteH)
            local typing = ns.Peer.IsTyping(peer)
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
            self.log:SetPoint("BOTTOMRIGHT", self.input, "TOPRIGHT", 0, 6 + quoteH)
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
        local nickOn = c and not c.group and not c.demo and ns.Nickname and ns.Nickname(c) and true or false
        local headH = 28
        if self.bare then
            headH = 1
        elseif ns.Setting("look") == "compact" then
            headH = nickOn and 30 or 22
        elseif nickOn then
            headH = 36
        end
        self.header:SetHeight(headH)
        self.input:SetPoint("BOTTOMLEFT", self.host, "BOTTOMLEFT", pad, pad)
        self.input:SetPoint("BOTTOMRIGHT", self.host, "BOTTOMRIGHT", -(pad + 52), pad)
        if self.quickBtn then
            self.quickBtn:SetPoint("BOTTOMRIGHT", self.host, "BOTTOMRIGHT", -(pad + 26), pad)
        end
        self.emojiBtn:SetPoint("BOTTOMRIGHT", self.host, "BOTTOMRIGHT", -pad, pad)
        local showReq = c and c.request == true
        if self.requestBar then
            self.requestBar:SetShown(showReq)
            if showReq then
                self.requestBar:ClearAllPoints()
                if self.bare then
                    self.requestBar:SetPoint("TOPLEFT", self.host, "TOPLEFT", pad, -4)
                    self.requestBar:SetPoint("TOPRIGHT", self.host, "TOPRIGHT", -pad, -4)
                else
                    self.requestBar:SetPoint("TOPLEFT", self.header, "BOTTOMLEFT", pad, -2)
                    self.requestBar:SetPoint("TOPRIGHT", self.header, "BOTTOMRIGHT", -pad, -2)
                end
            end
        end
        local reqOffset = showReq and 26 or 0
        if self.bare then
            self.log:SetPoint("TOPLEFT", self.host, "TOPLEFT", pad, -(4 + reqOffset))
        else
            self.log:SetPoint("TOPLEFT", self.header, "BOTTOMLEFT", pad, -(4 + reqOffset))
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
        if self.quickBtn and self.quickBtn.SetFrameLevel then
            self.quickBtn:SetFrameLevel(baseLevel + 4)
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
            if self.nameSub then
                self.nameSub:Hide()
            end
            ns.SetActionIcons(self.icons, nil)
            self.renderedKey = nil
            self.renderedRev = nil
            self.renderedCount = nil
            self.pendingQuote = nil
            if self.quoteBar then
                self.quoteBar:Hide()
            end
            self.log:Clear()
            self:RefreshStatus(nil, false, nil)
            if self.emptyPanel then
                if ns.ThreadEmptyCopy then
                    self.empty:SetText(ns.ThreadEmptyCopy())
                end
                self.emptyPanel:Show()
                if self.emptyPanel.refreshFriends then
                    self.emptyPanel.refreshFriends()
                end
            else
                self.empty:Show()
            end
            self.input:Hide()
            if self.quickBtn then self.quickBtn:Hide() end
            self.emojiBtn:Hide()
            if self.emojiCatch.wwDrop then
                self.emojiCatch.wwDrop()
            else
                self.emojiCatch:Hide()
            end
            return
        end
        self.input:Show()
        if self.quickBtn then self.quickBtn:SetShown(ns.Setting("quickRepliesOn") ~= false) end
        self.emojiBtn:Show()
        if self.emptyPanel then
            self.emptyPanel:Hide()
        else
            self.empty:Hide()
        end
        local peer = ns.PeerTarget and ns.PeerTarget(c) or c
        local linked = ns.Peer and ns.Peer.IsLinked(peer) and true or false
        local peerInfo = linked and ns.Peer.Info(peer) or nil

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
        local msgRev = ns.ShownRev and ns.ShownRev(c) or (c.msgRev or 0)
        local shown = ns.ShownLines and ns.ShownLines(c) or nil
        local msgCount = shown and #shown or (type(c.msgs) == "table" and #c.msgs or 0)
        local fontSetting = ns.Setting("font") or ""
        local themeSetting = (ns.CurrentTheme and ns.CurrentTheme()) or ns.Setting("theme") or ""
        local lookSetting = ns.Setting("look") or ""
        local clockSetting = ns.Setting("clock") or "24"
        local sizeSetting = ns.Setting("messageSize") or 12
        local emojiSizeSetting = ns.SingleEmojiSize and ns.SingleEmojiSize() or 28
        local outlineSetting = ns.Setting("outline") or ""
        local myHex = ns.Peer and ns.Peer.CleanHex(ns.Setting("peerColor") or "") or ""
        local peerHex = peerInfo and peerInfo.color or ""
        local trusted = ns.IsTrustedPeer(c) and true or false
        local peerTheme = c.peerTheme or "default"
        local zoneSuffix = ""
        if not c.group and not c.demo and ns.Presence and ns.Presence.Get then
            local pinfo = ns.Presence.Get(c)
            if pinfo and type(pinfo.zone) == "string" and pinfo.zone ~= "" then
                zoneSuffix = pinfo.zone
            end
        end

        -- Cheap presence/title updates: skip log rebuild when messages unchanged.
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
            and self.renderedEmojiSize == emojiSizeSetting
            and self.renderedOutline == outlineSetting
            and self.renderedMaxLines == cap
            and self.renderedMyHex == myHex
            and self.renderedPeerHex == peerHex
            and self.renderedTrusted == trusted
            and self.renderedLinked == linked
            and self.renderedPeerTheme == peerTheme
            and self.renderedNick == nickOn then
            if zoneSuffix ~= (self.renderedZone or "") then
                self.renderedZone = zoneSuffix
                if nickOn and self.nameSub then
                    local under = ns.RealName(c) or ""
                    if zoneSuffix ~= "" then
                        under = under .. " - " .. zoneSuffix
                    end
                    self.nameSub:SetText(under)
                else
                    local titleText = ns.DisplayName(c)
                    if zoneSuffix ~= "" then
                        titleText = titleText .. " |cff8a8a8a- " .. zoneSuffix .. "|r"
                    end
                    self.name:SetText(titleText)
                end
            end
            self:RefreshStatus(c, linked, peerInfo)
            if scroll then
                self.log:ScrollToBottom()
            end
            return
        end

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
        local nameRight
        if linked and self.peerBadge then
            self.peerBadge:ClearAllPoints()
            self.peerBadge:SetPoint("RIGHT", self.icons.copy, "LEFT", -6, 0)
            self.peerBadge:Show()
            nameRight = self.peerBadge
        else
            if self.peerBadge then self.peerBadge:Hide() end
            nameRight = self.icons.copy
        end
        local nameLeft = self.header
        local nameLeftX = 10
        if ns.ConvoIcon(self.icon, c) then
            self.icon:SetSize(18, 18)
            nameLeft = self.icon
            nameLeftX = 6
        end
        if nickOn and self.nameSub then
            local nameY = (ns.Setting("look") == "compact") and 4 or 6
            self.name:SetPoint("TOPLEFT", nameLeft, nameLeft == self.header and "TOPLEFT" or "TOPRIGHT", nameLeftX, -nameY)
            self.name:SetPoint("RIGHT", nameRight, "LEFT", nameRight == self.peerBadge and -4 or -8, 0)
            self.nameSub:ClearAllPoints()
            self.nameSub:SetPoint("TOPLEFT", self.name, "BOTTOMLEFT", 0, -1)
            self.nameSub:SetPoint("RIGHT", nameRight, "LEFT", nameRight == self.peerBadge and -4 or -8, 0)
            self.name:SetText(ns.DisplayName(c))
            local under = ns.RealName(c) or ""
            if zoneSuffix ~= "" then
                under = under .. " - " .. zoneSuffix
            end
            self.nameSub:SetText(under)
            self.nameSub:Show()
        else
            self.name:SetPoint("LEFT", nameLeft, nameLeft == self.header and "LEFT" or "RIGHT", nameLeftX, nameLeft == self.header and -2 or 0)
            self.name:SetPoint("RIGHT", nameRight, "LEFT", nameRight == self.peerBadge and -4 or -8, 0)
            local titleText = ns.DisplayName(c)
            if zoneSuffix ~= "" then
                titleText = titleText .. " |cff8a8a8a- " .. zoneSuffix .. "|r"
            end
            self.name:SetText(titleText)
            if self.nameSub then
                self.nameSub:Hide()
            end
        end
        self.name:SetTextColor(ns.NameColor(c, false))
        ns.SetActionIcons(self.icons, c)
        self.historyBtn:SetShown(not c.demo)

        self:RefreshStatus(c, linked, peerInfo)

        self.renderedKey = c.key
        self.renderedRev = msgRev
        self.renderedCount = msgCount
        self.renderedFont = activeFont
        self.renderedFontSetting = fontSetting
        self.renderedTheme = themeSetting
        self.renderedLook = lookSetting
        self.renderedClock = clockSetting
        self.renderedSize = sizeSetting
        self.renderedEmojiSize = emojiSizeSetting
        self.renderedOutline = outlineSetting
        self.renderedMaxLines = cap
        self.renderedMyHex = myHex
        self.renderedPeerHex = peerHex
        self.renderedTrusted = trusted
        self.renderedLinked = linked
        self.renderedNick = nickOn
        self.renderedZone = zoneSuffix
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
        if not shown then
            shown = ns.ShownLines and ns.ShownLines(c) or {}
        end
        local startAt = 1
        if #shown > cap then
            startAt = #shown - cap + 1
        end
        local prevDay = nil
        for i = startAt, #shown do
            local row = shown[i]
            local line = row.line or row
            local owner = row.owner or c
            local lineBn = row.bn
            if lineBn == nil then
                lineBn = c.bn and true or false
            end
            if type(line.t) == "number" and type(date) == "function" then
                local day = date("%Y-%m-%d", line.t)
                if day ~= prevDay then
                    prevDay = day
                    local lbl = dateLabel(line.t)
                    if lbl then
                        self.log:AddMessage("|cff6e7c85--- " .. lbl .. " ---|r")
                    end
                end
            end
            local nr, ng, nb
            local lr, lg, lb
            if line.hist or line.notice then
                nr, ng, nb = 0.54, 0.54, 0.54
                lr, lg, lb = 0.42, 0.42, 0.42
            else
                nr, ng, nb = ns.NameColor(owner, line.me)
                if ns.MessageBodyColor then
                    lr, lg, lb = ns.MessageBodyColor(line.me)
                else
                    lr, lg, lb = br, bg, bb
                end
            end
            local who
            if line.notice then
                who = ""
            elseif line.me then
                who = ns.L("You")
            elseif owner.group and line.sender and line.sender ~= "" then
                who = line.sender
            else
                who = ns.DisplayName(owner)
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
                body = ns.RenderLine(line.text or "", line.me or ns.IsTrustedPeer(owner), lineBn)
            end
            local tail = ""
            local reactIcons = ""
            if linked and not line.hist and type(line.seq) == "number" then
                tail = " |Hwhisperwell:react:" .. tostring(line.seq) .. "|h|cff888888[+]|r|h"
                if type(line.reactions) == "table" then
                    for emojiKey, whoReacted in pairs(line.reactions) do
                        if type(whoReacted) == "table" and (whoReacted.me or whoReacted.peer) then
                            reactIcons = reactIcons .. "|TInterface\\AddOns\\Whisperwell\\Media\\Emoji\\" .. emojiKey .. ".tga:14:14|t "
                        end
                    end
                end
            end
            -- Reply quotes the other person; never offer it on your own lines.
            if linked and not line.me and not line.hist and not line.notice and type(line.seq) == "number" then
                tail = tail .. " |Hwhisperwell:quote:" .. tostring(line.seq) .. "|h|cff888888[" .. ns.L("Reply") .. "]|r|h"
            end
            if type(line.quote) == "table" and type(line.quote.text) == "string" and line.quote.text ~= "" then
                paintQuoteBlock(self.log, owner, line.quote)
            end
            local whoText = formatPlayerLink(owner, line, who)
            if who == "" then
                -- Notices have no speaker name. Keep the previous empty-name spacing.
                self.log:AddMessage(when .. string.format(
                    "|cff%s%s|r |cff%s%s|r%s",
                    ns.Hex(nr, ng, nb), whoText, bodyHex, body, tail
                ))
            else
                self.log:AddMessage(when .. string.format(
                    "|cff%s%s|r%s|cff%s%s|r%s",
                    ns.Hex(nr, ng, nb), whoText, ns.NameSepText(), bodyHex, body, tail
                ))
            end
            if reactIcons ~= "" then
                self.log:AddMessage("    " .. reactIcons)
            end
        end
        if scroll then
            self.log:ScrollToBottom()
        end
    end

    return thread
end
