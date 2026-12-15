-- MCM API Implementations
-- Contains the core implementations of all MCM API methods

---@class MCMAPIUtilsModule
---@field WithFlexibleArgs fun(fn: function, positionalNames: string[], defaults?: table<string, any>): function
---@field WarnOnce fun(modUUID: string, methodName: string, message: string)
---@type MCMAPIUtilsModule
local MCMAPIUtils = Ext.Require("Shared/Helpers/MCM/GlobalTable/MCMAPIUtils.lua")

local MCMAPIImplementations = {}

-- Table to track which methods are client-only (used by the factory)
MCMAPIImplementations.CLIENT_ONLY_METHODS = {
    -- Client-only methods
    ["Keybinding.SetCallback"] = true,
    ["EventButton.IsEnabled"] = true,
    ["EventButton.ShowFeedback"] = true,
    ["EventButton.RegisterCallback"] = true,
    ["EventButton.UnregisterCallback"] = true,
    ["EventButton.SetDisabled"] = true,
    ["OpenMCMWindow"] = true,
    ["CloseMCMWindow"] = true,
    ["OpenModPage"] = true,
    ["InsertModMenuTab"] = true,
    ["SetKeybindingCallback"] = true,
}

---@class MCMGetImplArgs
---@field settingId string
---@field modUUID string

---@class MCMSetImplArgs
---@field settingId string
---@field value any
---@field modUUID string
---@field shouldEmitEvent? boolean

---@class MCMKeybindingGetImplArgs
---@field settingId string
---@field modUUID string

---@class MCMKeybindingSetCallbackImplArgs
---@field settingId string
---@field callback function
---@field modUUID string

---@class MCMListGetImplArgs
---@field listSettingId string
---@field modUUID string

---@class MCMListIsEnabledImplArgs
---@field listSettingId string
---@field itemName string
---@field modUUID string

---@class MCMListSetEnabledImplArgs
---@field listSettingId string
---@field itemName string
---@field enabled boolean
---@field modUUID string
---@field shouldEmitEvent? boolean

---@class MCMListInsertSuggestionsImplArgs
---@field listSettingId string
---@field suggestions string[]
---@field modUUID string

---@class MCMEnumSetChoicesImplArgs
---@field settingId string
---@field choices string[]
---@field choicesHandles? string[]
---@field modUUID string

---@class MCMEventButtonStateImplArgs
---@field buttonId string
---@field modUUID string

---@class MCMEventButtonFeedbackImplArgs
---@field buttonId string
---@field message string
---@field feedbackType string
---@field modUUID string
---@field durationInMs? number

---@class MCMEventButtonCallbackImplArgs
---@field buttonId string
---@field callback function
---@field modUUID string

---@class MCMEventButtonSetDisabledImplArgs
---@field buttonId string
---@field disabled boolean
---@field tooltipText? string
---@field modUUID string

---@class MCMOpenModPageImplArgs
---@field tabName string
---@field modUUID string
---@field shouldEmitEvent? boolean

---@class MCMInsertModMenuTabImplArgs
---@field tabName? string Display name; required only when the tab does not exist yet
---@field tabId? string Blueprint TabId of the target tab; matches regardless of language
---@field tabCallback function
---@field modUUID string
---@field skipDisclaimer? boolean

---@alias MCMEmptyArgs {}

---@class MCMStoreRegisterOptions
---@field default? any The default value for the variable
---@field type? string Optional type hint ("boolean", "number", "string", "table")
---@field storage? StorageType Storage backend for this variable. Defaults to "json". Unknown values warn and fall back to "json".
---@field storageConfig? StorageConfig Optional parameters (Server, Client, Persistent, SyncToClient, fileName for JSON, etc.)
---@field validate? fun(value: unknown): (boolean, string)? Optional validation function
---@field modUUID? string Optional mod UUID, defaults to caller mod

---@class MCMStoreGetImplArgs
---@field var string The name/key of the variable to retrieve
---@field modUUID string Optional mod UUID, defaults to caller mod

---@class MCMStoreSetImplArgs
---@field var string The name/key of the variable to set
---@field value StorageValue The value to set
---@field modUUID string Optional mod UUID, defaults to caller mod

---@class MCMStoreGetAllImplArgs
---@field modUUID string Optional mod UUID, defaults to caller mod
---@field storage? StorageType Storage backend to read values from. Defaults to "json". Unknown values warn and fall back to "json".

--- Implementation: Get the value of a setting
---@param args MCMGetImplArgs
---@return MCMSettingValue The value of the setting, or nil if not found
local function Get_Impl(args)
    return MCMAPI:GetSettingValue(args.settingId, args.modUUID)
end

--- Implementation: Set the value of a setting
---@param args MCMSetImplArgs
---@return boolean success True if the setting was successfully updated
local function Set_Impl(args)
    if Ext.IsClient() then
        local receipt = MCMProxy:SetSettingValue(args.settingId, args.value, args.modUUID, nil, args.shouldEmitEvent)
        return receipt.accepted
    end
    return MCMAPI:SetSettingValue(args.settingId, args.value, args.modUUID, args.shouldEmitEvent)
end

--- Create the core MCM API methods
---@param originalModUUID string The UUID of the mod that will receive these methods
---@return table MCMInstance The table containing all API methods
function MCMAPIImplementations.createCoreMethods(originalModUUID)
    ---@type table<string, any>
    local MCMInstance = {}

    --- Get the value of a setting
    ---@param settingId string|MCMGetArgs The ID of the setting to retrieve, or an argument table
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return MCMSettingValue The value of the setting, or nil if not found
    MCMInstance.Get = function(settingId, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(Get_Impl, { "settingId", "modUUID" }, { modUUID = originalModUUID })(
            settingId,
            modUUID
        )
    end

    --- Set the value of a setting
    ---@param settingId string|MCMSetArgs The ID of the setting to set, or an argument table
    ---@param value MCMSettingValue The value to set
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@param shouldEmitEvent? boolean Whether to emit a setting changed event
    ---@return boolean success True if the setting was successfully updated
    MCMInstance.Set = function(settingId, value, modUUID, shouldEmitEvent)
        return MCMAPIUtils.WithFlexibleArgs(
            Set_Impl,
            { "settingId", "value", "modUUID", "shouldEmitEvent" },
            { modUUID = originalModUUID }
        )(settingId, value, modUUID, shouldEmitEvent)
    end

    return MCMInstance
end

--- Implementation: Get a human-readable string representation of a keybinding
---@param args MCMKeybindingGetImplArgs
---@return string The formatted keybinding string
local function KeybindingGet_Impl(args)
    return KeyPresentationMapping:GetViewKeyForSetting(args.settingId, args.modUUID)
end

--- Implementation: Get the raw keybinding data
---@param args MCMKeybindingGetImplArgs
---@return MCMSettingValue The raw keybinding data structure or nil if not found
local function KeybindingGetRaw_Impl(args)
    return MCMAPI:GetSettingValue(args.settingId, args.modUUID)
end

--- Implementation: Set a callback for keyboard or mouse down/up events.
---@param args MCMKeybindingSetCallbackImplArgs
---@return nil
-- bg3-lint: allow BG3-MOVABLE -- Built by the shared API table; only the call is client-only.
local function KeybindingSetCallback_Impl(args)
    if not Ext.IsClient() then return end
    InputCallbackManager.SetKeybindingCallback(args.modUUID, args.settingId, args.callback)
end

--- Implementation: Set a callback for KeyDown events only
---@param args MCMKeybindingSetCallbackImplArgs
---@return nil
-- bg3-lint: allow BG3-MOVABLE -- Built by the shared API table; only the call is client-only.
local function KeybindingSetKeyDownCallback_Impl(args)
    if not Ext.IsClient() then return end
    InputCallbackManager.SetKeyDownCallback(args.modUUID, args.settingId, args.callback)
end

--- Implementation: Set a callback for KeyUp events only
---@param args MCMKeybindingSetCallbackImplArgs
---@return nil
-- bg3-lint: allow BG3-MOVABLE -- Built by the shared API table; only the call is client-only.
local function KeybindingSetKeyUpCallback_Impl(args)
    if not Ext.IsClient() then return end
    InputCallbackManager.SetKeyUpCallback(args.modUUID, args.settingId, args.callback)
end

--- Create the Keybinding API methods
---@param originalModUUID string The UUID of the mod that will receive these methods
---@return table KeybindingAPI The table containing Keybinding API methods
function MCMAPIImplementations.createKeybindingAPI(originalModUUID)
    ---@type table<string, any>
    local KeybindingAPI = {}

    --- Get a human-readable string representation of a keybinding
    ---@param settingId string|MCMKeybindingGetArgs The ID of the keybinding setting, or an argument table
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return string The formatted keybinding string (e.g., "[Ctrl] + [C]")
    KeybindingAPI.Get = function(settingId, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            KeybindingGet_Impl,
            { "settingId", "modUUID" },
            { modUUID = originalModUUID }
        )(settingId, modUUID)
    end

    --- Get the raw keybinding data
    ---@param settingId string|MCMKeybindingGetArgs The ID of the keybinding setting, or an argument table
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return table|nil The raw keybinding data structure or nil if not found
    KeybindingAPI.GetRaw = function(settingId, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            KeybindingGetRaw_Impl,
            { "settingId", "modUUID" },
            { modUUID = originalModUUID }
        )(settingId, modUUID)
    end

    --- Set a callback for keyboard or mouse down/up events.
    ---@param settingId string|MCMKeybindingSetCallbackArgs The ID of the keybinding setting, or an argument table
    ---@param callback fun(e:EclLuaKeyInputEventParams|EclLuaMouseButtonEventParams) The raw input event callback
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return nil
    KeybindingAPI.SetCallback = function(settingId, callback, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            KeybindingSetCallback_Impl,
            { "settingId", "callback", "modUUID" },
            { modUUID = originalModUUID }
        )(settingId, callback, modUUID)
    end

    --- Set a callback for KeyDown events only
    ---@param settingId string|MCMKeybindingSetCallbackArgs The ID of the keybinding setting, or an argument table
    ---@param callback fun(e:EclLuaKeyInputEventParams|EclLuaMouseButtonEventParams) Called on key down or mouse press
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return nil
    KeybindingAPI.SetKeyDownCallback = function(settingId, callback, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            KeybindingSetKeyDownCallback_Impl,
            { "settingId", "callback", "modUUID" },
            { modUUID = originalModUUID }
        )(settingId, callback, modUUID)
    end

    --- Set a callback for KeyUp events only
    ---@param settingId string|MCMKeybindingSetCallbackArgs The ID of the keybinding setting, or an argument table
    ---@param callback fun(e:EclLuaKeyInputEventParams|EclLuaMouseButtonEventParams) Called on key up or mouse release
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return nil
    KeybindingAPI.SetKeyUpCallback = function(settingId, callback, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            KeybindingSetKeyUpCallback_Impl,
            { "settingId", "callback", "modUUID" },
            { modUUID = originalModUUID }
        )(settingId, callback, modUUID)
    end

    return KeybindingAPI
end

--- Implementation: Get the names of enabled items in a list setting, in list order
---@param args MCMListGetImplArgs
---@return string[] enabledNames
local function ListGetEnabledNames_Impl(args)
    local setting = MCMAPI:GetSettingValue(args.listSettingId, args.modUUID)
    local enabledNames = {}
    if type(setting) == "table" and setting.enabled and setting.elements then
        ---@cast setting ListV2SettingValue
        for _, element in ipairs(setting.elements) do
            if element.enabled then table.insert(enabledNames, element.name) end
        end
    end
    return enabledNames
end

--- Implementation: Get a set of enabled items in a list setting
---@param args MCMListGetImplArgs
---@return table<string, true> enabledItems
local function ListGetEnabled_Impl(args)
    ---@type table<string, true>
    local enabledItems = {}
    for _, name in ipairs(ListGetEnabledNames_Impl(args)) do
        enabledItems[name] = true
    end
    return enabledItems
end

--- Implementation: Get the raw list setting data
---@param args MCMListGetImplArgs
---@return MCMSettingValue The raw list setting data or nil if not found
local function ListGetRaw_Impl(args)
    return MCMAPI:GetSettingValue(args.listSettingId, args.modUUID)
end

--- Implementation: Check if a specific item is enabled in a list setting
---@param args MCMListIsEnabledImplArgs
---@return boolean enabled
local function ListIsEnabled_Impl(args)
    local setting = MCMAPI:GetSettingValue(args.listSettingId, args.modUUID)
    if type(setting) == "table" and setting.enabled and setting.elements then
        ---@cast setting ListV2SettingValue
        for _, element in ipairs(setting.elements) do
            if element.name == args.itemName then return element.enabled == true end
        end
    end
    return false
end

--- Implementation: Set the enabled state of an item in a list setting
---@param args MCMListSetEnabledImplArgs
---@return boolean success
local function ListSetEnabled_Impl(args)
    if type(args.itemName) ~= "string" or args.itemName == "" or type(args.enabled) ~= "boolean" then return false end

    local definition = MCMAPI:GetBlueprintSetting(args.listSettingId, args.modUUID)
    if not definition or definition:GetType() ~= "list_v2" then return false end

    local current = MCMAPI:GetSettingValue(args.listSettingId, args.modUUID)
    if type(current) ~= "table" or type(current.elements) ~= "table" then return false end
    local setting = table.deepcopy(current)
    ---@cast setting ListV2SettingValue

    -- Find and update the element if it exists
    local elementFound = false
    for _, element in ipairs(setting.elements) do
        if element.name == args.itemName then
            element.enabled = args.enabled
            elementFound = true
            break
        end
    end

    -- If element doesn't exist, add it
    if not elementFound then
        table.insert(setting.elements, {
            name = args.itemName,
            enabled = args.enabled,
        })
    end

    -- Update the setting
    return Set_Impl({
        settingId = args.listSettingId,
        value = setting,
        modUUID = args.modUUID,
        shouldEmitEvent = args.shouldEmitEvent,
    })
end

--- Implementation: Insert search suggestions for a list_v2 setting
---@param args MCMListInsertSuggestionsImplArgs
---@return boolean success
local function ListInsertSuggestions_Impl(args)
    if not VCString:IsStringArray(args.suggestions) then
        MCMWarn(0, "Invalid 'suggestions' for MCM.List.InsertSuggestions; expected array of strings")
        return false
    end
    if not Ext.IsClient() then return false end
    IMGUIAPI:InsertListV2Suggestions(args.listSettingId, args.suggestions, args.modUUID)
    return true
end

--- Implementation: Update enum choices at runtime.
---@param args MCMEnumSetChoicesImplArgs
---@return boolean success
local function EnumSetChoices_Impl(args)
    if type(args.choices) ~= "table" then
        MCMWarn(0, "Invalid 'choices' for MCM.Enum.SetChoices; expected table of strings")
        return false
    end

    if Ext.IsServer() then
        return MCMAPI:SetEnumChoices(args.settingId, args.choices, args.choicesHandles, args.modUUID, true)
    end

    return MCMProxy:SetEnumChoices(args.settingId, args.choices, args.choicesHandles, args.modUUID)
end

--- Create the Enum API methods
---@param originalModUUID string The UUID of the mod that will receive these methods
---@return table EnumAPI The table containing Enum API methods
function MCMAPIImplementations.createEnumAPI(originalModUUID)
    ---@type table<string, any>
    local EnumAPI = {}

    --- Update enum choices at runtime.
    ---@param settingId string|MCMEnumSetChoicesArgs The ID of the enum setting, or an argument table
    ---@param choices string[] The choices to expose at runtime
    ---@param choicesHandles? string[] Optional parallel array of localization handles
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return boolean success True if the enum choices were updated successfully
    EnumAPI.SetChoices = function(settingId, choices, choicesHandles, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            EnumSetChoices_Impl,
            { "settingId", "choices", "choicesHandles", "modUUID" },
            { modUUID = originalModUUID }
        )(settingId, choices, choicesHandles, modUUID)
    end

    return EnumAPI
end

--- Create the List API methods
---@param originalModUUID string The UUID of the mod that will receive these methods
---@return table ListAPI The table containing List API methods
function MCMAPIImplementations.createListAPI(originalModUUID)
    ---@type table<string, any>
    local ListAPI = {}

    --- Get a set of enabled items in a list setting
    ---@param listSettingId string|MCMListGetArgs The ID of the list setting, or an argument table
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return table<string, true> enabledItems - A set where keys are enabled item names and values are always true
    ListAPI.GetEnabled = function(listSettingId, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            ListGetEnabled_Impl,
            { "listSettingId", "modUUID" },
            { modUUID = originalModUUID }
        )(listSettingId, modUUID)
    end

    --- Get the names of enabled items in a list setting, in list order
    ---@param listSettingId string|MCMListGetArgs The ID of the list setting, or an argument table
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return string[] enabledNames - An array of enabled item names in the user's list order
    ListAPI.GetEnabledNames = function(listSettingId, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            ListGetEnabledNames_Impl,
            { "listSettingId", "modUUID" },
            { modUUID = originalModUUID }
        )(listSettingId, modUUID)
    end

    --- Get the raw list setting data
    ---@param listSettingId string|MCMListGetArgs The ID of the list setting, or an argument table
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return table|nil The raw list setting data or nil if not found
    ListAPI.GetRaw = function(listSettingId, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            ListGetRaw_Impl,
            { "listSettingId", "modUUID" },
            { modUUID = originalModUUID }
        )(listSettingId, modUUID)
    end

    --- Check if a specific item is enabled in a list setting
    ---@param listSettingId string|MCMListIsEnabledArgs The ID of the list setting, or an argument table
    ---@param itemName string The name of the item to check
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return boolean enabled - True if the item is enabled, false otherwise
    ListAPI.IsEnabled = function(listSettingId, itemName, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            ListIsEnabled_Impl,
            { "listSettingId", "itemName", "modUUID" },
            { modUUID = originalModUUID }
        )(listSettingId, itemName, modUUID)
    end

    --- Set the enabled state of an item in a list setting
    ---@param listSettingId string|MCMListSetEnabledArgs The ID of the list setting, or an argument table
    ---@param itemName string The name of the item to update
    ---@param enabled boolean Whether the item should be enabled
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@param shouldEmitEvent? boolean Whether to emit a setting changed event (default: false)
    ---@return boolean success True if the update was successful
    ListAPI.SetEnabled = function(listSettingId, itemName, enabled, modUUID, shouldEmitEvent)
        return MCMAPIUtils.WithFlexibleArgs(
            ListSetEnabled_Impl,
            { "listSettingId", "itemName", "enabled", "modUUID", "shouldEmitEvent" },
            { modUUID = originalModUUID }
        )(listSettingId, itemName, enabled, modUUID, shouldEmitEvent)
    end

    --- Insert search suggestions for a list_v2 setting
    ---@param listSettingId string|MCMListInsertSuggestionsArgs The ID of the list setting, or an argument table
    ---@param suggestions string[] Table of suggestion strings to display below the input field
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return boolean success True if the operation was executed on client, false on server
    ListAPI.InsertSuggestions = function(listSettingId, suggestions, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            ListInsertSuggestions_Impl,
            { "listSettingId", "suggestions", "modUUID" },
            { modUUID = originalModUUID }
        )(listSettingId, suggestions, modUUID)
    end

    return ListAPI
end

--- Implementation: Check if an event button is enabled
---@param args MCMEventButtonStateImplArgs
---@return boolean|nil isEnabled
local function EventButtonIsEnabled_Impl(args)
    local isDisabled = MCMAPI:IsEventButtonDisabled(tostring(args.modUUID), args.buttonId)
    if isDisabled == nil then MCMDebug(1, "Button '%s' not found in mod '%s'", args.buttonId, args.modUUID) end
    return not isDisabled
end

--- Implementation: Show feedback message for an event button
---@param args MCMEventButtonFeedbackImplArgs
---@return boolean success
local function EventButtonShowFeedback_Impl(args)
    return MCMAPI:ShowEventButtonFeedback(
        tostring(args.modUUID),
        args.buttonId,
        args.message,
        args.feedbackType,
        args.durationInMs
    )
end

--- Implementation: Register a callback function for an event button
---@param args MCMEventButtonCallbackImplArgs
---@return boolean success
-- bg3-lint: allow BG3-MOVABLE -- the API table is built on both sides; false on the server
local function EventButtonRegisterCallback_Impl(args)
    if Ext.IsServer() then return false end
    local success = MCMAPI:RegisterEventButtonCallback(args.modUUID, args.buttonId, args.callback)
    if not success then
        MCMWarn(0, "Failed to register event button callback for button '%s' in mod '%s'", args.buttonId, args.modUUID)
    else
        MCMDebug(
            1,
            "Successfully registered event button callback for button '%s' in mod '%s'",
            args.buttonId,
            args.modUUID
        )
    end
    return success
end

--- Implementation: Unregister a callback function for an event button
---@param args MCMEventButtonStateImplArgs
---@return boolean success
-- bg3-lint: allow BG3-MOVABLE -- the API table is built on both sides; false on the server
local function EventButtonUnregisterCallback_Impl(args)
    if Ext.IsServer() then return false end
    local success = MCMAPI:UnregisterEventButtonCallback(args.modUUID, args.buttonId)
    if not success then
        MCMWarn(
            0,
            "Failed to unregister event button callback for button '%s' in mod '%s'",
            args.buttonId,
            args.modUUID
        )
    else
        MCMDebug(
            1,
            "Successfully unregistered event button callback for button '%s' in mod '%s'",
            args.buttonId,
            args.modUUID
        )
    end
    return success
end

--- Implementation: Set the disabled state of an event button
---@param args MCMEventButtonSetDisabledImplArgs
---@return boolean success
-- bg3-lint: allow BG3-MOVABLE -- the API table is built on both sides; false on the server
local function EventButtonSetDisabled_Impl(args)
    if Ext.IsServer() then return false end

    local success = MCMAPI:SetEventButtonDisabled(args.modUUID, args.buttonId, args.disabled, args.tooltipText)
    if not success then
        MCMWarn(0, "Failed to set disabled state for button '%s' in mod '%s'", args.buttonId, args.modUUID)
    else
        MCMDebug(
            1,
            "Successfully set disabled state for button '%s' in mod '%s' to %s",
            args.buttonId,
            args.modUUID,
            args.disabled
        )
    end
    return success
end

--- Create the Event Button API methods
---@param originalModUUID string The UUID of the mod that will receive these methods
---@return table EventButtonAPI The table containing Event Button API methods
function MCMAPIImplementations.createEventButtonAPI(originalModUUID)
    ---@type table<string, any>
    local EventButtonAPI = {
        FeedbackTypes = {
            SUCCESS = "success",
            ERROR = "error",
            INFO = "info",
            WARNING = "warning",
        },
    }

    --- Check if an event button is enabled (client only)
    ---@param buttonId string|MCMEventButtonStateArgs The ID of the event button, or an argument table
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return boolean|nil isEnabled True if enabled, false if disabled, nil if button not found
    EventButtonAPI.IsEnabled = function(buttonId, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            EventButtonIsEnabled_Impl,
            { "buttonId", "modUUID" },
            { modUUID = originalModUUID }
        )(buttonId, modUUID)
    end

    --- Show feedback message for an event button (client only)
    ---@param buttonId string|MCMEventButtonFeedbackArgs The ID of the event button, or an argument table
    ---@param message string The feedback message to display
    ---@param feedbackType string The type of feedback ("success", "error", "info", "warning")
    ---@param modUUID? string The UUID of the mod that owns the button (defaults to current mod)
    ---@param durationInMs? number How long to display the feedback in milliseconds. Defaults to 5000ms.
    ---@return boolean success True if the feedback was shown successfully
    EventButtonAPI.ShowFeedback = function(buttonId, message, feedbackType, modUUID, durationInMs)
        return MCMAPIUtils.WithFlexibleArgs(
            EventButtonShowFeedback_Impl,
            { "buttonId", "message", "feedbackType", "modUUID", "durationInMs" },
            { modUUID = originalModUUID }
        )(buttonId, message, feedbackType, modUUID, durationInMs)
    end

    --- Register a callback function for an event button
    ---@param buttonId string|MCMEventButtonCallbackArgs The ID of the event button, or an argument table
    ---@param callback function The callback function to execute when the button is clicked
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return boolean success True if the callback was registered successfully
    EventButtonAPI.RegisterCallback = function(buttonId, callback, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            EventButtonRegisterCallback_Impl,
            { "buttonId", "callback", "modUUID" },
            { modUUID = originalModUUID }
        )(buttonId, callback, modUUID)
    end

    --- Unregister a callback function for an event button
    ---@param buttonId string|MCMEventButtonStateArgs The ID of the event button, or an argument table
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return boolean success True if the callback was unregistered successfully
    EventButtonAPI.UnregisterCallback = function(buttonId, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            EventButtonUnregisterCallback_Impl,
            { "buttonId", "modUUID" },
            { modUUID = originalModUUID }
        )(buttonId, modUUID)
    end

    --- Set the disabled state of an event button
    ---@param buttonId string|MCMEventButtonSetDisabledArgs The ID of the event button, or an argument table
    ---@param disabled boolean Whether the button should be disabled
    ---@param tooltipText? string Optional tooltip text to show when disabled
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return boolean success True if the state was updated successfully
    EventButtonAPI.SetDisabled = function(buttonId, disabled, tooltipText, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            EventButtonSetDisabled_Impl,
            { "buttonId", "disabled", "tooltipText", "modUUID" },
            { modUUID = originalModUUID }
        )(buttonId, disabled, tooltipText, modUUID)
    end

    return EventButtonAPI
end

--- Create a deprecated alias wrapper that warns once, then calls the replacement.
---@param modUUID string
---@param oldName string
---@param newPath string
---@param impl function
---@return function
local function makeDeprecatedWrapper(modUUID, oldName, newPath, impl)
    --- Warn once, then call the replacement method.
    ---@param ... any
    ---@return any
    local function wrapper(...)
        MCMAPIUtils.WarnOnce(
            modUUID,
            oldName,
            string.format("MCM.%s is deprecated. Use MCM.%s instead.", oldName, newPath)
        )
        return impl(...)
    end
    return wrapper
end

--- Add deprecated alias methods that warn once per mod.
---@param MCMInstance table<string, any> The MCM instance to add deprecated methods to
---@param modUUID string The UUID of the mod receiving the methods
function MCMAPIImplementations.addDeprecatedMethods(MCMInstance, modUUID)
    --- Register a deprecated alias that warns once, then calls the replacement.
    ---@param oldName string
    ---@param newPath string
    ---@param impl function
    local function deprecated(oldName, newPath, impl)
        MCMInstance[oldName] = makeDeprecatedWrapper(modUUID, oldName, newPath, impl)
    end

    deprecated("SetKeybindingCallback", "Keybinding.SetCallback", MCMInstance.Keybinding.SetCallback)
    deprecated("GetList", "List.GetEnabled", MCMInstance.List.GetEnabled)
    deprecated("SetListElement", "List.SetEnabled", MCMInstance.List.SetEnabled)
end

--- Implementation: Open the MCM window
---@param _args MCMEmptyArgs
---@return nil
-- bg3-lint: allow BG3-MOVABLE -- Built by addClientOnlyMethods; only the body is client-only.
local function OpenMCMWindow_Impl(_args)
    if not Ext.IsClient() then return end
    IMGUIAPI:OpenMCMWindow(false)
end

--- Implementation: Close the MCM window
---@param _args MCMEmptyArgs
---@return nil
-- bg3-lint: allow BG3-MOVABLE -- Built by addClientOnlyMethods; only the body is client-only.
local function CloseMCMWindow_Impl(_args)
    if not Ext.IsClient() then return end
    IMGUIAPI:CloseMCMWindow(false)
end

--- Implementation: Open a mod page in the MCM
---@param args MCMOpenModPageImplArgs
---@return nil
-- bg3-lint: allow BG3-MOVABLE -- Built by addClientOnlyMethods; only the body is client-only.
local function OpenModPage_Impl(args)
    if not Ext.IsClient() then return end
    IMGUIAPI:OpenModPage(args.tabName, args.modUUID, args.shouldEmitEvent)
end

--- Implementation: Insert a new tab for a mod in the MCM
---@param args MCMInsertModMenuTabImplArgs
---@return nil
-- bg3-lint: allow BG3-MOVABLE -- Built by addClientOnlyMethods; only the body is client-only.
local function InsertModMenuTab_Impl(args)
    if not Ext.IsClient() then return end
    IMGUIAPI:InsertModMenuTab(args.modUUID, args.tabName, args.tabCallback, args.skipDisclaimer, args.tabId)
end

--- Create client-only methods
---@param MCMInstance table<string, any> The MCM instance to add client-only methods to
---@param originalModUUID string The UUID of the mod that will receive these methods
function MCMAPIImplementations.addClientOnlyMethods(MCMInstance, originalModUUID)
    --- Open the MCM window
    ---@return nil
    MCMInstance.OpenMCMWindow = MCMAPIUtils.WithFlexibleArgs(OpenMCMWindow_Impl, {}, {})

    --- Close the MCM window
    ---@return nil
    MCMInstance.CloseMCMWindow = MCMAPIUtils.WithFlexibleArgs(CloseMCMWindow_Impl, {}, {})

    --- Open a mod page in the MCM
    ---@param tabName string|MCMOpenModPageArgs The name of the tab to open, or an argument table
    ---@param modUUID? string The UUID of the mod, defaults to current mod
    ---@param shouldEmitEvent? boolean Whether to emit the mod page open event, defaults to true
    ---@return nil
    MCMInstance.OpenModPage = function(tabName, modUUID, shouldEmitEvent)
        return MCMAPIUtils.WithFlexibleArgs(
            OpenModPage_Impl,
            { "tabName", "modUUID", "shouldEmitEvent" },
            { modUUID = originalModUUID }
        )(tabName, modUUID, shouldEmitEvent)
    end

    --- Insert a new tab for a mod in the MCM
    ---@param tabName string|MCMInsertModMenuTabArgs|nil The name of the tab to be inserted (required only when the tab does not exist yet), or an argument table
    ---@param tabCallback function The callback function to create the tab
    ---@param modUUID? string The UUID of the mod, defaults to current mod
    ---@param skipDisclaimer? boolean If true, skip the disclaimer and render tab content immediately (default: false)
    ---@param tabId? string Blueprint TabId of the target tab; matches the tab regardless of language
    ---@return nil
    MCMInstance.InsertModMenuTab = function(tabName, tabCallback, modUUID, skipDisclaimer, tabId)
        return MCMAPIUtils.WithFlexibleArgs(
            InsertModMenuTab_Impl,
            { "tabName", "tabCallback", "modUUID", "skipDisclaimer", "tabId" },
            { modUUID = originalModUUID }
        )(tabName, tabCallback, modUUID, skipDisclaimer, tabId)
    end
end

-- =============================================================================
-- Store API - Custom persistence for non-blueprint settings
-- Delegates to SettingsService for storage abstraction
-- =============================================================================

local SettingsService = Ext.Require("Shared/DynamicSettings/Services/SettingsService.lua")
local AdapterFactory = Ext.Require("Shared/DynamicSettings/Factories/AdapterFactory.lua")

-- Default storage type for the Store API
---@type StorageType
local DEFAULT_STORAGE_TYPE = AdapterFactory.StorageType.Json

--- Resolve a caller-provided storage type, warning and falling back to the default when unrecognized.
---@param requested? StorageType Storage type supplied by the caller (nil uses the default)
---@param context string Caller label for diagnostics, e.g. "MCM.Store.RegisterVar"
---@return StorageType storage A storage type backed by a registered adapter
local function resolveStorageType(requested, context)
    if requested == nil then return DEFAULT_STORAGE_TYPE end

    if not AdapterFactory.IsKnown(requested) then
        MCMWarn(
            0,
            "%s: unknown storage type '%s'; falling back to '%s'. Recognized types: %s.",
            context,
            tostring(requested),
            DEFAULT_STORAGE_TYPE,
            AdapterFactory.KnownTypesList()
        )
        return DEFAULT_STORAGE_TYPE
    end

    return requested
end

--- Implementation: Register a variable for persistence
---@param varName string The variable name
---@param options? MCMStoreRegisterOptions The options for the variable
---@param modUUID string The UUID of the mod (from the MCM instance)
---@return boolean success
local function Store_RegisterVar_Impl(varName, options, modUUID)
    if not varName then
        MCMWarn(0, "MCM.Store.RegisterVar: variable name is required")
        return false
    end

    options = options or {}
    ---@type string|StorageType|nil
    local requestedStorage = options.storage
    ---@cast requestedStorage StorageType?
    local storage = resolveStorageType(requestedStorage, "MCM.Store.RegisterVar")
    local finalModUUID = options.modUUID or modUUID

    local definition = {
        type = options.type,
        default = options.default,
        validate = options.validate,
        storageConfig = options.storageConfig,
    }

    return SettingsService.Register(finalModUUID, varName, storage, definition)
end

--- Implementation: Get a stored value
---@param args MCMStoreGetImplArgs
---@return StorageValue value
local function Store_Get_Impl(args)
    if not args.var then
        MCMWarn(0, "MCM.Store.Get: var is required")
        return nil
    end

    return SettingsService.Get(args.modUUID, args.var)
end

--- Implementation: Set a stored value
---@param args MCMStoreSetImplArgs
---@return boolean success
local function Store_Set_Impl(args)
    if not args.var then
        MCMWarn(0, "MCM.Store.Set: var is required")
        return false
    end

    return SettingsService.Set(args.modUUID, args.var, args.value)
end

--- Implementation: Get all stored values for a mod
---@param args MCMStoreGetAllImplArgs
---@return table<string, StorageValue>
local function Store_GetAll_Impl(args)
    local storage = resolveStorageType(args.storage, "MCM.Store.GetAll")
    return SettingsService.GetAllForStorageType(args.modUUID, storage)
end

--- Create the Store API methods
---@param originalModUUID string The UUID of the mod that will receive these methods
---@return table StoreAPI The table containing Store API methods
function MCMAPIImplementations.createStoreAPI(originalModUUID)
    ---@type table<string, any>
    local StoreAPI = {}

    --- Register a variable for persistence
    ---@param varName string The variable name
    ---@param options? MCMStoreRegisterOptions The options for the variable
    ---@return boolean success True if the variable was registered successfully
    function StoreAPI.RegisterVar(varName, options)
        return Store_RegisterVar_Impl(varName, options, originalModUUID)
    end

    --- Get a stored value
    ---@param varOrArgs string|MCMStoreGetArgs The variable name, or an argument table
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return StorageValue value The stored value, or the registered default if not set
    StoreAPI.Get = function(varOrArgs, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(Store_Get_Impl, { "var", "modUUID" }, { modUUID = originalModUUID })(
            varOrArgs,
            modUUID
        )
    end

    --- Set a stored value
    ---@param varOrArgs string|MCMStoreSetArgs The variable name, or an argument table
    ---@param value? StorageValue The value to set
    ---@param modUUID? string Optional mod UUID, defaults to current mod
    ---@return boolean success True if the value was set successfully
    StoreAPI.Set = function(varOrArgs, value, modUUID)
        return MCMAPIUtils.WithFlexibleArgs(
            Store_Set_Impl,
            { "var", "value", "modUUID" },
            { modUUID = originalModUUID }
        )(varOrArgs, value, modUUID)
    end

    --- Get all stored values for this mod
    ---@param modUUIDOrArgs? string|MCMStoreGetAllArgs Optional mod UUID or argument table
    ---@return table<string, any> values All stored key-value pairs
    StoreAPI.GetAll = function(modUUIDOrArgs)
        return MCMAPIUtils.WithFlexibleArgs(Store_GetAll_Impl, { "modUUID" }, { modUUID = originalModUUID })(
            modUUIDOrArgs
        )
    end

    return StoreAPI
end

return MCMAPIImplementations
