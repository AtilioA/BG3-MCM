local names = D.gen.elements({ "Default", "Home", "Away", "Solo" })

---@class ProfilePropertyState
---@field manager ProfileManager
---@field members table<string, boolean>
---@field selected string
---@field saved string
---@field failLoad boolean
---@field activations string[]
---@field expectedActivations string[]

D.describe("ProfileManager", { tags = { "profiles", "property", "stateful" } }, function()
    D.property(
        "profile membership and selection survive edits and failed loads",
        D.stateful({
            maxSteps = 24,
            setup = function(ctx)
                local manager = assert(ProfileManager.Create({
                    Features = {
                        Profiles = { DefaultProfile = "Default", SelectedProfile = "Default", Profiles = { "Default" } },
                    },
                }))
                ---@type ProfilePropertyState
                local state = {
                    manager = manager,
                    members = { Default = true },
                    selected = "Default",
                    saved = "Default",
                    failLoad = false,
                    activations = {},
                    expectedActivations = {},
                }

                -- Isolate settings and intercept every persistence and event boundary before the first command.
                local originalMods = ModConfig.mods
                ctx.sandbox:TrackRestore(function()
                    ModConfig.mods = originalMods
                end)
                ModConfig.mods = {}
                rawset(manager, "SaveProfileValuesToConfig", function(self)
                    state.saved = self.SelectedProfile
                end)
                ctx.stub(ModConfig, "LoadSettings", function()
                    return not state.failLoad, {}
                end)
                ctx.stub(ModConfig, "SaveAllSettings", function() end)
                ctx.stub(ModEventManager, "Emit", function(_, channel, payload)
                    ctx.expect(channel).toBe(EventChannels.MCM_PROFILE_ACTIVATED)
                    table.insert(state.activations, payload.profileName)
                end)
                return state
            end,
            commands = {
                {
                    name = "create",
                    args = names,
                    ---@param ctx table
                    ---@param state ProfilePropertyState
                    ---@param name string
                    run = function(ctx, state, name)
                        local allowed = not state.members[name]
                        local created = state.manager:CreateProfile(name)
                        ctx.expect(created).toBe(allowed)
                        state.members[name] = true
                    end,
                },
                {
                    name = "select",
                    args = D.gen.record({ name = names, failLoad = D.gen.bool() }),
                    ---@param ctx table
                    ---@param state ProfilePropertyState
                    ---@param args {name: string, failLoad: boolean}
                    run = function(ctx, state, args)
                        state.failLoad = args.failLoad
                        local allowed = state.members[args.name] == true and not args.failLoad
                        ctx.expect(state.manager:SetCurrentProfile(args.name)).toBe(allowed)
                        if allowed then
                            state.selected = args.name
                            table.insert(state.expectedActivations, args.name)
                        end
                    end,
                },
                {
                    name = "delete",
                    args = names,
                    ---@param ctx table
                    ---@param state ProfilePropertyState
                    ---@param name string
                    run = function(ctx, state, name)
                        local allowed = name ~= "Default" and state.members[name] == true
                        ctx.expect(state.manager:DeleteProfile(name)).toBe(allowed)
                        if allowed then
                            state.members[name] = nil
                            if state.selected == name then state.selected = "Default" end
                        end
                    end,
                },
            },
            ---@param ctx table
            ---@param state ProfilePropertyState
            invariant = function(ctx, state)
                ---@type table<string, boolean>
                local seen = {}
                for _, name in ipairs(state.manager.Profiles) do
                    ctx.expect(seen[name] == nil).toBe(true)
                    seen[name] = true
                end
                ctx.expect(seen).toEqual(state.members)
                ctx.expect(state.manager:GetCurrentProfile()).toBe(state.selected)
                ctx.expect(state.saved).toBe(state.selected)
                ctx.expect(state.activations).toEqual(state.expectedActivations)
            end,
        })
    )
end)
