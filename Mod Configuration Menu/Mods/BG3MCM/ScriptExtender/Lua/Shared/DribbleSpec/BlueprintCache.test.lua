local StorageSyncService = Ext.Require("Shared/DynamicSettings/Services/StorageSyncService.lua")
local JsonAdapter = Ext.Require("Shared/DynamicSettings/Adapters/JsonAdapter.lua")
local SettingsService = Ext.Require("Shared/DynamicSettings/Services/SettingsService.lua")
---@type fun(storageSyncService: StorageSyncService, jsonAdapter: JsonStorageManager, settingsService: SettingsService): StorageSyncStateFixture
local NewStorageSyncStateFixture = Ext.Require("Shared/DribbleSpec/Fixtures/Sandbox.lua")

--- Build a blueprint with one root setting and one nested setting, with a cold cache.
---@return Blueprint
local function makeBlueprint()
    ---@type table
    local blueprintData = {
        ModUUID = TestConstants.ModuleUUIDs[1],
        SchemaVersion = 1,
        Settings = {
            {
                Id = "root-setting",
                Name = "Root Setting",
                Type = "checkbox",
                Default = true,
            },
        },
        Tabs = {
            {
                TabId = "main-tab",
                TabName = "Main",
                Tabs = {
                    {
                        TabId = "nested-tab",
                        TabName = "Nested",
                        Settings = {
                            {
                                Id = "nested-setting",
                                Name = "Nested Setting",
                                Type = "text",
                                Default = "nested",
                            },
                        },
                    },
                },
            },
        },
    }
    local blueprint = Blueprint:New(blueprintData)
    -- Cache tests start cold regardless of constructor traversal.
    BlueprintCache:InvalidateAll()
    return blueprint
end

--- Number of index builds for two lookups of one root.
---@return integer builds
local function CountBuilds()
    local root = {}
    local builds = 0
    --- Count one index build and return an empty index.
    ---@param _root table Root being indexed.
    ---@return BlueprintCacheIndex
    local function build(_root)
        builds = builds + 1
        return { byId = {}, entries = {}, containerPathById = {}, hasAnySettings = false }
    end
    BlueprintCache:GetOrBuild(root, build)
    BlueprintCache:GetOrBuild(root, build)
    return builds
end

D.describe("BlueprintCache", { tags = { "blueprint-cache", "blueprint", "unit" } }, function()
    ---@type table<string, ModConfigData>
    local originalModConfigMods
    local syncStateFixture = NewStorageSyncStateFixture(StorageSyncService, JsonAdapter, SettingsService)

    D.beforeEach(function(ctx)
        syncStateFixture:Isolate(ctx)
        originalModConfigMods = ModConfig.mods
        BlueprintCache:SetCacheEnabled(true)
        BlueprintCache:InvalidateAll()
    end)

    D.afterEach(function()
        ModConfig.mods = originalModConfigMods
        BlueprintCache:SetCacheEnabled(true)
        BlueprintCache:InvalidateAll()
        syncStateFixture.Restore()
    end)

    D.test("TestBlueprintCacheReturnsSettingsWhenEnabled", function()
        local blueprint = makeBlueprint()

        local rootSetting = blueprint:GetSettingById("root-setting")
        assert(rootSetting)
        D.expect(rootSetting:GetDefault()).toBe(true)
        D.expect(blueprint:GetAllSettings()["nested-setting"]:GetDefault()).toBe("nested")
    end)

    D.test("TestBlueprintCacheReturnsSettingsWhenDisabled", function()
        local blueprint = makeBlueprint()

        BlueprintCache:SetCacheEnabled(false)

        local rootSetting = blueprint:GetSettingById("root-setting")
        assert(rootSetting)
        D.expect(rootSetting:GetDefault()).toBe(true)
        D.expect(blueprint:GetAllSettings()["nested-setting"]:GetDefault()).toBe("nested")
    end)

    D.test("TestBlueprintCacheAppliesDebugDisableSetting", function(ctx)
        ctx.stub(MCMAPI, "GetSettingValue", function(_self, settingId, _modUUID)
            if settingId == "debug_level" then return 1 end

            if settingId == "enable_blueprint_cache" then return false end
        end)

        BlueprintCache:ApplyMCMSettings()

        D.expect(CountBuilds()).toBe(2)
    end)

    D.test("TestBlueprintCacheIgnoresDisableSettingWhenDebugHidden", function(ctx)
        ctx.stub(MCMAPI, "GetSettingValue", function(_self, settingId, _modUUID)
            if settingId == "debug_level" then return 0 end

            if settingId == "enable_blueprint_cache" then return false end
        end)

        BlueprintCache:ApplyMCMSettings()

        D.expect(CountBuilds()).toBe(1)
    end)

    D.test("TestBlueprintCacheMissingSettingStaysEnabled", function(ctx)
        ctx.stub(MCMAPI, "GetSettingValue", function(_self, settingId, _modUUID)
            if settingId == "debug_level" then return 1 end
        end)

        BlueprintCache:ApplyMCMSettings()

        D.expect(CountBuilds()).toBe(1)
    end)

    D.test("TestBlueprintCacheDropsEntriesWhenDisabled", function()
        local root = {}
        local builds = 0
        --- Count one index build and return an empty index.
        ---@param _root table Root being indexed.
        ---@return BlueprintCacheIndex
        local function build(_root)
            builds = builds + 1
            return { byId = {}, entries = {}, containerPathById = {}, hasAnySettings = false }
        end

        BlueprintCache:GetOrBuild(root, build)
        BlueprintCache:SetCacheEnabled(false)
        BlueprintCache:SetCacheEnabled(true)
        BlueprintCache:GetOrBuild(root, build)

        D.expect(builds).toBe(2)
    end)

    D.test("TestBlueprintCacheAppliesSettingsOnlyForMCMCacheSettings", function(ctx)
        ctx.stub(MCMAPI, "GetSettingValue", function(_self, settingId, _modUUID)
            if settingId == "debug_level" then return 1 end

            if settingId == "enable_blueprint_cache" then return false end
        end)

        for _, payload in ipairs({
            {},
            { modUUID = TestConstants.ModuleUUIDs[1], settingId = "debug_level" },
            { modUUID = ModuleUUID },
            { modUUID = ModuleUUID, settingId = "other_setting" },
        }) do
            BlueprintCache.OnInternalSettingSaved(payload)
            D.expect(CountBuilds()).toBe(1)
        end
        BlueprintCache.OnInternalSettingSaved(nil)
        D.expect(CountBuilds()).toBe(1)

        for _, settingId in ipairs({ "debug_level", "enable_blueprint_cache" }) do
            BlueprintCache:SetCacheEnabled(true)
            BlueprintCache.OnInternalSettingSaved({ modUUID = ModuleUUID, settingId = settingId })
            D.expect(CountBuilds()).toBe(2)
        end
    end)

    D.test("TestBlueprintCacheInvalidatesAfterAddSetting", function()
        local blueprint = makeBlueprint()

        blueprint:GetAllSettings()
        blueprint:AddSetting({
            Id = "added-setting",
            Name = "Added Setting",
            Type = "checkbox",
            Default = false,
        })

        D.expect(blueprint:GetSettingById("added-setting")).Not.toBeNil()
    end)

    D.test("TestBlueprintCacheInvalidatesAfterSetSettings", function()
        local blueprint = makeBlueprint()

        blueprint:GetAllSettings()
        blueprint:SetSettings({
            BlueprintSetting:New({
                Id = "replacement-setting",
                Name = "Replacement Setting",
                Type = "checkbox",
                Default = false,
            }),
        })

        D.expect(blueprint:GetSettingById("root-setting")).toBeNil()
        D.expect(blueprint:GetSettingById("replacement-setting")).Not.toBeNil()
    end)

    D.test("TestBlueprintCacheDoesNotNeedInvalidationForOptionMutation", function()
        ---@type table
        local blueprintData = {
            ModUUID = TestConstants.ModuleUUIDs[1],
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "dynamic-enum",
                    Name = "Dynamic Enum",
                    Type = "enum",
                    Default = "option-1",
                    Options = {
                        Dynamic = true,
                        Choices = { "option-1" },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        BlueprintCache:InvalidateAll()

        local setting = blueprint:GetSettingById("dynamic-enum")
        assert(setting)
        ---@class BlueprintEnumSetting : BlueprintSetting
        ---@field GetOptions fun(self: BlueprintEnumSetting): { Choices?: string[] }
        ---@cast setting BlueprintEnumSetting
        setting:GetOptions().Choices = { "option-1", "option-2" }

        D.expect(setting:GetOptions().Choices).toEqual({ "option-1", "option-2" })
    end)

    D.test("TestBlueprintCacheStoresNestedPaths", function()
        local blueprint = makeBlueprint()
        local path = BlueprintShape:GetPathForSetting(blueprint, "nested-setting")

        D.expect(path).toEqual({ "main-tab", "nested-tab" })
    end)

    D.test("TestBlueprintCacheOrderedTraversalPreservesSettingOrder", function()
        ---@type table
        local blueprintData = {
            ModUUID = TestConstants.ModuleUUIDs[1],
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "first-setting",
                    Name = "First Setting",
                    Type = "checkbox",
                    Default = true,
                },
                {
                    Id = "second-setting",
                    Name = "Second Setting",
                    Type = "checkbox",
                    Default = false,
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local ordered = blueprint:GetAllSettingsOrdered()
        local byId = blueprint:GetAllSettings()

        D.expect(#ordered).toBe(2)
        local first = ordered[1]
        assert(first)
        D.expect(first:GetName()).toBe("First Setting")
        local second = ordered[2]
        assert(second)
        D.expect(second:GetName()).toBe("Second Setting")
        D.expect(byId["first-setting"]:GetName()).toBe("First Setting")
        D.expect(byId["second-setting"]:GetName()).toBe("Second Setting")
    end)

    D.test("TestSaveSettingsForModUsesWarmedBlueprintCache", function(ctx)
        local modUUID = TestConstants.ModuleUUIDs[1]
        local blueprint = makeBlueprint()
        ---@type string|nil
        local savedPath
        ---@type table|nil
        local savedData

        blueprint:GetAllSettings()

        ModConfig.mods = {
            [modUUID] = {
                blueprint = blueprint,
                settingsValues = {
                    ["root-setting"] = false,
                    ["nested-setting"] = "saved",
                },
            },
        }
        ctx.stub(ModConfig, "GetSettingsFilePath", function(_self, _modUUID)
            return "mock/settings.json"
        end)
        ctx.stub(JsonLayer, "SaveJSONFile", function(path, data)
            savedPath = path
            savedData = data
        end)

        ModConfig:SaveSettingsForMod(modUUID)

        D.expect(savedPath).toBe("mock/settings.json")
        D.expect(savedData).toEqual({
            ["root-setting"] = false,
            ["main-tab"] = { ["nested-tab"] = { ["nested-setting"] = "saved" } },
        })
    end)

    D.test("TestBlueprintCacheDoesNotExposeMutableAllSettingsMap", function()
        local blueprint = makeBlueprint()

        local allSettings = blueprint:GetAllSettings()
        allSettings["root-setting"] = nil

        D.expect(blueprint:GetSettingById("root-setting")).Not.toBeNil()
    end)
end)
