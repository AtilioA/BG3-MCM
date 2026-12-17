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

    D.property("unsupported settings warn with the responsible mod and author", function(ctx)
        local previous = BlueprintPreprocessing.currentmodUUID
        ctx.sandbox:TrackRestore(function()
            BlueprintPreprocessing.currentmodUUID = previous
        end)
        local hasOwner = ctx.draw(D.gen.bool(), "known mod")
        BlueprintPreprocessing.currentmodUUID = nil
        if hasOwner then BlueprintPreprocessing.currentmodUUID = ModuleUUID end
        local warning = ""
        ctx.stub(Mods.BG3MCM, "MCMWarn", function(_, fmt, ...)
            warning = string.format(fmt, ...)
        end)
        local setting = BlueprintSetting:New({ Id = "future", Type = "unknown_type", Default = false })
        local value = ctx.draw(D.gen.elements({ false, 1, "invalid" }), "value")
        ctx.expect(DataPreprocessing.ValidateSetting(setting, value)).toBe(false)
        if hasOwner then
            local info = Ext.Mod.GetMod(ModuleUUID).Info
            ctx.expect(warning:find(info.Name, 1, true)).Not.toBeNil()
            ctx.expect(warning:find(info.Author, 1, true)).Not.toBeNil()
        else
            ctx.expect(warning:find("the mod author", 1, true)).Not.toBeNil()
        end
    end)

    D.property("repair rejects non-table input before flattening", function(ctx)
        local invalid = ctx.draw(D.gen.elements({ false, 1, "invalid" }), "invalid")
        local blueprint = Blueprint:New(ctx.draw(MCMGen.blueprint(), "blueprint"))
        -- Repair must report the invalid input instead of failing during traversal.
        local ok, err = pcall(LoadedSettingsRepair.Repair, LoadedSettingsRepair, blueprint, invalid)
        ctx.expect(ok).toBe(false)
        ctx.expect(tostring(err):find("Loaded settings must be a table", 1, true)).Not.toBeNil()
    end)

    D.property("flattening keeps composite values and exposes ordinary child settings", function(ctx)
        ---@type boolean
        local enabled = ctx.draw(D.gen.bool(), "enabled")
        ---@type string
        local device = ctx.draw(D.gen.elements({ "Keyboard", "Mouse" }), "device")
        ---@type {Keyboard?: {Key:string}, Mouse?: {Button:integer}}
        local binding
        if device == "Keyboard" then
            binding = { Keyboard = { Key = "A" } }
        else
            binding = { Mouse = { Button = 1 } }
        end
        local list = { enabled = enabled, elements = { { name = "item", enabled = not enabled } } }
        local legacy = { ScanCode = "B", Modifier = "NONE" }
        local flat = JsonLayer.FlattenSettingsJSON({
            section = { shortcut = binding, choices = list, legacy = legacy },
            flags = { enabled = enabled },
            counts = { elements = 2 },
        }, LoadedSettingsRepair.ShouldPreserveSettingGroup)
        ctx.expect(flat).toEqual({
            shortcut = binding,
            choices = list,
            legacy = legacy,
            enabled = enabled,
            elements = 2,
        })
    end)

    D.property("list-shaped containers flatten but corrupt list fields cannot overwrite siblings", function(ctx)
        ctx.stub(Mods.BG3MCM, "MCMWarn", function() end)
        ---@type boolean
        local enabled = ctx.draw(D.gen.bool(), "enabled")
        ---@type string
        local key = ctx.draw(D.gen.elements({ "items", "old" }), "list ID")
        ---@type table
        local data = {
            ModUUID = ModuleUUID,
            SchemaVersion = 1,
            Settings = {
                { Id = "items", OldId = "old", Type = "list_v2", Default = { enabled = true, elements = {} } },
                { Id = "other", Type = "checkbox", Default = false },
                { Id = "moved", Type = "checkbox", Default = not enabled },
            },
            Tabs = {
                {
                    TabId = "group",
                    TabName = "Group",
                    Settings = {
                        { Id = "enabled", Type = "checkbox", Default = not enabled },
                        { Id = "elements", Type = "checkbox", Default = enabled },
                    },
                },
            },
        }
        local repaired = LoadedSettingsRepair:Repair(Blueprint:New(data), {
            group = { enabled = enabled, elements = not enabled },
            [key] = { other = true },
            -- A former section now shares its name with an ordinary setting.
            other = { moved = enabled },
        })
        ctx.expect(repaired.enabled).toBe(enabled)
        ctx.expect(repaired.elements).toBe(not enabled)
        ctx.expect(repaired.other).toBe(false)
        ctx.expect(repaired.moved).toBe(enabled)
        ctx.expect(repaired.items).toEqual({ enabled = true, elements = {} })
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
        local before = #sandbox.notifications
        local once = LoadedSettingsRepair:Repair(blueprint, { old = names })
        ctx.expect(once).toEqual({ items = { enabled = true, elements = expected } })
        ctx.expect(LoadedSettingsRepair:Repair(blueprint, table.deepcopy(once))).toEqual(once)
        ctx.expect(#sandbox.notifications).toBe(before + 1)
        ctx.expect(sandbox.notifications[before + 1].options.displayOnceOnly).toBe(true)
    end)

    D.property("ordinary lists retain their array values and missing keys receive defaults", function(ctx)
        ---@type string[]
        local names = ctx.draw(D.gen.array(D.gen.elements({ "a", "b" }), { minLen = 1, maxLen = 5 }), "names")
        ---@type table
        local data = {
            ModUUID = ModuleUUID,
            SchemaVersion = 1,
            Settings = {
                { Id = "names", Type = "list", Default = {} },
                { Id = "missing", OldId = "previous", Type = "list", Default = { "default" } },
            },
        }
        local repaired = LoadedSettingsRepair:Repair(Blueprint:New(data), { names = table.deepcopy(names) })
        ctx.expect(repaired.names).toEqual(names)
        ctx.expect(repaired.missing).toEqual({ "default" })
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
