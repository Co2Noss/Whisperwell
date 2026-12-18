local _, ns = ...

-- Same palette shape Lodestar uses. Colors are applied on the window itself.
-- A Blizzard panel, when one is used, is decoration behind the controls.
ns.themeOrder = {
    "AUTO", "BLIZZARD", "ELVUI", "ELLESMERE", "GW2", "W2UI", "REALUI", "MINIMAL",
    "CELESTIAL", "OBSIDIAN", "FOLIO", "TACTICAL", "HALO", "VELVET", "NORDIC", "AUTUMN", "STARLIGHT",
}

-- Appearance skin cards: host match, other addons, then extra looks.
ns.themeGroups = {
    {
        id = "match",
        title = "Match your UI",
        order = { "AUTO", "ELLESMERE", "BLIZZARD", "MINIMAL" },
    },
    {
        id = "addons",
        title = "Other addons",
        order = { "ELVUI", "GW2", "W2UI", "REALUI" },
    },
    {
        id = "looks",
        title = "Looks",
        order = {
            "CELESTIAL", "OBSIDIAN", "FOLIO", "TACTICAL", "HALO",
            "VELVET", "NORDIC", "AUTUMN", "STARLIGHT",
        },
    },
}

local THEME_LABELS = {
    AUTO = "Auto",
    BLIZZARD = "Blizzard",
    ELVUI = "ElvUI",
    ELLESMERE = "EllesmereUI",
    GW2 = "GW2 UI",
    W2UI = "W2UI",
    REALUI = "RealUI",
    MINIMAL = "Minimal",
    CELESTIAL = "Brass Night",
    OBSIDIAN = "Deep Glass",
    FOLIO = "Field Journal",
    TACTICAL = "Scout's Kit",
    HALO = "Radiant",
    VELVET = "Soft Blush",
    NORDIC = "Frostline",
    AUTUMN = "Harvest Ember",
    STARLIGHT = "Violet Mist",
}

local LOOK_THEMES = {
    CELESTIAL = true, OBSIDIAN = true, FOLIO = true, TACTICAL = true, HALO = true,
    VELVET = true, NORDIC = true, AUTUMN = true, STARLIGHT = true,
}

function ns.IsLookTheme(id)
    return LOOK_THEMES[id] == true
end

function ns.ThemeLabel(id)
    return THEME_LABELS[id] or tostring(id or "")
end

-- Short hover copy for Appearance theme cards (what the player gets).
local THEME_TIPS = {
    AUTO = "Follows your chat UI — Ellesmere when that look is on, Blizzard's panel for Blizzard or Classic style, or another UI addon you're running.",
    BLIZZARD = "Blizzard's panel chrome and gold accent. Corners stay square.",
    ELVUI = "Matches ElvUI's backdrop and value color when ElvUI is installed.",
    ELLESMERE = "EllesmereUI colors with Whisperwell's small rounded corners.",
    GW2 = "GW2 UI golds and earth tones when that addon is installed.",
    W2UI = "W2UI panel and accent colors when that addon is installed.",
    REALUI = "RealUI / Aurora panel colors when that stack is installed.",
    MINIMAL = "Near-black quiet chrome with a faint edge. No host addon look.",
    CELESTIAL = "Midnight slate with a brushed-brass accent.",
    OBSIDIAN = "Deep glass navy with warm gold.",
    FOLIO = "Warm journal browns and map gold.",
    TACTICAL = "Cool slate with expedition gold.",
    HALO = "Ember grounds with radiant gold.",
    VELVET = "Soft rose grounds with a blush accent.",
    NORDIC = "Frost navy with icy cyan.",
    AUTUMN = "Warm ember browns and harvest orange.",
    STARLIGHT = "Misty violet with soft lavender.",
}

function ns.ThemeCardTip(id)
    return THEME_TIPS[id]
end

-- Theme card logos under Media/Themes/: host marks Charles imported, plus
-- look icons. Ellesmere still prefers that host's ## IconTexture when present.
local MEDIA_THEMES = "Interface\\AddOns\\Whisperwell\\Media\\Themes\\"

local THEME_ICONS = {
    AUTO = "Interface\\AddOns\\Whisperwell\\Media\\logo-ui.tga",
    BLIZZARD = "Interface\\Glues\\COMMON\\Glues-WoW-Logo",
    MINIMAL = "Interface\\AddOns\\Whisperwell\\Media\\logo-ui.tga",
    ELVUI = MEDIA_THEMES .. "elvui.png",
    GW2 = MEDIA_THEMES .. "gw2.png",
    W2UI = MEDIA_THEMES .. "w2ui.png",
    REALUI = MEDIA_THEMES .. "realui.png",
    CELESTIAL = MEDIA_THEMES .. "celestial.png",
    OBSIDIAN = MEDIA_THEMES .. "obsidian.png",
    FOLIO = MEDIA_THEMES .. "folio.png",
    TACTICAL = MEDIA_THEMES .. "tactical.png",
    HALO = MEDIA_THEMES .. "halo.png",
    VELVET = MEDIA_THEMES .. "velvet.png",
    NORDIC = MEDIA_THEMES .. "nordic.png",
    AUTUMN = MEDIA_THEMES .. "autumn.png",
    STARLIGHT = MEDIA_THEMES .. "starlight.png",
}

local function metadataIcon(addon)
    if type(addon) ~= "string" or addon == "" then
        return nil, nil
    end
    if not (C_AddOns and C_AddOns.GetAddOnMetadata) then
        return nil, nil
    end
    local tex = C_AddOns.GetAddOnMetadata(addon, "IconTexture")
    if type(tex) == "string" and tex ~= "" then
        local asNum = tonumber(tex)
        if asNum then
            return asNum, nil
        end
        return tex, nil
    end
    if type(tex) == "number" then
        return tex, nil
    end
    local atlas = C_AddOns.GetAddOnMetadata(addon, "IconAtlas")
    if type(atlas) == "string" and atlas ~= "" then
        return nil, atlas
    end
    return nil, nil
end

-- Returns texture (path or file id) and optional atlas name.
function ns.ThemeCardIcon(id)
    if id == "ELLESMERE" then
        local tex, atlas = metadataIcon("EllesmereUI")
        if tex ~= nil or atlas ~= nil then
            return tex, atlas
        end
        return THEME_ICONS.AUTO, nil
    end
    return THEME_ICONS[id] or THEME_ICONS.AUTO, nil
end

-- Static swatches for the picker (live ResolvePalette may differ when the host
-- addon is installed). AUTO previews as Ellesmere.
function ns.ThemeCardSwatches(id)
    local key = id
    if id == "AUTO" then
        key = "ELLESMERE"
    end
    local p = ns.palettes and (ns.palettes[key] or ns.palettes.ELLESMERE)
    if type(p) ~= "table" then
        return { 0.05, 0.05, 0.05, 1 }, { 0.3, 0.8, 0.7, 1 }, { 0.4, 0.4, 0.4, 1 }
    end
    local bg = p.bg or { 0.05, 0.05, 0.05, 1 }
    local accent = p.accent or { 0.3, 0.8, 0.7, 1 }
    local edge = p.border or p.panel or accent
    return bg, accent, edge
end

-- Extra look palette helper. Hex may include AA.
local function rgba(hex)
    local body = string.match(hex or "", "^#?(%x+)$")
    if not body or #body < 6 then
        return { 0, 0, 0, 1 }
    end
    local r = tonumber(string.sub(body, 1, 2), 16) / 255
    local g = tonumber(string.sub(body, 3, 4), 16) / 255
    local b = tonumber(string.sub(body, 5, 6), 16) / 255
    local a = 1
    if #body >= 8 then
        a = tonumber(string.sub(body, 7, 8), 16) / 255
    end
    return { r, g, b, a }
end

local function lookPalette(bg, panel, card, border, accent, text, warn, muted)
    return {
        bg = rgba(bg),
        panel = rgba(panel),
        card = rgba(card),
        border = rgba(border),
        accent = rgba(accent),
        text = rgba(text),
        warn = rgba(warn),
        muted = rgba(muted),
    }
end

ns.palettes = {
    BLIZZARD = {
        bg = { 0.09, 0.08, 0.07, 0.95 }, panel = { 0.13, 0.12, 0.10, 0.95 }, card = { 0.17, 0.155, 0.13, 0.95 },
        border = { 0.45, 0.36, 0.22, 1 }, accent = { 1, 0.82, 0, 1 }, text = { 1, 1, 1, 1 },
        warn = { 1, 0.125, 0.125, 1 }, muted = { 0.5, 0.5, 0.5, 1 },
    },
    ELVUI = {
        bg = { 0.025, 0.025, 0.025, 0.98 }, panel = { 0.045, 0.045, 0.045, 0.98 }, card = { 0.065, 0.065, 0.065, 0.98 },
        border = { 0.42, 0.42, 0.42, 1 }, accent = { 0.25, 0.75, 0.70, 1 }, text = { 0.9, 0.9, 0.9, 1 },
        warn = { 0.9, 0.35, 0.33, 1 }, muted = { 0.58, 0.58, 0.58, 1 },
    },
    ELLESMERE = {
        bg = { 0.02, 0.025, 0.035, 0.98 }, panel = { 0.035, 0.045, 0.06, 0.98 }, card = { 0.055, 0.07, 0.09, 0.98 },
        border = { 0.12, 0.2, 0.25, 1 }, accent = { 0.32, 0.82, 0.72, 1 }, text = { 0.9, 0.94, 0.96, 1 },
        warn = { 0.92, 0.4, 0.4, 1 }, muted = { 0.56, 0.62, 0.66, 1 },
    },
    GW2 = {
        bg = { 0.07, 0.05, 0.03, 0.98 }, panel = { 0.11, 0.08, 0.05, 0.98 }, card = { 0.15, 0.11, 0.07, 0.98 },
        border = { 0.45, 0.35, 0.22, 1 }, accent = { 1, 0.93, 0.73, 1 }, text = { 0.95, 0.92, 0.85, 1 },
        warn = { 0.9, 0.3, 0.2, 1 }, muted = { 0.62, 0.55, 0.45, 1 },
    },
    REALUI = {
        bg = { 0.04, 0.04, 0.05, 0.98 }, panel = { 0.07, 0.07, 0.08, 0.98 }, card = { 0.10, 0.10, 0.11, 0.98 },
        border = { 0.40, 0.40, 0.42, 1 }, accent = { 0.24, 0.57, 1, 1 }, text = { 0.9, 0.9, 0.92, 1 },
        warn = { 0.8, 0.25, 0.25, 1 }, muted = { 0.55, 0.55, 0.58, 1 },
    },
    W2UI = {
        bg = { 0.04, 0.05, 0.07, 0.98 }, panel = { 0.08, 0.10, 0.14, 0.96 }, card = { 0.10, 0.12, 0.17, 0.95 },
        border = { 0.20, 0.24, 0.31, 1 }, accent = { 1, 0.68, 0.22, 1 }, text = { 0.93, 0.95, 0.98, 1 },
        warn = { 0.82, 0.24, 0.24, 1 }, muted = { 0.57, 0.63, 0.73, 1 },
    },
    MINIMAL = {
        bg = { 0.018, 0.02, 0.024, 0.98 }, panel = { 0.028, 0.03, 0.035, 0.98 }, card = { 0.04, 0.043, 0.05, 0.98 },
        border = { 0.12, 0.13, 0.15, 1 }, accent = { 0.55, 0.65, 0.75, 1 }, text = { 0.9, 0.9, 0.92, 1 },
        warn = { 0.88, 0.42, 0.42, 1 }, muted = { 0.55, 0.58, 0.62, 1 },
    },
    -- Extra looks (border uses a subject tint for the card swatch).
    CELESTIAL = lookPalette("#0d121ff8", "#111829fa", "#172034", "#8fc6ff", "#e5b858", "#f6f2e8", "#f56e6e", "#9498a8"),
    OBSIDIAN = lookPalette("#090d16f2", "#0e1422f5", "#141c2e", "#94c9ff", "#e6c36c", "#f3f6fc", "#f26d75", "#8893a8"),
    FOLIO = lookPalette("#19130ef8", "#211912fa", "#2a2017", "#94c9ff", "#e2b14e", "#f5efe4", "#f2726a", "#9c8f7f"),
    TACTICAL = lookPalette("#0d1015f8", "#131720fa", "#1a202c", "#94c9ff", "#f0bc42", "#f4f6fa", "#f56c6c", "#8b94a4"),
    HALO = lookPalette("#0c0907f2", "#14100cf5", "#1c1611", "#95c8ff", "#f0c869", "#f4efe6", "#f26e6e", "#90877a"),
    VELVET = lookPalette("#171520f8", "#1f1c2bfa", "#2a263a", "#f5ad85", "#e2a8a4", "#f2ecee", "#ec6c68", "#908491"),
    NORDIC = lookPalette("#141922f8", "#1b212dfa", "#252e3d", "#5e81ac", "#88c0d0", "#eceff4", "#ec6c68", "#8392a6"),
    AUTUMN = lookPalette("#191614f8", "#211d1afa", "#2d2722", "#98971a", "#d9904c", "#ebdbb2", "#ec6c68", "#92836a"),
    STARLIGHT = lookPalette("#151521f8", "#1c1c2cfa", "#26263b", "#f5c2e7", "#b4befe", "#cdd6f4", "#ec6c68", "#7f849c"),
}

local function loaded(name)
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name) and true or false
end

local function chatFolder()
    local db = _G.EllesmereUIDB
    if type(db) ~= "table" or type(db.profiles) ~= "table" then
        return nil
    end
    local profile = db.profiles[db.activeProfile or "Default"]
    local addons = type(profile) == "table" and profile.addons
    local folder = type(addons) == "table" and addons.EllesmereUIChat
    if type(folder) ~= "table" then
        return nil
    end
    return folder
end

local function chatStyle()
    local folder = chatFolder()
    local chat = type(folder) == "table" and folder.chat
    if type(chat) ~= "table" then
        return "eui"
    end
    -- WoW Forever sets useBlizzardStyle together with useForeverStyle.
    -- That sibling keeps Auto on the Ellesmere skin.
    if chat.useForeverStyle then
        return "eui"
    end
    if chat.useClassicStyle then
        return "classic"
    end
    if chat.useBlizzardStyle then
        return "blizzard"
    end
    return "eui"
end

-- Name of Chatter (classColorChatter) on the chat table Themes already reads.
-- Absent keeps class colors. Only an explicit false turns sender colors off.
-- Names inside a message are not read from classColorNames.
function ns.ColorSenders()
    local folder = chatFolder()
    local chat = type(folder) == "table" and folder.chat
    if type(chat) ~= "table" then
        return true
    end
    if chat.classColorChatter == nil then
        return true
    end
    return chat.classColorChatter ~= false
end

function ns.DetectTheme()
    local style = chatStyle()
    if style == "blizzard" or style == "classic" then
        return "BLIZZARD"
    end
    if loaded("EllesmereUI") or loaded("EllesmereUIBlizzardSkin") or loaded("EllesmereUIChat") then
        return "ELLESMERE"
    end
    if loaded("W2UI") then
        return "W2UI"
    end
    if loaded("GW2_UI") then
        return "GW2"
    end
    if loaded("nibRealUI") or loaded("RealUI") or loaded("RealUI_Skins") then
        return "REALUI"
    end
    if loaded("ElvUI") then
        return "ELVUI"
    end
    return "BLIZZARD"
end

function ns.CurrentTheme()
    local wanted = ns.Setting("theme") or "AUTO"
    if wanted == "AUTO" then
        return ns.DetectTheme()
    end
    if ns.palettes[wanted] then
        return wanted
    end
    return "ELLESMERE"
end

local function color(value, fallback)
    if type(value) == "table" then
        if value.r then
            return { value.r, value.g or 0, value.b or 0, value.a or 1 }
        end
        if value[1] then
            return { value[1], value[2] or 0, value[3] or 0, value[4] or 1 }
        end
    end
    return fallback
end

local function clamp(v)
    if v < 0 then return 0 end
    if v > 1 then return 1 end
    return v
end

local function shade(rgba, factor, alpha)
    return {
        clamp(rgba[1] * factor),
        clamp(rgba[2] * factor),
        clamp(rgba[3] * factor),
        alpha or rgba[4] or 1,
    }
end

local function luminance(rgba)
    if type(rgba) ~= "table" then
        return 0
    end
    return 0.2126 * (rgba[1] or 0) + 0.7152 * (rgba[2] or 0) + 0.0722 * (rgba[3] or 0)
end

local function parseHexColor(str)
    if type(str) ~= "string" then
        return nil
    end
    local body = string.match(str, "|c(%x+)") or string.match(str, "^#?(%x+)$")
    if not body or string.len(body) < 6 then
        return nil
    end
    local hex = string.sub(body, -6)
    return {
        tonumber(string.sub(hex, 1, 2), 16) / 255,
        tonumber(string.sub(hex, 3, 4), 16) / 255,
        tonumber(string.sub(hex, 5, 6), 16) / 255,
        1,
    }
end

local function objectColor(value, fallback)
    if type(value) == "table" and value.GetRGBA then
        local ok, r, g, b, a = pcall(value.GetRGBA, value)
        if ok and r then
            return { r, g, b, a or 1 }
        end
    end
    return color(value, fallback)
end

local function getElvUI()
    if not loaded("ElvUI") or not _G.ElvUI then
        return nil
    end
    local ok, engine = pcall(unpack, _G.ElvUI)
    if not ok or type(engine) ~= "table" then
        return nil
    end
    return engine
end

local function buildElvUI()
    local E = getElvUI()
    if not E or type(E.media) ~= "table" then
        return nil
    end
    local base = ns.palettes.ELVUI
    local backdrop = color(E.media.backdropcolor, base.bg)
    local fade = color(E.media.backdropfadecolor, backdrop)
    local border = color(E.media.bordercolor, base.border)
    if luminance(border) < 0.22 then
        border = { base.border[1], base.border[2], base.border[3], base.border[4] or 1 }
    end
    local value = E.db and E.db.general and E.db.general.valuecolor
    ns.themeFont = E.media.normFont
    return {
        bg = { backdrop[1], backdrop[2], backdrop[3], 0.98 },
        panel = { fade[1], fade[2], fade[3], math.max(0.85, fade[4] or 0.9) },
        card = shade({ fade[1], fade[2], fade[3], 1 }, 1.35, 0.95),
        border = border,
        accent = color(value, base.accent),
        text = base.text,
        warn = base.warn,
        muted = base.muted,
    }
end

local function buildGW2()
    if not loaded("GW2_UI") or type(_G.GW2_ADDON) ~= "table" then
        return nil
    end
    local GW = _G.GW2_ADDON
    local base = ns.palettes.GW2
    local accent = parseHexColor(GW.Gw2Color)
    if not accent and GW.Colors then
        accent = color(GW.Colors.GOLD or GW.Colors.accent, base.accent)
    end
    local bg = base.bg
    if GW.Colors then
        bg = color(GW.Colors.BACKGROUND or GW.Colors.bg, base.bg)
    end
    local border = base.border
    if GW.Colors then
        border = color(GW.Colors.BORDER or GW.Colors.border, base.border)
    end
    if luminance(border) < 0.22 then
        border = { base.border[1], base.border[2], base.border[3], base.border[4] or 1 }
    end
    local font
    if GW.Libs and GW.Libs.LSM and GW.Libs.LSM.Fetch then
        local ok, fetched = pcall(GW.Libs.LSM.Fetch, GW.Libs.LSM, "font", "GW2_UI")
        if ok then
            font = fetched
        end
    end
    ns.themeFont = font or "Interface\\AddOns\\GW2_UI\\fonts\\menomonia.ttf"
    return {
        bg = { bg[1], bg[2], bg[3], 0.98 },
        panel = shade(bg, 1.4, 0.95),
        card = shade(bg, 1.8, 0.95),
        border = border,
        accent = accent or base.accent,
        text = base.text,
        warn = base.warn,
        muted = base.muted,
    }
end

local function buildW2()
    if not loaded("W2UI") or type(_G.W2UI) ~= "table" or type(_G.W2UI.GetThemeToken) ~= "function" then
        return nil
    end
    local W2 = _G.W2UI
    local base = ns.palettes.W2UI
    local function token(key, fallback)
        return color(W2:GetThemeToken(key), fallback)
    end
    local bg = token("background", base.bg)
    local panel = token("backgroundAlt", base.panel)
    local border = token("border", base.border)
    if luminance(border) < 0.22 then
        border = { base.border[1], base.border[2], base.border[3], base.border[4] or 1 }
    end
    ns.themeFont = nil
    return {
        bg = { bg[1], bg[2], bg[3], 0.98 },
        panel = { panel[1], panel[2], panel[3], 0.95 },
        card = shade(panel, 1.25, 0.95),
        border = border,
        accent = token("textAccent", base.accent),
        text = token("text", base.text),
        warn = token("danger", base.warn),
        muted = token("muted", base.muted),
    }
end

local function buildReal()
    local aurora = _G.Aurora
    if type(aurora) ~= "table" or type(aurora.Color) ~= "table" then
        return nil
    end
    if not (loaded("Aurora") or loaded("RealUI_Skins") or loaded("nibRealUI") or loaded("RealUI")) then
        return nil
    end
    local base = ns.palettes.REALUI
    local C = aurora.Color
    local bg = objectColor(C.panelBg or C.frame, base.bg)
    local border = objectColor(C.border or C.button, base.border)
    if luminance(border) < 0.22 then
        border = { base.border[1], base.border[2], base.border[3], base.border[4] or 1 }
    end
    ns.themeFont = nil
    return {
        bg = { bg[1], bg[2], bg[3], 0.98 },
        panel = shade(bg, 1.4, 0.95),
        card = shade(bg, 1.8, 0.95),
        border = border,
        accent = objectColor(C.highlight, base.accent),
        text = base.text,
        warn = objectColor(C.red, base.warn),
        muted = base.muted,
    }
end

local function clientColor(name, fallback)
    local value = _G[name]
    if type(value) == "table" and value.GetRGB then
        local ok, r, g, b = pcall(value.GetRGB, value)
        if ok and r then
            return { r, g, b, 1 }
        end
    end
    return fallback
end

local function buildBlizzard()
    local base = ns.palettes.BLIZZARD
    ns.themeFont = nil
    return {
        bg = base.bg,
        panel = base.panel,
        card = base.card,
        border = base.border,
        accent = clientColor("NORMAL_FONT_COLOR", base.accent),
        text = clientColor("WHITE_FONT_COLOR", base.text),
        warn = clientColor("RED_FONT_COLOR", base.warn),
        muted = clientColor("GRAY_FONT_COLOR", base.muted),
    }
end

function ns.ResolvePalette()
    local name = ns.CurrentTheme()
    ns.themeFont = nil
    local palette
    if name == "ELVUI" then
        palette = buildElvUI()
    elseif name == "GW2" then
        palette = buildGW2()
    elseif name == "W2UI" then
        palette = buildW2()
    elseif name == "REALUI" then
        palette = buildReal()
    elseif name == "BLIZZARD" then
        palette = buildBlizzard()
    end
    if name ~= "ELVUI" and name ~= "GW2" then
        if name ~= "W2UI" then
            ns.themeFont = nil
        end
    end
    palette = palette or ns.palettes[name] or ns.palettes.ELLESMERE
    ns.colors = palette
    ns.themeName = name
    return palette, name
end

function ns.UsePalette()
    local _, name = ns.ResolvePalette()
    return name ~= "ELLESMERE"
end

local function passMouse(frame)
    frame:EnableMouse(false)
    if frame.SetMouseClickEnabled then
        frame:SetMouseClickEnabled(false)
    end
    if frame.SetMouseMotionEnabled then
        frame:SetMouseMotionEnabled(false)
    end
    if frame.EnableKeyboard then
        frame:EnableKeyboard(false)
    end
end

local function lowerTree(frame, level, depth)
    if type(frame) ~= "table" or (depth or 0) > 8 then
        return
    end
    if frame.SetFrameLevel then
        pcall(frame.SetFrameLevel, frame, level)
    end
    passMouse(frame)
    if frame.GetChildren then
        local kids = { frame:GetChildren() }
        for i = 1, #kids do
            lowerTree(kids[i], level, (depth or 0) + 1)
        end
    end
end

local CHROME_TEMPLATES = { "DefaultPanelTemplate", "DialogBorderTemplate" }

function ns.EnsureChrome(frame)
    if frame.wwChrome or frame.wwChromeMissing then
        return frame.wwChrome
    end
    for i = 1, #CHROME_TEMPLATES do
        local ok, chrome = pcall(CreateFrame, "Frame", nil, frame, CHROME_TEMPLATES[i])
        if ok and chrome then
            chrome:SetAllPoints(frame)
            chrome.wwKeep = true
            passMouse(chrome)
            if chrome.SetPassThroughButtons then
                chrome:SetPassThroughButtons("LeftButton", "RightButton", "MiddleButton")
            end
            frame.wwChrome = chrome
            break
        end
    end
    if not frame.wwChrome then
        frame.wwChromeMissing = true
    end
    return frame.wwChrome
end

function ns.StackChrome(frame)
    if not frame or not frame.GetFrameLevel then
        return
    end
    local base = frame:GetFrameLevel()
    if type(base) ~= "number" then
        return
    end
    if frame.wwChrome then
        lowerTree(frame.wwChrome, base, 0)
        local container = frame.wwChrome.TitleContainer
        if type(container) == "table" and container.TitleText and container.TitleText.Hide then
            pcall(container.TitleText.Hide, container.TitleText)
        end
    end
    if frame.logoPlate and frame.logoPlate.SetFrameLevel then
        frame.logoPlate:SetFrameLevel(base + 6)
    end
    if frame.wwHead and frame.wwHead.SetFrameLevel then
        frame.wwHead:SetFrameLevel(base + 8)
    end
    if frame.wwTitleHold and frame.wwTitleHold.SetFrameLevel then
        frame.wwTitleHold:SetFrameLevel(base + 8)
    end
    if type(frame.wwTitleButtons) == "table" then
        for i = 1, #frame.wwTitleButtons do
            local btn = frame.wwTitleButtons[i]
            if btn and btn.SetFrameLevel then
                btn:SetFrameLevel(base + 12)
            end
        end
    end
    if frame.wwClose and frame.wwClose.SetFrameLevel then
        frame.wwClose:SetFrameLevel(base + 20)
    end
    if frame.wwGrip and frame.wwGrip.SetFrameLevel then
        frame.wwGrip:SetFrameLevel(base + 15)
    end
    if frame.wwSplit and frame.wwSplit.SetFrameLevel then
        frame.wwSplit:SetFrameLevel(base + 15)
    end
end
