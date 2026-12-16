local TableInjector = Ext.Require("Shared/Helpers/MCM/GlobalTable/TableInjector.lua")

---@class ListLifecycleModData : ModConfigData
---@field settingsValues { list?: { enabled: boolean, elements: { name: string, enabled: boolean }[] } }

D.describe("List default lifecycle", { tags = { "list-default-lifecycle" } }, function()
    ---@type string, { enabled: boolean, elements: { name: string, enabled: boolean }[] }, Blueprint, ListLifecycleModData
    local uuid, authorDefault, blueprint, mod

    D.beforeEach(function(ctx)
        uuid = ModuleUUID
        authorDefault = { enabled = true, elements = { { name = "original", enabled = true } } }
        blueprint = Blueprint:New({
            ModUUID = uuid,
            SchemaVersion = 1,
            Optional = false,
            KeybindingSortMode = "blueprint",
            Tabs = {},
            Sections = {},
            Settings = {
                BlueprintSetting:New({ Id = "list", Type = "list_v2", Default = authorDefault }),
            },
        })
        mod = { blueprint = blueprint, settingsValues = {} }
        ---@type table<string, ModConfigData>, table<string, ModConfigData>
        local oldAPI, oldConfig = MCMAPI.mods, ModConfig.mods
        ctx.sandbox:TrackRestore(function()
            MCMAPI.mods = oldAPI
            ModConfig.mods = oldConfig
        end)
        MCMAPI.mods, ModConfig.mods = { [uuid] = mod }, { [uuid] = mod }
        ctx.stub(JsonLayer, "SaveJSONFile", function() end)
        ctx.stub(ModConfig, "UpdateAllSettingsForMod", function(self, id, values)
            ---@cast self { mods: table<string, ModConfigData> }
            ---@cast id string
            self.mods[id].settingsValues = values
        end)
        ctx.stub(ModEventManager, "Emit", function() end)
    end)

    D.test("fresh settings do not share nested author defaults", function()
        ModConfig:HandleMissingSettings(uuid, blueprint, "mock/settings.json")
        local list = mod.settingsValues.list
        assert(list)
        local first = list.elements[1]
        assert(first)
        first.name = "changed"
        first.enabled = false
        local authorFirst = authorDefault.elements[1]
        assert(authorFirst)
        D.expect(authorFirst.name).toBe("original")
        D.expect(authorFirst.enabled).toBe(true)
    end)

    D.test("two resets restore author values after each mutation", function()
        ModConfig:HandleMissingSettings(uuid, blueprint, "mock/settings.json")
        local list = mod.settingsValues.list
        assert(list)
        local first = list.elements[1]
        assert(first)
        first.name = "first change"
        MCMAPI:ResetSettingValue("list", uuid)
        list = mod.settingsValues.list
        assert(list)
        first = list.elements[1]
        assert(first)
        D.expect(first.name).toBe("original")
        first.name = "second change"
        first.enabled = false
        MCMAPI:ResetSettingValue("list", uuid)
        list = mod.settingsValues.list
        assert(list)
        first = list.elements[1]
        assert(first)
        D.expect(first.name).toBe("original")
        D.expect(first.enabled).toBe(true)
        local authorFirst = authorDefault.elements[1]
        assert(authorFirst)
        D.expect(authorFirst.name).toBe("original")
        D.expect(authorFirst.enabled).toBe(true)
    end)
end)

D.describe("List enabled facade regression", { tags = { "list-enabled-facade" } }, function()
    D.test("rejects invalid requests and preserves old value on accepted writes", function(ctx)
        local uuid = TestConstants.ModuleUUIDs[1]
        local default =
            { enabled = true, elements = { { name = "one", enabled = true, note = "item" } }, note = "list" }
        local blueprint = Blueprint:New({
            ModUUID = uuid,
            SchemaVersion = 1,
            Optional = false,
            KeybindingSortMode = "blueprint",
            Tabs = {},
            Sections = {},
            Settings = {
                BlueprintSetting:New({ Id = "list", Type = "list_v2", Default = default }),
                BlueprintSetting:New({ Id = "other", Type = "checkbox", Default = true }),
            },
        })
        local mod = {
            blueprint = blueprint,
            settingsValues = { list = blueprint:RetrieveDefaultValueForSetting("list"), other = true },
        }
        local oldAPI, oldConfig = MCMAPI.mods, ModConfig.mods
        ctx.sandbox:TrackRestore(function()
            MCMAPI.mods = oldAPI
            ModConfig.mods = oldConfig
        end)
        MCMAPI.mods, ModConfig.mods = { [uuid] = mod }, { [uuid] = mod }
        ctx.stub(ModConfig, "UpdateAllSettingsForMod", function(self, id, values)
            ---@cast self { mods: table<string, ModConfigData> }
            ---@cast id string
            self.mods[id].settingsValues = values
        end)
        local events = {}
        ctx.stub(ModEventManager, "Emit", function(_, channel, data)
            if channel == EventChannels.MCM_SETTING_SAVED then table.insert(events, data) end
        end)
        ---@type { List: { SetEnabled: fun(args: table): boolean } }
        local facade = TableInjector.injectSharedMCMTable({}, uuid)
        local before = table.deepcopy(mod.settingsValues.list)
        for _, args in ipairs({
            { listSettingId = "list", itemName = "one" },
            { listSettingId = "list", itemName = "one", enabled = "false" },
            { listSettingId = "list", itemName = "", enabled = false },
            { listSettingId = "list", itemName = 12, enabled = false },
            { listSettingId = "other", itemName = "one", enabled = false },
        }) do
            D.expect(facade.List.SetEnabled(args)).toBe(false)
            D.expect(mod.settingsValues.list).toEqual(before)
            D.expect(#events).toBe(0)
        end
        D.expect(
            facade.List.SetEnabled({ listSettingId = "list", itemName = "one", enabled = false, shouldEmitEvent = true })
        )
            .toBe(true)
        local list = mod.settingsValues.list
        ---@cast list { elements: { name: string, enabled: boolean, note: string }[] }
        local first = list.elements[1]
        assert(first)
        D.expect(first.enabled).toBe(false)
        D.expect(first.note).toBe("item")
        D.expect(mod.settingsValues.list.note).toBe("list")
        D.expect(#events).toBe(1)
        D.expect(events[1].oldValue).toEqual(before)
        D.expect(blueprint:RetrieveDefaultValueForSetting("list")).toEqual(before)
        D.expect(
            facade.List.SetEnabled({ listSettingId = "list", itemName = "new", enabled = false, shouldEmitEvent = true })
        )
            .toBe(true)
        local listAfter = mod.settingsValues.list
        ---@cast listAfter { elements: { name: string, enabled: boolean, note: string }[] }
        local second = listAfter.elements[2]
        assert(second)
        D.expect(second.name).toBe("new")
        D.expect(second.enabled).toBe(false)
    end)
end)
