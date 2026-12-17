---@type MCMGen
local MCMGen = Ext.Require("Shared/DribbleSpec/Support/MCMGen.lua")
local NewSandbox = Ext.Require("Shared/DribbleSpec/Fixtures/Sandbox.lua")
local StorageSyncService = Ext.Require("Shared/DynamicSettings/Services/StorageSyncService.lua")
local JsonAdapter = Ext.Require("Shared/DynamicSettings/Adapters/JsonAdapter.lua")
local SettingsService = Ext.Require("Shared/DynamicSettings/Services/SettingsService.lua")

D.describe("Settings repair", { tags = { "property", "preprocessing" } }, function()
    ---@type StorageSyncStateFixture
    local sandbox = NewSandbox(StorageSyncService, JsonAdapter, SettingsService)
    D.beforeEach(function(ctx)
        sandbox:Isolate(ctx)
    end)
    D.afterEach(function()
        sandbox.Restore()
    end)

    D.property("validation preserves valid values and repairs dirty settings exactly once", function(ctx)
        ctx.stub(Mods.BG3MCM, "MCMWarn", function() end)
        ---@type GeneratedBlueprint
        local data = ctx.draw(MCMGen.blueprint(), "blueprint")
        ---@type table<string, MCMSettingValue>
        local raw = ctx.draw(MCMGen.dirtySettingsFor(data), "settings")
        local blueprint = Blueprint:New(data)
        local once = DataPreprocessing.ValidateAndFixSettings(blueprint, table.deepcopy(raw))
        local slider, toggle = data.Settings[1], data.Settings[2]
        local value = raw[slider.Id]
        local bounds = slider.Options
        local valid = type(value) == "number" and value % 1 == 0 and value >= bounds.Min and value <= bounds.Max
        if not valid then value = slider.Default end
        ctx.expect(once[slider.Id]).toBe(value)
        local enabled = raw[toggle.Id]
        if type(enabled) ~= "boolean" then enabled = toggle.Default end
        ctx.expect(once[toggle.Id]).toBe(enabled)
        ctx.expect(DataPreprocessing.ValidateAndFixSettings(blueprint, table.deepcopy(once))).toEqual(once)
    end)

    D.property("invalid slider defaults leave the unrepaired value intact", function(ctx)
        ctx.stub(Mods.BG3MCM, "MCMWarn", function() end)
        ---@type GeneratedBlueprint
        local data = ctx.draw(MCMGen.blueprint(), "blueprint")
        local slider = data.Settings[1]
        slider.Default = slider.Options.Max + 1
        local raw = { [slider.Id] = "invalid" }
        local repaired = DataPreprocessing.ValidateAndFixSettings(Blueprint:New(data), raw)
        ctx.expect(repaired[slider.Id]).toBe("invalid")
    end)

    D.property("renamed legacy lists preserve order and duplicates through repeated repair", function(ctx)
        ---@type string[]
        local names = ctx.draw(
            D.gen.array(D.gen.elements({ "first", "second", "third" }), {
                minLen = 1,
                maxLen = 8,
            }),
            "names"
        )
        local blueprint = Blueprint:New({
            ModUUID = ModuleUUID,
            SchemaVersion = 1,
            KeybindingSortMode = "blueprint",
            Tabs = {},
            Sections = {},
            Settings = {
                BlueprintSetting:New({
                    Id = "items",
                    OldId = "old",
                    Type = "list_v2",
                    Default = { enabled = true, elements = {} },
                }),
            },
        })
        ---@type {name:string, enabled:boolean}[]
        local expected = {}
        for i, name in ipairs(names) do
            expected[i] = { name = name, enabled = true }
        end
        local once = LoadedSettingsRepair:Repair(blueprint, { old = names })
        ctx.expect(once).toEqual({ items = { enabled = true, elements = expected } })
        ctx.expect(LoadedSettingsRepair:Repair(blueprint, table.deepcopy(once))).toEqual(once)
    end)

    D.property("migration prefers the current ID and preserves false values", function(ctx)
        ctx.stub(Mods.BG3MCM, "MCMWarn", function() end)
        ---@type GeneratedBlueprint
        local data = ctx.draw(MCMGen.blueprint(), "blueprint")
        local toggle = data.Settings[2]
        ---@type boolean
        local old = ctx.draw(D.gen.bool(), "old")
        local hasCurrent = ctx.draw(D.gen.bool(), "hasCurrent")
        local raw = { [toggle.OldId] = old }
        local expected = old
        if hasCurrent then
            expected = not old
            raw[toggle.Id] = expected
        end
        local blueprint = Blueprint:New(data)
        local once = LoadedSettingsRepair:Repair(blueprint, raw)
        ctx.expect(once[toggle.Id]).toBe(expected)
        ctx.expect(once[toggle.OldId]).toBeNil()
        ctx.expect(LoadedSettingsRepair:Repair(blueprint, table.deepcopy(once))).toEqual(once)
    end)
end)
