local StorageSyncService = Ext.Require("Shared/DynamicSettings/Services/StorageSyncService.lua")
local JsonAdapter = Ext.Require("Shared/DynamicSettings/Adapters/JsonAdapter.lua")
local SettingsService = Ext.Require("Shared/DynamicSettings/Services/SettingsService.lua")
local NewSandbox = Ext.Require("Shared/DribbleSpec/Fixtures/Sandbox.lua")
local Gen = D.gen

D.describe("Keybinding properties", { tags = { "property", "keybinding_v2", "unit" } }, function()
    ---@type StorageSyncStateFixture
    local sandbox = NewSandbox(StorageSyncService, JsonAdapter, SettingsService)
    D.beforeEach(function(ctx)
        sandbox:Isolate(ctx)
    end)
    D.afterEach(sandbox.Restore)

    D.property("modifier normalization preserves distinct keys regardless of order, case and duplicates", function(ctx)
        local left = ctx.draw(Gen.elements({ "LCtrl", "LAlt", "LShift" }), "left")
        local right = ctx.draw(Gen.elements({ "RCtrl", "RAlt", "RShift" }), "right")
        local input = { right, "none", left:lower(), "", left, right:upper() }
        local normalized = KeybindingManager:NormalizeModifiers(input)
        ctx.expect(normalized).toEqual({ left:upper(), right:upper() })
        ctx.expect(KeybindingManager:NormalizeModifiers(normalized)).toEqual(normalized)
    end)

    D.property("serialized canonical bindings preserve flags and exactly one device", function(ctx)
        ---@type string
        local key = ctx.draw(Gen.elements({ "a", "b", "f1", "Space" }), "key")
        local button = ctx.draw(Gen.int(0, 11), "button")
        local enabled = ctx.draw(Gen.bool(), "enabled")
        local allowConflict = ctx.draw(Gen.bool(), "allowConflict")
        local raw = {
            Keyboard = { Key = key, ModifierKeys = { "LAlt", "lalt" } },
            Mouse = { Button = button, ModifierKeys = { "RShift", "NONE" } },
            Enabled = enabled,
            AllowConflict = allowConflict,
        }
        local canonical = KeybindingManager:CanonicalizeV2Value(raw)
        ctx.expect(canonical.Enabled).toBe(enabled)
        ctx.expect(canonical.AllowConflict).toBe(allowConflict)
        if button >= 1 and button <= 10 then
            ctx.expect(canonical.Keyboard).toBe(nil)
            ctx.expect(canonical.Mouse).toEqual({ Button = button, ModifierKeys = { "RSHIFT" } })
        else
            ctx.expect(canonical.Mouse).toBe(nil)
            ctx.expect(canonical.Keyboard).toEqual({ Key = key:upper(), ModifierKeys = { "LALT" } })
        end
        local decoded = Ext.Json.Parse(Ext.Json.Stringify(canonical))
        ctx.expect(KeybindingManager:CanonicalizeV2Value(decoded)).toEqual(canonical)
        ctx.expect(KeybindingManager:AreBindingsEqual(raw, decoded)).toBe(true)
        ctx.expect(KeybindingManager:AreBindingsEqual(decoded, raw)).toBe(true)
        ctx.expect(KeybindingManager:AreBindingsEqual(raw, { Key = key })).toBe(false)
    end)
end)
