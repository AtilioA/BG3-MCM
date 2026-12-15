---@type NativeKeybindings
local NativeKeybindings = Ext.Require("Client/Helpers/Keybindings/NativeKeybindings.lua")

---@class KeybindingsUI
--- Handles UI-related functionality for keybindings in MCM
---@field GetAllKeybindings fun(self: KeybindingsUI): table<string, table>
---@field CreateKeybindingsPage fun(dualPane: DualPaneController, deferPopulate?: boolean): ExtuiGroup
---@field PopulateKeybindingsPage fun(hotkeysGroup: ExtuiGroup)
---@field EnsurePopulated fun(): boolean
---@field GetNativeKeybindings fun(self: KeybindingsUI): table[]
---@field KeybindingWidget? KeybindingV2IMGUIWidget
---@field NativeKeybindingWidget? NativeKeybindingIMGUIWidget
---@field _pendingHotkeysGroup? ExtuiGroup
---@field SearchBar? KeybindingSearchBar
KeybindingsUI = {}

KeybindingsUI.SearchBar = nil

-- Local references for better performance (desperate placebo stuff)
local pairs = pairs
local ipairs = ipairs
local table_insert = table.insert
local Fallback_Value = Fallback.Value

--- Resolves the current bindings, falling back to the setting defaults.
---@param setting table The keybinding setting
---@param currentBinding table|nil The saved binding values
---@return table|nil The keyboard binding
---@return table|nil The mouse binding
local function resolveKeybindingBindings(setting, currentBinding)
    if currentBinding then return currentBinding.Keyboard, currentBinding.Mouse end

    ---@type KeybindingKeyboardBinding|nil
    local defaultKeyboard = setting:GetDefault() and setting:GetDefault().Keyboard
    local keyboard = Fallback_Value(defaultKeyboard, { Key = "", ModifierKeys = {} })
    return keyboard, setting:GetDefault() and setting:GetDefault().Mouse
end

---@class KeybindingSettingOptions
---@field AllowConflict? boolean
---@field ShouldTriggerOnRepeat? boolean
---@field ShouldTriggerOnKeyUp? boolean
---@field ShouldTriggerOnKeyDown? boolean
---@field BlockIfLevelNotStarted? boolean
---@field PreventAction? boolean
---@field IsDeveloperOnly? boolean
---@field SkipCallback? boolean

--- Resolves the enabled and conflict flags for one keybinding setting.
---@param setting table The keybinding setting
---@param currentBinding KeybindingV2Value|nil The saved binding values
---@param options KeybindingSettingOptions|nil The setting options
---@return table<string, boolean> The flag values
local function resolveKeybindingFlags(setting, currentBinding, options)
    local defaultAllowConflict = false
    if options and options.AllowConflict ~= nil then defaultAllowConflict = options.AllowConflict end
    ---@type boolean|nil
    local enabled = currentBinding and currentBinding.Enabled
    ---@type boolean|nil
    local allowConflict = currentBinding and currentBinding.AllowConflict
    ---@type boolean|nil
    local defaultEnabled = setting:GetDefault() and setting:GetDefault().Enabled
    return {
        Enabled = Fallback_Value(enabled, true),
        DefaultEnabled = Fallback_Value(defaultEnabled, true),
        AllowConflict = Fallback_Value(allowConflict, defaultAllowConflict),
        DefaultAllowConflict = Fallback_Value(options and options.AllowConflict, false),
    }
end

---@param options KeybindingSettingOptions|nil
---@return table<string, boolean>
local function resolveTriggerOptions(options)
    return {
        ShouldTriggerOnRepeat = Fallback_Value(options and options.ShouldTriggerOnRepeat, false),
        ShouldTriggerOnKeyUp = Fallback_Value(options and options.ShouldTriggerOnKeyUp, false),
        ShouldTriggerOnKeyDown = Fallback_Value(options and options.ShouldTriggerOnKeyDown, true),
        BlockIfLevelNotStarted = Fallback_Value(options and options.BlockIfLevelNotStarted, false),
        PreventAction = Fallback_Value(options and options.PreventAction, true),
        IsDeveloperOnly = Fallback_Value(options and options.IsDeveloperOnly, false),
        SkipCallback = Fallback_Value(options and options.SkipCallback, false),
    }
end

--- Builds the unified action table for one keybinding_v2 setting.
---@param setting BlueprintSetting The keybinding setting
---@param settingIndex integer The setting position in the blueprint
---@param currentBinding KeybindingV2Value|nil The saved binding values
---@return table The unified action
local function buildKeybindingAction(setting, settingIndex, currentBinding)
    local settingId = setting:GetId()
    local options = setting:GetOptions()
    local flags = resolveKeybindingFlags(setting, currentBinding, options)
    local triggers = resolveTriggerOptions(options)
    local keyboardBinding, mouseBinding = resolveKeybindingBindings(setting, currentBinding)

    if currentBinding then
        MCMDebug(2, "Using saved keybinding for setting: %s", settingId)
    else
        MCMDebug(1, "Falling back to default keybinding for setting: %s", settingId)
    end

    local description = setting:GetDescription() or ""
    local tooltip = setting:GetTooltip() or ""

    local defaultValue = setting:GetDefault()
    ---@cast defaultValue KeybindingV2Input|nil
    ---@type KeybindingKeyboardBinding|nil
    local defaultKeyboardBinding = defaultValue and defaultValue.Keyboard
    ---@type KeybindingMouseBinding|nil
    local defaultMouseBinding = defaultValue and defaultValue.Mouse

    return {
        ActionId = settingId or "",
        ActionName = (setting.GetLocaName and setting:GetLocaName()) or "",
        KeyboardMouseBinding = keyboardBinding,
        MouseBinding = mouseBinding,
        DefaultEnabled = flags.DefaultEnabled,
        Enabled = flags.Enabled,
        DefaultKeyboardMouseBinding = Fallback_Value(defaultKeyboardBinding, { Key = "", ModifierKeys = {} }),
        DefaultMouseBinding = Fallback_Value(defaultMouseBinding, { Button = 0, ModifierKeys = {} }),
        Description = description,
        Tooltip = tooltip,
        ShouldTriggerOnRepeat = triggers.ShouldTriggerOnRepeat,
        ShouldTriggerOnKeyUp = triggers.ShouldTriggerOnKeyUp,
        ShouldTriggerOnKeyDown = triggers.ShouldTriggerOnKeyDown,
        BlockIfLevelNotStarted = triggers.BlockIfLevelNotStarted,
        PreventAction = triggers.PreventAction,
        IsDeveloperOnly = triggers.IsDeveloperOnly,
        AllowConflict = flags.AllowConflict,
        DefaultAllowConflict = flags.DefaultAllowConflict,
        SkipCallback = triggers.SkipCallback,
        SortOrder = (setting.GetSortOrder and setting:GetSortOrder()) or settingIndex,
    }
end

--- Gets all keybinding settings from loaded mods
---@return table<string, table> A table of keybinding settings organized by mod UUID
function KeybindingsUI.GetAllKeybindings()
    ---@type table[]
    local keybindings = {}

    for modUUID, modData in pairs(MCMClientState.mods) do
        ---@type Blueprint|nil
        local blueprint = modData.blueprint
        if blueprint then
            local keybindingSortMode = blueprint:GetKeybindingSortMode()
            ---@cast keybindingSortMode KeybindingSortMode|nil
            ---@type { ModUUID: string, Actions: table[], KeybindingSortMode: KeybindingSortMode|nil }
            local modKeybindings = {
                ModUUID = modUUID,
                Actions = {},
                KeybindingSortMode = keybindingSortMode or KeybindingSortMode.DEFAULT,
            }

            for settingIndex, setting in ipairs(blueprint:GetAllSettingsOrdered()) do
                if setting:GetType() == "keybinding_v2" then
                    local settingId = setting:GetId()
                    local currentBinding = modData.settingsValues and modData.settingsValues[settingId]
                    modKeybindings.Actions[#modKeybindings.Actions + 1] =
                        buildKeybindingAction(setting, settingIndex, currentBinding)
                end
            end

            if #modKeybindings.Actions > 0 then keybindings[#keybindings + 1] = modKeybindings end
        end
    end

    return keybindings
end

---@param kBinding NativeKeybinding
---@return table[] keyboard and mouse bindings of the native keybinding
local function collectKeyboardMouseBindings(kBinding)
    local bindings = {}
    for _, binding in ipairs(kBinding.Bindings or {}) do
        if binding.InputType == "Keyboard" or binding.InputType == "Mouse" then table_insert(bindings, binding) end
    end
    return bindings
end

--- Gets native keybindings in unified model
---@return table[] unified native keybinding groups
function KeybindingsUI.GetNativeKeybindings()
    ---@type table[]
    local result = {}
    ---@type NativeKeybindingsResult
    local native = NativeKeybindings.GetAll()
    if not native or not native.Public then return result end
    ---@type table<string, NativeKeybinding[]>
    local byCategory = {}
    for _, kBinding in ipairs(native.Public) do
        local category = kBinding.CategoryName
            or Ext.Loca.GetTranslatedString("hf3ff49ff1f6745f3baab4ed65795b61a300b")
            or "Uncategorized"
        byCategory[category] = byCategory[category] or {}
        table_insert(byCategory[category], kBinding)
    end
    for category, keybindings in pairs(byCategory) do
        ---@type table[]
        local actions = {}
        for _, kBinding in ipairs(keybindings) do
            local bindings = collectKeyboardMouseBindings(kBinding)
            local action = {
                ActionId = kBinding.EventName or "",
                ActionName = kBinding.EventName or "",
                Description = kBinding.Description or "",
                Bindings = bindings,
            }
            if #bindings > 0 then actions[#actions + 1] = action end
        end
        if #actions > 0 then result[#result + 1] = { CategoryName = category, Actions = actions } end
    end
    return result
end

--- Creates the keybindings page in the MCM UI
---@param dualPane DualPaneController The dual pane controller to add the keybindings to
---@param deferPopulate? boolean When true, creates only the menu section and group shell until first access
---@return ExtuiGroup The created hotkeys group
function KeybindingsUI.CreateKeybindingsPage(dualPane, deferPopulate)
    KeybindingsUI._pendingHotkeysGroup = nil
    ---@type KeybindingV2IMGUIWidget|nil
    local keybindingWidget = KeybindingsUI.KeybindingWidget
    if keybindingWidget then
        keybindingWidget:Destroy()
        KeybindingsUI.KeybindingWidget = nil
    end
    ---@type NativeKeybindingIMGUIWidget|nil
    local retiredNativeWidget = KeybindingsUI.NativeKeybindingWidget
    if retiredNativeWidget then
        KeybindingsUI.NativeKeybindingWidget = nil
        retiredNativeWidget:Destroy()
    end

    -- Create a dedicated "Hotkeys" menu section using the new interface
    ---@type ExtuiGroup
    local hotkeysGroup = dualPane:AddMenuSectionWithContent(
        Ext.Loca.GetTranslatedString("hb20ef6573e4b42329222dcae8e6809c9ab0c"),
        Ext.Loca.GetTranslatedString("h68e7c491c9ff4a02b2b099889c482fc323a0"),
        ClientGlobals.MCM_HOTKEYS
    )

    if deferPopulate == true then
        KeybindingsUI._pendingHotkeysGroup = hotkeysGroup
        return hotkeysGroup
    end

    KeybindingsUI.PopulateKeybindingsPage(hotkeysGroup)
    return hotkeysGroup
end

--- Populates the hotkeys group with search bar, MCM keybindings, and native keybindings.
---@param hotkeysGroup ExtuiGroup
function KeybindingsUI.PopulateKeybindingsPage(hotkeysGroup)
    -- Create search bar group at the top
    local searchBarGroup = hotkeysGroup:AddGroup("Search Keybindings")

    -- Create and render the search bar instance
    KeybindingsUI.SearchBar = KeybindingSearchBar:new()
    KeybindingsUI.SearchBar:Render(searchBarGroup)

    -- Create groups in advance to preserve order
    local nativeHotkeysGroup = hotkeysGroup:AddGroup("Native Keybindings")
    local MCMHotkeysGroup = hotkeysGroup:AddGroup("MCM Keybindings")
    MCMHotkeysGroup:AddDummy(0, 2)
    nativeHotkeysGroup:AddDummy(0, 2)

    -- Create the keybinding widget
    KeybindingsUI.KeybindingWidget = KeybindingV2IMGUIWidget:new(MCMHotkeysGroup)

    -- Add a separator to separate the groups
    MCMHotkeysGroup:AddSeparator()
    MCMHotkeysGroup:AddDummy(0, 2)

    -- Create native keybindings; own the widget before rendering so a failed render is still retired
    KeybindingsUI.NativeKeybindingWidget = NativeKeybindingIMGUIWidget:new(nativeHotkeysGroup)
    KeybindingsUI.NativeKeybindingWidget:RefreshUI()
end

--- Populates the deferred hotkeys page on first access if it was not populated eagerly.
---@return boolean populated Whether this call populated the page
function KeybindingsUI.EnsurePopulated()
    local pendingGroup = KeybindingsUI._pendingHotkeysGroup
    if not pendingGroup then return false end

    KeybindingsUI._pendingHotkeysGroup = nil
    -- Expects an error while rendering the hotkeys page; the traceback is logged so MCM stays usable.
    local success, err = xpcall(function()
        KeybindingsUI.PopulateKeybindingsPage(pendingGroup)
    end, debug.traceback)
    if not success then MCMError(0, "Failed to render keybindings page: %s", err) end
    return true
end

return KeybindingsUI
