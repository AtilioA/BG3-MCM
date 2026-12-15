local StorageSyncService = Ext.Require("Shared/DynamicSettings/Services/StorageSyncService.lua")
local JsonAdapter = Ext.Require("Shared/DynamicSettings/Adapters/JsonAdapter.lua")
local SettingsService = Ext.Require("Shared/DynamicSettings/Services/SettingsService.lua")
---@type fun(storageSyncService: StorageSyncService, jsonAdapter: JsonStorageManager, settingsService: SettingsService): StorageSyncStateFixture
local NewStorageSyncStateFixture = Ext.Require("Shared/DribbleSpec/Fixtures/Sandbox.lua")

--- Preprocess raw blueprint data, then sanitize the resulting blueprint.
---@param rawData table Raw blueprint data.
---@param modUUID string UUID of the mod owning the blueprint.
---@return Blueprint|nil sanitizedBlueprint
---@return Blueprint|nil blueprint
local function preprocessAndSanitize(rawData, modUUID)
    local preprocessedData = DataPreprocessing:PreprocessData(rawData, modUUID)
    if not preprocessedData then return nil, nil end

    local blueprint = Blueprint:New(preprocessedData)
    local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)
    return sanitizedBlueprint, blueprint
end

D.describe("DataPreprocessing", { tags = { "data-preprocessing", "preprocessing", "unit" } }, function()
    -- Mutation runs list "client": a mutant can reach any write or send, so both are sandboxed deny-by-default.
    local sandbox = NewStorageSyncStateFixture(StorageSyncService, JsonAdapter, SettingsService)

    D.beforeEach(function(ctx)
        sandbox:Isolate(ctx)
    end)

    D.afterEach(function()
        sandbox.Restore()
    end)

    D.test("TestSanitizeBlueprintWithSchemaVersion", function()
        local rawData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-1",
                    Name = "Setting 1",
                    Type = "checkbox",
                    Default = true,
                },
            },
        }
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = preprocessAndSanitize(rawData, modUUID)

        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)
        D.expect(sanitizedBlueprint:GetAllSettings()["setting-1"]:GetType()).toBe("checkbox")
        D.expect(sanitizedBlueprint:RetrieveDefaultValueForSetting("setting-1")).toBe(true)
    end)

    D.test("TestSanitizeBlueprintWithoutSchemaVersion", function()
        local rawData = {}
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = preprocessAndSanitize(rawData, modUUID)
        local sanitizedWithVersion = preprocessAndSanitize({ SchemaVersion = 1 }, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
        D.expect(sanitizedWithVersion).Not.toBeNil()
    end)

    D.test("TestBlueprintAllowsTopLevelSections", function()
        local rawData = {
            SchemaVersion = 1,
            Sections = {
                {
                    SectionId = "section-1",
                    SectionName = "Section 1",
                    Settings = {
                        {
                            Id = "setting-1",
                            Name = "Setting 1",
                            Type = "checkbox",
                            Default = true,
                        },
                    },
                },
            },
        }
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = preprocessAndSanitize(rawData, modUUID)

        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)
        D.expect(sanitizedBlueprint:RetrieveDefaultValueForSetting("setting-1")).toBe(true)
        local section = sanitizedBlueprint:GetSections()[1]
        assert(section)
        D.expect(section:GetId()).toBe("section-1")
        D.expect(section:GetLocaName()).toBe("Section 1")
        D.expect(#section:GetSettings()).toBe(1)
        local sectionSetting = section:GetSettings()[1]
        assert(sectionSetting)
        D.expect(sectionSetting:GetId()).toBe("setting-1")
    end)

    D.test("TestBlueprintAllowsNoSettings", function()
        local rawData = {
            SchemaVersion = 1,
        }
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = preprocessAndSanitize(rawData, modUUID)

        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)
        D.expect(BlueprintShape:HasAnySettings(sanitizedBlueprint)).toBe(false)
    end)

    D.test("TestBlueprintShouldHaveTabsOrSettings", function()
        local modUUID = TestConstants.ModuleUUIDs[1]

        local rawDataWithTabs = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "tab-1",
                    TabName = "Main",
                    Settings = {
                        {
                            Id = "setting-1",
                            Name = "Setting 1",
                            Type = "checkbox",
                            Default = true,
                        },
                    },
                },
            },
        }

        local rawDataWithSettings = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-1",
                    Name = "Setting 1",
                    Type = "checkbox",
                    Default = true,
                },
            },
        }

        local sanitizedBlueprint1 = preprocessAndSanitize(rawDataWithTabs, modUUID)
        local sanitizedBlueprint2 = preprocessAndSanitize(rawDataWithSettings, modUUID)

        D.expect(sanitizedBlueprint1).Not.toBeNil()
        D.expect(sanitizedBlueprint2).Not.toBeNil()
        assert(sanitizedBlueprint1)
        assert(sanitizedBlueprint2)
        local firstTab = sanitizedBlueprint1:GetTabs()[1]
        assert(firstTab)
        D.expect(firstTab:GetId()).toBe("tab-1")
        local firstSetting = sanitizedBlueprint2:GetSettings()[1]
        assert(firstSetting)
        D.expect(firstSetting:GetId()).toBe("setting-1")
    end)

    D.test("TestRootSettingsBlueprintIsValidThroughUsualPath", function()
        local modUUID = TestConstants.ModuleUUIDs[1]
        local rawData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "CheckboxSetting",
                    Name = "Checkbox Setting",
                    Type = "checkbox",
                    Default = true,
                    Tooltip = "This is a checkbox setting.",
                    Description = "This setting can be toggled on or off.",
                },
            },
        }

        local sanitizedBlueprint, blueprint = preprocessAndSanitize(rawData, modUUID)
        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)
        assert(blueprint)
        D.expect(#blueprint:GetSettings()).toBe(1)
        local checkboxSetting = blueprint:GetSettings()[1]
        assert(checkboxSetting)
        D.expect(checkboxSetting:GetId()).toBe("CheckboxSetting")
    end)

    D.test("TestBlueprintCanAddRootLevelSettingWithoutTabs", function()
        local modUUID = TestConstants.ModuleUUIDs[1]
        local rawData = {
            SchemaVersion = 1,
            Settings = {},
        }

        local _sanitizedBlueprint, blueprint = preprocessAndSanitize(rawData, modUUID)
        D.expect(blueprint).Not.toBeNil()
        assert(blueprint)

        blueprint:AddSetting({
            Id = "root-setting",
            Name = "Root Setting",
            Type = "checkbox",
            Default = true,
        })

        local rootSettings = blueprint:GetSettings()
        D.expect(#rootSettings).toBe(1)
        local rootSetting = rootSettings[1]
        assert(rootSetting)
        D.expect(rootSetting:GetId()).toBe("root-setting")

        local allSettings = blueprint:GetAllSettings()
        D.expect(allSettings["root-setting"]).Not.toBeNil()
        D.expect(blueprint:RetrieveDefaultValueForSetting("root-setting")).toBe(true)

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)
        D.expect(sanitizedBlueprint).Not.toBeNil()
    end)

    D.test("TestBlueprintShouldntHaveTabsAndSettings", function()
        local rawData = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "tab-1",
                    TabName = "Main",
                    Settings = {
                        {
                            Id = "tab-setting-1",
                            Name = "Tab Setting 1",
                            Type = "checkbox",
                            Default = true,
                        },
                    },
                },
            },
            Settings = {
                {
                    Id = "root-setting-1",
                    Name = "Root Setting 1",
                    Type = "checkbox",
                    Default = true,
                },
            },
        }
        local rawDataTabsOnly = {
            SchemaVersion = 1,
            Tabs = rawData.Tabs,
        }
        local modUUID = TestConstants.ModuleUUIDs[1]

        D.expect(preprocessAndSanitize(rawDataTabsOnly, modUUID)).Not.toBeNil()
        D.expect(preprocessAndSanitize(rawData, modUUID)).toBeNil()
    end)

    D.test("TestBlueprintShouldHaveSettingsAtSomeLevel", function()
        local modUUID = TestConstants.ModuleUUIDs[1]

        local rootLevel = preprocessAndSanitize({
            SchemaVersion = 1,
            Settings = {
                { Id = "root-int", Type = "int", Default = 7 },
            },
        }, modUUID)

        local tabLevel = preprocessAndSanitize({
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "tab-1",
                    TabName = "Tab 1",
                    Settings = {
                        { Id = "tab-int", Type = "int", Default = 8 },
                    },
                },
            },
        }, modUUID)

        local sectionLevel = preprocessAndSanitize({
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "tab-1",
                    TabName = "Tab 1",
                    Sections = {
                        {
                            SectionId = "section-1",
                            SectionName = "Section 1",
                            Settings = {
                                { Id = "section-int", Type = "int", Default = 9 },
                            },
                        },
                    },
                },
            },
        }, modUUID)

        assert(rootLevel)
        assert(tabLevel)
        assert(sectionLevel)
        D.expect(rootLevel:RetrieveDefaultValueForSetting("root-int")).toBe(7)
        D.expect(tabLevel:RetrieveDefaultValueForSetting("tab-int")).toBe(8)
        D.expect(sectionLevel:RetrieveDefaultValueForSetting("section-int")).toBe(9)
    end)

    D.test("TestBlueprintShapeIncludesNestedTabSettings", function()
        local modUUID = TestConstants.ModuleUUIDs[1]
        local rawData = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "tab-1",
                    TabName = "Main",
                    Tabs = {
                        {
                            TabId = "nested-tab-1",
                            TabName = "Nested",
                            Settings = {
                                {
                                    Id = "nested-setting",
                                    Name = "Nested Setting",
                                    Type = "checkbox",
                                    Default = true,
                                },
                            },
                        },
                    },
                },
            },
        }

        local blueprint = preprocessAndSanitize(rawData, modUUID)

        D.expect(blueprint).Not.toBeNil()
        assert(blueprint)
        D.expect(blueprint:GetAllSettings()["nested-setting"]).Not.toBeNil()
        D.expect(blueprint:RetrieveDefaultValueForSetting("nested-setting")).toBe(true)

        local topLevelTab = blueprint:GetTabs()[1]
        assert(topLevelTab)
        D.expect(topLevelTab:GetId()).toBe("tab-1")
        D.expect(#topLevelTab:GetTabs()).toBe(1)

        local nestedTab = topLevelTab:GetTabs()[1]
        assert(nestedTab)
        D.expect(nestedTab:GetId()).toBe("nested-tab-1")
        D.expect(#nestedTab:GetSettings()).toBe(1)
        local nestedSetting = nestedTab:GetSettings()[1]
        assert(nestedSetting)
        D.expect(nestedSetting:GetId()).toBe("nested-setting")
    end)

    D.test("TestValidateAndFixSettingsIncludesNestedTabSettings", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "tab-1",
                    TabName = "Main",
                    Tabs = {
                        {
                            TabId = "nested-tab-1",
                            TabName = "Nested",
                            Settings = {
                                {
                                    Id = "nested-int",
                                    Name = "Nested Int",
                                    Type = "int",
                                    Default = 7,
                                },
                            },
                        },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local config = {
            ["nested-int"] = "broken",
        }

        local fixedConfig = DataPreprocessing.ValidateAndFixSettings(blueprint, config)

        D.expect(fixedConfig["nested-int"]).toBe(7)
    end)

    D.test("TestUniqueTabIds", function()
        ---@type table
        local uniqueBlueprintData = {
            SchemaVersion = 1,
            Tabs = {
                { TabId = "tab-1", TabName = "Tab 1" },
                { TabId = "tab-2", TabName = "Tab 2" },
            },
        }
        local uniqueBlueprint = Blueprint:New(uniqueBlueprintData)
        ---@type table
        local duplicateBlueprintData = {
            SchemaVersion = 1,
            Tabs = {
                { TabId = "tab-1", TabName = "Tab 1" },
                { TabId = "tab-2", TabName = "Tab 2" },
                { TabId = "tab-1", TabName = "Tab 3" },
            },
        }
        local duplicateBlueprint = Blueprint:New(duplicateBlueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        D.expect(BlueprintPreprocessing:SanitizeBlueprint(uniqueBlueprint, modUUID)).Not.toBeNil()
        D.expect(BlueprintPreprocessing:SanitizeBlueprint(duplicateBlueprint, modUUID)).toBeNil()
    end)

    D.test("TestSettingIdCannotMatchSiblingContainerId", function()
        --- Build a blueprint with a shared setting id, a nested section, and a second tab.
        ---@param sectionId string Id of the nested section.
        ---@param sectionTabId string Id of the second tab.
        ---@return Blueprint
        local function blueprintWith(sectionId, sectionTabId)
            ---@type table
            local blueprintData = {
                SchemaVersion = 1,
                Tabs = {
                    {
                        TabId = "tab-1",
                        TabName = "Tab 1",
                        Settings = { { Id = "shared", Name = "Shared", Type = "checkbox", Default = false } },
                        Sections = {
                            {
                                SectionId = sectionId,
                                SectionName = "Section",
                                Settings = {
                                    { Id = "nested", Name = "Nested", Type = "checkbox", Default = true },
                                },
                            },
                        },
                    },
                    { TabId = sectionTabId, TabName = "Tab 2" },
                },
            }
            return Blueprint:New(blueprintData)
        end
        local modUUID = TestConstants.ModuleUUIDs[1]

        D.expect(BlueprintPreprocessing:SanitizeBlueprint(blueprintWith("shared", "tab-2"), modUUID)).toBeNil()
        -- The same ID under a different parent uses a different key.
        D.expect(BlueprintPreprocessing:SanitizeBlueprint(blueprintWith("section-1", "shared"), modUUID)).Not.toBeNil()
    end)

    D.test("TestUniqueSectionIds", function()
        ---@type table
        local uniqueBlueprintData = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "tab-1",
                    TabName = "Tab 1",
                    Sections = {
                        { SectionId = "section-1", SectionName = "Section 1" },
                        { SectionId = "section-2", SectionName = "Section 2" },
                    },
                },
            },
        }
        local uniqueBlueprint = Blueprint:New(uniqueBlueprintData)
        ---@type table
        local duplicateBlueprintData = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "tab-1",
                    TabName = "Tab 1",
                    Sections = {
                        { SectionId = "section-1", SectionName = "Section 1" },
                        { SectionId = "section-2", SectionName = "Section 2" },
                        { SectionId = "section-1", SectionName = "Section 3" },
                    },
                },
            },
        }
        local duplicateBlueprint = Blueprint:New(duplicateBlueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        D.expect(BlueprintPreprocessing:SanitizeBlueprint(uniqueBlueprint, modUUID)).Not.toBeNil()
        D.expect(BlueprintPreprocessing:SanitizeBlueprint(duplicateBlueprint, modUUID)).toBeNil()
    end)

    D.test("TestUniqueSettingIds", function()
        ---@type table
        local uniqueRootLevelData = {
            SchemaVersion = 1,
            Settings = {
                { Id = "setting-a", Type = "checkbox", Default = true },
                { Id = "setting-b", Type = "checkbox", Default = false },
            },
        }
        local uniqueRootLevel = Blueprint:New(uniqueRootLevelData)
        ---@type table
        local duplicateRootLevelData = {
            SchemaVersion = 1,
            Settings = {
                { Id = "setting-a", Type = "checkbox", Default = true },
                { Id = "setting-a", Type = "checkbox", Default = false },
            },
        }
        local duplicateRootLevel = Blueprint:New(duplicateRootLevelData)
        ---@type table
        local duplicateTabLevelData = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "tab-1",
                    TabName = "Tab 1",
                    Settings = {
                        { Id = "setting-a", Type = "checkbox", Default = true },
                        { Id = "setting-a", Type = "checkbox", Default = false },
                    },
                },
            },
        }
        local duplicateTabLevel = Blueprint:New(duplicateTabLevelData)
        ---@type table
        local duplicateSectionLevelData = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "tab-1",
                    TabName = "Tab 1",
                    Sections = {
                        {
                            SectionId = "section-1",
                            SectionName = "Section 1",
                            Settings = {
                                { Id = "setting-a", Type = "checkbox", Default = true },
                                { Id = "setting-a", Type = "checkbox", Default = false },
                            },
                        },
                    },
                },
            },
        }
        local duplicateSectionLevel = Blueprint:New(duplicateSectionLevelData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        D.expect(BlueprintPreprocessing:SanitizeBlueprint(uniqueRootLevel, modUUID)).Not.toBeNil()
        D.expect(BlueprintPreprocessing:SanitizeBlueprint(duplicateRootLevel, modUUID)).toBeNil()
        D.expect(BlueprintPreprocessing:SanitizeBlueprint(duplicateTabLevel, modUUID)).toBeNil()
        D.expect(BlueprintPreprocessing:SanitizeBlueprint(duplicateSectionLevel, modUUID)).toBeNil()
    end)

    D.test("TestBlueprintDefaultForIntShouldBeNumber", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-int",
                    Type = "int",
                    Default = "not-a-number",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("TestBlueprintDefaultForFloatShouldBeNumber", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-float",
                    Type = "float",
                    Default = "not-a-number",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        ---@type table
        local validBlueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-float",
                    Type = "float",
                    Default = 1.5,
                },
            },
        }
        local validBlueprint = Blueprint:New(validBlueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        D.expect(BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)).toBeNil()
        D.expect(BlueprintPreprocessing:SanitizeBlueprint(validBlueprint, modUUID)).Not.toBeNil()
    end)

    D.test("TestBlueprintDefaultForEnumShouldBeOneOfTheOptions", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-enum",
                    Type = "enum",
                    Options = {
                        Choices = { "option-1", "option-2", "option-3" },
                    },
                    Default = "option-4",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("TestBlueprintDefaultForRadioShouldBeOneOfTheOptions", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-radio",
                    Type = "radio",
                    Options = {
                        Choices = { "option-1", "option-2", "option-3" },
                    },
                    Default = "option-4",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("TestBlueprintDefaultForCheckboxShouldBeBoolean", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-checkbox",
                    Type = "checkbox",
                    Default = "not-a-boolean",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("TestBlueprintDefaultForStringShouldBeString", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-string",
                    Type = "text",
                    Default = 42,
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("TestBlueprintDefaultForColorShouldBeVec4", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-color",
                    Type = "color_picker",
                    Default = 42,
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        ---@type table
        local correctBlueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-color",
                    Type = "color_picker",
                    Default = { 0, 0, 0, 0 },
                },
            },
        }
        local correctBlueprint = Blueprint:New(correctBlueprintData)

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)
        local sanitizedCorrectBlueprint = BlueprintPreprocessing:SanitizeBlueprint(correctBlueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
        D.expect(sanitizedCorrectBlueprint).Not.toBeNil()
    end)

    D.test("TestBlueprintDefaultForSliderIntShouldBeInteger", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-slider-int",
                    Type = "slider_int",
                    Options = {
                        Min = 0,
                        Max = 100,
                    },
                    Default = 42.5,
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("TestBlueprintDefaultForSliderFloatShouldBeNumber", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-slider-float",
                    Type = "slider_float",
                    Options = {
                        Min = 0.0,
                        Max = 100.0,
                    },
                    Default = "not-a-number",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("TestBlueprintDefaultForDragIntShouldBeInteger", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-drag-int",
                    Type = "drag_int",
                    Options = {
                        Min = 0,
                        Max = 100,
                    },
                    Default = 42.5,
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("TestBlueprintDefaultForDragFloatShouldBeNumber", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-drag-float",
                    Type = "drag_float",
                    Options = {
                        Min = 0.0,
                        Max = 100.0,
                    },
                    Default = "not-a-number",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("TestBlueprintDefaultForSliderShouldBeBetweenMinAndMax", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-slider",
                    Type = "slider_int",
                    Options = {
                        Min = 0,
                        Max = 100,
                    },
                    Default = 200,
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("TestBlueprintDefaultForDragShouldBeBetweenMinAndMax", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-drag",
                    Type = "drag_int",
                    Options = {
                        Min = 0,
                        Max = 100,
                    },
                    Default = 200,
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("BlueprintShouldHaveOptionsForEnum", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-enum",
                    Type = "enum",
                    Default = "option-1",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("BlueprintShouldAllowEmptyChoicesForDynamicEnum", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-enum",
                    Type = "enum",
                    Options = {
                        Choices = {},
                    },
                    Default = "runtime-value",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)
        D.expect(sanitizedBlueprint:RetrieveDefaultValueForSetting("setting-enum")).toBe("runtime-value")
    end)

    D.test("BlueprintDynamicFlagForEnumShouldBeBoolean", function()
        ---@type table
        local invalidBlueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-enum",
                    Type = "enum",
                    Options = {
                        Dynamic = "true",
                        Choices = { "No change" },
                    },
                    Default = "No change",
                },
            },
        }
        local invalidBlueprint = Blueprint:New(invalidBlueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(invalidBlueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("BlueprintDynamicEnumShouldAllowDefaultOutsideChoices", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-enum",
                    Type = "enum",
                    Options = {
                        Dynamic = true,
                        Choices = { "No change" },
                    },
                    Default = "Runtime Only",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)
        D.expect(sanitizedBlueprint:RetrieveDefaultValueForSetting("setting-enum")).toBe("Runtime Only")
    end)

    D.test("BlueprintShouldHaveOptionsForRadio", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-radio",
                    Type = "radio",
                    Default = "option-1",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        ---@type table
        local blueprintWithChoicesData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-radio",
                    Type = "radio",
                    Options = {
                        Choices = { "option-1", "option-2" },
                    },
                    Default = "option-1",
                },
            },
        }
        local blueprintWithChoices = Blueprint:New(blueprintWithChoicesData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        D.expect(BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)).toBeNil()
        D.expect(BlueprintPreprocessing:SanitizeBlueprint(blueprintWithChoices, modUUID)).Not.toBeNil()
    end)

    D.test("BlueprintOptionsForEnumShouldHaveAChoicesArrayOfStrings", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-enum",
                    Type = "enum",
                    Options = {
                        1,
                        2,
                        3,
                    },
                    Default = "option-1",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        ---@type table
        local blueprintWithInvalidChoiceTypeData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-enum",
                    Type = "enum",
                    Options = {
                        Choices = { "option-1", 2 },
                    },
                    Default = "option-1",
                },
            },
        }
        local blueprintWithInvalidChoiceType = Blueprint:New(blueprintWithInvalidChoiceTypeData)
        ---@type table
        local blueprintWithChoicesData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-enum",
                    Type = "enum",
                    Options = {
                        Choices = {
                            "option-1",
                            "option-2",
                        },
                    },
                    Default = "option-1",
                },
            },
        }
        local blueprintWithChoices = Blueprint:New(blueprintWithChoicesData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)
        local sanitizedBlueprintWithInvalidChoiceType =
            BlueprintPreprocessing:SanitizeBlueprint(blueprintWithInvalidChoiceType, modUUID)
        local sanitizedBlueprintWithChoices = BlueprintPreprocessing:SanitizeBlueprint(blueprintWithChoices, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
        D.expect(sanitizedBlueprintWithInvalidChoiceType).toBeNil()
        D.expect(sanitizedBlueprintWithChoices).Not.toBeNil()
    end)

    D.test("BlueprintOptionsForRadioShouldHaveAChoicesArrayOfStrings", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-radio",
                    Type = "radio",
                    Options = {
                        1,
                        2,
                        3,
                    },
                    Default = "option-1",
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        ---@type table
        local blueprintWithInvalidChoiceTypeData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-radio",
                    Type = "radio",
                    Options = {
                        Choices = { "option-1", 2 },
                    },
                    Default = "option-1",
                },
            },
        }
        local blueprintWithInvalidChoiceType = Blueprint:New(blueprintWithInvalidChoiceTypeData)
        ---@type table
        local blueprintWithChoicesData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-radio",
                    Type = "radio",
                    Options = {
                        Choices = {
                            "option-1",
                            "option-2",
                        },
                    },
                    Default = "option-1",
                },
            },
        }
        local blueprintWithChoices = Blueprint:New(blueprintWithChoicesData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)
        local sanitizedBlueprintWithInvalidChoiceType =
            BlueprintPreprocessing:SanitizeBlueprint(blueprintWithInvalidChoiceType, modUUID)
        local sanitizedBlueprintWithChoices = BlueprintPreprocessing:SanitizeBlueprint(blueprintWithChoices, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
        D.expect(sanitizedBlueprintWithInvalidChoiceType).toBeNil()
        D.expect(sanitizedBlueprintWithChoices).Not.toBeNil()
    end)

    D.test("BlueprintShouldHaveMinAndMaxForSlider", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-slider",
                    Type = "slider_int",
                    Default = 50,
                    Options = {},
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        ---@type table
        local validBlueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-slider",
                    Type = "slider_int",
                    Default = 50,
                    Options = {
                        Min = 0,
                        Max = 100,
                    },
                },
            },
        }
        local validBlueprint = Blueprint:New(validBlueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        D.expect(BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)).toBeNil()
        D.expect(BlueprintPreprocessing:SanitizeBlueprint(validBlueprint, modUUID)).Not.toBeNil()
    end)

    D.test("BlueprintMinAndMaxForSliderShouldBeNumbers", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-slider",
                    Type = "slider_int",
                    Default = 50,
                    Options = {
                        Min = "0",
                        Max = "100",
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("BlueprintMinShouldBeLessThanMaxForSlider", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-slider",
                    Type = "slider_int",
                    Default = 50,
                    Options = {
                        Min = 50,
                        Max = 50,
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)

        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("TestBlueprintVisibleIfRejectsUnknownSettingId", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "master-toggle",
                    Type = "checkbox",
                    Default = true,
                },
                {
                    Id = "dependent-setting",
                    Type = "text",
                    Default = "ok",
                    VisibleIf = {
                        Conditions = {
                            {
                                SettingId = "missing-setting",
                                Operator = "==",
                                ExpectedValue = true,
                            },
                        },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, TestConstants.ModuleUUIDs[1])
        D.expect(sanitizedBlueprint).toBeNil()

        ---@type table
        local blueprintWithKnownSettingIdData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "master-toggle",
                    Type = "checkbox",
                    Default = true,
                },
                {
                    Id = "dependent-setting",
                    Type = "text",
                    Default = "ok",
                    VisibleIf = {
                        Conditions = {
                            {
                                SettingId = "master-toggle",
                                Operator = "==",
                                ExpectedValue = true,
                            },
                        },
                    },
                },
            },
        }
        local blueprintWithKnownSettingId = Blueprint:New(blueprintWithKnownSettingIdData)

        D.expect(BlueprintPreprocessing:SanitizeBlueprint(blueprintWithKnownSettingId, TestConstants.ModuleUUIDs[1])).Not
            .toBeNil()
    end)

    D.test("TestBlueprintVisibleIfAllowsValidCondition", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "master-toggle",
                    Type = "checkbox",
                    Default = true,
                },
                {
                    Id = "dependent-setting",
                    Type = "text",
                    Default = "ok",
                    VisibleIf = {
                        LogicalOperator = "and",
                        Conditions = {
                            {
                                SettingId = "master-toggle",
                                Operator = "==",
                                ExpectedValue = true,
                            },
                        },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, TestConstants.ModuleUUIDs[1])
        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)
        local dependentSetting = sanitizedBlueprint:GetSettingById("dependent-setting")
        assert(dependentSetting)
        local logicalOperator = dependentSetting:GetVisibleIf().LogicalOperator
        assert(logicalOperator)
        D.expect(logicalOperator).toBe("and")
    end)

    D.test("TestBlueprintVisibleIfRejectsEmptyConditionGroup", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "master-toggle",
                    Type = "checkbox",
                    Default = true,
                },
                {
                    Id = "dependent-setting",
                    Type = "text",
                    Default = "ok",
                    VisibleIf = {},
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, TestConstants.ModuleUUIDs[1])
        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("TestBlueprintVisibleIfWarnsOnAdditionalGroupFields", function(ctx)
        local warnings = {}
        ctx.stub(_G, "MCMWarn", function(_, fmt, ...)
            local message = tostring(fmt)
            if select("#", ...) > 0 then message = string.format(tostring(fmt), ...) end
            table.insert(warnings, message)
        end)

        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "master-toggle",
                    Type = "checkbox",
                    Default = true,
                },
                {
                    Id = "dependent-setting",
                    Type = "text",
                    Default = "ok",
                    VisibleIf = {
                        Conditions = {
                            {
                                SettingId = "master-toggle",
                                Operator = "==",
                                ExpectedValue = true,
                            },
                        },
                        ExtraField = true,
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, TestConstants.ModuleUUIDs[1])
        D.expect(sanitizedBlueprint).Not.toBeNil()
        D.expect(table.concat(warnings, "\n")).toContain("ExtraField")
    end)

    D.test("TestBlueprintVisibleIfWarnsOnAdditionalConditionFields", function(ctx)
        local warnings = {}
        ctx.stub(_G, "MCMWarn", function(_, fmt, ...)
            local message = tostring(fmt)
            if select("#", ...) > 0 then message = string.format(tostring(fmt), ...) end
            table.insert(warnings, message)
        end)

        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "master-toggle",
                    Type = "checkbox",
                    Default = true,
                },
                {
                    Id = "dependent-setting",
                    Type = "text",
                    Default = "ok",
                    VisibleIf = {
                        Conditions = {
                            {
                                SettingId = "master-toggle",
                                Operator = "==",
                                ExpectedValue = true,
                                ExtraField = "nope",
                            },
                        },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, TestConstants.ModuleUUIDs[1])
        D.expect(sanitizedBlueprint).Not.toBeNil()
        D.expect(table.concat(warnings, "\n")).toContain("ExtraField")
    end)

    D.test("TestBlueprintVisibleIfAllowsNumberExpectedValue", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "master-toggle",
                    Type = "checkbox",
                    Default = true,
                },
                {
                    Id = "dependent-setting",
                    Type = "text",
                    Default = "ok",
                    VisibleIf = {
                        Conditions = {
                            {
                                SettingId = "master-toggle",
                                Operator = "==",
                                ExpectedValue = 1,
                            },
                        },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, TestConstants.ModuleUUIDs[1])
        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)
        local dependentSetting = sanitizedBlueprint:GetSettingById("dependent-setting")
        assert(dependentSetting)
        local condition = dependentSetting:GetVisibleIf().Conditions[1]
        assert(condition)
        D.expect(condition.ExpectedValue).toBe(1)
    end)

    D.test("TestBlueprintVisibleIfAllowsRelationalOperatorWithStringExpectedValue", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "master-toggle",
                    Type = "checkbox",
                    Default = true,
                },
                {
                    Id = "dependent-setting",
                    Type = "text",
                    Default = "ok",
                    VisibleIf = {
                        Conditions = {
                            {
                                SettingId = "master-toggle",
                                Operator = ">",
                                ExpectedValue = "1",
                            },
                        },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, TestConstants.ModuleUUIDs[1])
        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)
        local dependentSetting = sanitizedBlueprint:GetSettingById("dependent-setting")
        assert(dependentSetting)
        local condition = dependentSetting:GetVisibleIf().Conditions[1]
        assert(condition)
        D.expect(condition.ExpectedValue).toBe("1")
    end)

    D.test("TestBlueprintVisibleIfAllowsRelationalOperatorWithBooleanExpectedValue", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "master-toggle",
                    Type = "checkbox",
                    Default = true,
                },
                {
                    Id = "dependent-setting",
                    Type = "text",
                    Default = "ok",
                    VisibleIf = {
                        Conditions = {
                            {
                                SettingId = "master-toggle",
                                Operator = "<=",
                                ExpectedValue = true,
                            },
                        },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, TestConstants.ModuleUUIDs[1])
        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)
        local dependentSetting = sanitizedBlueprint:GetSettingById("dependent-setting")
        assert(dependentSetting)
        local condition = dependentSetting:GetVisibleIf().Conditions[1]
        assert(condition)
        D.expect(condition.ExpectedValue).toBe(true)
    end)

    D.test("TestBlueprintVisibleIfAllowsRelationalOperatorWithNumberExpectedValue", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "master-toggle",
                    Type = "checkbox",
                    Default = true,
                },
                {
                    Id = "dependent-setting",
                    Type = "text",
                    Default = "ok",
                    VisibleIf = {
                        Conditions = {
                            {
                                SettingId = "master-toggle",
                                Operator = ">=",
                                ExpectedValue = 1,
                            },
                        },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, TestConstants.ModuleUUIDs[1])
        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)
        local dependentSetting = sanitizedBlueprint:GetSettingById("dependent-setting")
        assert(dependentSetting)
        local condition = dependentSetting:GetVisibleIf().Conditions[1]
        assert(condition)
        D.expect(condition.Operator).toBe(">=")
    end)

    D.test("TestBlueprintVisibleIfRejectsDuplicateConditions", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "master-toggle",
                    Type = "checkbox",
                    Default = true,
                },
                {
                    Id = "dependent-setting",
                    Type = "text",
                    Default = "ok",
                    VisibleIf = {
                        Conditions = {
                            {
                                SettingId = "master-toggle",
                                Operator = "==",
                                ExpectedValue = true,
                            },
                            {
                                SettingId = "master-toggle",
                                Operator = "==",
                                ExpectedValue = true,
                            },
                        },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, TestConstants.ModuleUUIDs[1])
        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("TestBlueprintVisibleIfAllowsValidOrConditionGroup", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "master-toggle",
                    Type = "checkbox",
                    Default = true,
                },
                {
                    Id = "mode",
                    Type = "text",
                    Default = "expert",
                },
                {
                    Id = "dependent-setting",
                    Type = "text",
                    Default = "ok",
                    VisibleIf = {
                        LogicalOperator = "or",
                        Conditions = {
                            {
                                SettingId = "master-toggle",
                                Operator = "==",
                                ExpectedValue = true,
                            },
                            {
                                SettingId = "mode",
                                Operator = "==",
                                ExpectedValue = "expert",
                            },
                        },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, TestConstants.ModuleUUIDs[1])
        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)

        local dependentSetting = sanitizedBlueprint:GetSettingById("dependent-setting")
        assert(dependentSetting)
        local visibleIf = dependentSetting:GetVisibleIf()
        assert(visibleIf)
        local logicalOperator = visibleIf.LogicalOperator
        assert(logicalOperator)
        D.expect(logicalOperator).toBe("or")
        D.expect(#visibleIf.Conditions).toBe(2)
        local firstCondition = visibleIf.Conditions[1]
        assert(firstCondition)
        D.expect(firstCondition.SettingId).toBe("master-toggle")
        D.expect(firstCondition.Operator).toBe("==")
        D.expect(firstCondition.ExpectedValue).toBe(true)
        local secondCondition = visibleIf.Conditions[2]
        assert(secondCondition)
        D.expect(secondCondition.SettingId).toBe("mode")
        D.expect(secondCondition.Operator).toBe("==")
        D.expect(secondCondition.ExpectedValue).toBe("expert")
    end)

    D.test("TestBlueprintVisibleIfAllowsValidTabAndSectionConditions", function()
        ---@type table
        local blueprintData = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "main-tab",
                    TabName = "Main",
                    VisibleIf = {
                        Conditions = {
                            {
                                SettingId = "master-toggle",
                                Operator = "==",
                                ExpectedValue = true,
                            },
                        },
                    },
                    Settings = {
                        {
                            Id = "master-toggle",
                            Type = "checkbox",
                            Default = true,
                        },
                    },
                    Sections = {
                        {
                            SectionId = "main-section",
                            SectionName = "Main Section",
                            VisibleIf = {
                                Conditions = {
                                    {
                                        SettingId = "master-toggle",
                                        Operator = "==",
                                        ExpectedValue = true,
                                    },
                                },
                            },
                            Settings = {
                                {
                                    Id = "inner-setting",
                                    Type = "text",
                                    Default = "ok",
                                },
                            },
                        },
                    },
                },
            },
        }
        local blueprint = Blueprint:New(blueprintData)

        local sanitizedBlueprint = BlueprintPreprocessing:SanitizeBlueprint(blueprint, TestConstants.ModuleUUIDs[1])
        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)

        local tab = sanitizedBlueprint:GetTabs()[1]
        assert(tab)
        local section = tab:GetSections()[1]
        assert(section)
        local tabCondition = tab:GetVisibleIf().Conditions[1]
        assert(tabCondition)
        D.expect(tabCondition.SettingId).toBe("master-toggle")
        D.expect(tabCondition.Operator).toBe("==")
        D.expect(tabCondition.ExpectedValue).toBe(true)
        local sectionCondition = section:GetVisibleIf().Conditions[1]
        assert(sectionCondition)
        D.expect(sectionCondition.SettingId).toBe("master-toggle")
        D.expect(sectionCondition.Operator).toBe("==")
        D.expect(sectionCondition.ExpectedValue).toBe(true)
    end)

    D.test("TestKeybindingV2OptionFlagsMustBeBoolean", function()
        ---@type table
        local invalidBlueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "kb-setting",
                    Type = "keybinding_v2",
                    Default = {
                        Keyboard = { Key = "A", ModifierKeys = {} },
                        Enabled = true,
                    },
                    Options = {
                        ShouldTriggerOnRepeat = "true",
                    },
                },
            },
        }
        local invalidBlueprint = Blueprint:New(invalidBlueprintData)

        ---@type table
        local validBlueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "kb-setting",
                    Type = "keybinding_v2",
                    Default = {
                        Keyboard = { Key = "A", ModifierKeys = {} },
                        Enabled = true,
                    },
                    Options = {
                        ShouldTriggerOnRepeat = true,
                        IsDeveloperOnly = false,
                        ShouldTriggerOnKeyUp = true,
                        ShouldTriggerOnKeyDown = false,
                        BlockIfLevelNotStarted = true,
                        PreventAction = false,
                        SkipCallback = false,
                        AllowConflict = true,
                    },
                },
            },
        }
        local validBlueprint = Blueprint:New(validBlueprintData)

        local invalidResult = BlueprintPreprocessing:SanitizeBlueprint(invalidBlueprint, TestConstants.ModuleUUIDs[1])
        local validResult = BlueprintPreprocessing:SanitizeBlueprint(validBlueprint, TestConstants.ModuleUUIDs[1])

        D.expect(invalidResult).toBeNil()
        D.expect(validResult).Not.toBeNil()
    end)

    D.test("TestKeybindingV2DefaultMustBeTable", function()
        local defaults = { true, 42, { Keyboard = 5, Mouse = { Button = 1 } }, { Keyboard = { Key = {} } } }
        for _, default in ipairs(defaults) do
            ---@type table
            local blueprintData = {
                SchemaVersion = 1,
                Settings = { { Id = "kb-setting", Type = "keybinding_v2", Default = default } },
            }
            local blueprint = Blueprint:New(blueprintData)

            D.expect(BlueprintPreprocessing:SanitizeBlueprint(blueprint, TestConstants.ModuleUUIDs[1])).toBeNil()
        end
    end)

    D.test("TestKeybindingV2MouseDefaultButtonBounds", function()
        ---@type table
        local validBlueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "kb-mouse-valid",
                    Type = "keybinding_v2",
                    Default = {
                        Mouse = {
                            Button = 1,
                            ModifierKeys = { "LCTRL" },
                        },
                        Enabled = true,
                    },
                },
            },
        }
        local validBlueprint = Blueprint:New(validBlueprintData)

        ---@type table
        local invalidBlueprintData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "kb-mouse-invalid",
                    Type = "keybinding_v2",
                    Default = {
                        Mouse = {
                            Button = 0,
                            ModifierKeys = {},
                        },
                        Enabled = true,
                    },
                },
            },
        }
        local invalidBlueprint = Blueprint:New(invalidBlueprintData)

        local validResult = BlueprintPreprocessing:SanitizeBlueprint(validBlueprint, TestConstants.ModuleUUIDs[1])
        local invalidResult = BlueprintPreprocessing:SanitizeBlueprint(invalidBlueprint, TestConstants.ModuleUUIDs[1])

        D.expect(validResult).Not.toBeNil()
        D.expect(invalidResult).toBeNil()
    end)

    D.test("TestKeybindingV2KeyboardDefaultModifiersCanonicalizeToEmptyList", function()
        local rawData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "kb-empty-keyboard-modifier",
                    Type = "keybinding_v2",
                    Default = {
                        Keyboard = {
                            Key = "A",
                            ModifierKeys = { "", "NONE", "none" },
                        },
                        Enabled = true,
                    },
                },
            },
        }

        local sanitizedBlueprint = preprocessAndSanitize(rawData, TestConstants.ModuleUUIDs[1])

        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)

        local setting = sanitizedBlueprint:GetSettings()[1]
        assert(setting)
        local keyboardValue = setting:GetDefault()
        ---@cast keyboardValue KeybindingV2KeyboardValue
        local keyboardDefault = keyboardValue.Keyboard
        D.expect(keyboardDefault.ModifierKeys).toEqual({})
    end)

    D.test("TestKeybindingV2MouseDefaultModifiersCanonicalizeToEmptyList", function()
        local rawData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "kb-empty-mouse-modifier",
                    Type = "keybinding_v2",
                    Default = {
                        Mouse = {
                            Button = 1,
                            ModifierKeys = { "", "NONE", "none" },
                        },
                        Enabled = true,
                    },
                },
            },
        }

        local sanitizedBlueprint = preprocessAndSanitize(rawData, TestConstants.ModuleUUIDs[1])

        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)

        local setting = sanitizedBlueprint:GetSettings()[1]
        assert(setting)
        local mouseValue = setting:GetDefault()
        ---@cast mouseValue KeybindingV2MouseValue
        local mouseDefault = mouseValue.Mouse
        D.expect(mouseDefault.ModifierKeys).toEqual({})
    end)

    D.test("TestKeybindingV2InvalidModifierStillFailsPreprocessing", function()
        local rawData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "kb-invalid-modifier",
                    Type = "keybinding_v2",
                    Default = {
                        Keyboard = {
                            Key = "A",
                            ModifierKeys = { "LCTRL_BAD" },
                        },
                        Enabled = true,
                    },
                },
            },
        }

        local sanitizedBlueprint = preprocessAndSanitize(rawData, TestConstants.ModuleUUIDs[1])
        D.expect(sanitizedBlueprint).toBeNil()
    end)

    D.test("TestHasSchemaVersionsEntry", function()
        ---@type table
        local validBlueprintData = {
            SchemaVersion = 1,
        }
        local validData = Blueprint:New(validBlueprintData)

        local invalidData1 = {}

        -- A string SchemaVersion is the invalid input under test.
        local invalidOptions = { SchemaVersion = "1" }
        ---@cast invalidOptions { SchemaVersion: number }
        local invalidData2 = Blueprint:New(invalidOptions)

        D.expect(BlueprintPreprocessing:HasSchemaVersionsEntry(validData)).toBe(true)
        D.expect(BlueprintPreprocessing:HasSchemaVersionsEntry(invalidData1)).toBe(false)
        D.expect(BlueprintPreprocessing:HasSchemaVersionsEntry(invalidData2)).toBe(false)
    end)

    --- Build raw blueprint data with one tab, one section, and one setting in each.
    ---@return table
    local function buildPreprocessTestData()
        return {
            SchemaVersion = 1,
            ModName = "Test Mod",
            Tabs = {
                {
                    TabId = "tab-1",
                    TabName = "Tab 1",
                    Settings = {
                        {
                            Id = "setting-1",
                            Name = "Setting 1",
                            Type = "boolean",
                            Default = true,
                            Description = "Description 1",
                            Tooltip = "Tooltip 1",
                        },
                    },
                    Sections = {
                        {
                            SectionId = "section-1",
                            SectionName = "Section 1",
                            Settings = {
                                {
                                    Id = "setting-2",
                                    Name = "Setting 2",
                                    Type = "number",
                                    Default = 42,
                                    Description = "Description 2",
                                    Tooltip = "Tooltip 2",
                                },
                            },
                        },
                    },
                },
            },
        }
    end

    D.test("TestPreprocessData", function()
        local preprocessedData = DataPreprocessing:PreprocessData(buildPreprocessTestData(), ModuleUUID)

        if preprocessedData == nil then error("Preprocessed data is nil") end
        D.expect(preprocessedData.SchemaVersion).toBe(1)
        D.expect(preprocessedData.ModName).toBe("Test Mod")
        D.expect(#preprocessedData.Tabs).toBe(1)

        local alphabeticalData = DataPreprocessing:PreprocessData({
            SchemaVersion = 1,
            KeybindingSortMode = KeybindingSortMode.ALPHABETICAL,
        }, ModuleUUID)
        D.expect(alphabeticalData.KeybindingSortMode).toBe("alphabetical")

        local tab = preprocessedData.Tabs[1]
        assert(tab)
        D.expect(tab:GetId()).toBe("tab-1")
        D.expect(tab:GetTabName()).toBe("Tab 1")
        D.expect(#tab:GetSettings()).toBe(1)
        D.expect(#tab:GetSections()).toBe(1)

        local setting1 = tab:GetSettings()[1]
        assert(setting1)
        D.expect(setting1:GetId()).toBe("setting-1")
        D.expect(setting1:GetName()).toBe("Setting 1")
        D.expect(setting1:GetType()).toBe("boolean")
        D.expect(setting1:GetDefault()).toBe(true)
        D.expect(setting1:GetDescription()).toBe("Description 1")
        D.expect(setting1:GetTooltip()).toBe("Tooltip 1")

        local section1 = tab:GetSections()[1]
        assert(section1)
        D.expect(section1:GetId()).toBe("section-1")
        D.expect(section1:GetLocaName()).toBe("Section 1")
        D.expect(#section1:GetSettings()).toBe(1)

        local setting2 = section1:GetSettings()[1]
        assert(setting2)
        D.expect(setting2:GetId()).toBe("setting-2")
        D.expect(setting2:GetName()).toBe("Setting 2")
        D.expect(setting2:GetType()).toBe("number")
        D.expect(setting2:GetDefault()).toBe(42)
        D.expect(setting2:GetDescription()).toBe("Description 2")
        D.expect(setting2:GetTooltip()).toBe("Tooltip 2")
    end)

    D.test("TestBlueprintDefaultsKeybindingSortMode", function()
        local rawData = {
            SchemaVersion = 1,
            Settings = {
                {
                    Id = "setting-1",
                    Name = "Setting 1",
                    Type = "checkbox",
                    Default = true,
                },
            },
        }
        local modUUID = TestConstants.ModuleUUIDs[1]

        local sanitizedBlueprint, blueprint = preprocessAndSanitize(rawData, modUUID)

        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)
        assert(blueprint)
        D.expect(blueprint:GetKeybindingSortMode()).toBe("blueprint")
    end)

    D.test("TabsCanHaveEitherTabIdOrId", function()
        local modUUID = TestConstants.ModuleUUIDs[1]

        local rawDataWithTabId = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "tab-1",
                    TabName = "Tab 1",
                    Settings = {
                        {
                            Id = "setting-1",
                            Name = "Setting 1",
                            Type = "checkbox",
                            Default = true,
                        },
                    },
                },
            },
        }

        local rawDataWithIdAlias = {
            SchemaVersion = 1,
            Tabs = {
                {
                    Id = "tab-2",
                    TabName = "Tab 2",
                    Settings = {
                        {
                            Id = "setting-2",
                            Name = "Setting 2",
                            Type = "checkbox",
                            Default = true,
                        },
                    },
                },
            },
        }

        local rawDataWithoutAnyTabId = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabName = "Tab 3",
                    Settings = {
                        {
                            Id = "setting-3",
                            Name = "Setting 3",
                            Type = "checkbox",
                            Default = true,
                        },
                    },
                },
            },
        }

        local blueprintWithTabId = Blueprint:New(DataPreprocessing:PreprocessData(rawDataWithTabId, modUUID))
        local blueprintWithIdAlias = Blueprint:New(DataPreprocessing:PreprocessData(rawDataWithIdAlias, modUUID))
        local invalidBlueprint = Blueprint:New(DataPreprocessing:PreprocessData(rawDataWithoutAnyTabId, modUUID))

        local validTab1 = BlueprintPreprocessing:SanitizeBlueprint(blueprintWithTabId, modUUID)
        local validTab2 = BlueprintPreprocessing:SanitizeBlueprint(blueprintWithIdAlias, modUUID)
        local invalidTab = BlueprintPreprocessing:SanitizeBlueprint(invalidBlueprint, modUUID)

        D.expect(validTab1).Not.toBeNil()
        D.expect(validTab2).Not.toBeNil()
        local aliasTab = blueprintWithIdAlias:GetTabs()[1]
        assert(aliasTab)
        D.expect(aliasTab:GetId()).toBe("tab-2")
        D.expect(invalidTab).toBeNil()
    end)

    D.test("TabsCanHaveEitherTabNameOrName", function()
        local modUUID = TestConstants.ModuleUUIDs[1]

        local rawDataWithTabName = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "tab-1",
                    TabName = "Tab 1",
                    Settings = {
                        {
                            Id = "setting-1",
                            Name = "Setting 1",
                            Type = "checkbox",
                            Default = true,
                        },
                    },
                },
            },
        }

        local rawDataWithNameAlias = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "tab-2",
                    Name = "Tab 2",
                    Settings = {
                        {
                            Id = "setting-2",
                            Name = "Setting 2",
                            Type = "checkbox",
                            Default = true,
                        },
                    },
                },
            },
        }

        local rawDataWithoutAnyTabName = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "tab-3",
                    Settings = {
                        {
                            Id = "setting-3",
                            Name = "Setting 3",
                            Type = "checkbox",
                            Default = true,
                        },
                    },
                },
            },
        }

        local blueprintWithTabName = Blueprint:New(DataPreprocessing:PreprocessData(rawDataWithTabName, modUUID))
        local blueprintWithNameAlias = Blueprint:New(DataPreprocessing:PreprocessData(rawDataWithNameAlias, modUUID))
        local invalidBlueprint = Blueprint:New(DataPreprocessing:PreprocessData(rawDataWithoutAnyTabName, modUUID))

        local validTab1 = BlueprintPreprocessing:SanitizeBlueprint(blueprintWithTabName, modUUID)
        local validTab2 = BlueprintPreprocessing:SanitizeBlueprint(blueprintWithNameAlias, modUUID)
        local invalidTab = BlueprintPreprocessing:SanitizeBlueprint(invalidBlueprint, modUUID)

        D.expect(validTab1).Not.toBeNil()
        D.expect(validTab2).Not.toBeNil()
        local aliasTab = blueprintWithNameAlias:GetTabs()[1]
        assert(aliasTab)
        D.expect(aliasTab:GetTabName()).toBe("Tab 2")
        D.expect(invalidTab).toBeNil()
    end)

    D.test("SectionsCanHaveEitherSectionIdOrId", function()
        local validSectionData1 = {
            SectionId = "section-1",
            SectionName = "Section 1",
        }
        local validSectionData2 = {
            Id = "section-2",
            SectionName = "Section 2",
        }
        local invalidSectionData = {
            SectionName = "Section 3",
        }

        local validSection1 = DataPreprocessing:PreprocessSection(validSectionData1, TestConstants.ModuleUUIDs[1])
        local validSection2 = DataPreprocessing:PreprocessSection(validSectionData2, TestConstants.ModuleUUIDs[1])
        local invalidSection = DataPreprocessing:PreprocessSection(invalidSectionData, TestConstants.ModuleUUIDs[1])

        assert(validSection1)
        assert(validSection2)
        D.expect(validSection1:GetId()).toBe("section-1")
        D.expect(validSection2:GetId()).toBe("section-2")
        D.expect(invalidSection).toBeNil()
    end)

    D.test("SectionsCanHaveEitherSectionNameOrName", function()
        local validSectionData1 = {
            SectionId = "section-1",
            SectionName = "Section 1",
        }
        local validSectionData2 = {
            Id = "section-2",
            Name = "Section 2",
        }
        local invalidSectionData = {
            SectionId = "section-3",
        }

        local validSection1 = DataPreprocessing:PreprocessSection(validSectionData1, TestConstants.ModuleUUIDs[1])
        local validSection2 = DataPreprocessing:PreprocessSection(validSectionData2, TestConstants.ModuleUUIDs[1])
        local invalidSection = DataPreprocessing:PreprocessSection(invalidSectionData, TestConstants.ModuleUUIDs[1])

        assert(validSection1)
        assert(validSection2)
        D.expect(validSection1:GetLocaName()).toBe("Section 1")
        D.expect(validSection2:GetLocaName()).toBe("Section 2")
        D.expect(invalidSection).toBeNil()
    end)

    D.test("SectionIdAndNameAliasesSurviveTheBlueprintPipeline", function()
        local rawData = {
            SchemaVersion = 1,
            Tabs = {
                {
                    TabId = "alias-tab",
                    TabName = "Alias Tab",
                    Sections = {
                        {
                            Id = "alias-section",
                            Name = "Alias Section",
                            Settings = {
                                {
                                    Id = "alias-setting",
                                    Type = "checkbox",
                                    Default = true,
                                },
                            },
                        },
                    },
                },
            },
        }

        local sanitizedBlueprint = preprocessAndSanitize(rawData, TestConstants.ModuleUUIDs[1])

        D.expect(sanitizedBlueprint).Not.toBeNil()
        assert(sanitizedBlueprint)
        local aliasTab = sanitizedBlueprint:GetTabs()[1]
        assert(aliasTab)
        local section = aliasTab:GetSections()[1]
        assert(section)
        D.expect(section:GetId()).toBe("alias-section")
        D.expect(section:GetLocaName()).toBe("Alias Section")
        D.expect(#section:GetSettings()).toBe(1)
        local aliasSetting = section:GetSettings()[1]
        assert(aliasSetting)
        D.expect(aliasSetting:GetId()).toBe("alias-setting")
        D.expect(sanitizedBlueprint:RetrieveDefaultValueForSetting("alias-setting")).toBe(true)
    end)

    D.test("TestPreprocessDataKeepsTabAndSectionDescriptionsAndHandles", function()
        local tabHandles = { NameHandle = "tab-name-handle" }
        local sectionHandles = { NameHandle = "section-name-handle" }
        local data = DataPreprocessing:PreprocessData({
            Tabs = {
                { TabId = "tab-a", TabName = "Tab A", TabDescription = "tab desc", Handles = tabHandles },
                { Id = "tab-b", Name = "Tab B", Description = "tab alias desc" },
            },
            Sections = {
                {
                    SectionId = "section-a",
                    SectionName = "Section A",
                    SectionDescription = "section desc",
                    Handles = sectionHandles,
                },
                { Id = "section-b", Name = "Section B", Description = "section alias desc" },
            },
        }, TestConstants.ModuleUUIDs[1])

        local tabA = data.Tabs[1]
        assert(tabA)
        D.expect(tabA:GetTabDescription()).toBe("tab desc")
        D.expect(tabA:GetHandles()).toBe(tabHandles)
        local tabB = data.Tabs[2]
        assert(tabB)
        D.expect(tabB:GetTabDescription()).toBe("tab alias desc")
        local sectionA = data.Sections[1]
        assert(sectionA)
        D.expect(sectionA:GetDescription()).toBe("section desc")
        D.expect(sectionA:GetHandles()).toBe(sectionHandles)
        local sectionB = data.Sections[2]
        assert(sectionB)
        D.expect(sectionB:GetDescription()).toBe("section alias desc")
    end)

    D.test("TestPreprocessTabRejectsTabWithoutIdOrName", function()
        D.expect(DataPreprocessing:PreprocessTab({ TabName = "No Id" }, TestConstants.ModuleUUIDs[1])).toBeNil()
        D.expect(DataPreprocessing:PreprocessTab({ TabId = "no-name" }, TestConstants.ModuleUUIDs[1])).toBeNil()
        D.expect(DataPreprocessing:PreprocessTab({ TabId = "valid", TabName = "Valid" }, TestConstants.ModuleUUIDs[1])).Not
            .toBeNil()
    end)

    D.test("TestPreprocessSectionKeepsNestedTabs", function()
        local section = DataPreprocessing:PreprocessSection({
            SectionId = "section-a",
            SectionName = "Section A",
            Tabs = { { TabId = "nested-tab", TabName = "Nested Tab" } },
        }, TestConstants.ModuleUUIDs[1])

        assert(section)
        D.expect(#section:GetTabs()).toBe(1)
        local nestedTab = section:GetTabs()[1]
        assert(nestedTab)
        D.expect(nestedTab:GetId()).toBe("nested-tab")
    end)

    D.test("TestValidateSettingRejectsUnknownSettingType", function(ctx)
        local previousModUUID = BlueprintPreprocessing.currentmodUUID
        ctx.sandbox:TrackRestore(function()
            BlueprintPreprocessing.currentmodUUID = previousModUUID
        end)
        BlueprintPreprocessing.currentmodUUID = ModuleUUID
        local setting = BlueprintSetting:New({ Id = "unknown-type-setting", Type = "no-such-type", Default = 1 })

        D.expect(DataPreprocessing.ValidateSetting(setting, 1)).toBe(false)
    end)
    D.test("ListFolder is trimmed before grouping", function()
        local result = DataPreprocessing:PreprocessData({ ListFolder = "  Libraries  " }, TestConstants.ModuleUUIDs[1])
        D.expect(result.ListFolder).toBe("Libraries")
    end)
end)

D.describe("List enabled blueprint regression", { tags = { "list-enabled-regression" } }, function()
    ---@param default table<string, any>
    ---@return Blueprint|nil
    local function build(default)
        local blueprint = preprocessAndSanitize({
            SchemaVersion = 1,
            Settings = {
                { Id = "list", Type = "list_v2", Default = default },
            },
        }, TestConstants.ModuleUUIDs[1])
        return blueprint
    end

    D.test("aliases preserve false and default omitted item state", function()
        local blueprint = build({
            enabled = false,
            Enabled = true,
            elements = { { name = "one" }, { name = "two", enabled = false, note = "kept" } },
            Elements = { { name = "ignored", enabled = true } },
            note = "kept",
        })
        D.expect(blueprint).Not.toBeNil()
        assert(blueprint)
        local value = blueprint:RetrieveDefaultValueForSetting("list")
        ---@cast value { enabled: boolean, note: string, elements: { name: string, enabled: boolean, note?: string }[], Enabled?: boolean, Elements?: table }
        D.expect(value.enabled).toBe(false)
        D.expect(value.Enabled).toBeNil()
        D.expect(value.Elements).toBeNil()
        D.expect(value.elements[1].enabled).toBe(true)
        D.expect(value.elements[2].enabled).toBe(false)
        D.expect(value.elements[2].note).toBe("kept")
        D.expect(value.note).toBe("kept")
        value.elements[1].enabled = false
        local freshValue = blueprint:RetrieveDefaultValueForSetting("list")
        ---@cast freshValue ListV2SettingValue
        local freshFirst = freshValue.elements[1]
        assert(freshFirst)
        D.expect(freshFirst.enabled).toBe(true)
    end)

    D.test("uppercase aliases and string whole-list boolean", function()
        local blueprint = build({ Enabled = "false", Elements = { { name = "one", enabled = false } } })
        D.expect(blueprint).Not.toBeNil()
        assert(blueprint)
        local value = blueprint:RetrieveDefaultValueForSetting("list")
        ---@cast value { enabled: boolean, elements: { name: string, enabled: boolean }[] }
        D.expect(value.enabled).toBe(false)
        local firstElement = value.elements[1]
        assert(firstElement)
        D.expect(firstElement.enabled).toBe(false)
    end)

    D.test("invalid lowercase alias cannot fall back to uppercase", function()
        local blueprint = build({ enabled = 42, Enabled = true, elements = {} })
        D.expect(blueprint).toBeNil()
    end)

    D.test("rejects invalid enabled types and coerces string element enabled", function()
        D.expect(build({ Enabled = 42, elements = {} })).toBeNil()
        D.expect(build({ enabled = "yes", elements = {} })).toBeNil()
        D.expect(build({ enabled = true, elements = { { name = "one", enabled = "yes" } } })).toBeNil()

        local coerced = build({ enabled = true, elements = { { name = "one", enabled = "true" } } })
        D.expect(coerced).Not.toBeNil()
        assert(coerced)
        local value = coerced:RetrieveDefaultValueForSetting("list")
        ---@cast value { enabled: boolean, elements: { name: string, enabled: boolean }[] }
        local firstElement = value.elements[1]
        assert(firstElement)
        D.expect(firstElement.enabled).toBe(true)
    end)

    D.test("lowercase string whole-list boolean converts", function()
        local blueprint = build({ enabled = "true", elements = {} })
        D.expect(blueprint).Not.toBeNil()
        assert(blueprint)
        local value = blueprint:RetrieveDefaultValueForSetting("list")
        ---@cast value { enabled: boolean, elements: { name: string, enabled: boolean }[] }
        D.expect(value.enabled).toBe(true)
    end)
end)
