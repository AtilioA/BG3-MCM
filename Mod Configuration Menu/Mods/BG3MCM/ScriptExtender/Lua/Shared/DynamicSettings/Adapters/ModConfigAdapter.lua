-- Stub for future ScriptExtender ModConfig support. Throws until SE exposes ModConfig methods.

local IStorageAdapter = Ext.Require("Shared/DynamicSettings/Adapters/IStorageAdapter.lua")

---@class ModConfigAdapter : IStorageAdapter
local ModConfigAdapter = {}
setmetatable(ModConfigAdapter, { __index = IStorageAdapter })
ModConfigAdapter.__index = ModConfigAdapter

--- Future: replace with something like Ext.ModConfig.GetValue(key,moduleUUID)
---@param _key string The key to read
---@param _moduleUUID string The UUID of the module
---@param _storageConfig? table Optional storage-specific configuration
---@return StorageValue value The raw Lua value or nil if not set
function ModConfigAdapter:GetValue(_key, _moduleUUID, _storageConfig)
    MCMError(0, "ModConfigAdapter:GetValue(): ModConfig not available yet.")
    return nil
end

--- Future: replace with something like Ext.ModConfig.SetValue(key, value, moduleUUID)
---@param _key string The key to write
---@param _value StorageValue The value to write (nil to delete)
---@param _moduleUUID string The UUID of the module
---@return boolean? saved False when the backend refuses the write; nil or true otherwise
function ModConfigAdapter:SetValue(_key, _value, _moduleUUID)
    MCMError(0, "ModConfigAdapter:SetValue(): ModConfig not available yet.")
    return nil
end

return ModConfigAdapter
