-- Engine module (/scfa/modules/lua/ui/windowedmenu.lua): switches the window between windowed
-- mode (when in the launcher, main menu, or lobby) and the user's configured fullscreen
-- primary_adapter (when a real match starts).

local Prefs = import('/lua/user/prefs.lua')

-- Tracks whether the window is currently switched to windowed mode by this module
-- (or synced from primary_adapter changes). nil means not yet initialized.
local currentWindowed = nil

---@return boolean
local function IsCommandLineOverridden()
    if HasCommandLineArg('/windowed')
        or HasCommandLineArg('/fullscreen')
        or HasCommandLineArg('/window')
    then
        return true
    end
    return GetPreference('options_overrides.primary_adapter.default') == 'overridden'
end

--- Returns the configured fullscreen primary_adapter string (e.g. "1920,1080,60"),
--- or nil when windowed mode is already enforced via CLI or primary_adapter == 'windowed'.
---@return string | nil
function GetTargetAdapter()
    if IsCommandLineOverridden() then
        return nil
    end

    local options = Prefs.GetFromCurrentProfile('options')
    local adapter = options and options.primary_adapter
    if not adapter or adapter == 'windowed' or adapter == 'overridden' then
        return nil
    end

    return adapter
end

---@return boolean
function IsAlreadyWindowedMode()
    return GetTargetAdapter() == nil
end

--- Returns whether windowed mode in menu & lobby is enabled for the current profile.
--- Falls back to the legacy WindowedLobby preference when options.windowed_menu is unset.
---@return boolean
function IsEnabled()
    local options = Prefs.GetFromCurrentProfile('options')
    if options and options.windowed_menu ~= nil then
        return options.windowed_menu == 1
    end
    return Prefs.GetFromCurrentProfile('WindowedLobby') == 'true'
end

--- Returns true when an actual match (not the launcher's background battle) is active.
---@return boolean
function IsInRealGame()
    local active = rawget(_G, 'SessionIsActive')
    if not active or not active() then
        return false
    end
    local ok, Battle = pcall(import, '/scfa/modules/lua/ui/launcher/battle.lua')
    if ok and Battle and Battle.InBattle and Battle.InBattle() then
        return false
    end
    return true
end

--- Switches between windowed mode and the user's configured primary_adapter.
--- No-op when primary_adapter is already windowed/overridden or already in the requested state.
---@param wantWindowed boolean
function Apply(wantWindowed)
    local targetAdapter = GetTargetAdapter()
    if not targetAdapter then
        return
    end

    if currentWindowed == nil then
        currentWindowed = false
    end

    if wantWindowed == currentWindowed then
        return
    end

    if wantWindowed then
        ConExecute('SC_PrimaryAdapter windowed')
    else
        ConExecute('SC_PrimaryAdapter ' .. tostring(targetAdapter))
    end

    currentWindowed = wantWindowed
end

--- Applies windowed mode if enabled in the current profile (for Launcher / Main Menu / Lobby).
function ApplyIfInMenu()
    Apply(IsEnabled())
end

--- Restores the configured fullscreen primary_adapter when entering a real match.
function RestoreForGame()
    Apply(false)
end

--- Keeps tracked state synchronized when primary_adapter is changed via Options -> Video.
---@param value string
function OnPrimaryAdapterChanged(value)
    currentWindowed = (value == 'windowed')
end
