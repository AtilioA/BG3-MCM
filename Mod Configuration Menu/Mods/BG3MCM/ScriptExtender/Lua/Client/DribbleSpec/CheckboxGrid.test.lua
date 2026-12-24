---@class CheckboxGridFakeElement
---@field kind string
---@field label? unknown
---@field detail? unknown
---@field children CheckboxGridFakeElement[]
---@field Visible boolean
---@field MinAutoColumnWidth? number
---@field Image? { Icon: string }
---@field SetColor fun(self: CheckboxGridFakeElement)
---@field SetStyle fun(self: CheckboxGridFakeElement)
---@field Destroy? fun(self: CheckboxGridFakeElement)
---@field AddImageButton? fun(self: CheckboxGridFakeElement): CheckboxGridFakeElement
---@field typeInfo { Members: table<string, unknown> }

---@param kind string
---@param label? unknown
---@param detail? unknown
---@param autoColumns? boolean
---@return CheckboxGridFakeElement element
local function fakeElement(kind, label, detail, autoColumns)
    local node =
        { kind = kind, label = label, detail = detail, children = {}, Visible = true, typeInfo = { Members = {} } }
    node.SetColor = function() end
    node.SetStyle = function() end
    if kind == "AddTable" and autoColumns ~= false then
        node.MinAutoColumnWidth = 0
        node.typeInfo.Members.MinAutoColumnWidth = true
    end
    return setmetatable(node, {
        __index = function(_, key)
            if key == "MinAutoColumnWidth" then error("Property does not exist") end
            if type(key) ~= "string" or key:sub(1, 3) ~= "Add" then return nil end
            ---@param parent CheckboxGridFakeElement
            ---@param childLabel? unknown
            ---@param childDetail? unknown
            ---@return CheckboxGridFakeElement
            return function(parent, childLabel, childDetail)
                local child = fakeElement(key, childLabel, childDetail, autoColumns)
                table.insert(parent.children, child)
                child.Destroy = function(self)
                    for i, candidate in ipairs(parent.children) do
                        if candidate == self then
                            table.remove(parent.children, i)
                            return
                        end
                    end
                end
                return child
            end
        end,
    }) --[[@as CheckboxGridFakeElement]]
end

---@param node CheckboxGridFakeElement
---@param kind string
---@return CheckboxGridFakeElement[]
local function childrenOf(node, kind)
    local matches = {}
    for _, child in ipairs(node.children) do
        if child.kind == kind then table.insert(matches, child) end
    end
    return matches
end

---@class CheckboxGridFakeWidget
---@field id string
---@field value unknown
---@field modUUID string
---@field compactCheckbox? boolean

D.describe("Checkbox grid rendering", { tags = { "checkbox-grid", "client", "unit" } }, function()
    D.test("keeps hidden slots, wraps in blueprint order, and registers normal widgets", function(ctx)
        ctx.stub(MCMRendering, "SupportsAutoColumns", function(_, grid)
            return grid.typeInfo.Members.MinAutoColumnWidth ~= nil
        end)
        local uuid = ModuleUUID
        local widgets = {} --[[@as table<string, any>]]
        local renderer = setmetatable({ mods = { [uuid] = { widgets = widgets } } }, { __index = MCMRendering })
        ---@cast renderer MCMRendering
        ---@type CheckboxGridFakeWidget[]
        local rendered = {}
        ctx.stub(InputWidgetFactory, "checkbox", function(_, setting, value, modUUID, compactCheckbox)
            ---@cast setting BlueprintSetting
            local widget = {
                id = setting:GetId(),
                value = value,
                modUUID = modUUID,
                compactCheckbox = compactCheckbox,
            }
            table.insert(rendered, widget)
            return widget
        end)
        local condition = {
            LogicalOperator = "and",
            Conditions = { { SettingId = "fourth", Operator = "==", ExpectedValue = true } },
        }
        ---@type CheckboxGridFakeElement[]
        local hiddenGroups = {}
        ctx.stub(VisibilityManager, "registerCondition", function(_, group, visibleIf)
            ---@cast group CheckboxGridFakeElement
            if type(visibleIf) == "table" then
                D.expect(visibleIf).toEqual(condition)
                hiddenGroups[#hiddenGroups + 1] = group
                group.Visible = false
            end
        end)
        local function checkbox(id, label, default, visibleIf)
            return {
                Id = id,
                Name = label,
                Tooltip = label .. " help",
                Type = "checkbox",
                Default = default,
                VisibleIf = visibleIf,
            }
        end
        local section = assert(DataPreprocessing:PreprocessSection({
            SectionId = "features",
            SectionName = "Features",
            SectionDescription = "Shared detail",
            Options = { CheckboxColumns = 3 },
            Settings = {
                checkbox("first", "First checkbox with a long label for narrow windows", true, condition),
                checkbox("second", "Second", true, condition),
                checkbox("third", "Third", false, condition),
                checkbox("fourth", "Fourth", false, nil),
            },
        }, uuid))
        local parent = fakeElement("root")
        renderer:CreateModMenuSection(
            1,
            parent --[[@as ExtuiTreeParent]],
            section,
            { first = false, second = true, third = false, fourth = false },
            uuid
        )
        local content = parent.children[1]
        D.expect(#childrenOf(content, "AddText")).toBe(1)
        local grid = assert(childrenOf(content, "AddTable")[1])
        D.expect(grid.detail).toBe(3)
        local rows = childrenOf(grid, "AddRow")
        D.expect(grid.MinAutoColumnWidth).toBe(260)
        D.expect(#childrenOf(grid, "AddColumn")).toBe(0)
        D.expect(#rows).toBe(1)
        local firstRow = childrenOf(rows[1], "AddCell")
        D.expect(#firstRow).toBe(4)
        D.expect(firstRow[1].children[1].label).toBe("first")
        D.expect(firstRow[2].children[1].label).toBe("second")
        D.expect(firstRow[3].children[1].label).toBe("third")
        D.expect(firstRow[4].children[1].label).toBe("fourth")
        D.expect(#hiddenGroups).toBe(3)
        for index, group in ipairs(hiddenGroups) do
            local cell = firstRow[index]
            D.expect(cell.Visible).toBe(true)
            D.expect(group.Visible).toBe(false)
            assert(cell.children[1] == group)
            group.Visible = true -- Simulate the registered group becoming visible.
            assert(cell.children[1] == group)
        end
        for _, widget in ipairs(rendered) do
            assert(widgets[widget.id] == widget)
        end
        D.expect(rendered[1].value).toBe(false)
        for _, widget in ipairs(rendered) do
            D.expect(widget.compactCheckbox).toBe(true)
        end
    end)

    D.test("keeps the reset icon or [R] in the same grid cell without adding a line", function(ctx)
        ctx.stub(IMGUIWidget, "GetIconSizes", function()
            return { 32, 32 }
        end)
        local previous = { ClientGlobals, IMGUIHelpers, IMGUIAPI, ModEventManager, EventChannels }
        ClientGlobals = { RESET_SETTING_BUTTON_ICON = "reset-icon" }
        local calls = 0
        ---@type unknown
        local tooltipTarget
        IMGUIHelpers = {
            AddTooltip = function(target)
                tooltipTarget = target
            end,
        }
        IMGUIAPI = {
            ResetSettingValue = function(_, id, uuid)
                assert(id == "first" and uuid == ModuleUUID)
                calls = calls + 1
            end,
        }
        ModEventManager = { Subscribe = function() end }
        EventChannels = { MCM_SETTING_SAVED = "saved" }
        -- Restore globals even when an assertion throws.
        local ok, err = pcall(function()
            for _, hasIcon in ipairs({ true, false }) do
                local owner = setmetatable({ _currentValue = true, _defaultValue = true }, { __index = IMGUIWidget })
                ---@cast owner IMGUIWidget
                local group, slot = fakeElement("group"), fakeElement("slot")
                slot.AddImageButton = function(parent)
                    local button = fakeElement("image")
                    local icon = ""
                    if hasIcon then icon = "reset-icon" end
                    button.Image = { Icon = icon }
                    parent.children[1] = button
                    button.Destroy = function()
                        parent.children[1] = nil
                    end
                    return button
                end
                local setting = BlueprintSetting:New({ Id = "first", Type = "checkbox", Default = true })
                owner:AddResetButton(
                    group --[[@as ExtuiTreeParent]],
                    setting,
                    ModuleUUID,
                    slot --[[@as ExtuiTreeParent]]
                )
                owner:UpdateResetButtonVisibility()
                local button = assert(owner._resetButton)
                D.expect(button.Visible).toBe(false)
                D.expect(button.SameLine).toBe(false)
                D.expect(button.IDContext).toBe(ModuleUUID .. "_ResetButton_first")
                assert(tooltipTarget == button)
                D.expect(#group.children).toBe(0)
                D.expect(#slot.children).toBe(2)
                assert(slot.children[1] == button)
                if not hasIcon then D.expect(slot.children[1].label).toBe("[R]") end

                local placeholder = assert(owner._resetPlaceholder) --[[@as unknown]]
                ---@cast placeholder CheckboxGridFakeElement
                D.expect(placeholder.label).toBe(40)
                D.expect(placeholder.detail).toBe(40)
                D.expect(placeholder.Visible).toBe(true)
                owner._currentValue = false
                owner:UpdateResetButtonVisibility()
                D.expect(button.Visible).toBe(true)
                D.expect(placeholder.Visible).toBe(false)
                button.OnClick()
            end
            D.expect(calls).toBe(2)

            -- Outside a grid, keep the localized label and original inline positioning.
            local owner = setmetatable({ _defaultValue = true }, { __index = IMGUIWidget })
            ---@cast owner IMGUIWidget
            local group = fakeElement("group")
            local setting = BlueprintSetting:New({ Id = "first", Type = "checkbox", Default = true })
            owner:AddResetButton(group --[[@as ExtuiTreeParent]], setting, ModuleUUID)
            D.expect(#group.children).toBe(1)
            D.expect(group.children[1].label)
                .toBe(Ext.Loca.GetTranslatedString("hf6cf844cd5fb40d3aca640d5584ed6d47459"))
            D.expect(assert(owner._resetButton).SameLine).toBe(true)
            D.expect(owner._resetPlaceholder).toBeNil()
        end)
        ClientGlobals, IMGUIHelpers, IMGUIAPI, ModEventManager, EventChannels =
            previous[1], previous[2], previous[3], previous[4], previous[5]
        assert(ok, err)
    end)

    D.test("keeps the existing vertical path for unconfigured, single-setting, and mixed sections", function()
        local renderer = setmetatable({
            CreateModMenuSetting = function(_, parent, ...)
                local args = { ... } --[[@as any[] ]]
                local setting = args[1] --[[@as BlueprintSetting]]
                D.expect(args[4]).toBeNil()
                return parent:AddGroup(setting:GetId())
            end,
        }, { __index = MCMRendering })
        ---@cast renderer MCMRendering
        local first = { Id = "first", Type = "checkbox", Default = true }
        local second = { Id = "second", Type = "checkbox", Default = false }
        local text = { Id = "third", Type = "text", Default = "" }
        for _, case in ipairs({
            { columns = nil, settings = { first, second } },
            { columns = 2, settings = { first } },
            { columns = 2, settings = { first, text } },
        }) do
            local section = assert(DataPreprocessing:PreprocessSection({
                SectionId = "features",
                SectionName = "Features",
                Options = { CheckboxColumns = case.columns },
                Settings = case.settings,
            }, ModuleUUID))
            local parent = fakeElement("root")
            renderer:CreateModMenuSection(1, parent --[[@as ExtuiTreeParent]], section, {}, ModuleUUID)
            local content = parent.children[1]
            D.expect(#childrenOf(content, "AddTable")).toBe(0)
            local groups = childrenOf(content, "AddGroup")
            D.expect(#groups).toBe(#case.settings)
            for index, setting in ipairs(case.settings) do
                D.expect(groups[index].label).toBe(setting.Id)
            end
        end
    end)

    D.test("keeps compact reset slots in fixed columns without MinAutoColumnWidth", function(ctx)
        ctx.stub(MCMRendering, "SupportsAutoColumns", function(_, grid)
            return grid.typeInfo.Members.MinAutoColumnWidth ~= nil
        end)
        local renderer = setmetatable({
            CreateModMenuSetting = function(_, parent, ...)
                local args = { ... } --[[@as any[] ]]
                local setting = args[1] --[[@as BlueprintSetting]]
                D.expect(args[4]).toBe(true)
                return parent:AddGroup(setting:GetId())
            end,
        }, { __index = MCMRendering })
        ---@cast renderer MCMRendering
        local first = { Id = "first", Type = "checkbox", Default = true }
        local second = { Id = "second", Type = "checkbox", Default = false }
        local third = { Id = "third", Type = "checkbox", Default = false }
        local section = assert(DataPreprocessing:PreprocessSection({
            SectionId = "features",
            SectionName = "Features",
            Options = { CheckboxColumns = 2 },
            Settings = { first, second, third },
        }, ModuleUUID))
        local parent = fakeElement("root", nil, nil, false)
        renderer:CreateModMenuSection(1, parent --[[@as ExtuiTreeParent]], section, {}, ModuleUUID)
        local content = parent.children[1]
        local grid = assert(childrenOf(content, "AddTable")[1])
        D.expect(grid.detail).toBe(2)
        D.expect(#childrenOf(grid, "AddColumn")).toBe(2)
        local rows = childrenOf(grid, "AddRow")
        D.expect(#rows).toBe(2)
        local firstRow = childrenOf(rows[1], "AddCell")
        local secondRow = childrenOf(rows[2], "AddCell")
        D.expect(#firstRow).toBe(2)
        D.expect(#secondRow).toBe(1)
        D.expect(firstRow[1].children[1].label).toBe("first")
        D.expect(firstRow[2].children[1].label).toBe("second")
        D.expect(secondRow[1].children[1].label).toBe("third")
    end)
end)
