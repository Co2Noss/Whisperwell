local _, ns = ...

ns.Side = {}

local GAP = 4
local AWAKE = 1.5

local ready
local anchor, row, bubble, card, preview, grip, thread
local tiles = {}
local awakeUntil = 0
local cardOpen = false
local cardKey
local sizing = false

local function growDir()
    local grow = ns.Setting("grow")
    if grow == "left" or grow == "up" or grow == "down" then
        return grow
    end
    return "right"
end

local function flyDir()
    local fly = ns.Setting("flyout")
    if fly == "left" or fly == "up" or fly == "down" then
        return fly
    end
    return "right"
end

-- Keep the mini window off the tiles when Grow and Flyout point the same way.
local function cardFlyDir(grow)
    local fly = flyDir()
    grow = grow or growDir()
    if fly == grow then
        if grow == "down" or grow == "up" then
            return "right"
        end
        return "down"
    end
    return fly
end

local function unlockActive()
    local host = ns.Host()
    if not (host and host.IsUnlockModeActive) then
        return false
    end
    local ok, on = pcall(host.IsUnlockModeActive, host)
    return ok and on == true
end

local function unlockAnchored()
    local host = ns.Host()
    if not (host and host.IsUnlockAnchored) then
        return false
    end
    local ok, on = pcall(host.IsUnlockAnchored, "WhisperwellStrip")
    return ok and on == true
end

local function savedPoint()
    local pos = ns.Setting("stripPoint")
    if type(pos) ~= "table" or type(pos.point) ~= "string" then
        return nil
    end
    return pos
end

local function savedPreviewPoint()
    local pos = ns.Setting("previewPoint")
    if type(pos) ~= "table" or type(pos.point) ~= "string" then
        return nil
    end
    return pos
end

local function cardHeight()
    local h = ns.Setting("cardHeight") or 220
    if h < 180 then h = 180 end
    if h > 700 then h = 700 end
    return h
end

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
    if row and row:IsShown() and row:IsMouseOver() then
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
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER")
    icon:Hide()
    button.icon = icon
    local initials = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    initials:SetPoint("CENTER", 0, 1)
    button.initials = initials
    ns.TrackFont(initials, "tile")
    local badge = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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
        if not convo or not ns.Hub then return end
        if mouseButton == "RightButton" then
            ns.OpenMenu(self, convo)
            return
        end
        local mode = ns.StripClick()
        if mode == "one" then
            ns.Side.Close()
            if ns.Hub.OneShowing(convo.key) then
                ns.Hub.Close()
            else
                ns.Hub.OpenOne(convo.key)
            end
        elseif mode == "solo" then
            ns.Side.Close()
            if ns.Hub.SoloShowing(convo.key) then
                ns.Hub.CloseOne(convo.key)
            else
                ns.Hub.OpenSolo(convo.key)
            end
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

function ns.StripClick()
    local mode = ns.Setting("stripClick")
    if mode == "card" or mode == "one" or mode == "solo" then
        return mode
    end
    if ns.Setting("windows") == "separate" then
        return "solo"
    end
    return "card"
end

function ns.Side.Showing(key)
    return cardOpen and cardKey == key
end

function ns.Side.IsOpen()
    return cardOpen and true or false
end

function ns.Side.Place()
    if not ready or not anchor or not bubble or not row or not ChatFrame1 then return end
    if sizing then return end
    local tile = ns.TileSize()
    local grow = growDir()
    local fly = cardFlyDir(grow)
    local moved = savedPoint() or unlockAnchored()
    -- The anchor is only the logo. Tiles hang off it, so a new one cannot shove the logo.
    anchor:SetSize(tile, tile)
    bubble:SetSize(tile, tile)
    if not unlockActive() and not unlockAnchored() then
        anchor:ClearAllPoints()
        local pos = savedPoint()
        local tabH = ChatFrame1Tab and ChatFrame1Tab.GetHeight and ChatFrame1Tab:GetHeight()
        if type(tabH) ~= "number" or tabH < 24 then
            tabH = 26
        end
        if pos then
            anchor:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
        elseif grow == "down" and ns.Setting("side") == "left" then
            anchor:SetPoint("TOPRIGHT", ChatFrame1, "TOPLEFT", -4, 0)
        elseif grow == "down" then
            anchor:SetPoint("TOPLEFT", ChatFrame1, "TOPRIGHT", 4, 0)
        elseif ns.Setting("side") == "left" then
            anchor:SetPoint("BOTTOMLEFT", ChatFrame1, "TOPLEFT", 0, tabH + 4)
        else
            anchor:SetPoint("BOTTOMRIGHT", ChatFrame1, "TOPRIGHT", 0, tabH + 4)
        end
    end
    bubble:ClearAllPoints()
    bubble:SetAllPoints(anchor)
    bubble:SetShown(ns.Setting("showStrip") ~= false or unlockActive())
    if ns.Side.SyncMinimap then
        ns.Side.SyncMinimap()
    end
    row:ClearAllPoints()
    if grow == "left" then
        row:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMLEFT", -GAP, 0)
    elseif grow == "up" then
        row:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, GAP)
    elseif grow == "down" then
        row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -GAP)
    else
        row:SetPoint("BOTTOMLEFT", anchor, "BOTTOMRIGHT", GAP, 0)
    end
    if card then
        card:ClearAllPoints()
        local width = cardOpen and cardWidth() or 1
        local besideChat = not moved and (fly == "left" or fly == "right") and ns.Setting("look") ~= "compact"
        local verticalStrip = grow == "down" or grow == "up"
        if besideChat and verticalStrip then
            card:SetHeight(ChatFrame1:GetHeight() or cardHeight())
            if fly == "left" then
                card:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -GAP, 0)
            else
                card:SetPoint("TOPLEFT", anchor, "TOPRIGHT", GAP, 0)
            end
        elseif besideChat and fly == "left" then
            card:SetPoint("TOPRIGHT", ChatFrame1, "TOPLEFT", -2, 0)
            card:SetPoint("BOTTOMRIGHT", ChatFrame1, "BOTTOMLEFT", -2, 0)
        elseif besideChat then
            card:SetPoint("TOPLEFT", ChatFrame1, "TOPRIGHT", 2, 0)
            card:SetPoint("BOTTOMLEFT", ChatFrame1, "BOTTOMRIGHT", 2, 0)
        else
            card:SetHeight(cardHeight())
            if fly == "left" then
                card:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -GAP, 0)
            elseif fly == "up" then
                card:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, GAP)
            elseif fly == "down" then
                card:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -GAP)
            elseif grow == "up" then
                card:SetPoint("BOTTOMLEFT", anchor, "BOTTOMRIGHT", GAP, 0)
            else
                card:SetPoint("TOPLEFT", anchor, "TOPRIGHT", GAP, 0)
            end
        end
        if not card:GetScript("OnUpdate") then
            card:SetWidth(width)
        end
        grip:ClearAllPoints()
        if fly == "up" then
            grip:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
            grip:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, 0)
            grip:SetHeight(8)
        elseif fly == "down" then
            grip:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 0, 0)
            grip:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, 0)
            grip:SetHeight(8)
        elseif fly == "left" then
            grip:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
            grip:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 0, 0)
            grip:SetWidth(8)
        else
            grip:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, 0)
            grip:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, 0)
            grip:SetWidth(8)
        end
    end
    if preview and not unlockActive() then
        preview:ClearAllPoints()
        local ppos = savedPreviewPoint()
        if ppos then
            preview:SetPoint(ppos.point, UIParent, ppos.relPoint or ppos.point, ppos.x or 0, ppos.y or 0)
        elseif fly == "up" or grow == "up" then
            preview:SetPoint("TOP", anchor, "BOTTOM", 0, -4)
        else
            preview:SetPoint("BOTTOM", anchor, "TOP", 0, 4)
        end
    end
    local count = row.count or 0
    local span = count > 0 and (count * tile + (count - 1) * GAP) or 1
    if grow == "up" or grow == "down" then
        row:SetWidth(tile)
        row:SetHeight(span)
    else
        row:SetHeight(tile)
        row:SetWidth(span)
    end
end

function ns.Side.Refresh()
    if not row then return end
    local list = ns.List()
    local maxTiles = ns.Setting("maxTiles") or 6
    if maxTiles < 1 then maxTiles = 1 end
    if maxTiles > 12 then maxTiles = 12 end
    local awake = unlockActive() or hovering() or GetTime() < awakeUntil or cardOpen
    local shown = {}
    for i = 1, #list do
        local c = list[i]
        if #shown < maxTiles and (awake or (c.unread or 0) > 0) then
            shown[#shown + 1] = c
        end
    end
    local tile = ns.TileSize()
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
            button.wwKeepVisible = nil
        else
            button.convo = c
            button:ClearAllPoints()
            local offset = (i - 1) * (tile + GAP)
            local grow = growDir()
            if grow == "left" then
                button:SetPoint("RIGHT", row, "RIGHT", -offset, 0)
            elseif grow == "up" then
                button:SetPoint("BOTTOM", row, "BOTTOM", 0, offset)
            elseif grow == "down" then
                button:SetPoint("TOP", row, "TOP", 0, -offset)
            else
                button:SetPoint("LEFT", row, "LEFT", offset, 0)
            end
            local r, g, b = ns.ClassColor(c.class)
            button.bg:Hide()
            local edge
            if ns.CornerRadius() > 0 then
                edge = { r, g, b, 0.9 }
            end
            ns.PaintRounded(button, { r * 0.22, g * 0.22, b * 0.22, 0.95 }, edge)
            button.wwKeepVisible = (c.unread or 0) > 0
            button:SetAlpha(1)
            if ns.ConvoIcon(button.icon, c) then
                button.icon:SetSize(tile - 8, tile - 8)
                button.initials:Hide()
            else
                button.initials:Show()
                button.initials:SetText(ns.Initials(c))
                button.initials:SetTextColor(r, g, b)
            end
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
    if unread > 0 then
        bubble.count:SetText(tostring(unread))
        bubble.count:SetTextColor(ns.Accent())
        bubble.count:Show()
    else
        bubble.count:Hide()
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
    ns.FadeShow(card)
    thread:SetKey(key)
    grip:Show()
    if not was then
        card:SetWidth(1)
        animateWidth(cardWidth())
    else
        card:SetWidth(cardWidth())
    end
    ns.Side.Refresh()
    if ns.Hub and ns.Hub.SyncEscape then ns.Hub.SyncEscape() end
end

function ns.Side.Close()
    if not cardOpen then return end
    cardOpen = false
    cardKey = nil
    grip:Hide()
    if ns.Setting("fade") then
        animateWidth(1, function()
            if not cardOpen then
                card:SetWidth(1)
            end
        end)
        ns.FadeHide(card, function()
            if not cardOpen then
                card:SetWidth(1)
            end
        end)
    else
        animateWidth(1, function()
            if not cardOpen then
                card:Hide()
            end
        end)
    end
    ns.Side.Refresh()
    if ns.Hub and ns.Hub.SyncEscape then ns.Hub.SyncEscape() end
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
    if string.len(body) > 80 then
        body = string.sub(body, 1, 77) .. "..."
    end
    body = ns.Emote(body)
    preview.text:SetText(ns.DisplayName(c) .. ": " .. body)
    preview:Show()
    if preview.timer then
        preview.timer:Cancel()
    end
    preview.timer = C_Timer.NewTimer(6, function()
        preview:Hide()
    end)
end

local mini
local miniAngle
local miniDragging

local function miniRadians()
    local angle = miniAngle
    if type(angle) ~= "number" then
        angle = ns.Setting("minimapAngle")
    end
    if type(angle) ~= "number" then
        angle = 45
    end
    miniAngle = angle
    return math.rad(angle)
end

local function placeMinimap()
    if not mini or not Minimap then return end
    local angle = miniRadians()
    local mw, mh = Minimap:GetWidth(), Minimap:GetHeight()
    if type(mw) ~= "number" or type(mh) ~= "number" then return end
    local radius = (math.max(mw, mh) / 2) + 5
    mini:ClearAllPoints()
    mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function ensureMinimap()
    if mini or not Minimap then return end
    mini = CreateFrame("Button", "WhisperwellMinimapButton", Minimap)
    mini:SetSize(32, 32)
    mini:SetFrameStrata("MEDIUM")
    mini:SetFrameLevel(8)
    mini:SetClampedToScreen(true)
    mini:SetMovable(true)
    mini:RegisterForClicks("anyUp")
    mini:RegisterForDrag("LeftButton")
    local bg = mini:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(25, 25)
    bg:SetPoint("CENTER")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetVertexColor(0, 0, 0, 1)
    local icon = mini:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER")
    icon:SetTexture("Interface\\AddOns\\Whisperwell\\Media\\logo-ui.tga")
    local overlay = mini:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetPoint("TOPLEFT")
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    mini:SetScript("OnClick", function(_, button)
        if miniDragging or InCombatLockdown() then return end
        if button == "RightButton" then
            ns.OpenSettings()
        elseif button == "MiddleButton" then
            ns.SetSetting("showMinimap", false)
            mini:Hide()
        elseif ns.Hub and ns.Hub.Toggle then
            ns.Hub.Toggle()
        end
    end)
    mini:SetScript("OnDragStart", function(self)
        if InCombatLockdown() then return end
        miniDragging = true
        self:LockHighlight()
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            if not mx or not cx or not scale or scale <= 0 then return end
            cx, cy = cx / scale, cy / scale
            miniAngle = math.deg(math.atan2(cy - my, cx - mx))
            placeMinimap()
        end)
        GameTooltip:Hide()
    end)
    mini:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        self:UnlockHighlight()
        miniDragging = false
        if type(miniAngle) == "number" then
            ns.SetSetting("minimapAngle", miniAngle, true)
        end
    end)
    mini:SetScript("OnEnter", function(self)
        if miniDragging then return end
        GameTooltip:SetOwner(self, "ANCHOR_NONE")
        GameTooltip:SetPoint("TOPRIGHT", self, "TOPLEFT", -2, 0)
        GameTooltip:SetText("Whisperwell")
        GameTooltip:AddLine(ns.L("Left-click: open or close whispers."), 1, 1, 1, true)
        GameTooltip:AddLine(ns.L("Right-click: settings."), 1, 1, 1, true)
        GameTooltip:AddLine(ns.L("Drag: move around the minimap."), 0.7, 0.7, 0.7, true)
        local unread = ns.Unread and ns.Unread() or 0
        if unread > 0 then
            GameTooltip:AddLine(ns.Lf("%1$d unread.", unread), 0.95, 0.8, 0.28, true)
        end
        GameTooltip:SetFrameStrata("TOOLTIP")
        GameTooltip:Show()
    end)
    mini:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

function ns.Side.SyncMinimap()
    if not Minimap then return end
    if ns.Setting("showMinimap") == false then
        if mini then mini:Hide() end
        return
    end
    ensureMinimap()
    if not mini then return end
    placeMinimap()
    mini:Show()
end

function ns.Side.Init()
    if ready or not ChatFrame1 then return end

    if not anchor then
    anchor = CreateFrame("Frame", "WhisperwellAnchor", UIParent)
    anchor:SetFrameStrata("HIGH")
    anchor:SetSize(40, 34)

    bubble = CreateFrame("Button", "WhisperwellBubble", anchor)
    bubble:SetSize(34, 34)
    local bg = bubble:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.08, 0.08, 0.09, 0.95)
    bubble.bg = bg
    local logo = bubble:CreateTexture(nil, "ARTWORK")
    logo:SetPoint("TOPLEFT", bubble, "TOPLEFT", 2, -2)
    logo:SetPoint("BOTTOMRIGHT", bubble, "BOTTOMRIGHT", -2, 2)
    logo:SetTexture("Interface\\AddOns\\Whisperwell\\Media\\logo-ui.png")
    bubble.logo = logo
    local count = bubble:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    count:SetPoint("BOTTOMRIGHT", -1, 2)
    count:Hide()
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
        GameTooltip:AddLine(ns.L("Open the whisper window."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    bubble:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    end

    if row then return end

    row = CreateFrame("Frame", nil, anchor)
    row:SetHeight(34)

    card = CreateFrame("Frame", "WhisperwellCard", UIParent)
    card:SetFrameStrata("HIGH")
    card:SetWidth(1)
    card:SetClampedToScreen(true)
    card:EnableMouse(true)
    card:Hide()
    ns.RegisterWindow(card)
    thread = ns.Thread.New(card, false)

    grip = CreateFrame("Button", nil, card)
    grip:SetWidth(8)
    grip:Hide()
    grip:SetScript("OnMouseDown", function(self)
        if InCombatLockdown() then return end
        sizing = true
        self:SetScript("OnUpdate", function()
            local scale = UIParent:GetEffectiveScale()
            if not scale or scale <= 0 then return end
            local x, y = GetCursorPosition()
            x = x / scale
            y = y / scale
            local fly = cardFlyDir()
            if fly == "up" or fly == "down" then
                local h
                if fly == "up" then
                    h = y - (card:GetBottom() or y)
                else
                    h = (card:GetTop() or y) - y
                end
                if h < 180 then h = 180 end
                if h > 700 then h = 700 end
                card:SetHeight(h)
            else
                local w
                if fly == "left" then
                    w = (card:GetRight() or x) - x
                else
                    w = x - (card:GetLeft() or x)
                end
                if w < 160 then w = 160 end
                if w > 600 then w = 600 end
                card:SetWidth(w)
            end
        end)
    end)
    grip:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
        sizing = false
        local fly = cardFlyDir()
        if fly == "up" or fly == "down" then
            ns.SetSetting("cardHeight", math.floor((card:GetHeight() or cardHeight()) + 0.5))
        else
            ns.SetSetting("cardWidth", math.floor((card:GetWidth() or cardWidth()) + 0.5))
        end
    end)

    preview = CreateFrame("Frame", "WhisperwellPreview", UIParent)
    preview:SetFrameStrata("HIGH")
    preview:SetSize(240, 28)
    preview:Hide()
    ns.RegisterPlate(preview)
    local text = preview:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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
            thread:Refresh(what == "heard" or what == "sent", what == "settings")
        end
        ns.Side.Refresh()
    end)

    ns.PaintWindow(card)
    ns.PaintPlate(preview)
    if not ns.stripUnlock then
        local host = ns.Host()
        if host and host.RegisterUnlockElements and host.MakeUnlockElement then
            ns.stripUnlock = true
            ns.SafeCall("RegisterUnlockElements", function()
                host:RegisterUnlockElements({
                    host.MakeUnlockElement({
                        key = "WhisperwellStrip",
                        label = "Whisperwell",
                        group = "Whisperwell",
                        order = 50,
                        noResize = true,
                        getFrame = function() return anchor end,
                        getSize = function() return anchor:GetWidth(), anchor:GetHeight() end,
                        isHidden = function() return false end,
                        savePos = function(_, point, relPoint, x, y)
                            ns.SetSetting("stripPoint", {
                                point = point,
                                relPoint = relPoint or point,
                                x = x,
                                y = y,
                            }, true)
                            if not unlockActive() then
                                ns.Side.Place()
                            end
                        end,
                        loadPos = function()
                            return savedPoint()
                        end,
                        clearPos = function()
                            ns.SetSetting("stripPoint", nil, true)
                            ns.Side.Place()
                        end,
                        applyPos = function()
                            if not unlockActive() then
                                ns.Side.Place()
                            end
                        end,
                    }),
                    host.MakeUnlockElement({
                        key = "WhisperwellPreview",
                        label = "Whisperwell Notice",
                        group = "Whisperwell",
                        order = 51,
                        noResize = true,
                        getFrame = function() return preview end,
                        getSize = function() return preview:GetWidth(), preview:GetHeight() end,
                        isHidden = function() return not ns.Setting("preview") end,
                        savePos = function(_, point, relPoint, x, y)
                            ns.SetSetting("previewPoint", {
                                point = point,
                                relPoint = relPoint or point,
                                x = x,
                                y = y,
                            }, true)
                            if not unlockActive() then
                                ns.Side.Place()
                            end
                        end,
                        loadPos = function()
                            return savedPreviewPoint()
                        end,
                        clearPos = function()
                            ns.SetSetting("previewPoint", nil, true)
                            ns.Side.Place()
                        end,
                        applyPos = function()
                            if not unlockActive() then
                                ns.Side.Place()
                            end
                        end,
                    }),
                }, "Whisperwell")
            end)
            if host.RegisterUnlockModeListener then
                ns.SafeCall("RegisterUnlockModeListener", function()
                    host:RegisterUnlockModeListener("Whisperwell", function(active)
                        if active then
                            awakeUntil = GetTime() + 3600
                            if preview and ns.Setting("preview") then
                                preview.text:SetText("Whisperwell: " .. ns.L("Preview new whispers"))
                                preview:Show()
                            end
                        else
                            awakeUntil = GetTime() + AWAKE
                            if preview and not preview.timer then
                                preview:Hide()
                            end
                        end
                        ns.Side.Refresh()
                    end)
                end)
            end
        end
    end
    ready = true
    ns.Side.Place()
    ns.Side.Refresh()
    ns.Restyle()
end
