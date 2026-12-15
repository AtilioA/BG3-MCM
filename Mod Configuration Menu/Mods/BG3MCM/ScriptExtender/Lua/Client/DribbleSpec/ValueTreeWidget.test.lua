D.describe("Value tree widget", { tags = { "modvar_browser", "client", "unit" } }, function()
    D.test("renders leaf groups inline, disables empty groups and applies nested keys", function()
        local widget = Ext.Require("Client/Components/IMGUIWidgets/ValueTreeIMGUIWidget.lua")
        ---@type table[]
        local created = {}

        ---@param kind string
        ---@return table
        local function element(kind)
            local item = {
                kind = kind,
                children = {} --[[@as table[] ]],
            }
            ---@param childKind string
            ---@param ... any
            ---@return table
            local function add(childKind, ...)
                local args = table.pack(...)
                local child = element(childKind)
                child.parent = item
                if childKind == "Checkbox" then
                    child.Label, child.Checked =
                        args[1], --[[@as string]]
                        args[2] --[[@as boolean]]
                elseif childKind == "InputInt" then
                    child.Text, child.Value = args[1], { args[2] }
                elseif childKind == "InputText" then
                    child.Text = args[1] or ""
                elseif childKind ~= "Tooltip" then
                    child.Label = args[1] --[[@as string]]
                end
                item.children[#item.children + 1] = child
                created[#created + 1] = child
                return child
            end
            item.colors = {} --[[@as table<string, any>]]
            ---@param key string
            ---@param color any
            function item:SetColor(key, color)
                self.colors[key] = color
            end
            item.SetStyle, item.Destroy = function() end, function() end
            item.RemoveAllChildren = function() end
            ---@return table
            function item:Tooltip()
                return add("Tooltip")
            end
            return setmetatable(item, {
                __index = function(_, key)
                    if type(key) ~= "string" or key:sub(1, 3) ~= "Add" then return nil end
                    local childKind = key:sub(4) --[[@as string]]
                    ---@param ... any
                    ---@return table
                    return function(_, ...)
                        return add(childKind, ...)
                    end
                end,
            })
        end

        ---@param kind string
        ---@param id string
        ---@return table
        local function find(kind, id)
            for _, item in ipairs(created) do
                if item.kind == kind and (item.IDContext == id or item.Label == id) then return item end
            end
            error("missing " .. kind .. " " .. tostring(id))
        end

        local page = {
            page = 1,
            pages = 2,
            skipped = 0,
            rows = {
                { key = "fetchedOldBooks", kind = "string", value = "true" },
                { key = "settings", kind = "table" },
                { key = "empty", kind = "table", empty = true },
                {
                    key = "tweaks",
                    kind = "table",
                    children = {
                        { key = "enabled", kind = "boolean", value = true },
                        { key = "count", kind = "number", value = 3 },
                    },
                },
            },
        }
        local navigated, applied = {}, {}
        widget.Render(element("Group"), page, function(nextPage, key)
            ---@cast nextPage integer
            ---@cast key ValueKey
            ---@cast navigated table[]
            navigated[#navigated + 1] = { nextPage, key }
        end, function(prefix, row, value, saved)
            ---@cast prefix ValueKey[]
            ---@cast row ValueRow
            ---@cast value ValueScalar
            ---@cast saved fun()
            ---@cast applied table[]
            applied[#applied + 1] = { prefix = prefix, row = row, value = value, saved = saved }
        end)

        local prev = find("ImageButton", "##PreviousPage")
        local nextPage = find("ImageButton", "##NextPage")
        D.expect(prev.Disabled).toBe(true)
        D.expect(prev.colors.Text).toBeTruthy()
        D.expect(prev.colors.Button).toBeTruthy()
        D.expect(prev.Tint).toBeTruthy()
        D.expect(nextPage.Disabled).toBeFalsy()
        D.expect(nextPage.colors.Button).toBeNil()

        local scalar = find("Checkbox", "Value1")
        D.expect(scalar.Label).toBe("Fetched Old Books")
        D.expect(scalar.Checked).toBe(true)

        local arrow = find("ImageButton", "##Browse2")
        local branch = find("Button", "Child2")
        D.expect(branch.Disabled).toBeFalsy()
        branch.OnClick()
        D.expect(navigated).toEqual({ { 1, "settings" } })
        D.expect(arrow.Disabled).toBeFalsy()

        local emptyArrow = find("ImageButton", "##Browse3")
        local emptyButton = find("Button", "Child3")
        D.expect(emptyArrow.Disabled).toBe(true)
        D.expect(emptyArrow.colors.Text).toBeTruthy()
        D.expect(emptyArrow.colors.Button).toBeTruthy()
        D.expect(emptyArrow.Tint).toBeTruthy()
        D.expect(emptyButton.Disabled).toBe(true)
        D.expect(emptyButton.colors.Text).toBeTruthy()
        D.expect(emptyButton.colors.Button).toBeTruthy()
        D.expect(emptyButton.OnClick).toBeNil()

        local header = find("CollapsingHeader", "Group4")
        D.expect(header.Label).toBe("Tweaks")
        D.expect(header.DefaultOpen).toBe(false)
        local leaf = find("Checkbox", "Value4_1")
        D.expect(leaf.Checked).toBe(true)
        local apply = find("Button", "Apply4_1")
        D.expect(apply.Visible).toBe(false)
        leaf.Checked = false
        leaf.OnChange()
        D.expect(apply.Visible).toBe(true)
        apply.OnClick()
        D.expect(#applied).toBe(1)
        D.expect(applied[1].prefix).toEqual({ "tweaks" })
        D.expect(applied[1].row.key).toBe("enabled")
        D.expect(applied[1].value).toBe(false)
        applied[1].saved()
        D.expect(apply.Visible).toBe(false)
        D.expect(page.rows[4].children[1].value).toBe(false)
    end)
end)
