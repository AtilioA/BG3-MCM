-- Handles the metatable setup for the Mods table to listen for new mods being added

local TableInjector = Ext.Require("Shared/Helpers/MCM/GlobalTable/TableInjector.lua")

local DEBUG_LEVEL_DETAIL = 3

-- Reverse lookup table for ModuleUUID to modTable
---@type table<string, string>
ModUUIDToModTableName = {}

-- Utility function to populate the reverse lookup table from already-loaded Mods
---@param lookupTable table<string, string>
local function initializeReverseLookupTable(lookupTable)
    for modTableName, modTable in pairs(Mods) do
        if type(modTable) == "table" and modTable.ModuleUUID then lookupTable[modTable.ModuleUUID] = modTableName end
    end
end

-- Utility function to get ModTable name by ModuleUUID using reverse lookup
---@param modUUID GUIDSTRING The UUID of the mod
---@return string|nil ModTable - The ModTable key string in the Mods table for the given modUUID
local function getModTableNameByUUID(modUUID)
    local cached = ModUUIDToModTableName[modUUID]
    if cached ~= nil then return cached end

    local mod = Ext.Mod.GetMod(modUUID)
    if not mod or not mod.Info or not mod.Info.Directory then return nil end

    local scriptExtenderConfigPath = string.format("Mods/%s/ScriptExtender/Config.json", mod.Info.Directory)
    local config = Ext.IO.LoadFile(scriptExtenderConfigPath, "data")
    if not config then
        MCMWarn(DEBUG_LEVEL_DETAIL, "No config for %s at %s", mod.Info.Name, scriptExtenderConfigPath)
        return nil
    end

    local modConfig = Ext.Json.Parse(config)
    if type(modConfig) == "table" and modConfig.ModTable then
        ModUUIDToModTableName[modUUID] = modConfig.ModTable
        return modConfig.ModTable
    end
    return nil
end

-- Helper: Get and validate the mod table for a given modUUID.
---@param modUUID GUIDSTRING The UUID of the mod
---@return table<string, any>|nil modTable The mod table or nil if not found
---@return string|nil modTableName The name of the mod table or nil if not found
local function getModTableForUUID(modUUID)
    local modTableName = getModTableNameByUUID(modUUID)
    if not modTableName then
        MCMWarn(1, "Unable to find ModTable name for modUUID: %s", modUUID)
        return nil
    end

    local modTable = Mods[modTableName]
    if not modTable then
        MCMWarn(2, "Mod table not found for modTableName: %s", modTableName)
        return nil
    end
    return modTable, modTableName
end

-- Set up the metatable for the Mods table so that we can listen for new mods being added
local function setupModsMetatable()
    -- Define a custom __newindex function to listen for new entries in the Mods table
    local modsMetatable = {
        __newindex = function(table, key, value)
            ---@cast value table<string, any>
            MCMDebug(2, "New mod being added to Mods table: %s", key)

            -- Set the new key-value pair in the table as normal
            rawset(table, key, value)

            if value.ModuleUUID then
                -- Update the reverse lookup table
                ModUUIDToModTableName[value.ModuleUUID] = key
                if MCMPrinter:IsEnabled("print", 2) then
                    local mod = Ext.Mod.GetMod(value.ModuleUUID)
                    local modName = (mod and mod.Info and mod.Info.Name) or value.ModuleUUID
                    MCMPrint(2, "Added to reverse lookup: %s -> %s (%s)", value.ModuleUUID, key, modName)
                end

                -- Inject MCM for all mods and always inject the NotificationManager.
                TableInjector.injectMCMToModTable(value.ModuleUUID)
                NotificationManager:InjectNotificationManagerToModTable(value.ModuleUUID)
            else
                MCMWarn(0, "Unexpected: mod '%s' does not have a ModuleUUID.", key)
            end
        end,
    }

    TableInjector.injectMCMToModTable(ModuleUUID)

    if not getmetatable(Mods) then
        setmetatable(Mods, modsMetatable)
        MCMPrint(1, "Metatable for Mods table has been set.")
    else
        MCMWarn(2, "Mods table already has a metatable. Skipping metatable assignment.")
    end
end

-- Public API
local MetatableInjection = {
    initializeReverseLookupTable = initializeReverseLookupTable,
    getModTableNameByUUID = getModTableNameByUUID,
    getModTableForUUID = getModTableForUUID,
    setupModsMetatable = setupModsMetatable,
}

return MetatableInjection
