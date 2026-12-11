local _, ns = ...

-- Native GamePad integration for WoW Forever and Retail (C_GamePad +
-- OnGamePadButtonDown), plus optional ConsolePort UI cursor registration.
-- Always yields immediately on PLAYER_REGEN_DISABLED so combat bindings are
-- never intercepted or tainted.

local GamePad = {}
ns.GamePad = GamePad

local catcher
local consolePortRegistered = {}

function GamePad.IsAvailable()
    if type(C_GamePad) == "table" and type(C_GamePad.IsEnabled) == "function" then
        local ok, enabled = pcall(C_GamePad.IsEnabled)
        if ok and enabled then
            return true
        end
    end
    return false
end

function GamePad.InCombat()
    return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

local function hasOpenWindow()
    if ns.Hub and ns.Hub.Showing and ns.Hub.Showing() then
        return true
    end
    if ns.Hub and ns.Hub.IsWhoOpen and ns.Hub.IsWhoOpen() then
        return true
    end
    if ns.History and ns.History.Showing and ns.History.Showing() then
        return true
    end
    return false
end

local function cycleConvo(delta)
    if not (ns.List and ns.Hub and ns.Hub.Focus) then
        return false
    end
    local list = ns.List()
    if #list == 0 then
        return false
    end
    local curKey = ns.Hub.SelectedKey and ns.Hub.SelectedKey() or nil
    local idx = 1
    for i = 1, #list do
        if list[i].key == curKey then
            idx = i
            break
        end
    end
    local nextIdx = idx + delta
    if nextIdx < 1 then
        nextIdx = #list
    elseif nextIdx > #list then
        nextIdx = 1
    end
    ns.Hub.Focus(list[nextIdx].key)
    return true
end

local function focusReply()
    if ns.Hub and ns.Hub.FocusInput then
        ns.Hub.FocusInput()
        return true
    end
    return false
end

local function scrollLog(delta)
    if ns.Hub and ns.Hub.ScrollActive then
        ns.Hub.ScrollActive(delta)
        return true
    end
    return false
end

function GamePad.HandleButton(button)
    if GamePad.InCombat() or type(button) ~= "string" then
        return false
    end
    if button == "PAD2" then
        if ns.Hub and ns.Hub.CloseTopWindow then
            return ns.Hub.CloseTopWindow() and true or false
        end
        return false
    elseif button == "PADDUP" or button == "PADLSHOULDER" then
        return cycleConvo(-1)
    elseif button == "PADDDOWN" or button == "PADRSHOULDER" then
        return cycleConvo(1)
    elseif button == "PAD1" then
        return focusReply()
    elseif button == "PAD3" then
        if ns.Hub and ns.Hub.OpenQuickReplies then
            return ns.Hub.OpenQuickReplies() and true or false
        end
        return false
    elseif button == "PAD4" then
        if ns.Hub and ns.Hub.OpenWho then
            ns.Hub.OpenWho()
            return true
        end
        return false
    elseif button == "PADLTRIGGER" then
        return scrollLog(3)
    elseif button == "PADRTRIGGER" then
        return scrollLog(-3)
    end
    return false
end

function GamePad.RegisterConsolePort(frame)
    if not frame or consolePortRegistered[frame] then
        return false
    end
    local cp = _G.ConsolePort
    if type(cp) == "table" and type(cp.AddInterfaceCursorFrame) == "function" then
        local ok = pcall(cp.AddInterfaceCursorFrame, cp, frame)
        if ok then
            consolePortRegistered[frame] = true
            return true
        end
    end
    return false
end

local function ensureCatcher()
    if catcher then
        return catcher
    end
    if type(CreateFrame) ~= "function" then
        return nil
    end
    local f = CreateFrame("Frame", "WhisperwellGamePadCatcher", UIParent)
    f:Hide()
    if f.EnableGamePadButton then
        f:EnableGamePadButton(false)
    end
    if f.SetScript then
        f:SetScript("OnGamePadButtonDown", function(_, button)
            GamePad.HandleButton(button)
        end)
    end
    catcher = f
    return catcher
end

function GamePad.Sync()
    local f = ensureCatcher()
    if not f then
        return false
    end
    local active = GamePad.IsAvailable() and (not GamePad.InCombat()) and hasOpenWindow()
    if active then
        f:Show()
        if f.EnableGamePadButton then
            pcall(f.EnableGamePadButton, f, true)
        end
    else
        if f.EnableGamePadButton then
            pcall(f.EnableGamePadButton, f, false)
        end
        f:Hide()
    end
    return active
end

-- Event watcher for combat transitions and controller connect/disconnect.
if type(CreateFrame) == "function" then
    local ev = CreateFrame("Frame")
    if ev.RegisterEvent then
        pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_DISABLED")
        pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_ENABLED")
        pcall(ev.RegisterEvent, ev, "GAME_PAD_CONNECTED")
        pcall(ev.RegisterEvent, ev, "GAME_PAD_DISCONNECTED")
        pcall(ev.RegisterEvent, ev, "GAME_PAD_ACTIVE_CHANGED")
    end
    if ev.SetScript then
        ev:SetScript("OnEvent", function()
            GamePad.Sync()
        end)
    end
end
