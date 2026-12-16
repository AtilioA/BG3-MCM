---@class MCMPrinterInstance : Printer
---@field LogLevels table<string, boolean>
---@field PrintDeprecations boolean
---@field UpdateLogLevels fun(self: MCMPrinterInstance)

---@type MCMPrinterInstance
MCMPrinter = Printer:New({
    Prefix = "Mod Configuration Menu",
    ApplyColor = true,
    DebugLevel = Config:GetCurrentDebugLevel(),
    LogLevels = {
        print = true,
        debug = false,
        info = false,
        warn = true,
        success = true,
    },
    PrintDeprecations = false,
}) --[[@as MCMPrinterInstance]]

local CHANNELS = Printer.Channels

-- Update the log levels and the cached deprecation switch when the settings change
function MCMPrinter:UpdateLogLevels()
    if not MCMAPI then return end
    self.LogLevels = {
        print = MCMAPI:GetSettingValue("log_level_print", ModuleUUID) ~= false, -- Enabled by default (opt-out)
        debug = MCMAPI:GetSettingValue("log_level_debug", ModuleUUID) == true, -- Disabled by default (opt-in)
        info = MCMAPI:GetSettingValue("log_level_info", ModuleUUID) == true,
        warn = MCMAPI:GetSettingValue("log_level_warn", ModuleUUID) ~= false,
        success = MCMAPI:GetSettingValue("log_level_success", ModuleUUID) ~= false,
    }
    self.PrintDeprecations = MCMAPI:GetSettingValue("print_deprecation_warnings", ModuleUUID) == true
        and Ext.Debug.IsDeveloperMode()
end

--- Whether a message of this kind and level would print. Use it to guard expensive log arguments.
---@param kind "print"|"debug"|"info"|"warn"|"success"|"deprecation"
---@param level? integer
---@return boolean
function MCMPrinter:IsEnabled(kind, level)
    if kind == "deprecation" then return self.PrintDeprecations == true and (level or 0) <= self.DebugLevel end
    return self.LogLevels[kind] == true and (level or 0) <= self.DebugLevel
end

-- Update the Printer debug level when the setting is changed, since the value is only used during the object's creation
Ext.ModEvents["BG3MCM"][EventChannels.MCM_INTERNAL_SETTING_SAVED]:Subscribe(function(payload)
    if not payload or payload.modUUID ~= ModuleUUID or not payload.settingId then return end

    if payload.settingId == "debug_level" then
        MCMPrint(0, "Setting debug level to %s", payload.value)
        MCMPrinter.DebugLevel = payload.value
        ---@type table<string, any>
        local config = Config:getCfg()
        ---@type table<string, any>
        local debugConfig = config.DEBUG
        debugConfig.level = payload.value
        Config:SaveCurrentConfig()
    elseif payload.settingId:find("^log_level_") or payload.settingId == "print_deprecation_warnings" then
        MCMPrinter:UpdateLogLevels()
    end
end)

--- Prints when the `print` log level is on and `debugLevel` is within the debug level.
---@param debugLevel? integer
---@param ... any
function MCMPrint(debugLevel, ...)
    if not MCMPrinter.LogLevels.print or (debugLevel or 0) > MCMPrinter.DebugLevel then return end
    MCMPrinter:Emit(CHANNELS.print, debugLevel, ...)
end

--- Prints in gray when the `info` log level is on.
---@param debugLevel integer Debug level for the message
---@param ... any Message parts to print
function MCMInfo(debugLevel, ...)
    if not MCMPrinter.LogLevels.info or (debugLevel or 0) > MCMPrinter.DebugLevel then return end
    MCMPrinter:Emit(CHANNELS.info, debugLevel, ...)
end

--- Prints in green when the `success` log level is on.
---@param debugLevel? integer
---@param ... any
function MCMSuccess(debugLevel, ...)
    if not MCMPrinter.LogLevels.success or (debugLevel or 0) > MCMPrinter.DebugLevel then return end
    MCMPrinter:Emit(CHANNELS.success, debugLevel, ...)
end

--- Prints a debug line when the `debug` log level is on.
---@param debugLevel? integer
---@param ... any
function MCMDebug(debugLevel, ...)
    if not MCMPrinter.LogLevels.debug or (debugLevel or 0) > MCMPrinter.DebugLevel then return end
    MCMPrinter:Emit(CHANNELS.debug, debugLevel, ...)
end

--- Prints a deprecation warning when the setting and developer mode are both on.
---@param debugLevel? integer
---@param ... any
function MCMDeprecation(debugLevel, ...)
    if not MCMPrinter.PrintDeprecations or (debugLevel or 0) > MCMPrinter.DebugLevel then return end
    MCMPrinter:Emit(CHANNELS.deprecation, debugLevel, ...)
end

--- Prints a warning when the `warn` log level is on.
---@param debugLevel? integer
---@param ... any
function MCMWarn(debugLevel, ...)
    if not MCMPrinter.LogLevels.warn or (debugLevel or 0) > MCMPrinter.DebugLevel then return end
    MCMPrinter:Emit(CHANNELS.warn, debugLevel, ...)
end

--- Prints an error. Log level settings do not hide errors.
---@param debugLevel? integer
---@param ... any
function MCMError(debugLevel, ...)
    -- Errors are always shown regardless of log level settings
    MCMPrinter:PrintError(debugLevel, ...)
end

--- Dumps `info` when the `debug` log level is on.
---@param debugLevel integer
---@param info any
---@param useOptions? boolean
---@param includeTime? boolean
function MCMDump(debugLevel, info, useOptions, includeTime)
    if not MCMPrinter.LogLevels.debug then return end
    MCMPrinter:Dump(debugLevel or 1, info, useOptions, includeTime)
end

--- Prints each array element when the `debug` log level is on.
---@param debugLevel integer
---@param array table
---@param arrayName? string
function MCMDumpArray(debugLevel, array, arrayName)
    if not MCMPrinter.LogLevels.debug then return end
    MCMPrinter:DumpArray(debugLevel or 1, array, arrayName)
end
