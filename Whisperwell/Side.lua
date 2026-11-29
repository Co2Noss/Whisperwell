local _, ns = ...

ns.Side = {}

local GAP = 4
local AWAKE = 1.5

local anchor, row, bubble, card, preview, grip, thread
local tiles = {}
local awakeUntil = 0
local cardOpen = false
local cardKey
local sizing = false

local function cardWidth()
    local w = ns.Setting("cardWidth") or 280
    if w < 160 then w = 160 end
    if w > 600 then w = 600 end
    return w
end

local function hovering()
    if sizing then return true end
    if ChatFrame1 and ChatFrame1:IsShown() and ChatFrame1:IsMouseOver() then
        return true
    end
    if anchor and anchor:IsMouseOver() then
        return true
    end
    if card and card:IsShown() and card:IsMouseOver() then
        return true
    end
    return false
end

local function makeTile(parent)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(34, 34)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.08, 0.08, 0.09, 0.95)
    button.bg = bg
    local initials = button:CreateFontString(nil, "OVERLAY")
    initials:SetPoint("CENTER", 0, 1)
    button.initials = initials
    ns.TrackFont(initials, "tile")
    local badge = button:CreateFontString(nil, "OVERLAY")
    badge:SetPoint("BOTTOMRIGHT", -1, 2)
    button.badge = badge
    ns.TrackFont(badge, "message")
    button:SetScript("OnEnter", function(self)
        awakeUntil = GetTime() + AWAKE
        if self.convo then
            ns.ShowTip(self, self.convo)
        end
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
        awakeUntil = GetTime() + AWAKE
    end)
    button:SetScript("OnClick", function(self, mouseButton)
        local convo = self.convo
        if not convo then return end
        if mouseButton == "RightButton" then
            ns.OpenMenu(self, convo)
        else
            ns.Side.Toggle(convo.key)
        end
    end)
    return button
end

local function animateWidth(target, done)
    if not card then return end
    if InCombatLockdown() then
        card:SetWidth(target)
        if done then done() end
        return
    end
    local start = card:GetWidth() or 1
    local began = GetTime()
    card:SetScript("OnUpdate", function(self)
        local p = (GetTime() - began) / 0.18
        if p >= 1 then
            self:SetWidth(target)
            self:SetScript("OnUpdate", nil)
            if done then done() end
            return
        end
        self:SetWidth(start + (target - start) * p)
    end)
end

function ns.Side.Showing(key)
    return cardOpen and cardKey == key
end

function ns.Side.Place()
    if not anchor or not ChatFrame1 then return end
    if sizing then return end
    local side = ns.Setting("side") == "left" and "left" or "right"
    local tile = ns.TileSize()
    anchor:SetHeight(tile)
    bubble:SetSize(tile, tile)
    row:SetHeight(tile)
    anchor:ClearAllPoints()
    if side == "left" then
        anchor:SetPoint("BOTTOMLEFT", ChatFrame1, "TOPLEFT", 0, -6)
    else
        anchor:SetPoint("BOTTOMRIGHT", ChatFrame1, "TOPRIGHT", 0, -6)
    end
    bubble:ClearAllPoints()
    row:ClearAllPoints()
    if side == "left" then
        bubble:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", 0, 0)
        row:SetPoint("BOTTOMLEFT", bubble, "BOTTOMRIGHT", GAP, 0)
    else
        bubble:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", 0, 0)
        row:SetPoint("BOTTOMRIGHT", bubble, "BOTTOMLEFT", -GAP, 0)
    end
    if card then
        card:ClearAllPoints()
        local width = cardOpen and cardWidth() or 1
        local sideLeft = side == "left"
        local x = sideLeft and -2 or 2
        if ns.Setting("look") == "compact" then
            local h = ns.Setting("cardHeight") or 220
            if h < 180 then h = 180 end
            if h > 700 then h = 700 end
            if sideLeft then
                card:SetPoint("TOPRIGHT", ChatFrame1, "TOPLEFT", x, 0)
            else
                card:SetPoint("TOPLEFT", ChatFrame1, "TOPRIGHT", x, 0)
            end
            card:SetHeight(h)
        elseif sideLeft then
            card:SetPoint("TOPRIGHT", ChatFrame1, "TOPLEFT", x, 0)
            card:SetPoint("BOTTOMRIGHT", ChatFrame1, "BOTTOMLEFT", x, 0)
        else
            card:SetPoint("TOPLEFT", ChatFrame1, "TOPRIGHT", x, 0)
            card:SetPoint("BOTTOMLEFT", ChatFrame1, "BOTTOMRIGHT", x, 0)
        end
        if not card:GetScript("OnUpdate") then
            card:SetWidth(width)
        end
        grip:ClearAllPoints()
        if side == "left" then
            grip:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
            grip:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 0, 0)
        else
            grip:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, 0)
            grip:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, 0)
        end
    end
    if preview then
        preview:ClearAllPoints()
        preview:SetPoint("BOTTOM", anchor, "TOP", 0, 4)
    end
    local count = row.count or 0
    local rowWidth = count > 0 and (count * tile + (count - 1) * GAP) or 1
    row:SetWidth(rowWidth)
    anchor:SetWidth(tile + GAP + rowWidth)
end

function ns.Side.Refresh()
    if not row then return end
    local list = ns.List()
    local maxTiles = ns.Setting("maxTiles") or 6
    if maxTiles < 1 then maxTiles = 1 end
    if maxTiles > 6 then maxTiles = 6 end
    local awake = hovering() or GetTime() < awakeUntil or cardOpen
    local shown = {}
    for i = 1, #list do
        local c = list[i]
        if #shown < maxTiles and (awake or (c.unread or 0) > 0) then
            shown[#shown + 1] = c
        end
    end
    local tile = ns.TileSize()
    local side = ns.Setting("side") == "left" and "left" or "right"
    while #tiles < #shown do
        tiles[#tiles + 1] = makeTile(row)
    end
    for i = 1, #tiles do
        local button = tiles[i]
        local c = shown[i]
        button:SetSize(tile, tile)
        if not c then
            button:Hide()
            button.convo = nil
        else
            button.convo = c
            button:ClearAllPoints()
            local offset = (i - 1) * (tile + GAP)
            if side == "left" then
                button:SetPoint("LEFT", row, "LEFT", offset, 0)
            else
                button:SetPoint("RIGHT", row, "RIGHT", -offset, 0)
            end
            button.initials:SetText(ns.Initials(c))
            local r, g, b = ns.ClassColor(c.class)
            button.initials:SetTextColor(r, g, b)
            button.bg:SetColorTexture(r * 0.22, g * 0.22, b * 0.22, 0.95)
            if (c.unread or 0) > 0 then
                button.badge:SetText(tostring(c.unread))
                if ns.Setting("look") == "class" then
                    button.badge:SetTextColor(r, g, b)
                else
                    button.badge:SetTextColor(ns.Accent())
                end
                button.badge:Show()
            else
                button.badge:Hide()
            end
            button:Show()
        end
    end
    row.count = #shown
    local unread = ns.Unread()
    bubble.count:SetText(unread > 0 and tostring(unread) or "W")
    bubble.count:SetTextColor(ns.Accent())
    if unread > 0 then
        bubble.bg:SetColorTexture(0.12, 0.12, 0.13, 0.98)
    else
        bubble.bg:SetColorTexture(0.07, 0.07, 0.08, 0.9)
    end
    row:SetShown(#shown > 0)
    ns.Side.Place()
end

function ns.Side.Open(key)
    local c = ns.Get(key)
    if not c or not card then return end
    local was = cardOpen
    cardOpen = true
    cardKey = key
    card:Show()
    thread:SetKey(key)
    grip:Show()
    if not was then
        card:SetWidth(1)
        animateWidth(cardWidth())
    else
        card:SetWidth(cardWidth())
    end
    ns.Side.Refresh()
end

function ns.Side.Close()
    if not cardOpen then return end
    cardOpen = false
    cardKey = nil
    grip:Hide()
    animateWidth(1, function()
        if not cardOpen then
            card:Hide()
        end
    end)
    ns.Side.Refresh()
end

function ns.Side.Toggle(key)
    if ns.Side.Showing(key) then
        ns.Side.Close()
    else
        ns.Side.Open(key)
    end
end

local function showPreview(c, text)
    if not ns.Setting("preview") or not preview then return end
    local body = text or ""
    if #body > 80 then
        body = string.sub(body, 1, 77) .. "..."
    end
    preview.text:SetText(ns.DisplayName(c) .. ": " .. body)
    preview:Show()
    if preview.timer then
        preview.timer:Cancel()
    end
    preview.timer = C_Timer.NewTimer(6, function()
        preview:Hide()
    end)
end

function ns.Side.Init()
    if anchor or not ChatFrame1 then return end

    anchor = CreateFrame("Frame", "WhisperwellAnchor", UIParent)
    anchor:SetFrameStrata("HIGH")
    anchor:SetSize(40, 34)

    bubble = CreateFrame("Button", "WhisperwellBubble", anchor)
    bubble:SetSize(34, 34)
    local bg = bubble:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.07, 0.07, 0.08, 0.95)
    bubble.bg = bg
    local count = bubble:CreateFontString(nil, "OVERLAY")
    count:SetPoint("CENTER")
    count:SetText("W")
    bubble.count = count
    ns.TrackFont(count, "name")
    bubble:SetScript("OnClick", function()
        if ns.Hub and ns.Hub.Toggle then
            ns.Hub.Toggle()
        end
    end)
    bubble:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Whisperwell")
        GameTooltip:AddLine("Open the whisper window.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    bubble:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    row = CreateFrame("Frame", nil, anchor)
    row:SetHeight(34)

    card = CreateFrame("Frame", "WhisperwellCard", UIParent)
    card:SetFrameStrata("HIGH")
    card:SetWidth(1)
    card:SetClampedToScreen(true)
    card:EnableMouse(true)
    card:Hide()
    ns.RegisterWindow(card)
    thread = ns.Thread.New(card, true)

    grip = CreateFrame("Button", nil, card)
    grip:SetWidth(8)
    grip:Hide()
    grip:SetScript("OnMouseDown", function(self)
        if InCombatLockdown() then return end
        sizing = true
        self:SetScript("OnUpdate", function()
            local scale = UIParent:GetEffectiveScale()
            if not scale or scale <= 0 then return end
            local x = GetCursorPosition() / scale
            local w
            if ns.Setting("side") == "left" then
                w = (card:GetRight() or x) - x
            else
                w = x - (card:GetLeft() or x)
            end
            if w < 160 then w = 160 end
            if w > 600 then w = 600 end
            card:SetWidth(w)
        end)
    end)
    grip:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
        sizing = false
        ns.SetSetting("cardWidth", math.floor((card:GetWidth() or cardWidth()) + 0.5))
    end)

    preview = CreateFrame("Frame", "WhisperwellPreview", UIParent)
    preview:SetFrameStrata("HIGH")
    preview:SetSize(240, 28)
    preview:Hide()
    ns.RegisterPlate(preview)
    local text = preview:CreateFontString(nil, "OVERLAY")
    text:SetPoint("LEFT", 8, 0)
    text:SetPoint("RIGHT", -8, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    preview.text = text
    ns.TrackFont(text, "message")

    if not ns.chatHooked then
        ns.chatHooked = true
        ChatFrame1:HookScript("OnEnter", function()
            awakeUntil = GetTime() + AWAKE
        end)
        ChatFrame1:HookScript("OnSizeChanged", function()
            ns.Side.Place()
        end)
    end

    C_Timer.NewTicker(0.25, function()
        if hovering() then
            awakeUntil = GetTime() + AWAKE
        end
        ns.Side.Refresh()
    end)

    ns.OnChange(function(key, what)
        if what == "heard" then
            awakeUntil = GetTime() + AWAKE
            local c = ns.Get(key)
            local last = c and c.msgs[#c.msgs]
            if c and last and not last.me then
                showPreview(c, last.text)
            end
        end
        if cardOpen and cardKey and not ns.Get(cardKey) then
            local nextList = ns.List()
            if nextList[1] then
                ns.Side.Open(nextList[1].key)
            else
                ns.Side.Close()
            end
        elseif thread and cardOpen and (key == cardKey or what == "settings") then
            thread:Refresh(what == "heard" or what == "sent")
        end
        ns.Side.Refresh()
    end)

    ns.PaintWindow(card)
    ns.PaintPlate(preview)
    ns.Side.Place()
    ns.Side.Refresh()
    ns.Restyle()
end
