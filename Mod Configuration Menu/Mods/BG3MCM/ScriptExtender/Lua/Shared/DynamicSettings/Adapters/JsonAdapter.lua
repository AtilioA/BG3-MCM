-- 'Internal' file handler
-- Handles the I/O for a single specific file.

local DEFAULT_FILE_NAME = "dynamic_settings.json"

---@class SettingsFile
---@field ModuleUUID string
---@field FileName string
---@field FilePath string
---@field Data table<string, StorageValue>
---@field Loaded boolean
---@field Unreadable boolean The file failed to parse; MCM keeps it unchanged and refuses writes
---@field new fun(self: SettingsFile, moduleUUID: string, fileName: string): SettingsFile
---@field _generatePath fun(self: SettingsFile): string
---@field Load fun(self: SettingsFile)
---@field Get fun(self: SettingsFile, key: string): StorageValue
---@field Set fun(self: SettingsFile, key: string, value: StorageValue): boolean
SettingsFile = {}
SettingsFile.__index = SettingsFile

---@param moduleUUID string
---@param fileName string File name inside the mod's Store directory
---@return SettingsFile
function SettingsFile:new(moduleUUID, fileName)
    local o = _MetaClass.New(self, {})
    o.ModuleUUID = moduleUUID
    o.FileName = fileName
    o.Data = {}
    o.Loaded = false
    o.Unreadable = false
    o.FilePath = o:_generatePath()
    return o
end

---Generates a file path based on the mod's directory.
function SettingsFile:_generatePath()
    ---@type Module|nil
    local modInfo = Ext.Mod.GetMod(self.ModuleUUID)
    local mcmDirectory = assert(Ext.Mod.GetMod(ModuleUUID)).Info.Directory
    local directory = "UnknownDirectory"
    if modInfo then
        directory = modInfo.Info.Directory
    else
        MCMWarn(0, "JsonAdapter: No mod info found for UUID: %s", self.ModuleUUID)
    end

    -- REFACTOR: allow proper Profile integration
    return string.format("%s/Profiles/Default/%s/%s", mcmDirectory, directory, self.FileName)
end

--- Loads the file from disk if not already loaded.
function SettingsFile:Load()
    if self.Loaded then return end

    ---@type string|nil
    local content = Ext.IO.LoadFile(self.FilePath)
    if content and content ~= "" then
        -- Expects Ext.Json.Parse to throw on a corrupt settings file; the warning below reports it.
        local ok, parsed = pcall(Ext.Json.Parse, content)
        if ok and type(parsed) == "table" then
            self.Data = parsed
        else
            MCMWarn(
                0,
                "JsonAdapter: Failed to parse JSON for: %s. MCM keeps the file unchanged and does not save values to it. Repair or delete the file, then reload.",
                self.FilePath
            )
            self.Unreadable = true
        end
    end
    self.Loaded = true
end

--- Get a value from the settings file, loading it first if needed.
---@param key string
---@return StorageValue
function SettingsFile:Get(key)
    self:Load()
    return self.Data[key]
end

--- Set a value in the settings file and save it.
---@param key string
---@param value StorageValue
---@return boolean saved False when the file is unreadable or the write fails; the value is then not kept
function SettingsFile:Set(key, value)
    self:Load()
    if self.Unreadable then
        MCMDebug(1, "JsonAdapter: Not saving '%s' to unreadable file: %s", key, self.FilePath)
        return false
    end
    local previous = self.Data[key]
    self.Data[key] = value
    if not Ext.IO.SaveFile(self.FilePath, Ext.Json.Stringify(self.Data)) then
        self.Data[key] = previous
        MCMWarn(0, "JsonAdapter: Could not write '%s' to: %s. MCM keeps the previous value.", key, self.FilePath)
        return false
    end
    return true
end

-- =============================================================================
-- The Adapter implementation
-- Manages multiple file handlers, keyed by UUID and file name.
-- =============================================================================

local IStorageAdapter = Ext.Require("Shared/DynamicSettings/Adapters/IStorageAdapter.lua")
Ext.Require("Shared/DynamicSettings/Services/StorageSyncService.lua")

---@class JsonStorageManager : IStorageAdapter
JsonStorageManager = {}
setmetatable(JsonStorageManager, { __index = IStorageAdapter })
JsonStorageManager.__index = JsonStorageManager
---@type table<string, table<string, SettingsFile>>
JsonStorageManager._cache = {}
---@type table<string, table<string, string>>
JsonStorageManager._fileNames = {}

-- Default configuration for JSON storage
JsonStorageManager.DEFAULTS = {
    Server = true,
    Client = true,
    WriteableOnServer = true,
    WriteableOnClient = true,
    Persistent = true,
    SyncToClient = true,
    SyncToServer = false,
}

---Internal helper to retrieve or create the file handler for a UUID and file name
---@param uuid string
---@param fileName string
---@return SettingsFile
function JsonStorageManager:_getFileHandler(uuid, fileName)
    self._cache[uuid] = self._cache[uuid] or {}
    if not self._cache[uuid][fileName] then self._cache[uuid][fileName] = SettingsFile:new(uuid, fileName) end
    return self._cache[uuid][fileName]
end

--- File that holds a variable: the registered file name, or dynamic_settings.json.
---@param moduleUUID string
---@param key string
---@return string fileName
function JsonStorageManager:_resolveFileName(moduleUUID, key)
    ---@type table<string, string>|nil
    local byMod = self._fileNames[moduleUUID]
    if byMod then
        ---@type string|nil
        local fileName = byMod[key]
        if fileName then return fileName end
    end
    return DEFAULT_FILE_NAME
end

--- Record the file that holds a variable. Re-registering with a different file name is rejected and keeps the first file.
---@param key string
---@param moduleUUID string
---@param storageConfig? StorageConfig `fileName` selects a file in the mod's Store directory
---@return boolean success
---@return string? message
function JsonStorageManager:EnsureRegistered(key, moduleUUID, storageConfig)
    local fileName = DEFAULT_FILE_NAME
    if storageConfig and storageConfig.fileName then fileName = storageConfig.fileName end
    -- Same rules as profile names (ProfileManager)
    ---@type boolean, string|nil
    local valid, reason
    if type(fileName) == "string" then
        valid, reason = PathValidator:IsValidPathComponent(fileName)
    else
        valid, reason = false, "must be a string"
    end
    if not valid then
        local message = string.format(
            "JsonAdapter: rejected '%s' (module %s): fileName '%s' is invalid: %s",
            key,
            moduleUUID,
            tostring(fileName),
            reason
        )
        MCMWarn(0, "%s", message)
        return false, message
    end

    self._fileNames[moduleUUID] = self._fileNames[moduleUUID] or {}
    ---@type string|nil
    local registeredFileName = self._fileNames[moduleUUID][key]
    if registeredFileName and registeredFileName ~= fileName then
        local message = string.format(
            "JsonAdapter: '%s' (module %s) is already registered in '%s'; ignoring fileName '%s'",
            key,
            moduleUUID,
            registeredFileName,
            fileName
        )
        MCMWarn(0, "%s", message)
        return false, message
    end

    self._fileNames[moduleUUID][key] = fileName
    return true
end

--- Whether the variable has a file on record from EnsureRegistered.
---@param key string
---@param moduleUUID string
---@return boolean registered
function JsonStorageManager:IsRegistered(key, moduleUUID)
    local byMod = self._fileNames[moduleUUID]
    return byMod ~= nil and byMod[key] ~= nil
end

--- Read the raw Lua value
---@param key string
---@param moduleUUID string
---@param _storageConfig? table Optional storage-specific configuration
---@return StorageValue
function JsonStorageManager:GetValue(key, moduleUUID, _storageConfig)
    local cached = StorageSyncService:GetCachedValue("json", moduleUUID, key)
    if cached ~= nil then return cached end

    local handler = self:_getFileHandler(moduleUUID, self:_resolveFileName(moduleUUID, key))
    return handler:Get(key)
end

--- Write the raw Lua value
---@param key string
---@param value StorageValue
---@param moduleUUID string
---@param storageConfig? table Optional storage configuration; the file comes from registration
---@return boolean saved False when the variable's file is unreadable or the write fails
function JsonStorageManager:SetValue(key, value, moduleUUID, storageConfig)
    local handler = self:_getFileHandler(moduleUUID, self:_resolveFileName(moduleUUID, key))
    if not handler:Set(key, value) then return false end

    StorageSyncService:OnLocalSet("json", moduleUUID, key, value, self:ResolveConfig(storageConfig))
    return true
end

---@return table<string, table<string, any>>
function JsonStorageManager:GetAllValues()
    ---@type table<string, table<string, any>>
    local result = {}

    for moduleUUID, handlers in pairs(self._cache) do
        result[moduleUUID] = result[moduleUUID] or {}
        for fileName, handler in pairs(handlers) do
            -- Every caller of _getFileHandler loads the file before GetAllValues can see the handler.
            for key, value in pairs(handler.Data) do
                -- Skip stale keys left in a file the variable is not registered to.
                if self:_resolveFileName(moduleUUID, key) == fileName then result[moduleUUID][key] = value end
            end
        end
    end

    return result
end

StorageSyncService:RegisterStorageAdapter("json", JsonStorageManager)

return JsonStorageManager
