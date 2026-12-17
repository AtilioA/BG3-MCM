local Gen = D.gen
---@class MCMGen
local MCMGen = {}

---@alias GeneratedSlider {Id:string, Default:integer, Options:{Min:integer, Max:integer, Step:integer}}
---@alias GeneratedToggle {Id:string, OldId:string, Default:boolean}
---@alias GeneratedBlueprint {Settings:[GeneratedSlider, GeneratedToggle], ModUUID:string, SchemaVersion:integer}

--- Generate the plain data that Blueprint:New consumes.
---@return DribbleSpecGenerator<GeneratedBlueprint>
function MCMGen.blueprint()
    return Gen.int(-100, 100):flatMap(function(minimum)
        return Gen.int(minimum + 1, minimum + 100):flatMap(function(maximum)
            return Gen.record({
                level = Gen.int(minimum, maximum),
                enabled = Gen.bool(),
            }):map(function(defaults)
                return {
                    ModUUID = TestConstants.ModuleUUIDs[1],
                    SchemaVersion = 1,
                    Settings = {
                        {
                            Id = "level",
                            Type = "slider_int",
                            Default = defaults.level,
                            Options = { Min = minimum, Max = maximum, Step = 1 },
                        },
                        { Id = "enabled", OldId = "legacy", Type = "checkbox", Default = defaults.enabled },
                    },
                }
            end)
        end)
    end)
end

---@param data GeneratedBlueprint
---@return DribbleSpecGenerator<table<string, MCMSettingValue>>
function MCMGen.dirtySettingsFor(data)
    local slider, toggle = data.Settings[1], data.Settings[2]
    local lo, hi = slider.Options.Min, slider.Options.Max
    return Gen.record({
        [slider.Id] = Gen.optional(Gen.elements({ lo, hi, lo - 1, hi + 1, lo + 0.5, "0", false })),
        [toggle.Id] = Gen.optional(Gen.elements({ true, false, "false", 0 })),
        unknown = Gen.int(0, 10),
    })
end

return MCMGen
