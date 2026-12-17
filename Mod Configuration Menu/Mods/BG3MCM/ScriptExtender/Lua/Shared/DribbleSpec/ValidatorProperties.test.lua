local StorageSyncService = Ext.Require("Shared/DynamicSettings/Services/StorageSyncService.lua")
local JsonAdapter = Ext.Require("Shared/DynamicSettings/Adapters/JsonAdapter.lua")
local SettingsService = Ext.Require("Shared/DynamicSettings/Services/SettingsService.lua")
local NewSandbox = Ext.Require("Shared/DribbleSpec/Fixtures/Sandbox.lua")
local Gen = D.gen

D.describe("Validator properties", { tags = { "property", "validators", "unit" } }, function()
    ---@type StorageSyncStateFixture
    local sandbox = NewSandbox(StorageSyncService, JsonAdapter, SettingsService)
    D.beforeEach(function(ctx)
        sandbox:Isolate(ctx)
    end)
    D.afterEach(sandbox.Restore)

    D.property("a forbidden character invalidates a valid path component", function(ctx)
        ---@type string
        local base = "profile_" .. ctx.draw(Gen.string({ maxLen = 32, alphabet = "abcXYZ_012-" }), "suffix")
        ---@type string
        local bad = ctx.draw(Gen.elements({ "<", ">", ":", '"', "/", "\\", "|", "?", "*" }), "forbidden")
        ---@type integer
        local split = ctx.draw(Gen.int(0, #base), "split")
        ---@type string
        local invalid = base:sub(1, split) .. bad .. base:sub(split + 1)
        local valid, reason = PathValidator:IsValidPathComponent(base)
        ctx.expect(valid).toBe(true)
        ctx.expect(reason).toBe(nil)
        local accepted, errorMessage = PathValidator:IsValidPathComponent(invalid)
        ctx.expect(accepted).toBe(false)
        ctx.expect(errorMessage).toBe("Path contains invalid character: " .. bad)
        ctx.expect(PathValidator:IsValidPathComponent(invalid:sub(1, split) .. invalid:sub(split + 2))).toBe(true)
    end)

    D.property("path limits apply to the full name and reserved stems ignore case", function(ctx)
        ---@type string
        local letter = ctx.draw(Gen.elements({ "a", "Z", "0", "_" }), "padding")
        ---@type string
        local stem = ctx.draw(Gen.elements({ "con", "NuL", "AUX", "com1", "LpT9" }), "stem")
        local limit = letter:rep(255)
        ctx.expect(PathValidator:IsValidPathComponent(limit)).toBe(true)
        ctx.expect(PathValidator:IsValidPathComponent(stem .. letter)).toBe(true)
        for _, name in ipairs({
            "",
            " " .. letter,
            letter .. " ",
            letter .. ".",
            letter .. "\n" .. letter,
            limit .. letter,
            stem,
            stem .. "." .. letter,
        }) do
            ctx.expect(PathValidator:IsValidPathComponent(name)).toBe(false)
        end
        for _, dot in ipairs({ ".", ".." }) do
            local _, reason = PathValidator:IsValidPathComponent(dot)
            ctx.expect(reason).toBe("Path component cannot be '.' or '..'")
        end
    end)

    D.property("integer sliders accept exactly the integers in the closed interval", function(ctx)
        ---@type integer
        local low = ctx.draw(Gen.int(-100, 100), "minimum")
        ---@type integer
        local high = low + ctx.draw(Gen.int(1, 100), "width")
        ---@type integer
        local n = ctx.draw(Gen.int(low, high), "integer")
        local slider = BlueprintSetting:New({
            Id = "bounded",
            Type = "slider_int",
            Default = n,
            Options = { Min = low, Max = high },
        })
        local integer = BlueprintSetting:New({ Id = "plain", Type = "int", Default = n })
        for _, value in ipairs({ low - 1, low, n, low + 0.5, high, high + 1, tostring(n), false }) do
            local whole = type(value) == "number" and value % 1 == 0
            ctx.expect(DataPreprocessing.ValidateSetting(integer, value)).toBe(whole)
            ctx.expect(DataPreprocessing.ValidateSetting(slider, value)).toBe(whole and value >= low and value <= high)
        end
    end)

    D.property("float validators include the epsilon boundary on both sides", function(ctx)
        ---@type integer
        local low = ctx.draw(Gen.int(-100, 100), "minimum")
        ---@type integer
        local high = low + ctx.draw(Gen.int(1, 100), "width")
        local epsilon = 1e-6
        local unbounded = BlueprintSetting:New({ Id = "free", Type = "float", Default = 0 })
        ctx.expect(DataPreprocessing.ValidateSetting(unbounded, high + 0.5)).toBe(true)
        -- A malformed Options value supplies no numeric bounds.
        local malformed = BlueprintSetting:New({ Id = "legacy", Type = "float", Default = 0, Options = true })
        ctx.expect(DataPreprocessing.ValidateSetting(malformed, low - 0.5)).toBe(true)
        for _, kind in ipairs({ "float", "slider_float" }) do
            local setting = BlueprintSetting:New({
                Id = "fraction",
                Type = kind,
                Default = low,
                Options = { Min = low, Max = high },
            })
            for _, value in ipairs({ low - epsilon, low + 0.5, high + epsilon }) do
                ctx.expect(DataPreprocessing.ValidateSetting(setting, value)).toBe(true)
            end
            for _, value in ipairs({ low - 2 * epsilon, high + 2 * epsilon, tostring(low) }) do
                ctx.expect(DataPreprocessing.ValidateSetting(setting, value)).toBe(false)
            end
        end
    end)

    D.property("checkboxes and text preserve types and enums require a listed value", function(ctx)
        ---@type string
        local text = "choice_" .. ctx.draw(Gen.string({ maxLen = 16 }), "suffix")
        local flag = ctx.draw(Gen.bool(), "flag")
        local checkbox = BlueprintSetting:New({ Id = "flag", Type = "checkbox", Default = false })
        local field = BlueprintSetting:New({ Id = "name", Type = "text", Default = "" })
        local enum = BlueprintSetting:New({
            Id = "choice",
            Type = "enum",
            Default = "first",
            Options = { Choices = { "first", text } },
        })
        ctx.expect(DataPreprocessing.ValidateSetting(checkbox, flag)).toBe(true)
        ctx.expect(DataPreprocessing.ValidateSetting(checkbox, tostring(flag))).toBe(false)
        ctx.expect(DataPreprocessing.ValidateSetting(field, text)).toBe(true)
        ctx.expect(DataPreprocessing.ValidateSetting(field, flag)).toBe(false)
        ctx.expect(DataPreprocessing.ValidateSetting(enum, text)).toBe(true)
        ctx.expect(DataPreprocessing.ValidateSetting(enum, text .. "_other")).toBe(false)
        ctx.expect(DataPreprocessing.ValidateSetting(enum, flag)).toBe(false)
    end)
end)
