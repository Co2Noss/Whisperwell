local _, ns = ...

local LOGO = "Interface\\AddOns\\Whisperwell\\Media\\logo-ui.png"
local PREVIEW_H = 232

local previews = {}
-- Strong keys: "Appearance" / "Windows". Page headers are recreated each tab
-- build; weak header keys orphaned the mock and left an empty spacer.
local byPage = {}

local function paint(tex, color)
    if not tex or not color then
        return
    end
    tex:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
end

local function addBar(parent, edge)
    local tex = parent:CreateTexture(nil, "BORDER")
    tex:SetColorTexture(1, 1, 1, 1)
    if edge == "TOP" or edge == "BOTTOM" then
        tex:SetHeight(1)
        tex:SetPoint("LEFT", parent, edge .. "LEFT", 0, 0)
        tex:SetPoint("RIGHT", parent, edge .. "RIGHT", 0, 0)
    else
        tex:SetWidth(1)
        tex:SetPoint("TOP", parent, "TOP" .. edge, 0, 0)
        tex:SetPoint("BOTTOM", parent, "BOTTOM" .. edge, 0, 0)
    end
    return tex
end

local function addText(parent)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function buildPreview(header)
    local box = CreateFrame("Frame", nil, header)
    box:EnableMouse(false)
    local mock = CreateFrame("Frame", nil, box)
    mock:EnableMouse(false)
    local bg = mock:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    local bars = {
        addBar(mock, "TOP"),
        addBar(mock, "BOTTOM"),
        addBar(mock, "LEFT"),
        addBar(mock, "RIGHT"),
    }
    local accent = mock:CreateTexture(nil, "ARTWORK")
    accent:SetHeight(2)
    accent:SetPoint("TOPLEFT", mock, "TOPLEFT", 4, -2)
    accent:SetPoint("TOPRIGHT", mock, "TOPRIGHT", -4, -2)
    accent:SetColorTexture(1, 1, 1, 1)
    local logo = mock:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(LOGO)
    logo:SetSize(14, 14)
    local title = addText(mock)
    local list = CreateFrame("Frame", nil, mock)
    list:EnableMouse(false)
    if list.SetClipsChildren then
        list:SetClipsChildren(true)
    end
    local listBg = list:CreateTexture(nil, "BACKGROUND")
    listBg:SetAllPoints()
    local search = list:CreateTexture(nil, "ARTWORK")
    search:SetHeight(16)
    local searchText = addText(list)
    searchText:SetText(ns.L("Search"))
    local clearText = addText(list)
    clearText:SetText(ns.L("Clear all"))
    local rows = {}
    for i = 1, 2 do
        local rowBg = list:CreateTexture(nil, "ARTWORK")
        local icon = list:CreateTexture(nil, "OVERLAY")
        local name = addText(list)
        local sub = addText(list)
        rows[i] = { bg = rowBg, icon = icon, name = name, sub = sub }
    end
    local split = mock:CreateTexture(nil, "OVERLAY")
    split:SetWidth(2)
    local chat = CreateFrame("Frame", nil, mock)
    chat:EnableMouse(false)
    local line1 = addText(chat)
    local line2 = addText(chat)
    local line3 = addText(chat)
    local reply = chat:CreateTexture(nil, "ARTWORK")
    reply:SetHeight(12)
    box.mock = mock
    box.bg = bg
    box.bars = bars
    box.accent = accent
    box.logo = logo
    box.title = title
    box.list = list
    box.listBg = listBg
    box.search = search
    box.searchText = searchText
    box.clearText = clearText
    box.rows = rows
    box.split = split
    box.chat = chat
    box.line1 = line1
    box.line2 = line2
    box.line3 = line3
    box.reply = reply
    return box
end

local function capSize(kind)
    local size = ns.Setting(kind) or 12
    if size < 8 then size = 8 end
    if size > 15 then size = 15 end
    return size
end

local function sampleClasses()
    local mine
    if type(UnitClass) == "function" then
        _, mine = UnitClass("player")
    end
    if type(mine) ~= "string" or mine == "" then
        mine = "MAGE"
    end
    local other = mine == "WARRIOR" and "MAGE" or "WARRIOR"
    return mine, other
end

-- Name + body line for the Appearance/Windows preview (matches thread coloring).
function ns.SettingsPreviewChatLine(mine, who, body)
    local nr, ng, nb
    if mine then
        nr, ng, nb = ns.Accent()
    else
        nr, ng, nb = ns.NameColor({ class = select(2, sampleClasses()) }, false)
    end
    local br, bg, bb
    if ns.MessageBodyColor then
        br, bg, bb = ns.MessageBodyColor(mine and true or false)
    else
        br, bg, bb = ns.BodyColor()
    end
    local sep = (ns.NameSepText and ns.NameSepText()) or " "
    return string.format("|cff%s%s|r%s|cff%s%s|r", ns.Hex(nr, ng, nb), who or "", sep, ns.Hex(br, bg, bb), body or "")
end

function ns.RefreshSettingsPreview(box, width)
    if not box or not box.mock then
        return
    end
    local colors = ns.ResolvePalette and ns.ResolvePalette()
    if type(colors) ~= "table" then
        return
    end
    local maxW = (type(width) == "number" and width or box:GetWidth() or 560) - 24
    if maxW < 220 then maxW = 220 end
    local maxH = PREVIEW_H - 16
    local separate = ns.Setting("windows") == "separate"
    local aspectW = separate and (ns.Setting("soloW") or 340) or (ns.Setting("hubW") or 640)
    local aspectH = separate and (ns.Setting("soloH") or 380) or (ns.Setting("hubH") or 440)
    if aspectW < 1 then aspectW = 1 end
    if aspectH < 1 then aspectH = 1 end
    local mockW = maxH * (aspectW / aspectH)
    local mockH = maxH
    if mockW > maxW then
        mockW = maxW
        mockH = mockW * (aspectH / aspectW)
    end
    if mockH < 150 then
        mockH = 150
        mockW = maxH > 0 and math.min(maxW, mockH * (aspectW / aspectH)) or maxW
    end
    local mock = box.mock
    mock:SetSize(mockW, mockH)
    mock:ClearAllPoints()
    mock:SetPoint("CENTER", box, "CENTER", 0, 0)
    paint(box.bg, colors.bg)
    local border = colors.border or colors.bg
    for i = 1, #box.bars do
        paint(box.bars[i], border)
    end
    local ar, ag, ab = ns.Accent()
    box.accent:SetVertexColor(ar, ag, ab)
    local text = colors.text or { 1, 1, 1, 1 }
    local muted = colors.muted or { 0.6, 0.6, 0.6, 1 }
    local nameSize = capSize("nameSize")
    local msgSize = capSize("messageSize")
    ns.ApplyFont(box.title, nameSize)
    box.title:SetTextColor(text[1], text[2], text[3])
    ns.ApplyFont(box.line1, msgSize)
    ns.ApplyFont(box.line2, msgSize)
    ns.ApplyFont(box.searchText, msgSize)
    ns.ApplyFont(box.clearText, msgSize)
    box.searchText:SetTextColor(muted[1], muted[2], muted[3])
    box.clearText:SetTextColor(text[1], text[2], text[3])
    local mine, other = sampleClasses()
    local logoOn = ns.Setting("showLogo") ~= false
    box.logo:ClearAllPoints()
    box.logo:SetSize(14, 14)
    box.logo:SetPoint("TOPLEFT", mock, "TOPLEFT", 6, -4)
    box.title:ClearAllPoints()
    if separate then
        box.title:SetText("Friend")
        box.logo:SetShown(true)
        ns.ApplyClassIcon(box.logo, other)
        box.title:SetPoint("LEFT", box.logo, "RIGHT", 4, 0)
    else
        box.title:SetText("Whisperwell")
        box.logo:SetTexture(LOGO)
        box.logo:SetTexCoord(0, 1, 0, 1)
        box.logo:SetVertexColor(1, 1, 1)
        box.logo:SetShown(logoOn)
        if logoOn then
            box.title:SetPoint("LEFT", box.logo, "RIGHT", 4, 0)
        else
            box.title:SetPoint("TOPLEFT", mock, "TOPLEFT", 8, -3)
        end
    end
    local listW = ns.Setting("listW") or 220
    local hubW = ns.Setting("hubW") or 640
    if hubW < 1 then hubW = 1 end
    local compact = (not separate) and listW < 118
    local listPx = math.floor(mockW * (listW / hubW))
    if compact then
        if listPx < 28 then listPx = 28 end
    elseif listPx < 112 then
        listPx = 112
    end
    if listPx > mockW * 0.5 then listPx = math.floor(mockW * 0.5) end
    local list = box.list
    list:SetShown(not separate)
    box.split:SetShown(not separate)
    list:ClearAllPoints()
    if separate then
        box.chat:ClearAllPoints()
        box.chat:SetPoint("TOPLEFT", mock, "TOPLEFT", 6, -20)
        box.chat:SetPoint("BOTTOMRIGHT", mock, "BOTTOMRIGHT", -6, 6)
    else
        list:SetPoint("TOPLEFT", mock, "TOPLEFT", 1, -18)
        list:SetPoint("BOTTOMLEFT", mock, "BOTTOMLEFT", 1, 1)
        list:SetWidth(listPx)
        paint(box.listBg, colors.panel or colors.bg)
        box.split:ClearAllPoints()
        box.split:SetPoint("TOP", list, "TOPRIGHT", 0, -4)
        box.split:SetPoint("BOTTOM", list, "BOTTOMRIGHT", 0, 4)
        box.split:SetColorTexture(1, 0.82, 0, 0.7)
        box.chat:ClearAllPoints()
        box.chat:SetPoint("TOPLEFT", list, "TOPRIGHT", 0, 0)
        box.chat:SetPoint("BOTTOMRIGHT", mock, "BOTTOMRIGHT", -4, 4)
    end
    local searchOn = (not separate) and (not compact) and ns.Setting("showSearch") ~= false
    local clearOn = (not separate) and (not compact) and ns.Setting("showClear") ~= false
    box.search:SetShown(searchOn)
    box.searchText:SetShown(searchOn)
    box.clearText:SetShown(clearOn)
    paint(box.search, colors.card or colors.panel or colors.bg)
    if searchOn then
        box.search:ClearAllPoints()
        box.search:SetPoint("TOPLEFT", list, "TOPLEFT", 4, -4)
        box.search:SetPoint("TOPRIGHT", list, "TOPRIGHT", -4, -4)
        box.searchText:ClearAllPoints()
        box.searchText:SetPoint("LEFT", box.search, "LEFT", 4, 0)
    end
    if clearOn then
        box.clearText:ClearAllPoints()
        box.clearText:SetPoint("BOTTOMLEFT", list, "BOTTOMLEFT", 4, 3)
    end
    local classes = { other, mine }
    local names = { "Friend", ns.L("You") }
    local subs = { "On my way", "Hey :)" }
    local bodyH = mockH - 22
    local iconSize = listPx - 6
    if iconSize > (bodyH / 2) - 2 then
        iconSize = math.floor((bodyH / 2) - 2)
    end
    if iconSize < 12 then iconSize = 12 end
    for i = 1, 2 do
        local row = box.rows[i]
        row.bg:SetShown(not separate)
        row.icon:SetShown(not separate)
        row.name:SetShown((not separate) and (not compact))
        row.sub:SetShown((not separate) and (not compact))
        if not separate then
            ns.ApplyFont(row.name, nameSize)
            ns.ApplyFont(row.sub, msgSize)
            local cr, cg, cb
            if i == 2 then
                cr, cg, cb = ns.Accent()
            else
                cr, cg, cb = ns.NameColor({ class = classes[i] }, false)
            end
            row.name:SetTextColor(cr, cg, cb)
            row.sub:SetTextColor(muted[1], muted[2], muted[3])
            row.name:SetText(names[i])
            local sub = ns.Emote(subs[i])
            if i == 2 and ns.NameJoin then
                sub = ns.NameJoin(ns.L("You"), sub)
            end
            row.sub:SetText(sub)
            ns.ApplyClassIcon(row.icon, classes[i])
            row.bg:ClearAllPoints()
            row.icon:ClearAllPoints()
            row.name:ClearAllPoints()
            row.sub:ClearAllPoints()
            if compact then
                row.icon:SetSize(iconSize, iconSize)
                row.icon:SetPoint("TOP", list, "TOP", 0, -((i - 1) * (iconSize + 2)) - 2)
                row.bg:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -1, 1)
                row.bg:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 1, -1)
            else
                local rowH = nameSize + msgSize + 12
                local top = searchOn and 26 or 6
                local y = -top - ((i - 1) * (rowH + 4))
                row.bg:SetPoint("TOPLEFT", list, "TOPLEFT", 2, y)
                row.bg:SetPoint("TOPRIGHT", list, "TOPRIGHT", -2, y)
                row.bg:SetHeight(rowH)
                row.icon:SetSize(18, 18)
                row.icon:SetPoint("LEFT", row.bg, "LEFT", 4, 0)
                row.name:SetPoint("TOPLEFT", row.bg, "TOPLEFT", 26, -4)
                row.name:SetPoint("RIGHT", row.bg, "RIGHT", -2, 0)
                row.sub:SetPoint("BOTTOMLEFT", row.bg, "BOTTOMLEFT", 26, 4)
                row.sub:SetPoint("RIGHT", row.bg, "RIGHT", -2, 0)
            end
            if i == 1 then
                row.bg:SetColorTexture(ar, ag, ab, 0.22)
            else
                row.bg:SetColorTexture(1, 1, 1, 0.04)
            end
        end
    end
    local inBody = "On my way."
    local outBody = ns.Emote("Hey :)") or "Hey :)"
    box.line1:ClearAllPoints()
    box.line1:SetPoint("TOPLEFT", box.chat, "TOPLEFT", 2, -2)
    box.line1:SetPoint("TOPRIGHT", box.chat, "TOPRIGHT", -2, -2)
    box.line1:SetText(ns.SettingsPreviewChatLine(false, "Friend", inBody))
    box.line1:SetTextColor(1, 1, 1)
    box.line2:ClearAllPoints()
    box.line2:SetPoint("TOPLEFT", box.line1, "BOTTOMLEFT", 0, -2)
    box.line2:SetPoint("TOPRIGHT", box.line1, "BOTTOMRIGHT", 0, -2)
    box.line2:SetText(ns.SettingsPreviewChatLine(true, ns.L("You"), outBody))
    box.line2:SetTextColor(1, 1, 1)
    if box.line3 then
        local emojiSize = ns.SingleEmojiSize and ns.SingleEmojiSize() or 28
        ns.ApplyFont(box.line3, msgSize)
        box.line3:ClearAllPoints()
        box.line3:SetPoint("TOPLEFT", box.line2, "BOTTOMLEFT", 0, -4)
        box.line3:SetPoint("TOPRIGHT", box.line2, "BOTTOMRIGHT", 0, -4)
        box.line3:SetText("|TInterface\\AddOns\\Whisperwell\\Media\\Emoji\\fire.tga:" .. emojiSize .. ":" .. emojiSize .. "|t")
    end
    paint(box.reply, colors.card or colors.panel or colors.bg)
    box.reply:ClearAllPoints()
    box.reply:SetPoint("BOTTOMLEFT", box.chat, "BOTTOMLEFT", 0, 0)
    box.reply:SetPoint("BOTTOMRIGHT", box.chat, "BOTTOMRIGHT", 0, 0)
end

local function frameAlive(frame)
    if type(frame) ~= "table" or type(frame.GetObjectType) ~= "function" then
        return false
    end
    local ok, typ = pcall(frame.GetObjectType, frame)
    return ok and typ ~= nil
end

local function hideOnePreview(box)
    if not box then
        return
    end
    if frameAlive(box) then
        box:Hide()
    end
end

local function pruneByPage()
    for page, box in pairs(byPage) do
        if not box or not frameAlive(box) then
            byPage[page] = nil
        end
    end
end

function ns.HideSettingsPreview(header)
    pruneByPage()
    if header then
        for _, box in pairs(byPage) do
            if box and rawget(box, "_previewHeader") == header then
                hideOnePreview(box)
            end
        end
        return
    end
    for _, box in pairs(byPage) do
        hideOnePreview(box)
    end
end

function ns.HideSettingsPreviewExcept(keepPage)
    pruneByPage()
    for page, box in pairs(byPage) do
        if page ~= keepPage then
            hideOnePreview(box)
        end
    end
end

-- Do not HookScript OnHide on the page header. EllesmereUI briefly hides the
-- scroll child during layout; an explicit box:Hide() there sticks after the
-- parent is shown again and leaves an empty preview gap. Page builds call
-- HideSettingsPreview / HideSettingsPreviewExcept instead.

-- header is the scroll child. pageKey is "Appearance" / "Windows" so tab
-- rebuilds reuse the same mock instead of orphaning it on a dead header.
function ns.SettingsPreviewHeader(header, width, yOffset, pageKey)
    local slot = pageKey
    if type(slot) ~= "string" or slot == "" then
        slot = "Appearance"
    end
    local box = byPage[slot]
    local existingMock = box and rawget(box, "mock")
    if box and not (frameAlive(box) and type(existingMock) == "table" and frameAlive(existingMock)) then
        byPage[slot] = nil
        box = nil
    end
    if not box then
        box = buildPreview(header)
        byPage[slot] = box
        previews[#previews + 1] = box
    end
    rawset(box, "_previewPageKey", slot)
    rawset(box, "_previewHeader", header)

    local top = (type(yOffset) == "number" and yOffset or 0) - 4
    box:SetParent(header)
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", header, "TOPLEFT", 8, top)
    box:SetPoint("TOPRIGHT", header, "TOPRIGHT", -8, top)
    box:SetHeight(PREVIEW_H)
    box:Show()
    if box.mock and box.mock.Show then
        box.mock:Show()
    end

    ns.RefreshSettingsPreview(box, width)
    return PREVIEW_H + 8
end

function ns.RefreshSettingsPreviews()
    local live = {}
    for i = 1, #previews do
        local box = previews[i]
        if box and frameAlive(box) and box.mock and frameAlive(box.mock) then
            live[#live + 1] = box
            if box:IsShown() then
                ns.RefreshSettingsPreview(box)
            end
        end
    end
    previews = live
end

ns.OnChange(function(_, what)
    if what == "settings" or what == nil then
        ns.RefreshSettingsPreviews()
    end
end)

-- Test harness: fetch the live mock for a settings preview tab.
function ns.SettingsPreviewBox(pageKey)
    if type(pageKey) ~= "string" or pageKey == "" then
        return nil
    end
    return byPage[pageKey]
end
