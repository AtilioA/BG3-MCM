local StorageSyncService = Ext.Require("Shared/DynamicSettings/Services/StorageSyncService.lua")
local JsonAdapter = Ext.Require("Shared/DynamicSettings/Adapters/JsonAdapter.lua")
local SettingsService = Ext.Require("Shared/DynamicSettings/Services/SettingsService.lua")
---@type fun(storageSyncService: StorageSyncService, jsonAdapter: JsonStorageManager, settingsService: SettingsService): StorageSyncStateFixture
local NewStorageSyncStateFixture = Ext.Require("Shared/DribbleSpec/Fixtures/Sandbox.lua")
local CONTEXT = "client"
if Ext.IsServer() then CONTEXT = "server" end

--- Path of a named file in MCM's Store directory.
---@param fileName string
---@return string path
local function StoreFilePath(fileName)
    local directory = Ext.Mod.GetMod(ModuleUUID).Info.Directory
    return string.format("%s/Profiles/Default/%s/%s", directory, directory, fileName)
end

D.describe("StorageSyncService", { tags = { "storage-sync", "store", "unit" } }, function()
    local syncStateFixture = NewStorageSyncStateFixture(StorageSyncService, JsonAdapter, SettingsService)

    D.beforeEach(function(ctx)
        syncStateFixture:Isolate(ctx)
    end)

    D.afterEach(function()
        syncStateFixture.Restore()
    end)

    D.test("TestBootstrapRequestSendsPayloadOnStoreBootstrapChannel", function(ctx)
        StorageSyncService:SetCachedValue("json", "mod-1", "k", "v")

        local sent = {}
        ctx.stub(ChunkedNet, "SendJSONToUser", function(...)
            table.insert(sent, { ... })
        end)

        ---@type table
        local response = StorageSyncService:HandleBootstrapRequest(nil, 7)

        D.expect(response).toEqual({ success = true })
        D.expect(#sent).toBe(1)
        D.expect(sent[1][1]).toBe(7)
        D.expect(sent[1][2].Channel).toBe("MCM_Server_Send_Store_Bootstrap")
        D.expect(sent[1][3]).toEqual({ stores = { json = { ["mod-1"] = { k = "v" } } } })
    end)

    D.test("TestStorageSyncCacheKeyedByStorageType", function(_ctx)
        StorageSyncService:SetCachedValue("json", "mod-1", "k", "json-v")
        StorageSyncService:SetCachedValue("yaml", "mod-1", "k", "yaml-v")
        StorageSyncService:SetCachedValue("json", "mod-1", "false-value", false)

        D.expect(StorageSyncService:GetCachedValue("json", "mod-1", "k")).toBe("json-v")
        D.expect(StorageSyncService:GetCachedValue("yaml", "mod-1", "k")).toBe("yaml-v")
        D.expect(StorageSyncService:GetCachedValue("json", "mod-1", "false-value")).toBe(false)
    end)

    D.test("TestStorageSyncNoLoopGuards", function(_ctx)
        StorageSyncService:BeginRemoteApply()
        D.expect(StorageSyncService:CanBroadcastLocalWrite({ SyncToClient = true })).toBe(false)
        D.expect(StorageSyncService:CanClientSendToServer({ SyncToServer = true })).toBe(false)
        StorageSyncService:EndRemoteApply()

        D.expect(StorageSyncService:CanBroadcastLocalWrite({ SyncToClient = true })).toBe(true)
        D.expect(StorageSyncService:CanBroadcastLocalWrite({ SyncToClient = false })).toBe(false)
        D.expect(StorageSyncService:CanBroadcastLocalWrite(nil)).toBe(false)
        D.expect(StorageSyncService:CanClientSendToServer({ SyncToServer = true })).toBe(true)
        D.expect(StorageSyncService:CanClientSendToServer({ SyncToServer = false })).toBe(false)
        D.expect(StorageSyncService:CanClientSendToServer(nil)).toBe(false)
    end)

    D.test("TestJsonResolveConfigAppliesOverridesOnDefaults", function(_ctx)
        ---@type StorageConfig
        local cfg = JsonAdapter:ResolveConfig({ SyncToServer = true, Client = false })
        D.expect(cfg).toEqual({
            Server = true,
            Client = false,
            WriteableOnServer = true,
            WriteableOnClient = true,
            Persistent = true,
            SyncToClient = true,
            SyncToServer = true,
        })
    end)

    D.test("TestJsonGetPrefersSyncedCache", function(_ctx)
        local moduleUUID = ModuleUUID
        local varName = "dribblespec_cache_false_conflict_" .. CONTEXT
        local fileName = "mcm_dribblespec_cache_conflict_" .. CONTEXT .. ".json"
        local path = StoreFilePath(fileName)

        D.expect(JsonAdapter:EnsureRegistered(varName, moduleUUID, { fileName = fileName })).toBe(true)
        D.expect(Ext.IO.SaveFile(path, Ext.Json.Stringify({ [varName] = true }))).toBe(true)
        StorageSyncService:SetCachedValue("json", moduleUUID, varName, false)

        ---@type StorageValue
        local value = JsonAdapter:GetValue(varName, moduleUUID, nil)
        D.expect(value).toBe(false)
    end)

    D.test("TestStorageSyncBootstrapPayloadIsDeepCopy", function(_ctx)
        StorageSyncService:SetCachedValue("json", "mod-1", "k", "v")
        StorageSyncService:SetCachedValue("json", "mod-1", "nested", {
            preferences = {
                enabled = true,
            },
        })

        ---@type { stores: { json: { ["mod-1"]: { k: string, nested: { preferences: { enabled: boolean } } } } } }
        local payload = StorageSyncService:BuildBootstrapPayload()
        D.expect(payload.stores.json["mod-1"]["k"]).toBe("v")
        D.expect(payload.stores.json["mod-1"]["nested"]).toEqual({
            preferences = { enabled = true },
        })
        payload.stores.json["mod-1"]["k"] = "mutated"
        payload.stores.json["mod-1"]["nested"].preferences.enabled = false

        D.expect(StorageSyncService:GetCachedValue("json", "mod-1", "k")).toBe("v")
        D.expect(StorageSyncService:GetCachedValue("json", "mod-1", "nested")).toEqual({
            preferences = { enabled = true },
        })
    end)
end)

D.describe("StorageSyncService remote values", { tags = { "storage-sync", "store", "unit" } }, function()
    local syncStateFixture = NewStorageSyncStateFixture(StorageSyncService, JsonAdapter, SettingsService)
    local FILE_NAME = "mcm_dribblespec_sync_remote.json"

    D.beforeEach(function(ctx)
        syncStateFixture:Isolate(ctx)
    end)

    D.afterEach(function()
        syncStateFixture.Restore()
    end)

    --- Register a synced variable in the JSON store.
    ---@param varName string
    ---@param syncToClient boolean
    ---@param syncToServer boolean
    local function register(varName, syncToClient, syncToServer)
        D.expect(MCM.Store.RegisterVar(varName, {
            storageConfig = { fileName = FILE_NAME, SyncToClient = syncToClient, SyncToServer = syncToServer },
        })).toBe(true)
    end

    --- Send a client set request for one variable through the sync service.
    ---@param varName string
    ---@param value any
    ---@param userID integer
    ---@return table
    local function clientSet(varName, value, userID)
        return StorageSyncService:HandleClientSet(
            { storageType = "JSON", moduleUUID = ModuleUUID, varName = varName, value = value },
            userID
        )
    end

    --- Read one variable's persisted value from the sync store file.
    ---@param varName string
    ---@return any
    local function fileValue(varName)
        return Ext.Json.Parse(Ext.IO.LoadFile(StoreFilePath(FILE_NAME)) or "{}")[varName]
    end

    D.test("TestClientSetRejectsInvalidRequests", function()
        D.expect(StorageSyncService:HandleClientSet(nil, 1)).toEqual({ success = false, error = "Invalid payload" })
        D.expect(StorageSyncService:HandleClientSet("{", 1)).toEqual({ success = false, error = "Invalid payload" })
        D.expect(StorageSyncService:HandleClientSet('"text"', 1))
            .toEqual({ success = false, error = "Invalid payload" })
        local missing = { success = false, error = "Missing storageType/moduleUUID/varName" }
        D.expect(StorageSyncService:HandleClientSet({ moduleUUID = ModuleUUID, varName = "v" }, 1)).toEqual(missing)
        D.expect(StorageSyncService:HandleClientSet({ storageType = "json", varName = "v" }, 1)).toEqual(missing)
        D.expect(StorageSyncService:HandleClientSet({ storageType = "json", moduleUUID = ModuleUUID }, 1))
            .toEqual(missing)
        D.expect(
            StorageSyncService:HandleClientSet({ storageType = "yaml", moduleUUID = ModuleUUID, varName = "v" }, 1)
        )
            .toEqual({ success = false, error = "Unknown storageType" })
        D.expect(clientSet("unregistered", 1, 1)).toEqual({ success = false, error = "Failed to apply value" })
        D.expect(#syncStateFixture.sentToClients).toBe(0)
    end)

    D.test("TestBootstrapPayloadAppliesSyncedValues", function()
        local syncToClient, syncToServer = false, true
        if not Ext.IsServer() then
            syncToClient, syncToServer = true, false
        end
        register("boot_synced", syncToClient, syncToServer)
        register("boot_local", false, false)

        StorageSyncService:HandleBootstrapPayload(nil)
        StorageSyncService:HandleBootstrapPayload(Ext.Json.Stringify({
            stores = { JSON = { [ModuleUUID] = { boot_synced = "remote", boot_local = "remote" } } },
        }))

        D.expect(MCM.Store.Get("boot_synced")).toBe("remote")
        D.expect(MCM.Store.Get("boot_local")).toBeNil()
    end)

    D.test("TestServerSyncPayloadAppliesValueWithoutOrigin", function()
        local syncToClient, syncToServer = false, true
        if not Ext.IsServer() then
            syncToClient, syncToServer = true, false
        end
        register("pushed", syncToClient, syncToServer)

        StorageSyncService:HandleServerSyncPayload(nil)
        StorageSyncService:HandleServerSyncPayload({
            storageType = "json",
            moduleUUID = ModuleUUID,
            varName = "pushed",
            value = "remote",
        })

        D.expect(MCM.Store.Get("pushed")).toBe("remote")
        D.expect(fileValue("pushed")).toBe("remote")
    end)

    D.test("TestBootstrapIncludesPersistedValuesOfRegisteredFilesOnly", function()
        Ext.IO.SaveFile(StoreFilePath(FILE_NAME), Ext.Json.Stringify({ persisted = "disk", stale = "old" }))
        register("persisted", false, false)
        D.expect(MCM.Store.RegisterVar("stale", { storageConfig = { fileName = "mcm_dribblespec_sync_other.json" } }))
            .toBe(true)
        MCM.Store.Get("persisted")
        MCM.Store.Get("stale")
        StorageSyncService:SetCachedValue("json", ModuleUUID, "cached", "memory")

        StorageSyncService:HandleBootstrapRequest(nil, 7)

        local sends = syncStateFixture.bootstrapSends
        ---@cast sends { [1]: BootstrapSendEntry }
        D.expect(#sends).toBe(1)
        D.expect(sends[1].userID).toBe(7)
        D.expect(sends[1].payload.stores.json[ModuleUUID]).toEqual({ persisted = "disk", cached = "memory" })
    end)
end)
