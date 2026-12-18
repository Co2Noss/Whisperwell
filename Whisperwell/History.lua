local _, ns = ...

ns.History = {}

local frame
local selected
local currentMode = "txt"
local rows = {}

local function plain(text)
    text = tostring(text or "")
    text = string.gsub(text, "|H.-|h(.-)|h", "%1")
    text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    text = string.gsub(text, "|r", "")
    return text
end

local function jsonEscape(text)
    text = tostring(text or "")
    text = string.gsub(text, "\\", "\\\\")
    text = string.gsub(text, "\"", "\\\"")
    text = string.gsub(text, "\r", "\\r")
    text = string.gsub(text, "\n", "\\n")
    text = string.gsub(text, "\t", "\\t")
    return text
end

local function csvEscape(text)
    text = tostring(text or "")
    if string.find(text, "[\",\r\n]") then
        return "\"" .. string.gsub(text, "\"", "\"\"") .. "\""
    end
    return text
end

local function stampText(t)
    if type(t) ~= "number" then
        return ""
    end
    return date("%Y-%m-%d %H:%M", t)
end

-- Formats a conversation as "txt", "md", "json", or "csv".
function ns.History.Format(c, mode)
    if not c or type(c.msgs) ~= "table" or #c.msgs == 0 then
        return ""
    end
    mode = mode or "txt"
    local who = ns.DisplayName(c)
    local you = ns.L("You")
    local lines = {}
    if mode == "json" then
        lines[#lines + 1] = "["
        for i = 1, #c.msgs do
            local m = c.msgs[i]
            local sender = m.me and you or who
            local comma = i < #c.msgs and "," or ""
            lines[#lines + 1] = string.format(
                "  {\"time\":\"%s\",\"sender\":\"%s\",\"me\":%s,\"text\":\"%s\"}%s",
                jsonEscape(stampText(m.t)),
                jsonEscape(sender),
                m.me and "true" or "false",
                jsonEscape(plain(m.text)),
                comma
            )
        end
        lines[#lines + 1] = "]"
        return table.concat(lines, "\n")
    elseif mode == "csv" then
        lines[#lines + 1] = "timestamp,sender,direction,text"
        for i = 1, #c.msgs do
            local m = c.msgs[i]
            local sender = m.me and you or who
            local dir = m.me and "out" or "in"
            lines[#lines + 1] = table.concat({
                csvEscape(stampText(m.t)),
                csvEscape(sender),
                dir,
                csvEscape(plain(m.text)),
            }, ",")
        end
        return table.concat(lines, "\n")
    elseif mode == "md" then
        for i = 1, #c.msgs do
            local m = c.msgs[i]
            local sender = m.me and you or who
            local stamp = stampText(m.t)
            local when = stamp ~= "" and (" *(" .. stamp .. ")*") or ""
            lines[#lines + 1] = "**" .. sender .. "**" .. when .. ": " .. plain(m.text)
        end
        return table.concat(lines, "\n")
    end
    -- Default: plain text (.txt)
    for i = 1, #c.msgs do
        local m = c.msgs[i]
        local sender = m.me and you or who
        local stamp = stampText(m.t)
        local when = stamp ~= "" and ("[" .. stamp .. "] ") or ""
        lines[#lines + 1] = when .. sender .. ": " .. plain(m.text)
    end
    return table.concat(lines, "\n")
end

local function matchesFilter(entry, q)
    if not q or q == "" then
        return true
    end
    if string.find(string.lower(entry.name or ""), q, 1, true) then
        return true
    end
    if string.find(string.lower(entry.char or ""), q, 1, true) then
        return true
    end
    local msgs = entry.convo and entry.convo.msgs
    if type(msgs) == "table" then
        for i = 1, #msgs do
            local text = plain(msgs[i].text)
            if string.find(string.lower(text), q, 1, true) then
                return true
            end
        end
    end
    return false
end

-- Collects all non-demo conversations with messages across saved characters and current session.
function ns.History.Collect(filter)
    local out = {}
    local seen = {}
    local q = type(filter) == "string" and string.lower(string.match(filter, "^%s*(.-)%s*$") or "") or ""

    local function add(charKey, c)
        if type(c) ~= "table" or c.demo or type(c.msgs) ~= "table" or #c.msgs == 0 then
            return
        end
        local id = tostring(charKey or "") .. "::" .. tostring(c.key or c.name or "")
        if seen[id] then
            return
        end
        seen[id] = true
        local last = c.msgs[#c.msgs]
        local entry = {
            id = id,
            char = charKey or "",
            key = c.key,
            name = ns.DisplayName(c),
            convo = c,
            count = #c.msgs,
            last = type(last and last.t) == "number" and last.t or 0,
        }
        if matchesFilter(entry, q) then
            out[#out + 1] = entry
        end
    end

    local me = ns.PlayerKey and ns.PlayerKey() or ""
    if type(ns.convos) == "table" then
        for _, c in pairs(ns.convos) do
            add(me, c)
        end
    end
    local chars = WhisperwellDB and WhisperwellDB.chars
    if type(chars) == "table" then
        for charKey, bucket in pairs(chars) do
            if type(bucket) == "table" and type(bucket.convos) == "table" then
                for _, c in pairs(bucket.convos) do
                    add(charKey, c)
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.last ~= b.last then
            return a.last > b.last
        end
        return (a.name or "") < (b.name or "")
    end)
    return out
end

local function refreshOutput()
    if not frame then
        return
    end
    for mode, btn in pairs(frame.modeBtns) do
        if btn.label then
            if mode == currentMode then
                btn.label:SetTextColor(1, 0.82, 0)
            else
                btn.label:SetTextColor(0.82, 0.82, 0.82)
            end
        end
    end
    local text = selected and ns.History.Format(selected.convo, currentMode) or ""
    local lineCount = 0
    for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
        lineCount = lineCount + math.max(1, math.ceil(#line / 54))
    end
    frame.edit:SetHeight(math.max(240, lineCount * 14 + 24))
    frame.edit:SetText(text)
    frame.scroll:SetVerticalScroll(0)
end

local function refreshList()
    if not frame then
        return
    end
    local rawQ = frame.search:GetText()
    local q = type(rawQ) == "string" and rawQ or ""
    local items = ns.History.Collect(q)
    local multiChar = false
    local firstChar
    for i = 1, #items do
        if not firstChar then
            firstChar = items[i].char
        elseif items[i].char ~= firstChar then
            multiChar = true
            break
        end
    end

    local foundSelected = false
    if selected then
        for i = 1, #items do
            if items[i].id == selected.id then
                selected = items[i]
                foundSelected = true
                break
            end
        end
    end
    if not foundSelected then
        selected = items[1]
    end

    local isEmpty = #items == 0
    local hasSearch = q ~= ""
    if frame.empty then
        if ns.HistoryEmptyCopy then
            frame.empty:SetText(ns.HistoryEmptyCopy(hasSearch))
        end
    end
    if frame.emptyPanel then
        frame.emptyPanel:SetShown(isEmpty)
    elseif frame.empty then
        frame.empty:SetShown(isEmpty)
    end
    local rowH = 34
    for i = 1, #items do
        local entry = items[i]
        local btn = rows[i]
        if not btn then
            btn = CreateFrame("Button", nil, frame.list)
            btn:SetHeight(rowH)
            local bg = btn:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            btn.bg = bg
            local nameFs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            nameFs:SetPoint("TOPLEFT", 8, -4)
            nameFs:SetPoint("TOPRIGHT", -8, -4)
            nameFs:SetJustifyH("LEFT")
            nameFs:SetWordWrap(false)
            if ns.TrackFont then ns.TrackFont(nameFs, "name") end
            btn.nameFs = nameFs
            local subFs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            subFs:SetPoint("BOTTOMLEFT", 8, 4)
            subFs:SetPoint("BOTTOMRIGHT", -8, 4)
            subFs:SetJustifyH("LEFT")
            subFs:SetWordWrap(false)
            if ns.TrackFont then ns.TrackFont(subFs, "message") end
            btn.subFs = subFs
            btn:SetScript("OnClick", function(self)
                selected = self.entry
                refreshList()
            end)
            rows[i] = btn
        end
        btn.entry = entry
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", frame.list, "TOPLEFT", 0, -((i - 1) * rowH))
        btn:SetPoint("TOPRIGHT", frame.list, "TOPRIGHT", 0, -((i - 1) * rowH))
        local active = selected and selected.id == entry.id
        if active then
            btn.bg:SetColorTexture(0.16, 0.24, 0.24, 0.9)
        else
            btn.bg:SetColorTexture(0.08, 0.1, 0.12, 0.5)
        end
        btn.nameFs:SetText(entry.name)
        local r, g, b = ns.NameColor(entry.convo, false)
        btn.nameFs:SetTextColor(r, g, b)
        local sub = tostring(entry.count) .. " " .. (multiChar and entry.char ~= "" and ("| " .. entry.char) or stampText(entry.last))
        btn.subFs:SetText(sub)
        btn.subFs:SetTextColor(0.65, 0.65, 0.65)
        btn:Show()
    end
    for i = #items + 1, #rows do
        rows[i]:Hide()
    end
    frame.list:SetHeight(math.max(1, #items * rowH))
    refreshOutput()
end

local function ensureFrame()
    if frame then
        return frame
    end
    local win = CreateFrame("Frame", "WhisperwellHistory", UIParent)
    win:SetSize(640, 440)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:EnableMouse(true)
    win:SetMovable(true)
    if win.SetClampedToScreen then
        win:SetClampedToScreen(true)
    end
    win:Hide()
    if ns.RegisterWindow then
        ns.RegisterWindow(win)
    end

    local title = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 14, -10)
    title:SetText("Whisperwell - " .. ns.L("History"))
    if ns.TrackFont then ns.TrackFont(title, "name") end
    win.title = title

    local drag = CreateFrame("Button", nil, win)
    drag:SetPoint("TOPLEFT", 0, 0)
    drag:SetPoint("TOPRIGHT", -32, 0)
    drag:SetHeight(28)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function()
        if not InCombatLockdown() then win:StartMoving() end
    end)
    drag:SetScript("OnDragStop", function()
        win:StopMovingOrSizing()
    end)
    win.wwDrag = drag

    local close = CreateFrame("Button", nil, win)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -6, -4)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    closeLabel:SetPoint("CENTER")
    closeLabel:SetText("x")
    close.label = closeLabel
    if ns.TrackFont then ns.TrackFont(closeLabel, "name") end
    if ns.TrackClose then ns.TrackClose(close) end
    close:SetScript("OnClick", function() win:Hide() end)
    win.wwClose = close

    local left = CreateFrame("Frame", nil, win)
    left:SetPoint("TOPLEFT", 10, -34)
    left:SetPoint("BOTTOMLEFT", 10, 10)
    left:SetWidth(200)

    local search = CreateFrame("EditBox", nil, left)
    search:SetFontObject("GameFontHighlight")
    search:SetAutoFocus(false)
    search:SetHeight(22)
    search:SetPoint("TOPLEFT", 0, 0)
    search:SetPoint("TOPRIGHT", 0, 0)
    search:SetMaxLetters(64)
    if search.SetTextInsets then search:SetTextInsets(6, 6, 0, 0) end
    if ns.TrackEdit then ns.TrackEdit(search) end
    search:SetScript("OnTextChanged", function() refreshList() end)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    win.search = search

    local listScroll = CreateFrame("ScrollFrame", nil, left, "UIPanelScrollFrameTemplate")
    listScroll:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -6)
    listScroll:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -22, 0)
    local listChild = CreateFrame("Frame", nil, listScroll)
    listChild:SetSize(176, 1)
    listScroll:SetScrollChild(listChild)
    win.list = listChild

    local emptyPanel = CreateFrame("Frame", nil, left)
    emptyPanel:SetPoint("CENTER", listScroll, "CENTER", 0, 0)
    emptyPanel:SetSize(168, 100)
    local emptyMark = emptyPanel:CreateTexture(nil, "ARTWORK")
    emptyMark:SetSize(28, 28)
    emptyMark:SetPoint("TOP", emptyPanel, "TOP", 0, 0)
    emptyMark:SetTexture("Interface\\AddOns\\Whisperwell\\Media\\logo-ui.png")
    local empty = emptyPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    empty:SetPoint("TOP", emptyMark, "BOTTOM", 0, -6)
    empty:SetWidth(160)
    empty:SetJustifyH("CENTER")
    empty:SetWordWrap(true)
    empty:SetText(ns.L("No saved history yet. Whispers you keep will show up here."))
    if ns.TrackFont then ns.TrackFont(empty, "message") end
    win.empty = empty
    win.emptyPanel = emptyPanel

    local right = CreateFrame("Frame", nil, win)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 10, 0)
    right:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -10, 10)

    win.modeBtns = {}
    local modes = {
        { id = "txt", label = "TXT" },
        { id = "md", label = "MD" },
        { id = "json", label = "JSON" },
        { id = "csv", label = "CSV" },
    }
    local prevBtn
    for i = 1, #modes do
        local info = modes[i]
        local b = CreateFrame("Button", nil, right)
        b:SetSize(48, 22)
        if prevBtn then
            b:SetPoint("LEFT", prevBtn, "RIGHT", 4, 0)
        else
            b:SetPoint("TOPLEFT", right, "TOPLEFT", 0, 0)
        end
        local lbl = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lbl:SetPoint("CENTER")
        lbl:SetText(info.label)
        b.label = lbl
        if ns.TrackFont then ns.TrackFont(lbl, "message") end
        if ns.TrackButton then ns.TrackButton(b) end
        b:SetScript("OnClick", function()
            currentMode = info.id
            refreshOutput()
        end)
        win.modeBtns[info.id] = b
        prevBtn = b
    end

    local selectAll = CreateFrame("Button", nil, right)
    selectAll:SetSize(84, 22)
    selectAll:SetPoint("TOPRIGHT", right, "TOPRIGHT", 0, 0)
    local selLbl = selectAll:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    selLbl:SetPoint("CENTER")
    selLbl:SetText(ns.L("Select all"))
    selectAll.label = selLbl
    if ns.TrackFont then ns.TrackFont(selLbl, "message") end
    if ns.TrackButton then ns.TrackButton(selectAll) end
    selectAll:SetScript("OnClick", function()
        win.edit:SetFocus()
        if win.edit.HighlightText then
            win.edit:HighlightText()
        end
    end)

    local scroll = CreateFrame("ScrollFrame", nil, right, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -28)
    scroll:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -24, 20)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetFontObject("GameFontHighlightSmall")
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetWidth(370)
    edit:SetHeight(240)
    edit:SetScript("OnEscapePressed", function() win:Hide() end)
    scroll:SetScrollChild(edit)
    win.scroll = scroll
    win.edit = edit

    local hint = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 0, 2)
    hint:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", 0, 2)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(false)
    hint:SetText(ns.L("Ctrl+A copies all. Drag over one line to copy just that line."))
    if ns.TrackFont then ns.TrackFont(hint, "message") end

    if win.SetPropagateKeyboardInput then
        win:EnableKeyboard(true)
        win:SetScript("OnKeyDown", function(self, key)
            if key == "ESCAPE" then
                if ns.SetPropagate then ns.SetPropagate(self, false) end
                self:Hide()
            else
                if ns.SetPropagate then ns.SetPropagate(self, true) end
            end
        end)
    end

    if ns.PaintWindow then
        ns.PaintWindow(win)
    end
    if ns.GamePad and ns.GamePad.RegisterConsolePort then
        ns.GamePad.RegisterConsolePort(win)
    end
    frame = win
    return win
end

function ns.History.Open(convo)
    local win = ensureFrame()
    if convo and type(convo) == "table" and win.search then
        local name = ns.DisplayName and ns.DisplayName(convo) or convo.name or ""
        win.search:SetText(name)
    elseif win.search then
        win.search:SetText("")
    end
    win:Show()
    refreshList()
    return true
end
