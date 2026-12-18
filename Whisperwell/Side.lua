local _, ns = ...

ns.Side = {}

local GAP = 4
local AWAKE = 1.5
local EDGE_MARGIN = 6
local ARROW_SZ = 16

local ready
local anchor, row, bubble, card, preview, grip, thread
local tiles = {}
local overflowBtn, scrollPrev, scrollNext
local overflowList = {}
local scrollOffset = 0
local awakeUntil = 0
local cardOpen = false
local cardKey
local sizing = false

local function overflowMode()
    local m = ns.Setting("stripOverflow")
    if m == "overflow" or m == "scroll" then
        return m
    end
    return "wrap"
end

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

local function openFromTile(convo)
    if not convo or not ns.Hub then return end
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
end

local function onStripWheel(_, delta)
    if overflowMode() ~= "scroll" then return end
    awakeUntil = GetTime() + AWAKE
    if delta > 0 then
        scrollOffset = math.max(0, scrollOffset - 1)
    elseif delta < 0 then
        scrollOffset = scrollOffset + 1
    end
    ns.Side.Refresh()
end

local function makeTile(parent)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(34, 34)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    if button.EnableMouseWheel then
        button:EnableMouseWheel(true)
        button:SetScript("OnMouseWheel", onStripWheel)
    end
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
    local dot = button:CreateTexture(nil, "OVERLAY")
    dot:SetSize(6, 6)
    dot:SetPoint("TOPRIGHT", button, "TOPRIGHT", -3, -3)
    dot:Hide()
    button.dot = dot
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
        openFromTile(convo)
    end)
    return button
end

local function ensureOverflowBtn(parent)
    if overflowBtn then return overflowBtn end
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(34, 34)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    if btn.EnableMouseWheel then
        btn:EnableMouseWheel(true)
        btn:SetScript("OnMouseWheel", onStripWheel)
    end
    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("CENTER", 0, 0)
    btn.label = label
    ns.TrackFont(label, "tile")
    btn:SetScript("OnEnter", function(self)
        awakeUntil = GetTime() + AWAKE
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.Lf("%1$d more conversations", #overflowList))
        GameTooltip:AddLine(ns.L("Left-click: pick a conversation. Right-click: open whisper window."), 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
        awakeUntil = GetTime() + AWAKE
    end)
    btn:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "RightButton" then
            if ns.Hub and ns.Hub.Toggle then
                ns.Hub.Toggle()
            end
            return
        end
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                root:CreateTitle(ns.Lf("%1$d more conversations", #overflowList))
                for i = 1, #overflowList do
                    local c = overflowList[i]
                    local title = ns.DisplayName(c)
                    local unreadN = ns.ShownUnread and ns.ShownUnread(c) or (c.unread or 0)
                    if unreadN > 0 then
                        title = title .. " (" .. tostring(unreadN) .. ")"
                    end
                    root:CreateButton(title, function()
                        openFromTile(c)
                    end)
                end
                root:CreateDivider()
                root:CreateButton(ns.L("Open whisper window"), function()
                    if ns.Hub and ns.Hub.Toggle then
                        ns.Hub.Toggle()
                    end
                end)
            end)
        elseif ns.Hub and ns.Hub.Toggle then
            ns.Hub.Toggle()
        end
    end)
    btn:Hide()
    overflowBtn = btn
    return btn
end

local function makeScrollBtn(parent, step)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(34, ARROW_SZ)
    btn:RegisterForClicks("LeftButtonUp")
    if btn.EnableMouseWheel then
        btn:EnableMouseWheel(true)
        btn:SetScript("OnMouseWheel", onStripWheel)
    end
    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("CENTER", 0, 0)
    btn.label = label
    btn:SetScript("OnEnter", function()
        awakeUntil = GetTime() + AWAKE
    end)
    btn:SetScript("OnLeave", function()
        awakeUntil = GetTime() + AWAKE
    end)
    btn:SetScript("OnClick", function()
        awakeUntil = GetTime() + AWAKE
        scrollOffset = math.max(0, scrollOffset + step)
        ns.Side.Refresh()
    end)
    btn:Hide()
    return btn
end

local function ensureScrollBtns(parent)
    if not scrollPrev then
        scrollPrev = makeScrollBtn(parent, -1)
    end
    if not scrollNext then
        scrollNext = makeScrollBtn(parent, 1)
    end
    return scrollPrev, scrollNext
end

local function availableSpan(grow)
    if not anchor or not UIParent then return nil end
    local uiW = UIParent.GetWidth and UIParent:GetWidth()
    local uiH = UIParent.GetHeight and UIParent:GetHeight()
    if type(uiW) ~= "number" or type(uiH) ~= "number" or uiW <= 0 or uiH <= 0 then
        return nil
    end
    if grow == "down" then
        local bot = anchor.GetBottom and anchor:GetBottom()
        if type(bot) ~= "number" then return nil end
        return (bot - GAP) - EDGE_MARGIN
    elseif grow == "up" then
        local top = anchor.GetTop and anchor:GetTop()
        if type(top) ~= "number" then return nil end
        return (uiH - (top + GAP)) - EDGE_MARGIN
    elseif grow == "left" then
        local left = anchor.GetLeft and anchor:GetLeft()
        if type(left) ~= "number" then return nil end
        return (left - GAP) - EDGE_MARGIN
    else
        local right = anchor.GetRight and anchor:GetRight()
        if type(right) ~= "number" then return nil end
        return (uiW - (right + GAP)) - EDGE_MARGIN
    end
end

local function fitCount(avail, tile, fallback)
    if type(avail) ~= "number" then
        return fallback
    end
    local n = math.floor((avail + GAP) / (tile + GAP))
    if n < 1 then n = 1 end
    return n
end

local function wrapSignFor(grow, tile)
    local uiW = UIParent and UIParent.GetWidth and UIParent:GetWidth()
    local uiH = UIParent and UIParent.GetHeight and UIParent:GetHeight()
    local hasGeo = anchor and type(uiW) == "number" and type(uiH) == "number" and uiW > 0 and uiH > 0
    if grow == "down" or grow == "up" then
        local sign = ns.Setting("side") == "left" and -1 or 1
        if hasGeo then
            local left = anchor.GetLeft and anchor:GetLeft()
            local right = anchor.GetRight and anchor:GetRight()
            if type(left) == "number" and type(right) == "number" then
                if sign > 0 and right + tile + GAP > uiW - EDGE_MARGIN and left - tile - GAP >= EDGE_MARGIN then
                    sign = -1
                elseif sign < 0 and left - tile - GAP < EDGE_MARGIN and right + tile + GAP <= uiW - EDGE_MARGIN then
                    sign = 1
                end
            end
        end
        return sign
    else
        if hasGeo then
            local bot = anchor.GetBottom and anchor:GetBottom()
            if type(bot) == "number" then
                return bot < (uiH * 0.5) and 1 or -1
            end
        end
        return 1
    end
end

function ns.Side.LayoutPlan(total, fit, mode, offset, scrollFit)
    if mode ~= "overflow" and mode ~= "scroll" then
        mode = "wrap"
    end
    fit = math.max(1, tonumber(fit) or 1)
    total = math.max(0, tonumber(total) or 0)
    if total == 0 then
        return {
            mode = mode, fit = fit, start = 1, visible = 0, overflow = 0,
            scrolling = false, offset = 0, maxOffset = 0, lines = 0, perLine = 0,
        }
    end
    if total <= fit then
        return {
            mode = mode, fit = fit, start = 1, visible = total, overflow = 0,
            scrolling = false, offset = 0, maxOffset = 0, lines = 1, perLine = total,
        }
    end
    if mode == "overflow" then
        local vis = math.max(0, fit - 1)
        return {
            mode = mode, fit = fit, start = 1, visible = vis, overflow = total - vis,
            scrolling = false, offset = 0, maxOffset = 0, lines = 1, perLine = vis + 1,
        }
    end
    if mode == "scroll" then
        local sfit = math.max(1, tonumber(scrollFit) or math.max(1, fit - 1))
        local vis = math.min(total, sfit)
        local maxOff = math.max(0, total - vis)
        local off = math.floor(tonumber(offset) or 0)
        if off < 0 then off = 0 end
        if off > maxOff then off = maxOff end
        return {
            mode = mode, fit = fit, start = off + 1, visible = vis, overflow = 0,
            scrolling = true, offset = off, maxOffset = maxOff, lines = 1, perLine = vis,
        }
    end
    local lines = math.ceil(total / fit)
    return {
        mode = "wrap", fit = fit, start = 1, visible = total, overflow = 0,
        scrolling = false, offset = 0, maxOffset = 0, lines = lines, perLine = fit,
    }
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
    local view = ns.ViewKey and ns.ViewKey(key) or key
    return cardOpen and (cardKey == key or cardKey == view)
end

function ns.Side.IsOpen()
    return cardOpen and true or false
end

-- Logo + tile strip root (nil before Side.Init). Used by the welcome tour spotlight.
function ns.Side.StripFrame()
    if ready and anchor then
        return anchor
    end
    return nil
end

-- Prefer the tiles row when it extends farther than the logo (coach placement).
function ns.Side.StripPlaceFrame()
    local root = ns.Side.StripFrame()
    if not root then
        return nil
    end
    if row and row.IsShown and row:IsShown() and row.GetRight and root.GetRight then
        local rr = row:GetRight()
        local ar = root:GetRight()
        if type(rr) == "number" and type(ar) == "number" and rr > ar + 1 then
            return row
        end
    end
    return root
end

-- Visible strip tile for a conversation key (welcome tour spotlight).
function ns.Side.TileForKey(key)
    if type(key) ~= "string" or key == "" then
        return nil
    end
    local want = ns.ViewKey and ns.ViewKey(key) or key
    for i = 1, #tiles do
        local button = tiles[i]
        local c = button and button.convo
        if c and button:IsShown() then
            local ck = c.key
            local view = ns.ViewKey and ns.ViewKey(ck) or ck
            if ck == key or ck == want or view == key or view == want then
                return button
            end
        end
    end
    return nil
end

function ns.Side.Place()
    if not ready or not anchor or not bubble or not row or not ChatFrame1 then return end
    if sizing then return end
    local tile = ns.TileSize()
    if card and card.SetScale then
        local sc = tonumber(ns.Setting("windowScale")) or 100
        if sc < 75 then sc = 75 elseif sc > 150 then sc = 150 end
        card:SetScale(sc / 100)
    end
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
    local lines = row.lines or 1
    local perLine = row.perLine or row.count or 0
    local wrapSign = row.wrapSign or 1
    local scrolling = row.scrolling and true or false
    local extraWrap = lines > 1 and ((lines - 1) * (tile + GAP)) or 0
    row:ClearAllPoints()
    if grow == "left" then
        if wrapSign < 0 then
            row:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -GAP, 0)
        else
            row:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMLEFT", -GAP, 0)
        end
    elseif grow == "up" then
        if wrapSign < 0 then
            row:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, GAP)
        else
            row:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, GAP)
        end
    elseif grow == "down" then
        if wrapSign < 0 then
            row:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -GAP)
        else
            row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -GAP)
        end
    else
        if wrapSign < 0 then
            row:SetPoint("TOPLEFT", anchor, "TOPRIGHT", GAP, 0)
        else
            row:SetPoint("BOTTOMLEFT", anchor, "BOTTOMRIGHT", GAP, 0)
        end
    end
    if card then
        card:ClearAllPoints()
        local width = cardOpen and cardWidth() or 1
        local besideChat = not moved and (fly == "left" or fly == "right") and ns.Setting("look") ~= "compact"
        local verticalStrip = grow == "down" or grow == "up"
        local shiftX = (verticalStrip and ((fly == "right" and wrapSign > 0) or (fly == "left" and wrapSign < 0))) and extraWrap or 0
        local shiftY = ((not verticalStrip) and ((fly == "up" and wrapSign > 0) or (fly == "down" and wrapSign < 0))) and extraWrap or 0
        if besideChat and verticalStrip then
            card:SetHeight(ChatFrame1:GetHeight() or cardHeight())
            if fly == "left" then
                card:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -(GAP + shiftX), 0)
            else
                card:SetPoint("TOPLEFT", anchor, "TOPRIGHT", GAP + shiftX, 0)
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
                card:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -(GAP + shiftX), 0)
            elseif fly == "up" then
                card:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, GAP + shiftY)
            elseif fly == "down" then
                card:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -(GAP + shiftY))
            elseif grow == "up" then
                card:SetPoint("BOTTOMLEFT", anchor, "BOTTOMRIGHT", GAP + shiftX, 0)
            else
                card:SetPoint("TOPLEFT", anchor, "TOPRIGHT", GAP + shiftX, 0)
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
    local primary = perLine > 0 and (perLine * tile + (perLine - 1) * GAP) or 1
    if scrolling then
        primary = primary + 2 * (ARROW_SZ + GAP)
    end
    local secondary = lines > 0 and (lines * tile + (lines - 1) * GAP) or tile
    if grow == "up" or grow == "down" then
        row:SetWidth(secondary)
        row:SetHeight(primary)
    else
        row:SetHeight(secondary)
        row:SetWidth(primary)
    end
end

local function placeSlot(frame, grow, wrapSign, p, s, tile, lead)
    frame:ClearAllPoints()
    local step = tile + GAP
    local po = (lead or 0) + p * step
    local so = s * step * wrapSign
    if grow == "left" then
        if wrapSign < 0 then
            frame:SetPoint("TOPRIGHT", row, "TOPRIGHT", -po, so)
        else
            frame:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -po, so)
        end
    elseif grow == "up" then
        if wrapSign < 0 then
            frame:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", so, po)
        else
            frame:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", so, po)
        end
    elseif grow == "down" then
        if wrapSign < 0 then
            frame:SetPoint("TOPRIGHT", row, "TOPRIGHT", so, -po)
        else
            frame:SetPoint("TOPLEFT", row, "TOPLEFT", so, -po)
        end
    else
        if wrapSign < 0 then
            frame:SetPoint("TOPLEFT", row, "TOPLEFT", po, so)
        else
            frame:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", po, so)
        end
    end
end

function ns.Side.Refresh()
    if not row then return end
    if preview and preview.wwUnlockSample and not unlockActive() then
        preview.wwUnlockSample = nil
        if not preview.timer then
            preview:Hide()
        end
    end
    local list = ns.List()
    local maxTiles = ns.Setting("maxTiles") or 6
    if maxTiles < 1 then maxTiles = 1 end
    if maxTiles > 12 then maxTiles = 12 end
    local awake = unlockActive() or hovering() or GetTime() < awakeUntil or cardOpen
    local shown = {}
    for i = 1, #list do
        local c = list[i]
        local unreadN = ns.ShownUnread and ns.ShownUnread(c) or (c.unread or 0)
        if #shown < maxTiles and (awake or unreadN > 0) then
            shown[#shown + 1] = c
        end
    end
    local tile = ns.TileSize()
    local grow = growDir()
    local mode = overflowMode()
    local avail = availableSpan(grow)
    local fit = fitCount(avail, tile, maxTiles)
    local scrollFit = type(avail) == "number" and fitCount(avail - 2 * (ARROW_SZ + GAP), tile, math.max(1, fit - 1)) or math.max(1, fit - 1)
    local plan = ns.Side.LayoutPlan(#shown, fit, mode, scrollOffset, scrollFit)
    scrollOffset = plan.offset
    local wrapSign = wrapSignFor(grow, tile)
    local lead = plan.scrolling and (ARROW_SZ + GAP) or 0

    while #tiles < plan.visible do
        tiles[#tiles + 1] = makeTile(row)
    end
    for i = 1, #tiles do
        local button = tiles[i]
        local c = i <= plan.visible and shown[plan.start + i - 1] or nil
        button:SetSize(tile, tile)
        if not c then
            button:Hide()
            button.convo = nil
            button.wwKeepVisible = nil
        else
            button.convo = c
            local idx = i - 1
            local p, s
            if plan.mode == "wrap" and plan.lines > 1 then
                p = idx % plan.fit
                s = math.floor(idx / plan.fit)
            else
                p = idx
                s = 0
            end
            placeSlot(button, grow, wrapSign, p, s, tile, lead)
            local r, g, b = ns.ClassColor(c.class)
            button.bg:Hide()
            local edge
            if ns.CornerRadius() > 0 then
                edge = { r, g, b, 0.9 }
            end
            ns.PaintRounded(button, { r * 0.22, g * 0.22, b * 0.22, 0.95 }, edge)
            button.wwKeepVisible = (ns.ShownUnread and ns.ShownUnread(c) or (c.unread or 0)) > 0
            button:SetAlpha(1)
            if ns.ConvoIcon(button.icon, c) then
                button.icon:SetSize(tile - 8, tile - 8)
                button.initials:Hide()
            else
                button.initials:Show()
                button.initials:SetText(ns.Initials(c))
                button.initials:SetTextColor(r, g, b)
            end
            local unreadN = ns.ShownUnread and ns.ShownUnread(c) or (c.unread or 0)
            if unreadN > 0 then
                button.badge:SetText(tostring(unreadN))
                if ns.Setting("look") == "class" then
                    button.badge:SetTextColor(r, g, b)
                else
                    button.badge:SetTextColor(ns.Accent())
                end
                button.badge:Show()
            else
                button.badge:Hide()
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
            button:Show()
        end
    end

    overflowList = {}
    if plan.overflow > 0 then
        local hasUnread = false
        for i = plan.visible + 1, #shown do
            overflowList[#overflowList + 1] = shown[i]
            local unreadN = ns.ShownUnread and ns.ShownUnread(shown[i]) or (shown[i].unread or 0)
            if unreadN > 0 then
                hasUnread = true
            end
        end
        local ob = ensureOverflowBtn(row)
        ob:SetSize(tile, tile)
        placeSlot(ob, grow, wrapSign, plan.visible, 0, tile, 0)
        local ar, ag, ab = ns.Accent()
        local edge = ns.CornerRadius() > 0 and (hasUnread and { ar, ag, ab, 0.95 } or { 0.35, 0.40, 0.45, 0.85 }) or nil
        ns.PaintRounded(ob, { 0.08, 0.09, 0.11, 0.95 }, edge)
        ob.label:SetText("+" .. tostring(plan.overflow))
        if hasUnread then
            ob.label:SetTextColor(ar, ag, ab)
        else
            ob.label:SetTextColor(0.88, 0.91, 0.94)
        end
        ob:Show()
    elseif overflowBtn then
        overflowBtn:Hide()
    end

    if plan.scrolling then
        local prevB, nextB = ensureScrollBtns(row)
        local vertical = grow == "down" or grow == "up"
        local bw = vertical and tile or ARROW_SZ
        local bh = vertical and ARROW_SZ or tile
        prevB:SetSize(bw, bh)
        nextB:SetSize(bw, bh)
        prevB:ClearAllPoints()
        nextB:ClearAllPoints()
        if grow == "down" then
            prevB:SetPoint("TOP", row, "TOP", 0, 0)
            nextB:SetPoint("BOTTOM", row, "BOTTOM", 0, 0)
            prevB.label:SetText("^")
            nextB.label:SetText("v")
        elseif grow == "up" then
            prevB:SetPoint("BOTTOM", row, "BOTTOM", 0, 0)
            nextB:SetPoint("TOP", row, "TOP", 0, 0)
            prevB.label:SetText("v")
            nextB.label:SetText("^")
        elseif grow == "left" then
            prevB:SetPoint("RIGHT", row, "RIGHT", 0, 0)
            nextB:SetPoint("LEFT", row, "LEFT", 0, 0)
            prevB.label:SetText(">")
            nextB.label:SetText("<")
        else
            prevB:SetPoint("LEFT", row, "LEFT", 0, 0)
            nextB:SetPoint("RIGHT", row, "RIGHT", 0, 0)
            prevB.label:SetText("<")
            nextB.label:SetText(">")
        end
        local prevUnread, nextUnread = false, false
        for i = 1, plan.start - 1 do
            local unreadN = ns.ShownUnread and ns.ShownUnread(shown[i]) or (shown[i].unread or 0)
            if unreadN > 0 then prevUnread = true break end
        end
        for i = plan.start + plan.visible, #shown do
            local unreadN = ns.ShownUnread and ns.ShownUnread(shown[i]) or (shown[i].unread or 0)
            if unreadN > 0 then nextUnread = true break end
        end
        local ar, ag, ab = ns.Accent()
        ns.PaintRounded(prevB, { 0.08, 0.09, 0.11, 0.9 }, prevUnread and { ar, ag, ab, 0.9 } or nil)
        ns.PaintRounded(nextB, { 0.08, 0.09, 0.11, 0.9 }, nextUnread and { ar, ag, ab, 0.9 } or nil)
        if prevUnread then
            prevB.label:SetTextColor(ar, ag, ab)
        else
            prevB.label:SetTextColor(0.85, 0.88, 0.92)
        end
        if nextUnread then
            nextB.label:SetTextColor(ar, ag, ab)
        else
            nextB.label:SetTextColor(0.85, 0.88, 0.92)
        end
        prevB:SetAlpha(plan.offset > 0 and 1 or 0.35)
        nextB:SetAlpha(plan.offset < plan.maxOffset and 1 or 0.35)
        prevB:Show()
        nextB:Show()
    else
        if scrollPrev then scrollPrev:Hide() end
        if scrollNext then scrollNext:Hide() end
    end

    row.count = plan.perLine
    row.perLine = plan.perLine
    row.lines = plan.lines
    row.wrapSign = wrapSign
    row.scrolling = plan.scrolling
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
    key = ns.OpenKey and ns.OpenKey(key) or key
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
    if c and ns.IsMuted and ns.IsMuted(c) then return end
    local body = text or ""
    if string.len(body) > 80 then
        body = string.sub(body, 1, 77) .. "..."
    end
    body = ns.Emote(body, c and c.bn and true or false)
    preview.wwUnlockSample = nil
    preview.text:SetText(ns.NameJoin(ns.DisplayName(c), body))
    preview:Show()
    if preview.timer then
        preview.timer:Cancel()
        preview.timer = nil
    end
    preview.timer = C_Timer.NewTimer(6, function()
        preview.timer = nil
        if not unlockActive() then
            preview:Hide()
        end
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
    bubble:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    bubble:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "RightButton" then
            ns.OpenSettings()
            return
        end
        if ns.Hub and ns.Hub.Toggle then
            ns.Hub.Toggle()
        end
    end)
    bubble:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Whisperwell")
        GameTooltip:AddLine(ns.L("Open the whisper window."), 1, 1, 1, true)
        GameTooltip:AddLine(ns.L("Right-click: settings."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    bubble:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    end

    if row then return end

    row = CreateFrame("Frame", nil, anchor)
    row:SetHeight(34)
    if row.EnableMouseWheel then
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", onStripWheel)
    end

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

    local lastTickAwake = false
    C_Timer.NewTicker(0.25, function()
        local isHover = hovering()
        if isHover then
            awakeUntil = GetTime() + AWAKE
        end
        local isAwake = GetTime() < awakeUntil
        if isHover or isAwake or lastTickAwake then
            lastTickAwake = isAwake
            ns.Side.Refresh()
        end
    end)

    ns.OnChange(function(key, what)
        if what == "heard" then
            awakeUntil = GetTime() + AWAKE
            local src = ns.Get(key)
            local viewKey = ns.ViewKey and ns.ViewKey(key) or key
            local c = (viewKey and ns.Get(viewKey)) or src
            local last = src and src.msgs[#src.msgs]
            if c and last and not last.me then
                showPreview(c, last.text)
            end
        end
        local cardConvo = cardOpen and cardKey and ns.Get(cardKey)
        if cardOpen and cardKey and (not cardConvo or cardConvo.closed) then
            local nextList = ns.List()
            if nextList[1] then
                ns.Side.Open(nextList[1].key)
            else
                ns.Side.Close()
            end
        elseif thread and cardOpen and (key == cardKey or what == "settings" or (key and ns.ViewKey and ns.ViewKey(key) == cardKey)) then
            if what ~= "presence" then
                thread:Refresh(what == "heard" or what == "sent", what == "settings")
            else
                thread:Refresh(false, false)
            end
        end
        -- Presence only needs status dots — full strip rebuild was optional work.
        if what == "presence" then
            for i = 1, #tiles do
                local button = tiles[i]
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
                                if preview.timer then
                                    preview.timer:Cancel()
                                    preview.timer = nil
                                end
                                preview.wwUnlockSample = true
                                preview.text:SetText("Whisperwell: " .. ns.L("Preview new whispers"))
                                preview:Show()
                            end
                        else
                            awakeUntil = GetTime() + AWAKE
                            if preview then
                                preview.wwUnlockSample = nil
                                if not preview.timer then
                                    preview:Hide()
                                end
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
