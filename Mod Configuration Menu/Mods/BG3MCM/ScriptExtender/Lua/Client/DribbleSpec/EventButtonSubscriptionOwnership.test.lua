D.describe(
    "Event button subscription ownership",
    { tags = { "event_button_subscription", "client", "unit" } },
    function()
        local BehaviorSubject = Ext.Require("Lib/reactivex/subjects/behaviorsubject.lua")
        local MOD_UUID = "00000000-0000-0000-0000-00000000E002"
        local SETTING_ID = "event-button-fixture"
        local STALE_HANDLE = "IMGUI object no longer exists"

        ---@class SubscriptionTestElement : ExtuiGroup
        ---@field Children SubscriptionTestElement[]
        ---@field DestroyCalls integer
        ---@field Destroyed? boolean
        ---@field Kind? string
        ---@field Label? string
        ---@field Disabled? boolean
        ---@field IDContext? string
        ---@field Image? table
        ---@field AddGroup fun(self: SubscriptionTestElement, label: string): SubscriptionTestElement
        ---@field AddButton fun(self: SubscriptionTestElement, label: string): SubscriptionTestElement
        ---@field AddText fun(self: SubscriptionTestElement, label: string): SubscriptionTestElement
        ---@field SetColor fun(self: SubscriptionTestElement)
        ---@field Destroy fun(self: SubscriptionTestElement)

        --- Fake IMGUI element whose handle throws once its tree is dead, as a destroyed BG3SE element does
        ---@param tree { dead: boolean } Shared tree state
        ---@param fields? table
        ---@return SubscriptionTestElement element
        local function FakeElement(tree, fields)
            local state = fields or {}
            state.Children = {}
            state.DestroyCalls = 0

            --- Builds one child-element factory
            ---@param kind string
            ---@return fun(_: any, label: string): SubscriptionTestElement addChild
            local function add(kind)
                return function(_, label)
                    local child = FakeElement(tree, { Kind = kind, Label = label })
                    table.insert(state.Children, child)
                    return child
                end
            end
            state.AddGroup = add("group")
            state.AddButton = add("button")
            state.AddText = add("text")
            state.SetColor = function() end
            state.Destroy = function()
                state.DestroyCalls = state.DestroyCalls + 1
                state.Destroyed = true
            end

            local element = setmetatable({}, {
                __index = function(_, key)
                    if tree.dead then error(STALE_HANDLE) end
                    return state[key]
                end,
                __newindex = function(_, key, value)
                    if tree.dead then error(STALE_HANDLE) end
                    ---@cast state table<string, string|boolean|number|table|function|nil>
                    ---@cast key string
                    ---@cast value string|boolean|number|table|function|nil
                    state[key] = value
                end,
            })
            ---@cast element SubscriptionTestElement
            return element
        end

        ---@param options? table
        ---@return BlueprintSetting
        local function FakeSetting(options)
            local setting = BlueprintSetting:New({
                Id = SETTING_ID,
                Name = "Setting name",
                Type = "event_button",
                Options = options or {},
            })
            rawset(setting, "GetOptions", function()
                return options or {}
            end)
            rawset(setting, "GetHandles", function()
                return {}
            end)
            rawset(setting, "GetLocaName", function()
                return "Setting name"
            end)
            rawset(setting, "GetId", function()
                return SETTING_ID
            end)
            return setting
        end

        --- Replaces the registry's subject and widget map, so no test touches the live coordinator
        ---@param ctx table
        ---@return { subject: table, registry: table, widgets: table<string, table>, warnings: string[], errors: string[], tooltips: string[], cooldowns: table[], queuedConfirm?: fun(), tooltipThrows: boolean|nil } world subject (a real BehaviorSubject), widgets, warnings, errors, tooltips, cooldowns
        local function IsolatedWorld(ctx)
            ---@type { subject: table, registry: table, widgets: table<string, table>, warnings: string[], errors: string[], tooltips: string[], cooldowns: table[], queuedConfirm?: fun(), tooltipThrows: boolean|nil }
            local world = {
                subject = BehaviorSubject.Create({}),
                registry = {},
                widgets = {},
                warnings = {},
                errors = {},
                tooltips = {},
                cooldowns = {},
            }

            ctx.stub(EventButtonRegistry, "GetSubject", function()
                return world.subject
            end)
            ctx.stub(EventButtonRegistry, "GetRegistry", function()
                return world.registry
            end)
            ctx.stub(EventButtonRegistry, "GetWidget", function(_, settingId)
                return world.widgets[settingId]
            end)
            ctx.stub(EventButtonRegistry, "SetWidget", function(_, settingId, widget)
                world.widgets[settingId] = widget
            end)
            local removeWidget = EventButtonRegistry.RemoveWidget
            ctx.stub(EventButtonRegistry, "RemoveWidget", function(modUUID, settingId, widget)
                local originalWidgets = EventButtonRegistry.Widgets
                EventButtonRegistry.Widgets = { [modUUID] = world.widgets }
                removeWidget(modUUID, settingId, widget)
                EventButtonRegistry.Widgets = originalWidgets
            end)
            ctx.stub(ModEventManager, "Emit", function() end)
            ctx.stub(DialogService, "Confirm", function(_, options)
                world.queuedConfirm = options.onOk
                return { SetOkLabel = function() end, SetCancelLabel = function() end, Show = function() end }
            end)
            ctx.stub(VCString, "InterpolateLocalizedMessage", function(_, _, value)
                return tostring(value)
            end)
            ctx.stub(IMGUIHelpers, "AddTooltip", function(_, text)
                if world.tooltipThrows then error("tooltip failed") end
                table.insert(world.tooltips, text)
                return { Destroy = function() end }
            end)
            ctx.stub(CooldownHelper, "StartCooldown", function(element, duration, onTick, onComplete)
                local run = { element = element, duration = duration, onTick = onTick, onComplete = onComplete }
                table.insert(world.cooldowns, run)
                onTick(element, math.floor(duration))
            end)
            ctx.stub(Mods.BG3MCM, "MCMWarn", function(_, format, ...)
                table.insert(world.warnings, string.format(format, ...))
            end)
            ctx.stub(Mods.BG3MCM, "MCMError", function(_, format, ...)
                table.insert(world.errors, string.format(format, ...))
            end)
            ctx.stub(Mods.BG3MCM, "MCMDebug", function() end)

            return world
        end

        ---@param options? table
        ---@return table widget Real widget built through its constructor; widget.tree.dead kills its handles
        local function NewWidget(options)
            local tree = { dead = false }
            ---@type table
            local widget = EventButtonIMGUIWidget:new(FakeElement(tree), FakeSetting(options), nil, MOD_UUID)
            widget.tree = tree
            return widget
        end

        --- Builds one registry snapshot entry
        ---@param callback function
        ---@param disabled? boolean
        ---@return table entry
        local function Entry(callback, disabled)
            return { [MOD_UUID] = { [SETTING_ID] = { eventButtonCallback = callback, disabled = disabled } } }
        end

        D.describe("registry state", function()
            D.test("disables the button during replay when no callback is registered", function(ctx)
                local world = IsolatedWorld(ctx)

                local widget = NewWidget()

                D.expect(widget.Widget.Button.Disabled).toBe(true)
                D.expect(#world.tooltips).toBe(1)
                D.expect(#world.warnings).toBe(0)
            end)

            D.test("follows later registry changes", function(ctx)
                local world = IsolatedWorld(ctx)
                local widget = NewWidget()

                world.subject:OnNext(Entry(function() end))
                D.expect(widget.Widget.Button.Disabled).toBe(false)

                world.subject:OnNext(Entry(function() end, true))
                D.expect(widget.Widget.Button.Disabled).toBe(true)
            end)

            D.test("re-disabling after enable reuses the button tooltip without destroying it", function(ctx)
                local realAddTooltip = IMGUIHelpers.AddTooltip
                local world = IsolatedWorld(ctx)
                local tooltipState = { dead = false }
                local tooltip = FakeElement(tooltipState, { Kind = "tooltip", Visible = true })
                tooltip.SetStyle = function() end
                tooltip.RemoveAllChildren = function(self)
                    for i = #self.Children, 1, -1 do
                        self.Children[i] = nil
                    end
                end
                tooltip.Destroy = function()
                    tooltipState.dead = true
                end

                local widget = NewWidget()
                widget.Widget.Button.Tooltip = function()
                    return tooltip
                end
                ctx.stub(IMGUIHelpers, "AddTooltip", realAddTooltip)

                -- Disable -> Enable -> Disable -> Disable with new text
                world.subject:OnNext({
                    [MOD_UUID] = {
                        [SETTING_ID] = {
                            eventButtonCallback = function() end,
                            disabled = true,
                            disabledTooltip = "First reason",
                        },
                    },
                })
                D.expect(tooltip.Visible).toBe(true)
                D.expect(#tooltip.Children).toBe(1)

                world.subject:OnNext(Entry(function() end, false))
                D.expect(tooltipState.dead).toBe(false)
                D.expect(tooltip.Visible).toBe(false)
                D.expect(#tooltip.Children).toBe(0)

                world.subject:OnNext({
                    [MOD_UUID] = {
                        [SETTING_ID] = {
                            eventButtonCallback = function() end,
                            disabled = true,
                            disabledTooltip = "Second reason",
                        },
                    },
                })
                D.expect(tooltip.Visible).toBe(true)
                D.expect(#tooltip.Children).toBe(1)

                world.subject:OnNext({
                    [MOD_UUID] = {
                        [SETTING_ID] = {
                            eventButtonCallback = function() end,
                            disabled = true,
                            disabledTooltip = "Third reason",
                        },
                    },
                })
                D.expect(#tooltip.Children).toBe(1)
            end)
        end)

        D.test("propagates initial state errors without attaching an observer", function(ctx)
            local world = IsolatedWorld(ctx)
            world.tooltipThrows = true

            -- Expects the injected tooltip error to reach the caller.
            local ok, err = pcall(NewWidget)

            D.expect(ok).toBe(false)
            D.expect(tostring(err):find("tooltip failed", 1, true) ~= nil).toBe(true)
            D.expect(#world.subject.observers).toBe(0)
            D.expect(world.widgets[SETTING_ID]).toBe(nil)
        end)

        D.test("ignores invalid disabled tooltips while retaining the disabled state", function(ctx)
            local warnings = 0
            ctx.stub(_G, "MCMWarn", function()
                warnings = warnings + 1
            end)
            ctx.stub(EventButtonRegistry.GetSubject(), "OnNext", function() end)
            local original = EventButtonRegistry.Registry[MOD_UUID]
            local entry = { eventButtonCallback = function() end }
            ---@cast entry table
            ---@cast entry EventButtonRegistryEntry
            EventButtonRegistry.Registry[MOD_UUID] = { [SETTING_ID] = entry }

            ---@diagnostic disable-next-line: param-type-mismatch -- This invalid tooltip exercises the registry's fallback behavior.
            local accepted = EventButtonRegistry.SetDisabled(MOD_UUID, SETTING_ID, true, {})
            local disabled, tooltip, warningCount = entry.disabled, entry.disabledTooltip, warnings
            EventButtonRegistry.SetDisabled(MOD_UUID, SETTING_ID, true, "Reason")
            local validTooltip = entry.disabledTooltip
            EventButtonRegistry.SetDisabled(MOD_UUID, SETTING_ID, true, nil)
            local retainedTooltip = entry.disabledTooltip
            EventButtonRegistry.Registry[MOD_UUID] = original

            D.expect(accepted).toBe(true)
            D.expect(disabled).toBe(true)
            D.expect(tooltip).toBe("")
            D.expect(warningCount).toBe(1)
            D.expect(validTooltip).toBe("Reason")
            D.expect(retainedTooltip).toBe("Reason")
            D.expect(warnings).toBe(1)
        end)

        D.describe("second render of a setting", function()
            -- MCMRendering reuses the mod group, so the first button can stay live; these pin the HEAD behavior.
            D.test("registers the new widget and keeps both following the registry", function(ctx)
                local world = IsolatedWorld(ctx)
                local first = NewWidget()

                local second = NewWidget()
                world.subject:OnNext(Entry(function() end))

                D.expect(world.widgets[SETTING_ID]).toBe(second)
                D.expect(#world.subject.observers).toBe(2)
                D.expect(first.Widget.Button.Disabled).toBe(false)
                D.expect(second.Widget.Button.Disabled).toBe(false)
            end)

            D.test("keeps feedback routed to the newer widget after the older one is destroyed", function(ctx)
                local world = IsolatedWorld(ctx)
                local first = NewWidget()
                local second = NewWidget()
                ---@type string|nil
                local feedback
                ---@param message string
                second.UpdateFeedback = function(_, message)
                    feedback = message
                end

                first:Destroy()

                D.expect(EventButtonRegistry.ShowFeedback(MOD_UUID, SETTING_ID, "Live", "info", 1)).toBe(true)
                D.expect(feedback).toBe("Live")
                second:Destroy()
                D.expect(world.widgets[SETTING_ID]).toBe(nil)
            end)

            D.test("keeps the current widget when the second widget cannot be built", function(ctx)
                local world = IsolatedWorld(ctx)
                local current = NewWidget()
                local tree = { dead = false }
                local brokenGroup = FakeElement(tree)
                brokenGroup.AddButton = function()
                    error("add failed")
                end

                -- Expects the injected "add failed": the constructor must propagate it.
                local built = pcall(function()
                    EventButtonIMGUIWidget:new(brokenGroup, FakeSetting(), nil, MOD_UUID)
                end)

                D.expect(built).toBe(false)
                D.expect(world.widgets[SETTING_ID]).toBe(current)
                world.subject:OnNext(Entry(function() end))
                D.expect(current.Widget.Button.Disabled).toBe(false)
            end)
        end)

        D.describe("destroy", function()
            D.test("stops deliveries, unregisters the widget and destroys its group", function(ctx)
                local world = IsolatedWorld(ctx)
                local widget = NewWidget()
                ---@type { DestroyCalls: integer }
                local group = widget.Widget.Group

                widget:Destroy()

                D.expect(world.widgets[SETTING_ID]).toBe(nil)
                D.expect(#world.subject.observers).toBe(0)
                D.expect(group.DestroyCalls).toBe(1)
            end)
        end)

        D.describe("click and cooldown", function()
            --- Builds a widget whose first click runs the callback
            ---@param world table
            ---@param callback function
            ---@param cooldown number
            ---@return table widget
            local function ClickableWidget(world, callback, cooldown)
                world.registry = Entry(callback)
                world.subject:OnNext(world.registry)
                return NewWidget({ Cooldown = cooldown })
            end

            D.test("runs the callback and starts the configured cooldown", function(ctx)
                local world = IsolatedWorld(ctx)
                local runs = 0
                local widget = ClickableWidget(world, function()
                    runs = runs + 1
                end, 3)

                widget.Widget.Button.OnClick()

                D.expect(runs).toBe(1)
                D.expect(#world.cooldowns).toBe(1)
                D.expect(assert(world.cooldowns[1]).duration).toBe(3)
                D.expect(widget.Widget.Button.Disabled).toBe(true)
            end)

            D.test("isolates a throwing author callback and starts no cooldown", function(ctx)
                local world = IsolatedWorld(ctx)
                local widget = ClickableWidget(world, function()
                    error("author failure")
                end, 3)

                widget.Widget.Button.OnClick()

                D.expect(#world.cooldowns).toBe(0)
                D.expect(#world.errors).toBe(1)
                D.expect(assert(world.errors[1]):find("author failure", 1, true) ~= nil).toBe(true)
            end)

            D.test("re-enables the button when the cooldown completes", function(ctx)
                local world = IsolatedWorld(ctx)
                local widget = ClickableWidget(world, function() end, 3)
                widget.Widget.Button.OnClick()
                local run = assert(world.cooldowns[1])

                D.expect(run.onTick(run.element, 2)).toBe(false)
                run.onComplete(run.element)

                D.expect(widget.Widget.Button.Disabled).toBe(false)
                D.expect(widget.Widget.CooldownGroup.Children[1].Destroyed).toBe(true)
            end)

            D.test("the first button still runs the callback and its cooldown after a second render", function(ctx)
                local world = IsolatedWorld(ctx)
                local runs = 0
                local first = ClickableWidget(world, function()
                    runs = runs + 1
                end, 3)
                NewWidget({ Cooldown = 3 })

                first.Widget.Button.OnClick()

                D.expect(runs).toBe(1)
                D.expect(#world.cooldowns).toBe(1)
                D.expect(assert(world.cooldowns[1]).element).toBe(first.Widget.Button)
            end)

            D.test("a queued confirmation still runs the callback after a second render", function(ctx)
                local world = IsolatedWorld(ctx)
                local runs = 0
                world.registry = Entry(function()
                    runs = runs + 1
                end)
                local first = NewWidget({ ConfirmDialog = {} })
                first.Widget.Button.OnClick()
                D.expect(runs).toBe(0)

                NewWidget({ ConfirmDialog = {} })
                assert(world.queuedConfirm)()

                D.expect(runs).toBe(1)
            end)
        end)

        D.describe("feedback", function()
            -- The synchronous runner cannot yield to the engine timer.
            D.test.skip("removes the label after its duration", function(ctx)
                IsolatedWorld(ctx)
                local widget = NewWidget()

                widget:UpdateFeedback("Done", "success", 1)
                ---@type { Label: string, DestroyCalls: integer }
                local label = widget._actionFeedbackLabel
                D.expect(label.Label).toBe("Done")

                ctx.waitUntil(function()
                    ---@type { Label: string, DestroyCalls: integer }|nil
                    local currentLabel = widget._actionFeedbackLabel
                    return currentLabel == nil
                end, { timeoutTicks = 60 })
                D.expect(label.DestroyCalls).toBe(1)
            end)

            D.test("replaces and destroys the previous feedback label", function(ctx)
                IsolatedWorld(ctx)
                local widget = NewWidget()

                widget:UpdateFeedback("Done", "success", 1)
                ---@type { Label: string, DestroyCalls: integer }
                local label = widget._actionFeedbackLabel
                D.expect(label.Label).toBe("Done")

                widget:UpdateFeedback("Updated", "success", 1)

                D.expect(label.DestroyCalls).toBe(1)
                ---@type { Label: string, DestroyCalls: integer }
                local updatedLabel = widget._actionFeedbackLabel
                D.expect(updatedLabel.Label).toBe("Updated")
            end)
        end)
    end
)
