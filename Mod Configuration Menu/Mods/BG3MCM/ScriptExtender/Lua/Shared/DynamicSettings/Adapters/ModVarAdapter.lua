-- Concrete implementation of IStorageAdapter for ScriptExtender's ModVars.
-- Supports full SE parameter compatibility and automatic nested table dirty/sync.
-- NOTE: Actual value access is deferred until SessionLoaded event.

local IStorageAdapter = Ext.Require("Shared/DynamicSettings/Adapters/IStorageAdapter.lua")

local DEBUG_LEVEL_DETAIL = 3

---@class ModVarPendingOperation
---@field type "get"|"set"|"ready"
---@field key? string
---@field moduleUUID? string
---@field storageConfig? StorageConfig
---@field value? StorageValue
---@field callback? fun(value: StorageValue)
---@field fn? fun()

---@class ModVarAdapter : IStorageAdapter
---@field _registered table<string, table<string, boolean>>
---@field _pendingOperations ModVarPendingOperation[]
local ModVarAdapter = {}
setmetatable(ModVarAdapter, { __index = IStorageAdapter })
ModVarAdapter.__index = ModVarAdapter

-- Track registered variables per module to avoid duplicate registrations
-- Structure: _registered[moduleUUID][varName] = true
ModVarAdapter._registered = {}

-- Track if SessionLoaded has fired
ModVarAdapter._sessionLoaded = false

-- Queue for pending operations before SessionLoaded
-- Structure: { { type = "get"|"set", key = ..., moduleUUID = ..., storageConfig = ..., value = ..., callback = ... }, ... }
ModVarAdapter._pendingOperations = {}

-- Default SE ModVar configuration values
-- These match SE defaults but with MCM-specific overrides for Client and SyncToClient
ModVarAdapter.DEFAULTS = {
    Server = true,
    Client = true, -- MCM override: need client visibility for UI
    WriteableOnServer = true,
    WriteableOnClient = true, -- MCM override: need client writeability for UI
    Persistent = true, -- Save-aware by default
    SyncToClient = true, -- MCM override: sync settings to client UI
    SyncToServer = false,
    SyncOnTick = true,
    SyncOnWrite = false,
    DontCache = false,
}

-- Subscribe to SessionLoaded to process pending operations
Ext.Events.SessionLoaded:Subscribe(function()
    ModVarAdapter._sessionLoaded = true
    MCMDebug(
        2,
        "ModVarAdapter: SessionLoaded fired, processing %d pending operations",
        #ModVarAdapter._pendingOperations
    )

    -- Process all pending operations.
    -- REVIEW? maybe use ReactiveX for this?
    for _, op in ipairs(ModVarAdapter._pendingOperations) do
        if op.type == "get" then
            local value = ModVarAdapter:_doGetValue(op.key, op.moduleUUID, op.storageConfig)
            if op.callback then op.callback(value) end
        elseif op.type == "set" then
            ModVarAdapter:_doSetValue(op.key, op.value, op.moduleUUID, op.storageConfig)
        elseif op.type == "ready" then
            if op.fn then op.fn() end
        end
    end

    -- Clear the queue
    ModVarAdapter._pendingOperations = {}
end)

--- Run `fn` once SE ModVar values are available (i.e. after SessionLoaded, when the savegame has restored persisted values). Runs immediately if SessionLoaded already fired; otherwise queues `fn` to run when it does.
---@param fn fun() Callback to run when the adapter is ready
function ModVarAdapter:RunWhenReady(fn)
    if self._sessionLoaded then
        fn()
    else
        table.insert(self._pendingOperations, { type = "ready", fn = fn })
    end
end

--- The server owns defaults because it restores saved values. A client's nil can precede the sync, and a client default with SyncToServer can overwrite the save.
--- A client-only ModVar (`Server = false`) is owned by the client.
---@param storageConfig? StorageConfig Optional SE configuration parameters
---@return boolean owns
function ModVarAdapter:OwnsDefaults(storageConfig)
    return Ext.IsServer() == self:ResolveConfig(storageConfig).Server
end

--- Ensure a ModVar is registered with SE if not already registered.
--- Uses exact SE parameter names for compatibility.
---@param varName string The variable name to register
---@param moduleUUID string The module UUID
---@param storageConfig? StorageConfig Optional SE configuration parameters
---@param skipBroadcast? boolean Internal use to prevent loops
---@return boolean success
function ModVarAdapter:EnsureRegistered(varName, moduleUUID, storageConfig, skipBroadcast)
    -- Initialize tracking for this module if needed
    ---@type table<string, boolean>|nil
    local registeredVars = self._registered[moduleUUID]
    if not registeredVars then
        registeredVars = {}
        self._registered[moduleUUID] = registeredVars
    end

    -- Skip if already registered
    if registeredVars[varName] then return true end

    -- Merge user config with defaults using IStorageAdapter logic
    local config = self:ResolveConfig(storageConfig)

    -- Persistent ModVars MUST be registered during bootstrap: SE restores their saved values BEFORE SessionLoaded. Registering after SessionLoaded means this session's  saved value can no longer be restored.
    if self._sessionLoaded and config.Persistent ~= false then
        -- Warn so authors move registration to bootstrap.
        MCMWarn(
            0,
            "ModVarAdapter: persistent ModVar '%s' (module %s) registered AFTER SessionLoaded; "
                .. "its saved value cannot be restored this session. Register ModVars Store vars during your mod's bootstrap.",
            varName,
            moduleUUID
        )
    end

    -- Register with SE
    Ext.Vars.RegisterModVariable(moduleUUID, varName, config)
    registeredVars[varName] = true

    MCMDebug(2, "ModVarAdapter: Registered '%s' for module %s with config: %s", varName, moduleUUID, config)

    -- Broadcast registration to other contexts.
    if not skipBroadcast and self._sessionLoaded and NetChannels and NetChannels.MCM_ENSURE_MODVAR_REGISTERED then
        local payload = {
            varName = varName,
            moduleUUID = moduleUUID,
            storageConfig = storageConfig,
        }
        if Ext.IsServer() then
            NetChannels.MCM_ENSURE_MODVAR_REGISTERED:Broadcast(payload)
        elseif MCMUtils.IsClientMainMenu() then
            MCMDebug(
                DEBUG_LEVEL_DETAIL,
                "ModVarAdapter: Skipping server registration relay for '%s' while in main menu",
                varName
            )
        else
            NetChannels.MCM_ENSURE_MODVAR_REGISTERED:SendToServer(payload)
        end
    end

    return true
end

--- Internal: Actually perform the GetValue operation (assumes SessionLoaded has fired)
---@param key string The key to read
---@param moduleUUID string The UUID of the module
---@param storageConfig? table Optional SE configuration parameters
---@return StorageValue value The raw Lua value or nil if not set
function ModVarAdapter:_doGetValue(key, moduleUUID, storageConfig)
    -- Ensure the variable is registered before reading to avoid SE indexing errors
    self:EnsureRegistered(key, moduleUUID, storageConfig)

    ---@type table<string, StorageValue>|nil
    local vars = Ext.Vars.GetModVariables(moduleUUID)
    if not vars then return nil end
    local v = vars[key]
    -- SE returns nil if unset, or the stored Lua value (boolean/number/string/table)
    return v
end

--- Read a ModVar for this moduleUUID and key. Returns raw Lua value or nil.
--- NOTE: If called before SessionLoaded, returns nil immediately and the actual value will be available via callback if provided.
---@param key string The key to read
---@param moduleUUID string The UUID of the module
---@param storageConfig? StorageConfig Optional SE configuration parameters
---@param callback? fun(value: StorageValue) Optional callback(value) called when value is actually retrieved
---@return StorageValue value The raw Lua value or nil if not set (may be nil if before SessionLoaded)
function ModVarAdapter:GetValue(key, moduleUUID, storageConfig, callback)
    -- If SessionLoaded hasn't fired yet, queue the operation and return nil
    if not self._sessionLoaded then
        MCMDebug(2, "ModVarAdapter:GetValue('%s') called before SessionLoaded, queuing operation", key)
        table.insert(self._pendingOperations, {
            type = "get",
            key = key,
            moduleUUID = moduleUUID,
            storageConfig = storageConfig,
            callback = callback,
        })
        return nil
    end

    -- SessionLoaded has fired, execute immediately
    return self:_doGetValue(key, moduleUUID, storageConfig)
end

--- Internal: Actually perform the SetValue operation (assumes SessionLoaded has fired)
---@param key string The key to write
---@param value StorageValue The value to write (nil to delete)
---@param moduleUUID string The UUID of the module
---@param storageConfig? StorageConfig Optional SE configuration parameters
function ModVarAdapter:_doSetValue(key, value, moduleUUID, storageConfig)
    -- Ensure the variable is registered before writing.
    self:EnsureRegistered(key, moduleUUID, storageConfig)

    -- Expects a mod variables API call to throw; the warning after the block reports it.
    local ok, err = pcall(function()
        ---@type table<string, StorageValue>|nil
        local vars = Ext.Vars.GetModVariables(moduleUUID)
        if not vars then
            MCMWarn(0, "ModVarAdapter:SetValue() - GetModVariables returned nil for %s", moduleUUID)
            return
        end

        -- Write the value
        vars[key] = value

        -- Always dirty and sync to handle nested table changes
        -- SE does not auto-detect nested table modifications, so we must explicitly dirty
        Ext.Vars.DirtyModVariables(moduleUUID)

        -- Immediate sync if configured
        local syncOnWrite = storageConfig and storageConfig.SyncOnWrite
        if syncOnWrite then Ext.Vars.SyncModVariables() end
        -- Otherwise sync happens on next tick (SyncOnTick = true by default)
        MCMDebug(1, "ModVarAdapter:SetValue() - Set value for '%s' to '%s' for module %s", key, value, moduleUUID)
    end)

    if not ok then MCMWarn(0, "ModVarAdapter:SetValue() failed: %s", err) end
end

--- Write a ModVar for (key, value, moduleUUID). If value==nil, remove that variable.
--- Automatically handles nested table dirty/sync.
--- NOTE: If called before SessionLoaded, the operation is queued and executed after SessionLoaded.
---@param key string The key to write
---@param value StorageValue The value to write (nil to delete)
---@param moduleUUID string The UUID of the module
---@param storageConfig? StorageConfig Optional SE configuration parameters
function ModVarAdapter:SetValue(key, value, moduleUUID, storageConfig)
    -- If SessionLoaded hasn't fired yet, queue the operation
    if not self._sessionLoaded then
        MCMDebug(2, "ModVarAdapter:SetValue('%s') called before SessionLoaded, queuing operation", key)
        table.insert(self._pendingOperations, {
            type = "set",
            key = key,
            value = value,
            moduleUUID = moduleUUID,
            storageConfig = storageConfig,
        })
        return
    end

    -- SessionLoaded has fired, execute immediately
    self:_doSetValue(key, value, moduleUUID, storageConfig)
end

--- The owner has already registered this variable. Never replace its prototype.
---@param uuid string
---@param key string
---@param value StorageValue
---@param previous StorageValue
---@param verify fun(actual: any): boolean
---@return boolean
function ModVarAdapter:WriteExisting(uuid, key, value, previous, verify)
    if not self._sessionLoaded then return false end
    ---@type table<string, StorageValue>|nil
    local vars = Ext.Vars.GetModVariables(uuid)
    if not vars then return false end
    -- SE may throw while serializing a table or flushing the variable cache.
    local ok, saved, reason = pcall(function()
        vars[key] = value
        if not verify(vars[key]) then return false, "verify_after_assign" end
        Ext.Vars.DirtyModVariables(uuid, key)
        local refreshed = Ext.Vars.GetModVariables(uuid)
        if not refreshed then return false, "refreshed_nil" end
        if not verify(refreshed[key]) then return false, "verify_after_dirty" end
        return true, nil
    end)
    if ok and saved then return true end

    -- A failed flush can also throw when restoring the previous value.
    local restored, err = pcall(function()
        if vars[key] == previous then return end
        vars[key] = previous
        Ext.Vars.DirtyModVariables(uuid, key)
    end)
    if not restored then MCMWarn(0, "ModVar rollback failed for %s / %s: %s", uuid, key, err) end
    local detail = reason or "unknown"
    if not ok then detail = tostring(saved) end
    MCMWarn(0, "ModVar write failed for %s / %s (%s)", uuid, key, detail)
    return false
end

return ModVarAdapter
