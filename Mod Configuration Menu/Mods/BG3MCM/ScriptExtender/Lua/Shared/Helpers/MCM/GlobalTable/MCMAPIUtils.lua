local MCMAPIUtils = {}

-- Shared state for deprecation warnings
---@type table<string, table<string, boolean>>
local warnedDeprecation = {}

--- Helper function to show a deprecation warning once per mod and method
---@param modUUID string The UUID of the mod showing the warning
---@param methodName string The name of the deprecated method
---@param message string The deprecation message
function MCMAPIUtils.WarnOnce(modUUID, methodName, message)
    ---@type table<string, boolean>|nil
    local modWarnings = warnedDeprecation[modUUID]
    if not modWarnings then
        modWarnings = {}
        warnedDeprecation[modUUID] = modWarnings
    end
    if not modWarnings[methodName] then
        if MCMPrinter:IsEnabled("deprecation", 1) then
            local mod = Ext.Mod.GetMod(modUUID)
            local modName = (mod and mod.Info and mod.Info.Name) or modUUID
            MCMDeprecation(1, "%s: %s", modName, message)
        end
        modWarnings[methodName] = true
    end
end

--- Return the provided UUID, or the default when none was provided.
---@param providedUUID string|nil
---@param defaultUUID string|nil
---@return string|nil
function MCMAPIUtils.EnsureModUUID(providedUUID, defaultUUID)
    return providedUUID or defaultUUID
end

--- Normalize arguments for hybrid (table or positional) APIs.
--- Detects whether the first argument is a named table or positional arguments,
--- and returns a normalized table with all parameters properly mapped.
---@param arg1 any First argument (either a table or first positional value)
---@param positionalNames string[] List of parameter names in positional order
---@param defaults? table<string, any> Default values for optional parameters
---@param ... any Additional positional arguments
---@return table<string, any> args Normalized argument table with all parameters
function MCMAPIUtils.NormalizeArgs(arg1, positionalNames, defaults, ...)
    -- Check if arg1 is a named table (non-array table or empty table)
    if type(arg1) == "table" and (#arg1 == 0 or next(arg1, #arg1) ~= nil) then
        ---@cast arg1 table<string, any>
        ---@type table<string, any>
        local args = {}
        -- Apply defaults first
        for k, v in pairs(defaults or {}) do
            if arg1[k] ~= nil then
                args[k] = arg1[k]
            else
                args[k] = v
            end
        end
        -- Override with provided values
        for k, v in pairs(arg1) do
            args[k] = v
        end
        return args
    end

    -- Handle positional arguments
    local values = { arg1, ... }
    ---@type table<string, any>
    local args = {}
    for i, name in ipairs(positionalNames) do
        args[name] = values[i]
    end
    -- Apply defaults for missing values
    for k, v in pairs(defaults or {}) do
        if args[k] == nil then args[k] = v end
    end
    return args
end

--- Create a flexible wrapper function that accepts both table and positional arguments.
--- The returned function will automatically normalize arguments before calling the implementation.
---@param fn function The implementation function that expects a single table argument
---@param positionalNames string[] List of parameter names in positional order
---@param defaults? table<string, any> Default values for optional parameters
---@return function wrapper A wrapper function that accepts flexible arguments
function MCMAPIUtils.WithFlexibleArgs(fn, positionalNames, defaults)
    return function(arg1, ...)
        local args = MCMAPIUtils.NormalizeArgs(arg1, positionalNames, defaults, ...)
        return fn(args)
    end
end

return MCMAPIUtils
