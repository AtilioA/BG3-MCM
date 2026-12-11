------------------------------------------------------------
-- VisibilityManager module
-- Handles UI element visibility using VisibleIf definitions from blueprints.
------------------------------------------------------------

VisibilityManager = {}
VisibilityManager.__index = VisibilityManager

-- Internal table mapping modUUID to a table of UI elements and their condition groups.
---@type table<string, table<table, VisibleIfConditionGroup|string>>
VisibilityManager.registered = {}

--- Registers a UI element with its associated visibility condition group.
--- Immediately evaluates and sets the initial visibility.
--- @param modUUID string The mod's unique identifier.
--- @param uiElement table The UI element to control visibility.
--- @param conditionGroup VisibleIfConditionGroup|string The VisibleIf group; "" means no condition.
function VisibilityManager.registerCondition(modUUID, uiElement, conditionGroup)
    if not modUUID or not uiElement or not conditionGroup then
        MCMWarn(0, "Failed to register visibility condition: missing modUUID, UI element, or condition group.")
        return
    end

    VisibilityManager.registered[modUUID] = VisibilityManager.registered[modUUID] or {}
    VisibilityManager.registered[modUUID][uiElement] = conditionGroup

    -- Evaluate and apply the initial visibility.
    uiElement.Visible = VisibilityManager.evaluateGroup(modUUID, conditionGroup)
end

--- Returns the name and author of a mod, falling back to its UUID when the mod is not loaded.
--- @param modUUID string The mod's unique identifier.
--- @return string modName
--- @return string modAuthor
local function getModNameAndAuthor(modUUID)
    local mod = Ext.Mod.GetMod(modUUID)
    if not mod or not mod.Info then return modUUID, modUUID end
    return mod.Info.Name or modUUID, mod.Info.Author or modUUID
end

--- Evaluates an entire group of conditions for a mod.
--- Caches mod info for all conditions in the group.
--- @param modUUID string The mod's unique identifier.
--- @param conditionGroup VisibleIfConditionGroup|string The VisibleIf group; "" means no condition.
--- @return boolean True if the conditions pass (combined per LogicalOperator), false otherwise.
function VisibilityManager.evaluateGroup(modUUID, conditionGroup)
    local modName, modAuthor = getModNameAndAuthor(modUUID)

    local logicalOp = conditionGroup.LogicalOperator or "and"
    local conditions = conditionGroup.Conditions
    if not conditions or type(conditions) ~= "table" or #conditions == 0 then
        -- No conditions provided means no restrictions; default to visible.
        return true
    end

    if logicalOp == "and" then
        for _, cond in ipairs(conditions) do
            if not VisibilityManager.evaluateConditionWithInfo(modName, modAuthor, modUUID, cond) then return false end
        end
        return true
    elseif logicalOp == "or" then
        for _, cond in ipairs(conditions) do
            if VisibilityManager.evaluateConditionWithInfo(modName, modAuthor, modUUID, cond) then return true end
        end
        return false
    else
        MCMWarn(0, "Unknown logical operator '%s' for mod '%s'. Please contact %s.", logicalOp, modName, modAuthor)
        return false
    end
end

--- Evaluates a single condition for a mod using cached mod info.
---@type table<string, fun(a: number, b: number): boolean>
local NUMERIC_COMPARISONS = {
    [">"] = function(a, b)
        return a > b
    end,
    ["<"] = function(a, b)
        return a < b
    end,
    [">="] = function(a, b)
        return a >= b
    end,
    ["<="] = function(a, b)
        return a <= b
    end,
}

--- @param modName string The mod's name.
--- @param modAuthor string The mod author's name.
--- @param modUUID string The mod's unique identifier.
--- @param cond VisibleIfCondition A condition object with 'SettingId', 'Operator', and 'ExpectedValue'.
--- @return boolean True if the condition passes, false otherwise.
function VisibilityManager.evaluateConditionWithInfo(modName, modAuthor, modUUID, cond)
    local currentValue = MCMRendering.GetClientStateValue(cond.SettingId, modUUID)
    if currentValue == nil then
        MCMWarn(
            0,
            "Missing value for setting '%s' required for visibility condition in mod '%s'. Please contact %s.",
            cond.SettingId,
            modName,
            modAuthor
        )
        return false
    end

    local op = cond.Operator
    if op == "==" or op == "!=" then
        local isEqual = tostring(currentValue) == tostring(cond.ExpectedValue)
        if op == "==" then return isEqual end
        return not isEqual
    end

    ---@type (fun(a: number, b: number): boolean)|nil
    local numericCompare = NUMERIC_COMPARISONS[op]
    if numericCompare then
        local numCurrent = tonumber(currentValue)
        local numExpected = tonumber(cond.ExpectedValue)
        if numCurrent == nil or numExpected == nil then
            MCMWarn(
                0,
                "Non-numeric value encountered for numeric comparison in setting '%s' in mod '%s'. Please contact %s.",
                cond.SettingId,
                modName,
                modAuthor
            )
            return false
        end
        return numericCompare(numCurrent, numExpected)
    end

    MCMWarn(
        0,
        "Invalid comparison operator: '"
            .. op
            .. "' for mod '"
            .. modName
            .. "' in setting '"
            .. cond.SettingId
            .. "'. Please contact "
            .. modAuthor
            .. "."
    )
    return false
end

--- Handles a setting update event by re-evaluating all registered UI elements that depend on the updated setting.
--- @param modUUID string The mod's unique identifier.
--- @param settingId string The ID of the setting that was updated.
--- @param _value any The new value (evaluation still uses MCMRendering to fetch the current value).
function VisibilityManager.handleSettingUpdate(modUUID, settingId, _value)
    --- Defer evaluation by one tick to ensure MCMRendering is up-to-date.
    VCTimer:OnTicks(1, function()
        local modElements = VisibilityManager.registered[modUUID]
        if not modElements then return end

        for uiElement, conditionGroup in pairs(modElements) do
            ---@type boolean
            local shouldReevaluate = false
            for _, cond in ipairs(conditionGroup.Conditions or {}) do
                if cond.SettingId == settingId then
                    shouldReevaluate = true
                    break
                end
            end

            if shouldReevaluate then
                local newVisibility = VisibilityManager.evaluateGroup(modUUID, conditionGroup)
                if uiElement.Visible ~= newVisibility then uiElement.Visible = newVisibility end
            end
        end
    end)
end

-- Subscribe to setting update events.
ModEventManager:Subscribe(EventChannels.MCM_INTERNAL_SETTING_SAVED, function(payload)
    ---@type string
    local modUUID = payload.modUUID
    ---@type string
    local settingId = payload.settingId
    ---@type MCMSettingValue
    local newValue = payload.value
    VisibilityManager.handleSettingUpdate(modUUID, settingId, newValue)
end)

return VisibilityManager
