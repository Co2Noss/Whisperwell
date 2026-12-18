local _, ns = ...

-- Skippable, version-aware welcome tour and per-feature spotlights.
-- Authoring contract (also .cursor/rules/tutorial.mdc):
--   ns.Tutorial.Register(id, { version, auto, steps })
--   step = { id, title, body, enter?, leave?, retailOnly?, skipIf?, place?, spotlight? }
--   place = "center" | "right" | "left" | "controls" (above + / gear)
--   spotlight = "hub" | "strip" | "controls" | "settings" | "thread" raises target(s) above the dimmer
-- Persistence:
--   WhisperwellDB.tutorials[id] = completed version number
--   WhisperwellDB.tutorials.never = true stops auto-offers (Replay / force still work)
-- Coach chrome mirrors EllesmereUI popups; Escape/Skip stay skippable.
-- Forever: never coach keybinds (retailOnly / skipIf). Demos via PlayDemo only.

ns.Tutorial = ns.Tutorial or {}

local FIRST_RUN_ID = "firstRun"
local FIRST_RUN_VERSION = 1

local modules = {}
local moduleOrder = {}

local activeId
local activeSteps
local stepIndex = 0
local coach
local pausedCombat = false
local offerScheduled = false
local hubHooked = false
local combatFrame
local spotlightSaved
local spotlightGlows

local function inCombat()
    return InCombatLockdown and InCombatLockdown() and true or false
end

local function ensureDB()
    ns.InitDB()
    if type(WhisperwellDB.tutorials) ~= "table" then
        WhisperwellDB.tutorials = {}
    end
    return WhisperwellDB.tutorials
end

function ns.Tutorial.EnsureDB()
    return ensureDB()
end

function ns.Tutorial.IsNever()
    local db = ensureDB()
    return db.never == true
end

function ns.Tutorial.SetNever(on)
    local db = ensureDB()
    if on then
        db.never = true
    else
        db.never = nil
    end
end

function ns.Tutorial.IsComplete(id)
    if type(id) ~= "string" or id == "" then
        return true
    end
    local mod = modules[id]
    local need = (mod and mod.version) or 1
    local db = ensureDB()
    local got = db[id]
    return type(got) == "number" and got >= need
end

function ns.Tutorial.MarkComplete(id)
    if type(id) ~= "string" or id == "" then
        return
    end
    local mod = modules[id]
    local ver = (mod and mod.version) or 1
    local db = ensureDB()
    db[id] = ver
end

function ns.Tutorial.Reset(id)
    local db = ensureDB()
    if type(id) == "string" and id ~= "" then
        db[id] = nil
        return
    end
    for key in pairs(db) do
        db[key] = nil
    end
end

function ns.Tutorial.Register(id, def)
    if type(id) ~= "string" or id == "" or type(def) ~= "table" then
        return false
    end
    if not modules[id] then
        moduleOrder[#moduleOrder + 1] = id
    end
    modules[id] = def
    return true
end

function ns.Tutorial.ActiveId()
    return activeId
end

function ns.Tutorial.StepIndex()
    return stepIndex
end

local function resolveSteps(mod)
    if not mod then
        return nil
    end
    if type(mod.steps) == "function" then
        return mod.steps()
    end
    if type(mod.steps) == "table" then
        return mod.steps
    end
    return nil
end

local function currentStep()
    if type(activeSteps) ~= "table" or stepIndex < 1 or stepIndex > #activeSteps then
        return nil
    end
    return activeSteps[stepIndex]
end

local function leaveStep()
    local step = currentStep()
    if step and type(step.leave) == "function" then
        ns.SafeCall("tutorial leave", step.leave, step)
    end
end

local function shouldSkipStep(step)
    if not step then
        return true
    end
    if type(step.skipIf) == "function" then
        local ok, result = pcall(step.skipIf, step)
        if ok and result then
            return true
        end
    end
    -- Forever must never see keybind coaching.
    if step.retailOnly and ns.IsForever and ns.IsForever() then
        return true
    end
    return false
end

local function findDemoKey()
    local list = ns.List and ns.List() or {}
    for i = 1, #list do
        if list[i] and list[i].demo then
            return list[i].key
        end
    end
    return nil
end

local function openHubQuiet(key)
    if not ns.Hub or not ns.Hub.Open then
        return
    end
    ns.Hub.Open(key)
end

-- Coach chrome mirrors EllesmereUI announcement / setup-wizard shells:
-- full-screen dimmer, top bar with step dots, accent eyebrow, large title,
-- footer rule, secondary Back + accent Next. Still skippable (Escape / Skip).
local COACH_W, COACH_H = 560, 300
local COACH_TOP_BAR = 25
local COACH_FOOT = 78
local COACH_SIDE = 40
local COACH_BTN_BACK_W, COACH_BTN_NEXT_W = 120, 168

local function coachFont()
    local EUI = _G.EllesmereUI
    if EUI and type(EUI.EXPRESSWAY) == "string" and EUI.EXPRESSWAY ~= "" then
        return EUI.EXPRESSWAY
    end
    if ns.FontPath then
        local path = ns.FontPath()
        if type(path) == "string" and path ~= "" then
            return path
        end
    end
    return "Fonts\\FRIZQT__.TTF"
end

local function coachAccent()
    local r, g, b = 0.047, 0.824, 0.624
    if ns.Accent then
        local ar, ag, ab = ns.Accent()
        if type(ar) == "number" then
            r, g, b = ar, ag, ab
        end
    end
    return r, g, b
end

local function makeActionBtn(parent, text, r, g, b, opts)
    opts = opts or {}
    local EUI = _G.EllesmereUI
    if EUI and EUI.MakeActionButton then
        local btn = EUI.MakeActionButton(parent, coachFont(), text, r, g, b, {
            w = opts.w or 120,
            secondary = opts.secondary,
            hoverA = opts.hoverA or 0.8,
        })
        btn.label = btn._label
        if ns.TrackButton then ns.TrackButton(btn) end
        return btn
    end

    local secondary = opts.secondary == true
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(opts.w or 120, 38)
    local parentLvl = parent.GetFrameLevel and parent:GetFrameLevel()
    if type(parentLvl) == "number" then
        btn:SetFrameLevel(parentLvl + 2)
    end
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.077, 0.068, 0.058, 0.92)
    btn.bg = bg
    local edge = btn:CreateTexture(nil, "BORDER")
    edge:SetPoint("TOPLEFT", -1, 1)
    edge:SetPoint("BOTTOMRIGHT", 1, -1)
    edge:SetColorTexture(r, g, b, secondary and 0.35 or 0.9)
    btn.edge = edge
    local fill = btn:CreateTexture(nil, "ARTWORK")
    fill:SetAllPoints()
    fill:SetColorTexture(0.077, 0.068, 0.058, 0.92)
    local lbl = btn:CreateFontString(nil, "OVERLAY")
    lbl:SetFont(coachFont(), 15, "")
    lbl:SetPoint("CENTER")
    lbl:SetTextColor(r, g, b, secondary and 0.55 or 0.9)
    lbl:SetText(text)
    btn.label = lbl
    btn:SetScript("OnEnter", function()
        lbl:SetTextColor(r, g, b, 1)
        edge:SetColorTexture(r, g, b, secondary and (opts.hoverA or 0.8) or 1)
    end)
    btn:SetScript("OnLeave", function()
        lbl:SetTextColor(r, g, b, secondary and 0.55 or 0.9)
        edge:SetColorTexture(r, g, b, secondary and 0.35 or 0.9)
    end)
    if ns.TrackFont then ns.TrackFont(lbl, "message") end
    if ns.TrackButton then ns.TrackButton(btn) end
    return btn
end

local function makeTextBtn(parent, text)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(140, 18)
    local lbl = btn:CreateFontString(nil, "OVERLAY")
    lbl:SetFont(coachFont(), 12, "")
    lbl:SetPoint("CENTER")
    lbl:SetTextColor(1, 1, 1, 0.4)
    lbl:SetText(text)
    btn.label = lbl
    btn:SetScript("OnEnter", function()
        lbl:SetTextColor(1, 1, 1, 0.85)
    end)
    btn:SetScript("OnLeave", function()
        lbl:SetTextColor(1, 1, 1, 0.4)
    end)
    if ns.TrackFont then ns.TrackFont(lbl, "message") end
    if ns.TrackButton then ns.TrackButton(btn) end
    return btn
end

local function paintCoachDots(frame, idx, total)
    local dots = frame.dots
    if type(dots) ~= "table" then
        dots = {}
        frame.dots = dots
    end
    local ar, ag, ab = coachAccent()
    local DOT, CUR, GAP = 8, 22, 8
    local DOT_Y = -(COACH_TOP_BAR - DOT) / 2
    local n = math.max(total, 0)
    local totalW = 0
    if n > 0 then
        totalW = (n - 1) * (DOT + GAP) + CUR
    end
    local x = -totalW / 2
    for i = 1, math.max(n, #dots) do
        local d = dots[i]
        if i <= n then
            if not d then
                d = frame:CreateTexture(nil, "ARTWORK")
                d:SetColorTexture(1, 1, 1, 1)
                dots[i] = d
            end
            local w = (i == idx) and CUR or DOT
            d:ClearAllPoints()
            d:SetSize(w, DOT)
            d:SetPoint("TOPLEFT", frame, "TOP", x, DOT_Y)
            if i < idx then
                d:SetColorTexture(ar, ag, ab, 0.5)
            elseif i == idx then
                d:SetColorTexture(ar, ag, ab, 1)
            else
                d:SetColorTexture(1, 1, 1, 0.16)
            end
            d:Show()
            x = x + w + GAP
        elseif d then
            d:Hide()
        end
    end
end

local function ensureCoach()
    if coach then
        return coach
    end

    local EUI = _G.EllesmereUI
    local dimmer, frame
    local usedEuiShell = false
    if EUI and EUI.BuildPopupShell then
        dimmer, frame = EUI.BuildPopupShell("WhisperwellTutorial", {
            w = COACH_W,
            h = COACH_H,
            dimAlpha = 0.5,
            windowLook = true,
            onEscape = function()
                ns.Tutorial.Skip()
            end,
        })
        usedEuiShell = true
        dimmer:Hide()
    else
        dimmer = CreateFrame("Frame", "WhisperwellTutorialDimmer", UIParent)
        dimmer:SetFrameStrata("FULLSCREEN_DIALOG")
        dimmer:SetAllPoints(UIParent)
        dimmer:EnableMouse(true)
        dimmer:EnableMouseWheel(true)
        dimmer:SetScript("OnMouseWheel", function() end)
        dimmer:Hide()
        local dimTex = dimmer:CreateTexture(nil, "BACKGROUND")
        dimTex:SetAllPoints()
        dimTex:SetColorTexture(0, 0, 0, 0.5)

        frame = CreateFrame("Frame", "WhisperwellTutorialCoach", dimmer)
        frame:SetSize(COACH_W, COACH_H)
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        frame:SetFrameStrata("FULLSCREEN_DIALOG")
        local dimLvl = dimmer.GetFrameLevel and dimmer:GetFrameLevel()
        if type(dimLvl) ~= "number" then
            dimLvl = 0
        end
        frame:SetFrameLevel(dimLvl + 10)
        frame:EnableMouse(true)
        if ns.RegisterPlate then
            ns.RegisterPlate(frame)
        end

        local topBar = frame:CreateTexture(nil, "BACKGROUND", nil, 3)
        topBar:SetColorTexture(0, 0, 0, 0.5)
        topBar:SetPoint("TOPLEFT")
        topBar:SetPoint("TOPRIGHT")
        topBar:SetHeight(COACH_TOP_BAR)
        frame._topBar = topBar
    end

    frame.dimmer = dimmer
    frame.usedEuiShell = usedEuiShell
    frame.dots = {}

    local font = coachFont()
    local ar, ag, ab = coachAccent()

    local eyebrow = frame:CreateFontString(nil, "OVERLAY")
    eyebrow:SetFont(font, 13, "")
    eyebrow:SetTextColor(ar, ag, ab, 0.9)
    eyebrow:SetPoint("TOP", frame, "TOP", 0, -(COACH_TOP_BAR + 18))
    if ns.TrackFont then ns.TrackFont(eyebrow, "message") end
    frame.eyebrow = eyebrow

    local title = frame:CreateFontString(nil, "OVERLAY")
    title:SetFont(font, 24, "")
    title:SetTextColor(1, 1, 1, 1)
    title:SetJustifyH("CENTER")
    title:SetWordWrap(true)
    if title.SetMaxLines then title:SetMaxLines(2) end
    title:SetWidth(COACH_W - 80)
    title:SetPoint("TOP", eyebrow, "BOTTOM", 0, -8)
    if ns.TrackFont then ns.TrackFont(title, "name") end
    frame.title = title

    local body = frame:CreateFontString(nil, "OVERLAY")
    body:SetFont(font, 14, "")
    body:SetTextColor(1, 1, 1, 0.55)
    body:SetJustifyH("CENTER")
    body:SetWordWrap(true)
    if body.SetMaxLines then body:SetMaxLines(5) end
    body:SetWidth(COACH_W - 100)
    body:SetPoint("TOP", title, "BOTTOM", 0, -12)
    if ns.TrackFont then ns.TrackFont(body, "message") end
    frame.body = body

    local footLine = frame:CreateTexture(nil, "ARTWORK")
    footLine:SetColorTexture(1, 1, 1, 0.06)
    footLine:SetSize(COACH_W - 2 * COACH_SIDE, 1)
    footLine:SetPoint("BOTTOM", frame, "BOTTOM", 0, COACH_FOOT - 4)
    frame.footLine = footLine

    frame.backBtn = makeActionBtn(frame, ns.L("Back"), 1, 1, 1, {
        w = COACH_BTN_BACK_W,
        secondary = true,
        hoverA = 0.8,
    })
    frame.backBtn:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", COACH_SIDE, 28)

    frame.nextBtn = makeActionBtn(frame, ns.L("Next"), ar, ag, ab, {
        w = COACH_BTN_NEXT_W,
    })
    frame.nextBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -COACH_SIDE, 28)

    frame.skipBtn = makeTextBtn(frame, ns.L("Skip tour"))
    frame.skipBtn:SetPoint("BOTTOM", frame, "BOTTOM", -70, 8)

    frame.neverBtn = makeTextBtn(frame, ns.L("Never show again"))
    frame.neverBtn:SetWidth(160)
    frame.neverBtn:SetPoint("BOTTOM", frame, "BOTTOM", 90, 8)

    if not usedEuiShell then
        frame:SetScript("OnKeyDown", function(self, key)
            if inCombat() then
                return
            end
            if self.SetPropagateKeyboardInput then
                self:SetPropagateKeyboardInput(key ~= "ESCAPE")
            end
            if key == "ESCAPE" then
                ns.Tutorial.Skip()
            end
        end)
        frame:SetScript("OnShow", function(self)
            if ns.PaintPlate then ns.PaintPlate(self) end
            if not inCombat() and self.EnableKeyboard then
                self:EnableKeyboard(true)
                if self.SetPropagateKeyboardInput then
                    self:SetPropagateKeyboardInput(true)
                end
            end
        end)
        frame:SetScript("OnHide", function(self)
            if not inCombat() and self.EnableKeyboard then
                self:EnableKeyboard(false)
            end
        end)
    end

    coach = frame
    return frame
end

local function clearSpotlight()
    if type(spotlightSaved) == "table" then
        for i = 1, #spotlightSaved do
            local entry = spotlightSaved[i]
            local target = entry and entry.frame
            if target and target.SetFrameStrata then
                if type(entry.strata) == "string" then
                    target:SetFrameStrata(entry.strata)
                end
                if type(entry.level) == "number" and target.SetFrameLevel then
                    target:SetFrameLevel(entry.level)
                end
            end
        end
    end
    spotlightSaved = nil
    if type(spotlightGlows) == "table" then
        for i = 1, #spotlightGlows do
            local glow = spotlightGlows[i]
            if glow then
                glow:Hide()
                glow:SetParent(nil)
            end
        end
    end
    spotlightGlows = nil
end

local function hubSpotlightTarget()
    if ns.Hub and ns.Hub.MainFrame then
        local hub = ns.Hub.MainFrame()
        if hub and hub.IsShown and hub:IsShown() then
            return hub
        end
    end
    local named = _G.WhisperwellHub
    if named and named.IsShown and named:IsShown() then
        return named
    end
    return nil
end

local function stripSpotlightTarget()
    if ns.Side and ns.Side.StripFrame then
        local strip = ns.Side.StripFrame()
        if strip and (not strip.IsShown or strip:IsShown()) then
            return strip
        end
    end
    local named = _G.WhisperwellAnchor
    if named and (not named.IsShown or named:IsShown()) then
        return named
    end
    return nil
end

local function stripPlaceTarget()
    if ns.Side and ns.Side.StripPlaceFrame then
        local place = ns.Side.StripPlaceFrame()
        if place then
            return place
        end
    end
    return stripSpotlightTarget()
end

local function controlsSpotlightTargets()
    if not ns.Hub or not ns.Hub.FooterControls then
        return nil
    end
    local plus, gear = ns.Hub.FooterControls()
    local out = {}
    if plus then
        out[#out + 1] = plus
    end
    if gear then
        out[#out + 1] = gear
    end
    if #out == 0 then
        return nil
    end
    return out
end

-- Frame probes must pcall: UIParent walks / host tables can hold Blizzard
-- frames that raise "forbidden object" when touched from addon code.
local function frameShown(f)
    if type(f) ~= "table" or type(f.IsShown) ~= "function" then
        return false
    end
    local ok, shown = pcall(f.IsShown, f)
    return ok and shown == true
end

local function frameSize(f)
    if type(f) ~= "table" then
        return nil, nil
    end
    local okW, w = pcall(function()
        return f.GetWidth and f:GetWidth()
    end)
    local okH, h = pcall(function()
        return f.GetHeight and f:GetHeight()
    end)
    if not okW or not okH then
        return nil, nil
    end
    return w, h
end

local function isUsableSettingsFrame(f)
    if type(f) ~= "table" or type(f.SetFrameStrata) ~= "function" then
        return false
    end
    if not frameShown(f) then
        return false
    end
    if coach and (f == coach or f == coach.dimmer) then
        return false
    end
    local hub = hubSpotlightTarget and hubSpotlightTarget()
    if hub and f == hub then
        return false
    end
    local strip = _G.WhisperwellAnchor
    if strip and f == strip then
        return false
    end
    local w, h = frameSize(f)
    if type(w) ~= "number" or type(h) ~= "number" then
        return false
    end
    -- Settings shells are large panels; ignore tiny chrome / tooltips.
    return w >= 360 and h >= 280
end

local function settingsSpotlightTarget()
    local host = ns.Host and ns.Host()
    if type(host) == "table" then
        local candidates = {
            host.frame, host.Frame, host.configFrame, host.ConfigFrame,
            host.panel, host.Panel, host.window, host.Window,
            host.settingsFrame, host.SettingsFrame, host.mainFrame, host.MainFrame,
        }
        for i = 1, #candidates do
            if isUsableSettingsFrame(candidates[i]) then
                return candidates[i]
            end
        end
        -- Walk host fields for a shown Frame-like panel (Ellesmere naming varies).
        for _, v in pairs(host) do
            if isUsableSettingsFrame(v) then
                local okOt, ot = pcall(function()
                    return v.GetObjectType and v:GetObjectType()
                end)
                if okOt and (ot == "Frame" or ot == "Button" or type(ot) ~= "string") then
                    return v
                end
            end
        end
    end
    -- Named Ellesmere shells only — never scan UIParent children (taints /
    -- forbidden Blizzard dialogs like CommunitiesAddDialog).
    local names = {
        "EllesmereUIFrame",
        "EllesmereUIConfig",
        "EllesmereUIConfigFrame",
        "EllesmereUI_Config",
        "EllesmereUIOptions",
        "EllesmereUIOptionsFrame",
    }
    for i = 1, #names do
        local f = _G[names[i]]
        if isUsableSettingsFrame(f) then
            return f
        end
    end
    return nil
end

local function spotlightTarget(kind)
    if kind == "hub" or kind == "thread" then
        return hubSpotlightTarget()
    end
    if kind == "strip" then
        return stripSpotlightTarget()
    end
    if kind == "settings" then
        return settingsSpotlightTarget()
    end
    return nil
end

local function placeTargetForStep(step)
    if not step then
        return nil
    end
    if step.spotlight == "strip" then
        return stripPlaceTarget()
    end
    if step.spotlight == "settings" then
        return settingsSpotlightTarget() or hubSpotlightTarget()
    end
    if step.spotlight == "hub" or step.spotlight == "controls" or step.spotlight == "thread" then
        return hubSpotlightTarget()
    end
    return hubSpotlightTarget() or stripPlaceTarget()
end

local function dimmerLevel()
    local dimmer = coach and coach.dimmer
    if dimmer and dimmer.GetFrameLevel then
        local lvl = dimmer:GetFrameLevel()
        if type(lvl) == "number" then
            return lvl
        end
    end
    return 0
end

local function raiseAboveDimmer(target)
    if not target or not target.SetFrameStrata then
        return
    end
    local strata = target.GetFrameStrata and target:GetFrameStrata() or "MEDIUM"
    local level = target.GetFrameLevel and target:GetFrameLevel() or 1
    if type(level) ~= "number" then
        level = 1
    end
    if type(spotlightSaved) ~= "table" then
        spotlightSaved = {}
    end
    spotlightSaved[#spotlightSaved + 1] = { frame = target, strata = strata, level = level }
    target:SetFrameStrata("FULLSCREEN_DIALOG")
    if target.SetFrameLevel then
        -- +7 leaves room for glow rings at +4 under controls.
        target:SetFrameLevel(dimmerLevel() + 7)
    end
end

local function addControlGlow(target)
    if not target or not coach then
        return
    end
    local parent = coach.dimmer or coach
    local glow = CreateFrame("Frame", nil, parent)
    glow:SetFrameStrata("FULLSCREEN_DIALOG")
    -- Behind the raised + / gear so the icons stay crisp.
    glow:SetFrameLevel(dimmerLevel() + 4)
    local pad = 5
    local w = (target.GetWidth and target:GetWidth()) or 22
    local h = (target.GetHeight and target:GetHeight()) or 22
    if type(w) ~= "number" then w = 22 end
    if type(h) ~= "number" then h = 22 end
    glow:SetSize(w + pad * 2, h + pad * 2)
    glow:SetPoint("CENTER", target, "CENTER", 0, 0)
    local ar, ag, ab = coachAccent()
    -- Four-edge ring (no fill over the button).
    local function edge(point, rel, w2, h2, ox, oy)
        local tex = glow:CreateTexture(nil, "ARTWORK")
        tex:SetColorTexture(ar, ag, ab, 0.95)
        tex:SetSize(w2, h2)
        tex:SetPoint(point, glow, rel or point, ox or 0, oy or 0)
        return tex
    end
    local thick = 2
    edge("TOPLEFT", "TOPLEFT", w + pad * 2, thick, 0, 0)
    edge("BOTTOMLEFT", "BOTTOMLEFT", w + pad * 2, thick, 0, 0)
    edge("TOPLEFT", "TOPLEFT", thick, h + pad * 2, 0, 0)
    edge("TOPRIGHT", "TOPRIGHT", thick, h + pad * 2, 0, 0)
    glow:EnableMouse(false)
    glow:Show()
    if type(spotlightGlows) ~= "table" then
        spotlightGlows = {}
    end
    spotlightGlows[#spotlightGlows + 1] = glow
end

local function applySpotlight(step)
    clearSpotlight()
    local kind = step and step.spotlight
    local dimmer = coach and coach.dimmer
    if not kind or not dimmer then
        return
    end
    if kind == "controls" then
        local targets = controlsSpotlightTargets()
        if not targets then
            return
        end
        for i = 1, #targets do
            addControlGlow(targets[i])
            raiseAboveDimmer(targets[i])
        end
        return
    end
    if kind == "thread" then
        -- Bright Hub + accent rings on the selected chat row, thread pane, and strip tile.
        local hub = hubSpotlightTarget()
        if hub then
            raiseAboveDimmer(hub)
        end
        local strip = stripSpotlightTarget()
        if strip then
            raiseAboveDimmer(strip)
        end
        local rowBtn = ns.Hub and ns.Hub.SelectedRow and ns.Hub.SelectedRow()
        if rowBtn then
            addControlGlow(rowBtn)
        end
        local host = ns.Hub and ns.Hub.ThreadHost and ns.Hub.ThreadHost()
        if host then
            addControlGlow(host)
        end
        local key = ns.Hub and ns.Hub.SelectedKey and ns.Hub.SelectedKey()
        local tile = key and ns.Side and ns.Side.TileForKey and ns.Side.TileForKey(key)
        if tile then
            raiseAboveDimmer(tile)
            addControlGlow(tile)
        end
        return
    end
    if kind == "settings" then
        local target = settingsSpotlightTarget()
        if target then
            raiseAboveDimmer(target)
            addControlGlow(target)
        end
        return
    end
    local target = spotlightTarget(kind)
    if not target then
        return
    end
    raiseAboveDimmer(target)
end

local function placeBeside(frame, anchorFrame, preferLeft)
    local gap = 18
    local margin = 12
    local aRight = anchorFrame:GetRight()
    local aLeft = anchorFrame:GetLeft()
    local uiRight = UIParent:GetRight()
    local uiLeft = UIParent:GetLeft()
    local aCy = select(2, anchorFrame:GetCenter())
    local uiCy = select(2, UIParent:GetCenter())
    local screenY = 0
    if type(aCy) == "number" and type(uiCy) == "number" then
        screenY = aCy - uiCy
    end
    -- Prefer measuring a laid-out anchor; nil sides mean "not ready" — fall
    -- back to a safe on-screen pin instead of guessing past the edge.
    local sidesReady = type(aLeft) == "number" and type(aRight) == "number"
        and type(uiLeft) == "number" and type(uiRight) == "number"
    local canLeft = sidesReady and (aLeft - gap - COACH_W) >= (uiLeft + margin)
    local canRight = sidesReady and (aRight + gap + COACH_W) <= (uiRight - margin)
    if preferLeft then
        if canLeft then
            frame:SetPoint("RIGHT", anchorFrame, "LEFT", -gap, 0)
            return true
        end
        if canRight then
            frame:SetPoint("LEFT", anchorFrame, "RIGHT", gap, 0)
            return true
        end
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, screenY)
        return true
    end
    if canRight then
        frame:SetPoint("LEFT", anchorFrame, "RIGHT", gap, 0)
        return true
    end
    if canLeft then
        frame:SetPoint("RIGHT", anchorFrame, "LEFT", -gap, 0)
        return true
    end
    -- Strip/hub geo not ready yet (or no room beside): stay centered, not
    -- glued to the screen edge (that reads as "starts off-screen").
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, screenY)
    return true
end

local function placeCoach(step)
    local frame = coach
    if not frame or not frame.ClearAllPoints then
        return
    end
    frame:ClearAllPoints()
    local place = step and step.place or "center"
    local anchorFrame = placeTargetForStep(step)
    if place == "controls" then
        local plus, gear = nil, nil
        if ns.Hub and ns.Hub.FooterControls then
            plus, gear = ns.Hub.FooterControls()
        end
        local anchorBtn = gear or plus
        if anchorBtn then
            -- Sit above the + / gear cluster so the rings stay visible.
            frame:SetPoint("BOTTOM", anchorBtn, "TOP", -40, 16)
            return
        end
    end
    if (place == "right" or place == "left") and anchorFrame and anchorFrame.GetRight and UIParent and UIParent.GetRight then
        placeBeside(frame, anchorFrame, place == "left")
        return
    end
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
end

local function hideCoach()
    clearSpotlight()
    if coach then
        placeCoach(nil)
    end
    if coach and coach.dimmer then
        coach.dimmer:Hide()
    elseif coach then
        coach:Hide()
    end
end

local function paintCoach(step)
    local frame = ensureCoach()
    -- Re-anchor before any paint/Show work. enter() may have just hidden the
    -- previous place target (e.g. Hub on the strip step); leaving the coach
    -- glued there flashes it off-screen for a frame.
    placeCoach(step)

    local total = type(activeSteps) == "table" and #activeSteps or 0
    local titleText = step and step.title or ""
    local bodyText = step and step.body or ""
    if type(titleText) == "function" then
        titleText = titleText()
    end
    if type(bodyText) == "function" then
        bodyText = bodyText()
    end
    -- Titles/bodies are already ns.L()'d when the step list is built.
    frame.title:SetText(tostring(titleText or ""))
    frame.body:SetText(tostring(bodyText or ""))

    local ar, ag, ab = coachAccent()
    if frame.eyebrow then
        if total > 0 then
            frame.eyebrow:SetText(ns.Lf("STEP %1$d OF %2$d", stepIndex, total))
        else
            frame.eyebrow:SetText(ns.L("WELCOME TOUR"))
        end
        frame.eyebrow:SetTextColor(ar, ag, ab, 0.9)
    end
    paintCoachDots(frame, stepIndex, total)

    frame.backBtn:SetShown(stepIndex > 1)
    local last = total > 0 and stepIndex >= total
    if frame.nextBtn.label then
        frame.nextBtn.label:SetText(last and ns.L("Done") or ns.L("Next"))
    end

    if not frame.usedEuiShell and ns.PaintPlate then
        ns.PaintPlate(frame)
    end
    if frame.dimmer then
        frame.dimmer:Show()
    end
    -- Spotlight Hub first so placeCoach can measure a shown frame.
    applySpotlight(step)
    frame:Show()
    -- Place after Show in case the shell recenters on display.
    placeCoach(step)
    -- Keep the coach card above the spotlighted Hub.
    if frame.dimmer and frame.SetFrameLevel then
        local dimLvl = 0
        if frame.dimmer.GetFrameLevel then
            local lvl = frame.dimmer:GetFrameLevel()
            if type(lvl) == "number" then
                dimLvl = lvl
            end
        end
        frame:SetFrameLevel(dimLvl + 20)
    end
end

local function finishTour(markDone, clearDemo)
    leaveStep()
    local id = activeId
    activeId = nil
    activeSteps = nil
    stepIndex = 0
    pausedCombat = false
    hideCoach()
    -- Privacy step opens settings; close it on Done / Skip / Never.
    if ns.CloseSettings then
        ns.SafeCall("tutorial close settings", ns.CloseSettings)
    end
    if markDone and id then
        ns.Tutorial.MarkComplete(id)
    end
    if clearDemo and ns.ClearDemo then
        ns.ClearDemo()
    end
end

local function showStep(index)
    if not activeId or type(activeSteps) ~= "table" then
        return false
    end
    if inCombat() then
        pausedCombat = true
        hideCoach()
        return false
    end
    pausedCombat = false

    local n = #activeSteps
    while index >= 1 and index <= n and shouldSkipStep(activeSteps[index]) do
        index = index + 1
    end
    if index < 1 or index > n then
        finishTour(true, true)
        return true
    end

    leaveStep()
    stepIndex = index
    local step = activeSteps[stepIndex]
    if step and type(step.enter) == "function" then
        ns.SafeCall("tutorial enter", step.enter, step)
    end
    paintCoach(step)
    -- Re-place / re-spotlight after UI that enter() opened has a chance to show.
    if step and type(step.afterEnter) == "function" then
        local expectedId = activeId
        local expectedIndex = stepIndex
        local runAfter = function()
            if activeId ~= expectedId or stepIndex ~= expectedIndex then
                return
            end
            if not activeSteps or activeSteps[stepIndex] ~= step then
                return
            end
            ns.SafeCall("tutorial afterEnter", step.afterEnter, step)
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0, runAfter)
        else
            runAfter()
        end
    end
    return true
end

function ns.Tutorial.Stop(opts)
    opts = opts or {}
    if not activeId then
        return
    end
    finishTour(opts.complete == true, opts.clearDemo ~= false)
end

function ns.Tutorial.Skip()
    if not activeId then
        return
    end
    finishTour(true, true)
end

function ns.Tutorial.NeverShowAgain()
    ns.Tutorial.SetNever(true)
    if activeId then
        finishTour(true, true)
    else
        -- Mark registered auto tours complete so reset is the only way back to auto.
        for i = 1, #moduleOrder do
            local id = moduleOrder[i]
            local mod = modules[id]
            if mod and mod.auto ~= false then
                ns.Tutorial.MarkComplete(id)
            end
        end
    end
end

function ns.Tutorial.Next()
    if not activeId then
        return
    end
    if stepIndex >= (activeSteps and #activeSteps or 0) then
        finishTour(true, true)
        return
    end
    showStep(stepIndex + 1)
end

function ns.Tutorial.Back()
    if not activeId or stepIndex <= 1 then
        return
    end
    local index = stepIndex - 1
    while index >= 1 and shouldSkipStep(activeSteps[index]) do
        index = index - 1
    end
    if index >= 1 then
        showStep(index)
    end
end

function ns.Tutorial.Start(id, opts)
    opts = opts or {}
    if type(id) ~= "string" or id == "" then
        return false
    end
    local mod = modules[id]
    if not mod then
        return false
    end
    if not opts.force then
        if ns.Tutorial.IsNever() then
            return false
        end
        if ns.Tutorial.IsComplete(id) then
            return false
        end
    end
    if not ns.ChatReady or not ns.ChatReady() then
        return false
    end
    if inCombat() then
        pausedCombat = true
        activeId = id
        activeSteps = resolveSteps(mod)
        stepIndex = 0
        return false
    end

    if activeId then
        finishTour(false, false)
    end

    activeId = id
    activeSteps = resolveSteps(mod)
    stepIndex = 0
    if type(activeSteps) ~= "table" or #activeSteps == 0 then
        finishTour(true, false)
        return false
    end

    local frame = ensureCoach()
    frame.backBtn:SetScript("OnClick", function()
        ns.Tutorial.Back()
    end)
    frame.nextBtn:SetScript("OnClick", function()
        ns.Tutorial.Next()
    end)
    frame.skipBtn:SetScript("OnClick", function()
        ns.Tutorial.Skip()
    end)
    frame.neverBtn:SetScript("OnClick", function()
        ns.Tutorial.NeverShowAgain()
    end)

    return showStep(1)
end

function ns.Tutorial.Replay(id)
    id = id or FIRST_RUN_ID
    return ns.Tutorial.Start(id, { force = true })
end

local function nextAutoId()
    for i = 1, #moduleOrder do
        local id = moduleOrder[i]
        local mod = modules[id]
        if mod and mod.auto ~= false and not ns.Tutorial.IsComplete(id) then
            return id
        end
    end
    return nil
end

function ns.Tutorial.MaybeOffer()
    if activeId or pausedCombat then
        return false
    end
    if ns.Tutorial.IsNever() then
        return false
    end
    if not ns.ChatReady or not ns.ChatReady() then
        return false
    end
    local id = nextAutoId()
    if not id then
        return false
    end
    if inCombat() then
        pausedCombat = true
        activeId = id
        activeSteps = resolveSteps(modules[id])
        stepIndex = 0
        return false
    end
    return ns.Tutorial.Start(id)
end

local function scheduleOffer()
    if offerScheduled or ns.Tutorial.IsNever() or nextAutoId() == nil then
        return
    end
    offerScheduled = true
    local delay = 2.5
    if C_Timer and C_Timer.After then
        C_Timer.After(delay, function()
            offerScheduled = false
            ns.Tutorial.MaybeOffer()
        end)
    else
        offerScheduled = false
        ns.Tutorial.MaybeOffer()
    end
end

local function hookHubOpen()
    if hubHooked or not ns.Hub or not ns.Hub.Open then
        return
    end
    hubHooked = true
    local prev = ns.Hub.Open
    ns.Hub.Open = function(...)
        prev(...)
        if not activeId and not ns.Tutorial.IsNever() and nextAutoId() then
            if C_Timer and C_Timer.After then
                C_Timer.After(0.4, function()
                    ns.Tutorial.MaybeOffer()
                end)
            else
                ns.Tutorial.MaybeOffer()
            end
        end
    end
end

local function ensureCombatWatch()
    if combatFrame then
        return
    end
    combatFrame = CreateFrame("Frame")
    combatFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
    combatFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    combatFrame:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            if activeId then
                pausedCombat = true
                hideCoach()
            end
            return
        end
        if event == "PLAYER_REGEN_ENABLED" and pausedCombat then
            pausedCombat = false
            if activeId and stepIndex > 0 then
                -- Resume the same step without re-running enter (avoids replaying demos).
                paintCoach(currentStep())
            elseif activeId and stepIndex == 0 then
                showStep(1)
            else
                ns.Tutorial.MaybeOffer()
            end
        end
    end)
end

local function firstRunSteps()
    return {
        {
            id = "welcome",
            title = ns.L("Welcome to Whisperwell"),
            body = ns.L("Your whispers live beside chat now. This short tour shows the strip, the window, and a couple of fake messages. Skip anytime."),
        },
        {
            id = "hub",
            title = ns.L("Your whisper window"),
            body = ns.L("This is the Hub — conversations on the left, the thread on the right. Open it with /ww whenever you need it."),
            place = "right",
            spotlight = "hub",
            enter = function()
                openHubQuiet()
            end,
        },
        {
            id = "demo",
            title = ns.L("Tiles beside chat"),
            body = ns.L("New whispers show up as tiles next to chat. Here come a couple of demo ones — nothing is saved or sent."),
            place = "right",
            spotlight = "strip",
            enter = function()
                -- Keep focus on the strip tiles, not the Hub window.
                if ns.Hub and ns.Hub.Close then
                    ns.Hub.Close()
                end
                if ns.PlayDemo then
                    ns.PlayDemo(2)
                end
                if ns.Side and ns.Side.Refresh then
                    ns.Side.Refresh()
                end
            end,
            -- Demo tiles + strip layout settle a frame after Close/PlayDemo.
            afterEnter = function(step)
                if ns.Side and ns.Side.Refresh then
                    ns.Side.Refresh()
                end
                if applySpotlight then
                    applySpotlight(step)
                end
                if placeCoach then
                    placeCoach(step)
                end
            end,
        },
        {
            id = "thread",
            title = ns.L("Open a conversation"),
            body = ns.L("Click a tile or a name in the list to open the thread. Replies go out like a normal whisper."),
            place = "right",
            spotlight = "thread",
            enter = function()
                local key = findDemoKey()
                if not key then
                    if ns.PlayDemo then
                        ns.PlayDemo(2)
                    end
                    if ns.Side and ns.Side.Refresh then
                        ns.Side.Refresh()
                    end
                    key = findDemoKey()
                end
                if key then
                    openHubQuiet(key)
                else
                    openHubQuiet()
                end
                if ns.Hub and ns.Hub.Render then
                    ns.Hub.Render()
                end
            end,
        },
        {
            id = "controls",
            title = ns.L("Start new, open settings"),
            body = ns.L("The + starts a whisper by name. The gear opens Whisperwell settings — Privacy, strip, sounds, and more."),
            place = "controls",
            spotlight = "controls",
            enter = function()
                openHubQuiet(findDemoKey())
            end,
        },
        {
            id = "privacy",
            title = ns.L("Privacy is yours"),
            body = ns.L("Settings > Privacy controls typing indicators, Seen, Discovery (/ww who), and stranger Requests. Change them whenever you want."),
            place = "left",
            spotlight = "settings",
            enter = function()
                if ns.Hub and ns.Hub.Close then
                    ns.Hub.Close()
                end
                if ns.OpenSettings then
                    ns.OpenSettings("Privacy")
                end
            end,
            -- Ellesmere may lay out the host on the next frame; re-anchor + glow then.
            afterEnter = function(step)
                if applySpotlight then
                    applySpotlight(step)
                end
                if placeCoach then
                    placeCoach(step)
                end
            end,
        },
        {
            id = "keybind",
            title = ns.L("Optional keybind"),
            body = ns.L("In Key Bindings you can bind Toggle Whisperwell if you want a hotkey. Totally optional."),
            retailOnly = true,
        },
        {
            id = "done",
            title = ns.L("You're set"),
            body = ns.L("Replay this anytime with /ww tutorial, or from Support in settings. Have fun."),
        },
    }
end

local APPEARANCE_LOOKS_ID = "appearanceLooks"

local function appearanceLooksSteps()
    return {
        {
            id = "open",
            title = ns.L("New window looks"),
            body = ns.L("Appearance now has three theme folders — Match your UI, Other addons, and Looks. They start collapsed; click a header to open one."),
            place = "left",
            spotlight = "settings",
            enter = function()
                if ns.Hub and ns.Hub.Close then
                    ns.Hub.Close()
                end
                if ns.ExpandThemeGroup then
                    ns.ExpandThemeGroup("looks")
                end
                if ns.OpenSettings then
                    ns.OpenSettings("Appearance")
                end
            end,
            afterEnter = function(step)
                if ns.ExpandThemeGroup then
                    ns.ExpandThemeGroup("looks")
                end
                if applySpotlight then
                    applySpotlight(step)
                end
                if placeCoach then
                    placeCoach(step)
                end
            end,
        },
        {
            id = "pick",
            title = ns.L("Try a Look"),
            body = ns.L("Looks are extra color themes — Brass Night, Frostline, Violet Mist, and more. Hover a card for a tip; the preview at the top follows your pick."),
            place = "left",
            spotlight = "settings",
            enter = function()
                if ns.ExpandThemeGroup then
                    ns.ExpandThemeGroup("looks")
                end
                if ns.OpenSettings then
                    ns.OpenSettings("Appearance")
                end
            end,
            afterEnter = function(step)
                if ns.ExpandThemeGroup then
                    ns.ExpandThemeGroup("looks")
                end
                if applySpotlight then
                    applySpotlight(step)
                end
                if placeCoach then
                    placeCoach(step)
                end
            end,
        },
        {
            id = "done",
            title = ns.L("You're set"),
            body = ns.L("Match your UI stays for Auto and host addons. Open Looks anytime from Appearance when you want a different vibe."),
        },
    }
end

function ns.Tutorial.Init()
    ensureDB()
    ensureCombatWatch()
    hookHubOpen()

    if not modules[FIRST_RUN_ID] then
        ns.Tutorial.Register(FIRST_RUN_ID, {
            version = FIRST_RUN_VERSION,
            auto = true,
            steps = firstRunSteps,
        })
    end

    if not modules[APPEARANCE_LOOKS_ID] then
        ns.Tutorial.Register(APPEARANCE_LOOKS_ID, {
            version = 1,
            auto = true,
            steps = appearanceLooksSteps,
        })
    end

    scheduleOffer()
end

-- Test helpers (no UI).
function ns.Tutorial.RegisteredIds()
    local out = {}
    for i = 1, #moduleOrder do
        out[i] = moduleOrder[i]
    end
    return out
end

function ns.Tutorial.FirstRunId()
    return FIRST_RUN_ID
end

function ns.Tutorial.CountSteps(id)
    local mod = modules[id or FIRST_RUN_ID]
    local steps = resolveSteps(mod)
    if type(steps) ~= "table" then
        return 0
    end
    local n = 0
    for i = 1, #steps do
        if not shouldSkipStep(steps[i]) then
            n = n + 1
        end
    end
    return n
end

-- Test helper: shallow place/spotlight map by step id (no UI).
function ns.Tutorial.StepMeta(id)
    local mod = modules[id or FIRST_RUN_ID]
    local steps = resolveSteps(mod)
    local out = {}
    if type(steps) ~= "table" then
        return out
    end
    for i = 1, #steps do
        local s = steps[i]
        if type(s) == "table" and type(s.id) == "string" then
            out[s.id] = {
                place = s.place,
                spotlight = s.spotlight,
                hasAfterEnter = type(s.afterEnter) == "function",
            }
        end
    end
    return out
end
