local RX = {
    BehaviorSubject = Ext.Require("Lib/reactivex/subjects/behaviorsubject.lua"),
}

---@alias EventButtonRegistryEntry { eventButtonCallback: function, disabled: boolean, disabledTooltip: string }

---@class EventButtonRegistry
---@field Registry table<string, table<string, EventButtonRegistryEntry>|nil>
---@field Widgets table<string, table<string, table>>
EventButtonRegistry = {
    ---@type table<string, table<string, EventButtonRegistryEntry>|nil>
    Registry = {},
    ---@type table<string, table<string, table>>
    Widgets = {},
}

-- BehaviorSubject to emit registry changes.
---@type BehaviorSubject
local subject = RX.BehaviorSubject.Create(EventButtonRegistry.Registry)

--- Register a callback for an event button.
---@param modUUID string The mod's UUID.
---@param settingId string The event button setting ID.
---@param callback function The callback to execute.
---@return boolean success
function EventButtonRegistry.RegisterCallback(modUUID, settingId, callback)
    if not modUUID or not settingId or type(callback) ~= "function" then
        MCMWarn(0, "Invalid parameters to EventButtonRegistry.RegisterCallback.")
        return false
    end

    local modRegistry = EventButtonRegistry.Registry[modUUID]
    if not modRegistry then
        modRegistry = {}
        EventButtonRegistry.Registry[modUUID] = modRegistry
    end
    modRegistry[settingId] = { eventButtonCallback = callback }

    subject:OnNext(EventButtonRegistry.Registry)
    return true
end

--- Unregister a callback for an event button.
---@param modUUID string The mod's UUID.
---@param settingId string The event button setting ID.
---@return boolean success
function EventButtonRegistry.UnregisterCallback(modUUID, settingId)
    local modRegistry = EventButtonRegistry.Registry[modUUID]
    if modRegistry and modRegistry[settingId] then
        modRegistry[settingId] = nil
        subject:OnNext(EventButtonRegistry.Registry)
        return true
    end
    return false
end

--- Get the BehaviorSubject for registry updates.
---@return BehaviorSubject
function EventButtonRegistry.GetSubject()
    return subject
end

--- Get current registry table.
---@return table<string, table<string, EventButtonRegistryEntry>|nil>
function EventButtonRegistry.GetRegistry()
    return EventButtonRegistry.Registry
end

--- Set the disabled state of an event button
---@param modUUID string The mod's UUID
---@param settingId string The event button setting ID
---@param disabled boolean Whether the button should be disabled
---@param tooltipText? string Optional tooltip text to show when disabled (only used when disabling)
---@return boolean success True if the state was updated
function EventButtonRegistry.SetDisabled(modUUID, settingId, disabled, tooltipText)
    if not modUUID or not settingId then
        MCMWarn(0, "Invalid parameters to EventButtonRegistry.SetDisabled")
        return false
    end

    -- Ensure the mod and setting exist in the registry
    local modRegistry = EventButtonRegistry.Registry[modUUID]
    if not modRegistry or not modRegistry[settingId] then
        MCMWarn(0, "Button not found: mod='%s', setting='%s'", modUUID, settingId)
        return false
    end

    if tooltipText ~= nil and type(tooltipText) ~= "string" then
        MCMWarn(0, "Invalid tooltip for EventButtonRegistry.SetDisabled; expected a string or nil")
        tooltipText = nil
    end

    -- Update disabled state and tooltip
    local entry = modRegistry[settingId]
    entry.disabled = disabled

    if disabled then
        -- When disabling, store the current tooltip if not already stored
        if tooltipText ~= nil then
            entry.disabledTooltip = tooltipText
        elseif entry.disabledTooltip == nil then
            entry.disabledTooltip = ""
        end
    else
        -- When re-enabling, clear the disabled tooltip to restore the original
        entry.disabledTooltip = nil
    end

    -- Notify subscribers of the change
    subject:OnNext(EventButtonRegistry.Registry)
    return true
end

--- Check if an event button is disabled
---@param modUUID string The mod's UUID
---@param settingId string The event button setting ID
---@return boolean|nil isDisabled True if disabled, false if enabled, nil if not found
function EventButtonRegistry.IsDisabled(modUUID, settingId)
    if not modUUID or not settingId then
        MCMWarn(0, "Invalid parameters to EventButtonRegistry.IsDisabled")
        return nil
    end

    local modRegistry = EventButtonRegistry.Registry[modUUID]
    if modRegistry and modRegistry[settingId] then return modRegistry[settingId].disabled == true end
    return nil
end

--- Get a widget by mod UUID and setting ID
---@param modUUID string
---@param settingId string
---@return table|nil widget
function EventButtonRegistry.GetWidget(modUUID, settingId)
    if not EventButtonRegistry.Widgets[modUUID] then return nil end
    return EventButtonRegistry.Widgets[modUUID][settingId]
end

--- Set a widget reference for a specific button
---@param modUUID string
---@param settingId string
---@param widget table The widget to store
function EventButtonRegistry.SetWidget(modUUID, settingId, widget)
    if not modUUID or not settingId or not widget then return end

    if not EventButtonRegistry.Widgets[modUUID] then EventButtonRegistry.Widgets[modUUID] = {} end
    EventButtonRegistry.Widgets[modUUID][settingId] = widget
end

--- Remove a widget reference
---@param modUUID string
---@param settingId string
---@param widget table
function EventButtonRegistry.RemoveWidget(modUUID, settingId, widget)
    if EventButtonRegistry.Widgets[modUUID] and EventButtonRegistry.Widgets[modUUID][settingId] == widget then
        EventButtonRegistry.Widgets[modUUID][settingId] = nil
    end
end

--- Show feedback for an event button
---@param modUUID string
---@param settingId string
---@param message string
---@param feedbackType? string The type of feedback ("success", "error", "info", "warning"). Defaults to "info".
---@param durationInMs? number How long to display the feedback in milliseconds. Defaults to 5000ms.
---@return boolean success
function EventButtonRegistry.ShowFeedback(modUUID, settingId, message, feedbackType, durationInMs)
    if not modUUID or not settingId or not message then return false end
    if not feedbackType then feedbackType = "info" end
    if not durationInMs then durationInMs = ClientGlobals.MCM_EVENT_BUTTON_FEEDBACK_DURATION end

    local widget = EventButtonRegistry.GetWidget(modUUID, settingId)

    if not widget then
        MCMWarn(0, "Widget not found for mod='%s', setting='%s'", modUUID, settingId)
        return false
    end

    -- Call the UpdateFeedback method on the widget with all parameters
    if widget.UpdateFeedback then
        widget:UpdateFeedback(message, feedbackType, durationInMs)
        return true
    end

    return false
end

return EventButtonRegistry
