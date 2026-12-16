---@class CheckboxGridFakeElement
---@field kind string
---@field label? unknown
---@field detail? unknown
---@field children CheckboxGridFakeElement[]
---@field Visible boolean
---@field SetColor fun(self: CheckboxGridFakeElement)

---@param kind string
---@param label? unknown
---@param detail? unknown
---@return CheckboxGridFakeElement element
local function fakeElement(kind, label, detail)
    local node = { kind = kind, label = label, detail = detail, children = {}, Visible = true }
    node.SetColor = function() end
    return setmetatable(node, {
        __index = function(_, key)
            if type(key) ~= "string" or key:sub(1, 3) ~= "Add" then return nil end
            return function(parent, childLabel, childDetail)
                local child = fakeElement(key, childLabel, childDetail)
                table.insert(parent.children, child)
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
---@field _resetButton { SameLine: boolean }
---@field MoveResetToOwnLine fun(self: CheckboxGridFakeWidget)

D.describe("Checkbox grid rendering", { tags = { "checkbox-grid", "client", "unit" } }, function()
    D.test("keeps hidden slots, wraps in blueprint order, and registers normal widgets", function(ctx)
        local uuid = ModuleUUID
        local widgets = {} --[[@as table<string, any>]]
        local renderer = setmetatable({ mods = { [uuid] = { widgets = widgets } } }, { __index = MCMRendering })
        ---@cast renderer MCMRendering
        ---@type CheckboxGridFakeWidget[]
        local rendered = {}
        ctx.stub(InputWidgetFactory, "checkbox", function(_, setting, value, modUUID)
            ---@cast setting BlueprintSetting
            local widget = {
                id = setting:GetId(),
                value = value,
                modUUID = modUUID,
                _resetButton = { SameLine = true },
                MoveResetToOwnLine = IMGUIWidget.MoveResetToOwnLine --[[@as fun(self: CheckboxGridFakeWidget)]],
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
        D.expect(#rows).toBe(2)
        local firstRow = childrenOf(rows[1], "AddCell")
        local secondRow = childrenOf(rows[2], "AddCell")
        D.expect(#firstRow).toBe(3)
        D.expect(#secondRow).toBe(1)
        D.expect(firstRow[1].children[1].label).toBe("first")
        D.expect(firstRow[2].children[1].label).toBe("second")
        D.expect(firstRow[3].children[1].label).toBe("third")
        D.expect(secondRow[1].children[1].label).toBe("fourth")
        D.expect(#hiddenGroups).toBe(3)
        for index, cell in ipairs(firstRow) do
            local group = hiddenGroups[index]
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
            D.expect(widget._resetButton.SameLine).toBe(false)
        end
    end)

    D.test("keeps the existing vertical path for unconfigured, single-setting, and mixed sections", function()
        local renderer = setmetatable({
            CreateModMenuSetting = function(_, parent, setting)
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
end)
