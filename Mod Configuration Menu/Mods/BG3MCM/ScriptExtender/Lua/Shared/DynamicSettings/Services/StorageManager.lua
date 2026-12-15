local adapter = Ext.Require("Shared/DynamicSettings/Adapters/ModVarAdapter.lua")
local tree = Ext.Require("Shared/DynamicSettings/ValueTree.lua")
local StorageManager = {}
---@type table<string, boolean>
local excludedCache = {}

---@param uuid string
---@return boolean
function StorageManager.Excluded(uuid)
    local cached = excludedCache[uuid]
    if cached ~= nil then return cached end
    local mod = Ext.Mod.GetMod(uuid)
    if not mod or not mod.Info or not mod.Info.Directory then
        excludedCache[uuid] = true
        return true
    end
    local marker = "Mods/" .. mod.Info.Directory .. "/MCM_DisableDiscovery.txt"
    local isExcluded = Ext.IO.LoadFile(marker, "data") ~= nil
    excludedCache[uuid] = isExcluded
    return isExcluded
end

function StorageManager.ClearExcludedCache()
    excludedCache = {}
end

---@class ModVarRequest : ValueRequest
---@field uuid string

---@param uuid string
---@return boolean
local function hasValues(uuid)
    if StorageManager.Excluded(uuid) then return false end
    ---@type table<string, StorageValue>|nil
    local vars = Ext.Vars.GetModVariables(uuid)
    if not vars or #vars == 0 then return false end
    for key, value in pairs(vars) do
        if (type(key) == "string" or type(key) == "number") and tree.Supported(key) and tree.Supported(value) then
            return true
        end
    end
    return false
end

--- Only advertise holders with at least one value visible on this side.
---@return table<string,boolean>
function StorageManager.Discover()
    excludedCache = {}
    ---@type table<string, boolean>
    local found = {}
    if not adapter._sessionLoaded then return found end
    for _, uuid in ipairs(Ext.Mod.GetLoadOrder()) do
        if hasValues(uuid) then found[uuid] = true end
    end
    return found
end

---@param entry VariableEntry
---@param value StorageValue
---@return boolean
local function validForStore(entry, value)
    if entry.type and entry.type ~= type(value) then return false end
    if not entry.validate then return true end
    -- Third-party validators can throw instead of returning false.
    local ok, valid = pcall(entry.validate, value)
    return ok and not not valid
end

---@param data ModVarRequest
---@param roots table<string, StorageValue>
---@return {error:string}?
local function write(data, roots)
    local uuid, path = data.uuid, data.path
    local target = { table.unpack(path) }
    target[#target + 1] = data.key
    local key = target[1]
    ---@cast key string
    if tree.At(roots, target) ~= data.expected then return { error = "changed" } end
    ---@type StorageValue
    local updated = tree.Replace(roots, target, data.expected, data.value)
    if updated == nil then return { error = "invalid" } end
    local previous = roots[key]
    ---@type ModuleSchema|nil
    local schema = SettingsService.schema[uuid]
    ---@type VariableEntry|nil
    local entry = schema and schema.modvar and schema.modvar[key]
    if entry and not validForStore(entry, updated) then return { error = "invalid" } end
    ---@type boolean
    local saved = adapter:WriteExisting(uuid, key, updated, previous, function(actual)
        return tree.At(actual, target, 2) == data.value
    end)
    if not saved then return { error = "refused" } end
    if entry then
        ModEventManager:Emit(EventChannels.MCM_DYNAMIC_SETTING_SAVED, {
            modUUID = uuid,
            key = key,
            storageType = "modvar",
            oldValue = previous,
            value = updated,
        }, false)
    end
    roots[key] = updated
end

---@param data ModVarRequest
---@return ValuePage|{saved:boolean}|{error:string}
local function request(data)
    local uuid = data.uuid
    if not adapter._sessionLoaded then return { error = "denied" } end
    if StorageManager.Excluded(uuid) then return { error = "excluded" } end
    ---@type table<string, StorageValue>
    local roots = {}
    ---@type table<string, StorageValue>|nil
    local vars = Ext.Vars.GetModVariables(uuid)
    if not vars then return { error = "unavailable" } end
    local path = data.path
    if #path >= 1 then
        local rootKey = path[1]
        if type(rootKey) == "string" then roots[rootKey] = vars[rootKey] end
    else
        for key, value in pairs(vars) do
            roots[key] = value
        end
    end

    ---@type table<ValueKey, any>|ValueScalar|nil
    local node = tree.At(roots, path)
    if type(node) ~= "table" then return { error = "changed" } end
    ---@cast node table<ValueKey, any>
    if data.key ~= nil then return write(data, roots) or { saved = true } end
    ---@cast node table<ValueKey, any>
    ---@type ValuePage
    local result = tree.Page(node, data.page)
    if result.skipped > 0 then MCMDebug(1, "Skipped %d unsupported entries for %s", result.skipped, uuid) end
    return result
end

---@param data ModVarRequest
---@return ValuePage|{saved:boolean}|{error:string}
function StorageManager.Request(data)
    -- A mod can disappear or its variable holder can fail during a session change.
    local ok, response = pcall(request, data)
    if ok then return response end
    MCMWarn(0, "ModVar browser request failed: %s", response)
    return { error = "unavailable" }
end

return StorageManager
