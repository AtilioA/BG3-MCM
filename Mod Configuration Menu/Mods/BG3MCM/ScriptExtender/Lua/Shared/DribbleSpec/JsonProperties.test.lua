local StorageSyncService = Ext.Require("Shared/DynamicSettings/Services/StorageSyncService.lua")
local JsonAdapter = Ext.Require("Shared/DynamicSettings/Adapters/JsonAdapter.lua")
local SettingsService = Ext.Require("Shared/DynamicSettings/Services/SettingsService.lua")
---@type fun(service: StorageSyncService, adapter: JsonStorageManager, settings: SettingsService): StorageSyncStateFixture
local NewSandbox = Ext.Require("Shared/DribbleSpec/Fixtures/Sandbox.lua")

D.describe("Settings JSON", { tags = { "property", "blueprint", "json-layer" } }, function()
    local sandbox = NewSandbox(StorageSyncService, JsonAdapter, SettingsService)
    local gen = D.gen
    local values = gen.record({
        enabled = gen.bool(),
        count = gen.int(-100, 100),
        -- Binary fractions survive the JSON codec's decimal precision.
        scale = gen.int(-256, 256):map(function(n)
            return n / 16
        end),
        names = gen.array(gen.string({ maxLen = 12 }), { minLen = 1, maxLen = 5 }),
    })

    D.beforeEach(function(ctx)
        sandbox:Isolate(ctx)
    end)

    D.afterEach(function()
        sandbox.Restore()
    end)

    D.property("round trips nested settings and fills only missing values", function(ctx)
        ---@type {enabled: boolean, count: integer, scale: number, names: string[]}
        local input = ctx.draw(values, "settings")
        local blueprint = Blueprint:New({
            ModUUID = ModuleUUID,
            SchemaVersion = 1,
            Optional = false,
            KeybindingSortMode = "blueprint",
            Settings = { BlueprintSetting:New({ Id = "enabled", Type = "checkbox", Default = true }) },
            Sections = {},
            Tabs = {
                BlueprintTab:New({
                    TabId = "display",
                    TabName = "Display",
                    Settings = { BlueprintSetting:New({ Id = "count", Type = "int", Default = 1 }) },
                    Sections = {
                        BlueprintSection:New({
                            SectionId = "detail",
                            SectionName = "Detail",
                            Settings = {
                                BlueprintSetting:New({ Id = "scale", Type = "float", Default = 1.0 }),
                                BlueprintSetting:New({ Id = "names", Type = "list", Default = {} }),
                                BlueprintSetting:New({ Id = "missing", Type = "checkbox", Default = false }),
                            },
                        }),
                    },
                }),
            },
        })
        local nested = ModConfig.BuildSettingsJSON(blueprint, input)
        local decoded = Ext.Json.Parse(Ext.Json.Stringify(nested))
        ctx.expect(decoded).toEqual({
            enabled = input.enabled,
            display = { count = input.count, detail = { scale = input.scale, names = input.names, missing = false } },
        })
        local flat = JsonLayer.FlattenSettingsJSON(decoded, LoadedSettingsRepair.ShouldPreserveSettingGroup)
        ctx.expect(flat).toEqual({
            enabled = input.enabled,
            count = input.count,
            scale = input.scale,
            names = input.names,
            missing = false,
        })
    end)
end)
