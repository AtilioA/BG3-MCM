-- Handles the creation and injection of the MCM table into mod tables

---@class MCMAPIMethodsModule
---@field createMCMAPIMethods fun(originalModUUID: string, modTable?: table<string, any>): table<string, any>
---@type MCMAPIMethodsModule
local MCMAPIMethods = Ext.Require("Shared/Helpers/MCM/GlobalTable/MCMAPIMethods.lua")

---@class MetatableInjectionModule
---@field initializeReverseLookupTable fun(lookupTable: table<string, string>)
---@field getModTableForUUID fun(modUUID: GUIDSTRING): table<string, any>|nil, string|nil
---@field setupModsMetatable fun()
---@type MetatableInjectionModule|nil
local MetatableInjection = nil

-- Ensure that the mod's MCM table exists and attach common functions.
---@param modTable table<string, any> The mod table to inject the MCM table into
---@param originalModUUID GUIDSTRING The UUID of the mod
---@return table<string, any> MCMInstance The injected MCM table
local function injectSharedMCMTable(modTable, originalModUUID)
    ---@cast modTable table<string, table<string, any>>
    if not modTable.MCM or table.isEmpty(modTable.MCM) then modTable.MCM = {} end

    local MCMInstance = MCMAPIMethods.createMCMAPIMethods(originalModUUID)

    -- Apply the methods to the mod's MCM table
    for key, value in pairs(MCMInstance) do
        modTable.MCM[key] = value
    end

    return modTable.MCM
end

-- Expose MCM API methods in the BG3MCM global table
---@param mcmTable table<string, any> The MCM table with API methods to expose
local function exposeMCMInGlobals(mcmTable)
    ---@type table<string, any>|nil
    local mods = _G.Mods
    if not mods then return end
    ---@type table<string, any>|nil
    local mcmGlobals = mods.BG3MCM
    if not mcmGlobals then return end

    -- Copy all MCM API methods to Mods.BG3MCM
    for key, value in pairs(mcmTable) do
        if type(value) == "function" then mcmGlobals[key] = value end
    end

    -- Handle nested tables like MCM.List, MCM.EventButton, etc.
    ---@param source table<string, any>
    ---@param target table<string, any>
    local function copyNestedTables(source, target)
        for k, v in pairs(source) do
            if type(v) == "table" and not target[k] then
                target[k] = {}
                copyNestedTables(v, target[k])
            elseif type(v) == "function" and not target[k] then
                target[k] = v
            end
        end
    end

    copyNestedTables(mcmTable, mcmGlobals)
end

--- Load the MetatableInjection module on first use.
---@return MetatableInjectionModule
local function loadMetatableInjection()
    if not MetatableInjection then
        MetatableInjection = Ext.Require("Shared/Helpers/MCM/GlobalTable/MetatableInjection.lua")
    end
    return assert(MetatableInjection)
end

-- Main function to inject MCM into the mod table
---@param originalModUUID GUIDSTRING The UUID of the mod to inject MCM into
local function injectMCMToModTable(originalModUUID)
    -- Ensure MetatableInjection is loaded
    local metatableInjection = loadMetatableInjection()

    if MCMPrinter:IsEnabled("print", 2) then
        local modData = Ext.Mod.GetMod(originalModUUID)
        local modName = (modData and modData.Info and modData.Info.Name) or "Unknown"
        MCMPrint(2, "Injecting MCM to mod table for modUUID: %s (%s)", originalModUUID, modName)
    end

    local modTable, modTableName = metatableInjection.getModTableForUUID(originalModUUID)
    if not modTable then return end

    MCMPrint(2, "Mod table name: %s", modTableName)
    local MCMInstance = injectSharedMCMTable(modTable, originalModUUID)
    MCMAPIMethods.createMCMAPIMethods(originalModUUID, modTable)

    modTable.MCM = MCMInstance

    MCMSuccess(1, "Successfully injected MCM to mod table for modUUID: %s", originalModUUID)
end

-- Initialize the MCM table injection system
function Initialize()
    -- Ensure MetatableInjection is loaded
    local metatableInjection = loadMetatableInjection()

    -- Expose the BG3MCM API in the global table as well for console purposes
    local bg3mcmInstance = MCMAPIMethods.createMCMAPIMethods(ModuleUUID)
    exposeMCMInGlobals(bg3mcmInstance)

    -- Initialize the reverse lookup table with existing Config.json files
    metatableInjection.initializeReverseLookupTable(ModUUIDToModTableName)

    -- Set up the metatable to handle future additions to Mods and possible MCM injection
    metatableInjection.setupModsMetatable()

    MCMPrint(1, "MCM Table Injector initialized successfully")
end

-- Public API
local TableInjector = {
    injectSharedMCMTable = injectSharedMCMTable,
    injectMCMToModTable = injectMCMToModTable,
    Initialize = Initialize,
}

return TableInjector
