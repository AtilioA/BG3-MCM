local StorageSyncService = Ext.Require("Shared/DynamicSettings/Services/StorageSyncService.lua")
local JsonAdapter = Ext.Require("Shared/DynamicSettings/Adapters/JsonAdapter.lua")
local SettingsService = Ext.Require("Shared/DynamicSettings/Services/SettingsService.lua")
---@type fun(storageSyncService: StorageSyncService, jsonAdapter: JsonStorageManager, settingsService: SettingsService): StorageSyncStateFixture
local NewStorageSyncStateFixture = Ext.Require("Shared/DribbleSpec/Fixtures/Sandbox.lua")

D.describe("ValidateAndFixSettings", { tags = { "validate-and-fix", "preprocessing", "unit" } }, function()
    -- Mutation runs list "client": a mutant can reach any write or send, so both are sandboxed deny-by-default.
    local sandbox = NewStorageSyncStateFixture(StorageSyncService, JsonAdapter, SettingsService)

    D.beforeEach(function(ctx)
        sandbox:Isolate(ctx)
    end)

    D.afterEach(function()
        sandbox.Restore()
    end)

    D.test("ShouldFixInvalidSettingsAtRootLevel", function(_ctx)
        -- Create a mock blueprint
        ---@type table
        local blueprintData = {
            Optional = false,
            KeybindingSortMode = "blueprint",
            SchemaVersion = 1,
            Settings = {
                BlueprintSetting:New({
                    Id = "setting-1",
                    Type = "int",
                    Default = 42,
                }),
                BlueprintSetting:New({
                    Id = "setting-2",
                    Type = "float",
                    Default = 3.14,
                }),
                BlueprintSetting:New({
                    Id = "setting-3",
                    Type = "checkbox",
                    Default = true,
                }),
            },
            Tabs = {},
            Sections = {},
        }
        local blueprint = Blueprint:New(blueprintData)

        -- Create a mock config table with some invalid values
        local config = {
            ["setting-1"] = "invalid1",
            ["setting-2"] = "3.14",
            ["setting-3"] = "false",
        }

        -- Call the ValidateAndFixSettings function
        DataPreprocessing.ValidateAndFixSettings(blueprint, config)

        -- Assert that the config table has been updated with the default values
        D.expect(config["setting-1"]).toBe(42)
        D.expect(config["setting-2"]).toBe(3.14)
        D.expect(config["setting-3"]).toBe(true)
    end)

    D.test("ShouldFixInvalidSettingInsideTab", function(_ctx)
        ---@type table
        local blueprintData = {
            Optional = false,
            KeybindingSortMode = "blueprint",
            SchemaVersion = 1,
            Tabs = {
                BlueprintTab:New({
                    TabId = "tab-1",
                    TabName = "Tab 1",
                    Settings = {
                        BlueprintSetting:New({
                            Id = "setting-1",
                            Type = "float",
                            Default = 3.14,
                        }),
                        BlueprintSetting:New({
                            Id = "setting-2",
                            Type = "int",
                            Default = 42,
                        }),
                        BlueprintSetting:New({
                            Id = "setting-3",
                            Type = "checkbox",
                            Default = true,
                        }),
                    },
                }),
            },
            Sections = {},
            Settings = {},
        }
        local blueprint = Blueprint:New(blueprintData)

        local config = {
            ["setting-2"] = "42",
        }

        local fixedConfig = DataPreprocessing.ValidateAndFixSettings(blueprint, config)

        D.expect(fixedConfig["setting-2"]).toBe(42)
        -- Settings missing from the stored config fall back to the blueprint default
        D.expect(fixedConfig["setting-1"]).toBe(3.14)
        D.expect(fixedConfig["setting-3"]).toBe(true)
    end)

    D.test("ShouldFixInvalidSettingsInsideTab", function(_ctx)
        ---@type table
        local blueprintData = {
            Optional = false,
            KeybindingSortMode = "blueprint",
            SchemaVersion = 1,
            Tabs = {
                BlueprintTab:New({
                    TabId = "tab-1",
                    TabName = "Tab 1",
                    Settings = {
                        BlueprintSetting:New({
                            Id = "setting-1",
                            Type = "int",
                            Default = 42,
                        }),
                        BlueprintSetting:New({
                            Id = "setting-2",
                            Type = "float",
                            Default = 3.14,
                        }),
                        BlueprintSetting:New({
                            Id = "setting-3",
                            Type = "checkbox",
                            Default = true,
                        }),
                    },
                }),
            },
            Sections = {},
            Settings = {},
        }
        local blueprint = Blueprint:New(blueprintData)

        local config = {
            ["setting-1"] = "invalid1",
            ["setting-2"] = "invalid2",
            ["setting-3"] = "invalid3",
        }

        DataPreprocessing.ValidateAndFixSettings(blueprint, config)

        D.expect(config["setting-1"]).toBe(42)
        D.expect(config["setting-2"]).toBe(3.14)
        D.expect(config["setting-3"]).toBe(true)
    end)

    D.test("ShouldFixInvalidSettingInsideTabSection", function(_ctx)
        ---@type table
        local blueprintData = {
            Optional = false,
            KeybindingSortMode = "blueprint",
            SchemaVersion = 1,
            Tabs = {
                BlueprintTab:New({
                    TabId = "tab-1",
                    TabName = "Tab 1",
                    Sections = {
                        BlueprintSection:New({
                            SectionId = "section-1",
                            SectionName = "Section 1",
                            Settings = {
                                BlueprintSetting:New({
                                    Id = "setting-1",
                                    Type = "checkbox",
                                    Default = true,
                                }),
                            },
                        }),
                    },
                }),
            },
            Sections = {},
            Settings = {},
        }
        local blueprint = Blueprint:New(blueprintData)

        local config = {
            ["setting-1"] = "true",
            ["dynamic-only-setting"] = "kept",
        }

        local fixedConfig = DataPreprocessing.ValidateAndFixSettings(blueprint, config)

        D.expect(fixedConfig["setting-1"]).toBe(true)
        -- Values that are not part of the blueprint (dynamic settings) survive the repair
        D.expect(fixedConfig["dynamic-only-setting"]).toBe("kept")
    end)

    D.test("ShouldKeepValidKeybindingV2WithUppercaseModifier", function(_ctx)
        ---@type table
        local blueprintData = {
            Optional = false,
            KeybindingSortMode = "blueprint",
            SchemaVersion = 1,
            Settings = {
                BlueprintSetting:New({
                    Id = "open_cpf",
                    Type = "keybinding_v2",
                    Default = {
                        Keyboard = { Key = "INSERT", ModifierKeys = {} },
                        Enabled = true,
                        AllowConflict = false,
                    },
                }),
            },
            Tabs = {},
            Sections = {},
        }
        local blueprint = Blueprint:New(blueprintData)

        local config = {
            ["open_cpf"] = {
                Keyboard = {
                    Key = "P",
                    ModifierKeys = { "LCTRL" },
                },
                Enabled = true,
                AllowConflict = false,
            },
        }

        local fixedConfig = DataPreprocessing.ValidateAndFixSettings(blueprint, config)

        D.expect(fixedConfig["open_cpf"]).toEqual({
            Keyboard = { Key = "P", ModifierKeys = { "LCTRL" } },
            Enabled = true,
            AllowConflict = false,
        })
    end)

    D.test("ShouldKeepValidKeybindingV2WithModifierVariants", function(_ctx)
        ---@type table
        local blueprintData = {
            Optional = false,
            KeybindingSortMode = "blueprint",
            SchemaVersion = 1,
            Settings = {
                BlueprintSetting:New({
                    Id = "open_cpf",
                    Type = "keybinding_v2",
                    Default = {
                        Keyboard = { Key = "INSERT", ModifierKeys = {} },
                        Enabled = true,
                        AllowConflict = false,
                    },
                }),
            },
            Tabs = {},
            Sections = {},
        }
        local blueprint = Blueprint:New(blueprintData)

        local validModifierVariants = { "LCtrl", "lctrl", "LShift", "lshift", "RALT", "none" }

        for _, modifier in ipairs(validModifierVariants) do
            local config = {
                ["open_cpf"] = {
                    Keyboard = {
                        Key = "P",
                        ModifierKeys = { modifier },
                    },
                    Enabled = true,
                    AllowConflict = false,
                },
            }

            local fixedConfig = DataPreprocessing.ValidateAndFixSettings(blueprint, config)
            D.expect(fixedConfig["open_cpf"]).toEqual({
                Keyboard = { Key = "P", ModifierKeys = { modifier } },
                Enabled = true,
                AllowConflict = false,
            })
        end
    end)

    D.test("ShouldResetInvalidKeybindingV2Modifier", function(_ctx)
        ---@type table
        local blueprintData = {
            Optional = false,
            KeybindingSortMode = "blueprint",
            SchemaVersion = 1,
            Settings = {
                BlueprintSetting:New({
                    Id = "open_cpf",
                    Type = "keybinding_v2",
                    Default = {
                        Keyboard = { Key = "INSERT", ModifierKeys = {} },
                        Enabled = true,
                        AllowConflict = false,
                    },
                }),
            },
            Tabs = {},
            Sections = {},
        }
        local blueprint = Blueprint:New(blueprintData)

        local config = {
            ["open_cpf"] = {
                Keyboard = {
                    Key = "P",
                    ModifierKeys = { "LCTRL_BAD" },
                },
                Enabled = true,
                AllowConflict = true,
            },
        }

        local fixedConfig = DataPreprocessing.ValidateAndFixSettings(blueprint, config)

        D.expect(fixedConfig["open_cpf"]).toEqual({
            Keyboard = { Key = "INSERT", ModifierKeys = {} },
            Enabled = true,
            AllowConflict = false,
        })
    end)

    D.test("ShouldFixInvalidListV2Setting", function(_ctx)
        local defaultListValue = {
            enabled = true,
            elements = {
                {
                    name = "Alpha",
                    enabled = true,
                },
            },
        }

        ---@type table
        local blueprintData = {
            Optional = false,
            KeybindingSortMode = "blueprint",
            SchemaVersion = 1,
            Settings = {
                BlueprintSetting:New({
                    Id = "list-v2-setting",
                    Type = "list_v2",
                    Default = defaultListValue,
                }),
            },
            Tabs = {},
            Sections = {},
        }
        local blueprint = Blueprint:New(blueprintData)

        local config = {
            ["list-v2-setting"] = {
                enabled = "true",
                elements = {
                    {
                        name = "Broken",
                        enabled = true,
                    },
                },
            },
        }

        local fixedConfig = DataPreprocessing.ValidateAndFixSettings(blueprint, config)

        D.expect(fixedConfig["list-v2-setting"]).toEqual({
            enabled = true,
            elements = { { name = "Alpha", enabled = true } },
        })
    end)

    D.test("ShouldKeepInvalidListV2ValueWhenDefaultIsAlsoInvalid", function(_ctx)
        local invalidDefault = {
            enabled = { "Alpha", "Beta" },
            elements = {
                {
                    name = "Alpha",
                    enabled = true,
                },
                {
                    name = "Beta",
                    enabled = true,
                },
            },
        }

        ---@type table
        local blueprintData = {
            Optional = false,
            KeybindingSortMode = "blueprint",
            SchemaVersion = 1,
            Settings = {
                BlueprintSetting:New({
                    Id = "list-v2-setting",
                    Type = "list_v2",
                    Default = invalidDefault,
                }),
            },
            Tabs = {},
            Sections = {},
        }
        local blueprint = Blueprint:New(blueprintData)

        local invalidConfigValue = {
            enabled = { "Gamma" },
            elements = {
                {
                    name = "Gamma",
                    enabled = true,
                },
            },
        }

        local config = {
            ["list-v2-setting"] = invalidConfigValue,
        }

        local fixedConfig = DataPreprocessing.ValidateAndFixSettings(blueprint, config)

        D.expect(fixedConfig["list-v2-setting"]).toEqual({
            enabled = { "Gamma" },
            elements = { { name = "Gamma", enabled = true } },
        })
    end)

    D.test("ShouldKeepValidListV2Setting", function(_ctx)
        local defaultListValue = {
            enabled = false,
            elements = {
                {
                    name = "Alpha",
                    enabled = false,
                },
            },
        }

        ---@type table
        local blueprintData = {
            Optional = false,
            KeybindingSortMode = "blueprint",
            SchemaVersion = 1,
            Settings = {
                BlueprintSetting:New({
                    Id = "list-v2-setting",
                    Type = "list_v2",
                    Default = defaultListValue,
                }),
            },
            Tabs = {},
            Sections = {},
        }
        local blueprint = Blueprint:New(blueprintData)

        local validListValue = {
            enabled = true,
            elements = {
                {
                    name = "Alpha",
                    enabled = true,
                },
                {
                    name = "Beta",
                    enabled = false,
                },
            },
        }

        local config = {
            ["list-v2-setting"] = validListValue,
        }

        local fixedConfig = DataPreprocessing.ValidateAndFixSettings(blueprint, config)

        D.expect(fixedConfig["list-v2-setting"]).toEqual({
            enabled = true,
            elements = {
                { name = "Alpha", enabled = true },
                { name = "Beta", enabled = false },
            },
        })
    end)

    D.test("ShouldKeepDynamicEnumStringValueUntilChoicesAreInjected", function(_ctx)
        ---@type table
        local blueprintData = {
            Optional = false,
            KeybindingSortMode = "blueprint",
            SchemaVersion = 1,
            Settings = {
                BlueprintSetting:New({
                    Id = "dynamic-enum",
                    Type = "enum",
                    Default = "runtime-default",
                    Options = {
                        Choices = {},
                    },
                }),
            },
            Tabs = {},
            Sections = {},
        }
        local blueprint = Blueprint:New(blueprintData)

        local config = {
            ["dynamic-enum"] = "manually-edited-value",
        }

        local fixedConfig = DataPreprocessing.ValidateAndFixSettings(blueprint, config)

        D.expect(fixedConfig["dynamic-enum"]).toBe("manually-edited-value")
    end)

    D.test("ShouldKeepDynamicEnumStringValueWithChoicesWhenMarkedDynamic", function(_ctx)
        ---@type table
        local blueprintData = {
            Optional = false,
            KeybindingSortMode = "blueprint",
            SchemaVersion = 1,
            Settings = {
                BlueprintSetting:New({
                    Id = "preset_karlach",
                    Type = "enum",
                    Default = "No change",
                    Options = {
                        Dynamic = true,
                        Choices = { "No change" },
                    },
                }),
            },
            Tabs = {},
            Sections = {},
        }
        local blueprint = Blueprint:New(blueprintData)

        local config = {
            ["preset_karlach"] = "Karlach AEE",
        }

        local fixedConfig = DataPreprocessing.ValidateAndFixSettings(blueprint, config)

        D.expect(fixedConfig["preset_karlach"]).toBe("Karlach AEE")
    end)

    D.test("ShouldPreserveValidSettingsWhenMixedWithInvalid", function(_ctx)
        ---@type table
        local blueprintData = {
            Optional = false,
            KeybindingSortMode = "blueprint",
            SchemaVersion = 1,
            Settings = {
                BlueprintSetting:New({
                    Id = "valid-int",
                    Type = "int",
                    Default = 42,
                }),
                BlueprintSetting:New({
                    Id = "invalid-int",
                    Type = "int",
                    Default = 100,
                }),
                BlueprintSetting:New({
                    Id = "valid-checkbox",
                    Type = "checkbox",
                    Default = true,
                }),
            },
            Tabs = {},
            Sections = {},
        }
        local blueprint = Blueprint:New(blueprintData)

        local config = {
            ["valid-int"] = 7,
            ["invalid-int"] = "not-a-number",
            ["valid-checkbox"] = false,
        }

        local fixedConfig = DataPreprocessing.ValidateAndFixSettings(blueprint, config)

        D.expect(fixedConfig["valid-int"]).toBe(7)
        D.expect(fixedConfig["invalid-int"]).toBe(100)
        D.expect(fixedConfig["valid-checkbox"]).toBe(false)
    end)
end)
