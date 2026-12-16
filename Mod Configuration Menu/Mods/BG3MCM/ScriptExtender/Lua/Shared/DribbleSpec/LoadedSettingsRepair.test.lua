local StorageSyncService = Ext.Require("Shared/DynamicSettings/Services/StorageSyncService.lua")
local JsonAdapter = Ext.Require("Shared/DynamicSettings/Adapters/JsonAdapter.lua")
local SettingsService = Ext.Require("Shared/DynamicSettings/Services/SettingsService.lua")
---@type fun(storageSyncService: StorageSyncService, jsonAdapter: JsonStorageManager, settingsService: SettingsService): StorageSyncStateFixture
local NewStorageSyncStateFixture = Ext.Require("Shared/DribbleSpec/Fixtures/Sandbox.lua")

D.describe("LoadedSettingsRepair", { tags = { "preprocessing", "unit" } }, function()
    -- Mutation runs list "client": a mutant can reach any write or send, so both are sandboxed deny-by-default.
    local sandbox = NewStorageSyncStateFixture(StorageSyncService, JsonAdapter, SettingsService)

    D.beforeEach(function(ctx)
        sandbox:Isolate(ctx)
    end)

    D.afterEach(function()
        sandbox.Restore()
    end)

    D.test("TestAddKeysMissingFromBlueprintShouldUseOldIdOnlyIfNoValueOnCurrentId", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting2",
                    OldId = "setting1",
                    Type = "string",
                    Default = "def",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local oldValue = "toto"
        local settings = {
            setting1 = oldValue,
        }

        LoadedSettingsRepair.AddKeysMissingFromBlueprint(blueprint, settings)

        D.expect(settings["setting2"]).toBe(oldValue)
        D.expect(settings["setting1"]).toBe(oldValue)
    end)

    D.test("TestAddKeysMissingFromBlueprintShouldUseNotOldIdOnlyIfValueOnCurrentId", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting2",
                    OldId = "setting1",
                    Type = "string",
                    Default = "def",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local value = "titi"
        local oldValue = "toto"
        local settings = {
            setting1 = oldValue,
            setting2 = value,
        }

        LoadedSettingsRepair.AddKeysMissingFromBlueprint(blueprint, settings)

        D.expect(settings["setting2"]).toBe(value)
        D.expect(settings["setting1"]).toBe(oldValue)
    end)

    D.test("TestLoadedSettingsRepairShouldFlattenMigrateAndValidate", function(ctx)
        local notifications = {}
        ctx.stub(NotificationManager, "CreateIMGUINotification", function(_, spec)
            table.insert(notifications, spec.options)
        end)
        local modUUID = TestConstants.ModuleUUIDs[1]
        ---@type table
        local blueprintData = {
            ModUUID = modUUID,
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "list-v2-setting",
                    Type = "list_v2",
                    Default = {
                        enabled = true,
                        elements = {},
                    },
                },
                {
                    Id = "int-setting",
                    Type = "int",
                    Default = 42,
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local repaired = LoadedSettingsRepair:Repair(blueprint, {
            group = {
                ["list-v2-setting"] = { "Alpha", "Beta" },
                ["int-setting"] = "broken",
            },
        })

        D.expect(repaired["list-v2-setting"].enabled).toBe(true)
        D.expect(repaired["list-v2-setting"].elements[1].name).toBe("Alpha")
        D.expect(repaired["list-v2-setting"].elements[2].name).toBe("Beta")
        D.expect(repaired["list-v2-setting"].elements[1].enabled).toBe(true)
        D.expect(repaired["int-setting"]).toBe(42)
        D.expect(#notifications).toBe(1)
        D.expect(notifications[1].displayOnceOnly).toBe(true)
    end)

    D.test("TestLoadedSettingsRepairConvertsMCMNamedFontSizeToPixels", function()
        ---@param value string|number
        ---@return any
        local function repairFontSize(value)
            local blueprint = Blueprint:New({
                ModUUID = ModuleUUID,
                SchemaVersion = 1,
                Settings = { { Id = "font_size", Type = "slider_int", Default = 36, Options = { Min = 16, Max = 64 } } },
            })
            return LoadedSettingsRepair:Repair(blueprint, { font = { font_size = value } }).font_size
        end

        D.expect(repairFontSize("Large")).toBe(40)
        D.expect(repairFontSize("Tiny")).toBe(24)
        D.expect(repairFontSize("Huge")).toBe(36)
        D.expect(repairFontSize(50)).toBe(50)
    end)

    D.test("TestLoadedSettingsRepairShouldKeepNestedListV2AndFlattenGroups", function()
        local listValue = { enabled = false, elements = { { name = "Alpha", enabled = false } } }
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                { Id = "list-v2-setting", Type = "list_v2", Default = { enabled = true, elements = {} } },
                { Id = "enabled", Type = "checkbox", Default = false },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local repaired = LoadedSettingsRepair:Repair(blueprint, {
            tab = { ["list-v2-setting"] = listValue },
            group = { enabled = true },
        })

        D.expect(repaired["list-v2-setting"]).toEqual(listValue)
        D.expect(repaired["enabled"]).toBe(true)
    end)

    D.test("TestLoadedSettingsRepairShouldUseOldIdAndDropUnknownKeys", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                { Id = "new-id", OldId = "old-id", Type = "int", Default = 1 },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local repaired = LoadedSettingsRepair:Repair(blueprint, { ["old-id"] = 7, ["unknown"] = 3 })

        D.expect(repaired).toEqual({ ["new-id"] = 7 })
    end)

    D.test("TestLoadedSettingsRepairShouldUseDefaultWithoutOldValue", function(ctx)
        local warn = ctx.spyOn(Mods.BG3MCM, "MCMWarn")
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                { Id = "setting", OldId = "old-setting", Type = "int", Default = 5 },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local repaired = LoadedSettingsRepair:Repair(blueprint, {})

        D.expect(repaired).toEqual({ setting = 5 })
        D.expect(warn).Not.toHaveBeenCalled()
    end)

    D.test("TestLoadedSettingsRepairShouldResetNonTableListV2WithoutMigration", function(ctx)
        local notified = false
        ctx.stub(NotificationManager, "CreateIMGUINotification", function()
            notified = true
        end)
        local default = { enabled = true, elements = {} }
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                { Id = "list-v2-setting", Type = "list_v2", Default = default },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local repaired = LoadedSettingsRepair:Repair(blueprint, { ["list-v2-setting"] = "legacy" })

        D.expect(repaired["list-v2-setting"]).toEqual(default)
        D.expect(notified).toBe(false)
    end)

    D.test("TestLoadedSettingsRepairShouldPreserveMouseKeybindingV2", function()
        local settingId = "mouse-keybinding"
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = settingId,
                    Type = "keybinding_v2",
                    Default = {
                        Keyboard = { Key = "K", ModifierKeys = {} },
                        Enabled = true,
                        AllowConflict = false,
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local repaired = LoadedSettingsRepair:Repair(blueprint, {
            [settingId] = {
                Mouse = { Button = 5, ModifierKeys = { "LCTRL" } },
                Enabled = false,
                AllowConflict = true,
            },
        })

        D.expect(repaired[settingId]).toEqual({
            Mouse = { Button = 5, ModifierKeys = { "LCTRL" } },
            Enabled = false,
            AllowConflict = true,
        })
    end)

    D.test("TestLoadedSettingsRepairShouldPreserveEmptyUnknownTables", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "known-setting",
                    Type = "checkbox",
                    Default = true,
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local settings = {
            ["known-setting"] = false,
            ["unknown-empty"] = {},
            ["unknown-value"] = "remove me",
        }

        LoadedSettingsRepair.RemoveDeprecatedKeys(blueprint, settings)

        D.expect(settings["known-setting"]).toBe(false)
        D.expect(settings["unknown-empty"]).toEqual({})
        D.expect(settings["unknown-value"]).toBeNil()
    end)
    D.test("renamed legacy array and canonical list load", function(ctx)
        ctx.stub(NotificationManager, "CreateIMGUINotification", function() end)
        ---@type table
        local blueprintData = {
            ModUUID = TestConstants.ModuleUUIDs[1],
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "list",
                    OldId = "old-list",
                    Type = "list_v2",
                    Default = { enabled = true, elements = {} },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local migrated = LoadedSettingsRepair:Repair(blueprint, { ["old-list"] = { "first", "second" } })
        D.expect(migrated.list.elements[1].name).toBe("first")
        D.expect(migrated.list.elements[2].name).toBe("second")
        local canonical = { enabled = false, elements = { { name = "a", enabled = false } } }
        D.expect(LoadedSettingsRepair:Repair(blueprint, { list = canonical }).list).toEqual(canonical)
    end)

    D.test("section with list-shaped child setting IDs remains a section", function()
        ---@type table
        local blueprintData = {
            ModUUID = TestConstants.ModuleUUIDs[1],
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "group",
                    TabName = "Group",
                    Settings = {
                        { Id = "enabled", Type = "checkbox", Default = true },
                        { Id = "elements", Type = "checkbox", Default = true },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local result = LoadedSettingsRepair:Repair(blueprint, { group = { enabled = false, elements = true } })
        D.expect(result.enabled).toBe(false)
        D.expect(result.elements).toBe(true)
    end)

    D.test("object and mixed list values are not migrated as arrays", function(ctx)
        local notifications = 0
        ctx.stub(NotificationManager, "CreateIMGUINotification", function()
            notifications = notifications + 1
        end)
        ---@type table
        local blueprintData = {
            ModUUID = TestConstants.ModuleUUIDs[1],
            SchemaVersion = 1,
            Settings = { { Id = "list", Type = "list_v2", Default = { enabled = true, elements = {} } } },
        }
        local blueprint = Blueprint:New(blueprintData)
        LoadedSettingsRepair:Repair(blueprint, { list = { [1] = "a", extra = "metadata" } })
        LoadedSettingsRepair:Repair(blueprint, { list = { unexpected = "metadata" } })
        D.expect(notifications).toBe(0)
    end)

    D.test("cross-branch list and section names load and save independently", function(ctx)
        local modUUID = TestConstants.ModuleUUIDs[1]
        ---@type table
        local blueprintData = {
            ModUUID = modUUID,
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "A",
                    TabName = "A",
                    Settings = {
                        { Id = "list", Type = "list_v2", Default = { enabled = true, elements = {} } },
                    },
                },
                {
                    TabId = "list",
                    TabName = "List",
                    Settings = {
                        { Id = "enabled", Type = "checkbox", Default = true },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local list = { enabled = true, elements = { { name = "kept", enabled = false } } }
        local values = LoadedSettingsRepair:Repair(blueprint, { A = { list = list }, list = { enabled = false } })
        local config = setmetatable(
            { mods = { [modUUID] = { blueprint = blueprint, settingsValues = values } } },
            { __index = ModConfig }
        )
        ---@type table
        local saved
        ctx.stub(config, "GetSettingsFilePath", function()
            return "mock/settings.json"
        end)
        ctx.stub(JsonLayer, "SaveJSONFile", function(_, data)
            saved = data
        end)
        ---@cast config ModConfig
        config:SaveSettingsForMod(modUUID)
        D.expect(saved.A.list).toEqual(list)
        D.expect(saved.list.enabled).toBe(false)
    end)

    D.test("removed list does not overwrite a setting that shares a child key", function()
        ---@type table
        local blueprintData = {
            ModUUID = TestConstants.ModuleUUIDs[1],
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "T",
                    TabName = "T",
                    Settings = {
                        { Id = "enabled", Type = "checkbox", Default = true },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local result = LoadedSettingsRepair:Repair(blueprint, {
            T = {
                enabled = false,
                gone = { enabled = true, elements = { { name = "a", enabled = true } } },
            },
        })
        D.expect(result).toEqual({ enabled = false })
    end)
end)
