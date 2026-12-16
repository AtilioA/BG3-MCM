D.describe("keybinding identities", { tags = { "keybinding_identity", "client" } }, function()
    D.test("same-named mods retain distinct headers through repeated navigation", function(ctx)
        local a = "00000000-0000-0000-0000-0000000000a1"
        local b = "00000000-0000-0000-0000-0000000000b2"
        local group = { Children = {} }
        --- Builds one header with a recorded open state
        ---@param label string
        ---@return table header
        local function FakeHeader(label)
            local header = { Label = label }
            --- Records the open state
            ---@param open boolean
            function header:SetOpen(open)
                self.open = open
            end
            return header
        end
        --- Adds a text row
        ---@return table text
        function group:AddText()
            return {}
        end
        --- Adds a header and records it in Children
        ---@param label string
        ---@return table header
        function group:AddTree(label)
            local header = FakeHeader(label)
            table.insert(self.Children, header)
            return header
        end
        group.AddCollapsingHeader = group.AddTree
        ctx.stub(MCMClientState, "GetModName", function()
            return "Same name"
        end)
        ctx.stub(KeybindingV2IMGUIWidget, "SortFilteredActions", function() end)
        ctx.stub(KeybindingV2IMGUIWidget, "RenderKeybindingTable", function() end)
        local widget = setmetatable({
            Widget = {
                Group = group,
                FilteredActions = { { ModUUID = a, ModName = "Same name" }, { ModUUID = b, ModName = "Same name" } },
                DynamicElements = { ModHeaders = {} },
            },
        }, { __index = KeybindingV2IMGUIWidget })
        ---@cast widget KeybindingV2IMGUIWidget
        widget:RenderKeybindingTables()
        ---@type table, table
        local first, second = group.Children[1], group.Children[2]
        D.expect(first.IDContext).toBe(a .. "_CollapsingHeader")
        D.expect(second.IDContext).toBe(b .. "_CollapsingHeader")
        DualPaneController:_toggleCollapsingHeaders(group, DualPaneController:_computeTargetHeaderId(a))
        D.expect(first.open).toBe(true)
        D.expect(second.open).toBe(false)
        DualPaneController:_toggleCollapsingHeaders(group, DualPaneController:_computeTargetHeaderId(b))
        D.expect(first.open).toBe(false)
        D.expect(second.open).toBe(true)
        D.expect(first.IDContext).toBe(a .. "_CollapsingHeader")
        D.expect(second.IDContext).toBe(b .. "_CollapsingHeader")
    end)

    D.test("same-named mods retain distinct action control and tooltip identities", function(ctx)
        local ids = {}
        ctx.stub(IMGUIHelpers, "ApplyInputStyle", function() end)
        ctx.stub(IMGUIHelpers, "AddTooltip", function(_, _, id)
            table.insert(ids, id)
        end)
        local row = {}
        local a = {
            ModUUID = "mod-a",
            ModName = "Same name",
            Actions = {},
            KeybindingSortMode = KeybindingSortMode.DEFAULT,
        }
        ---@cast a table
        ---@cast a KeybindingUIMod
        local b = {
            ModUUID = "mod-b",
            ModName = "Same name",
            Actions = {},
            KeybindingSortMode = KeybindingSortMode.DEFAULT,
        }
        ---@cast b table
        ---@cast b KeybindingUIMod
        local action = { ActionId = "action", Enabled = true }
        ---@cast action table
        ---@cast action KeybindingUIAction
        local controls = {}
        --- Adds the enabled cell controls for one row
        ---@return table cell
        function row:AddCell()
            return {
                AddCheckbox = function()
                    local checkbox = {}
                    table.insert(controls, checkbox)
                    return checkbox
                end,
            }
        end
        ---@cast row table
        ---@cast row ExtuiTableRow
        KeybindingV2IMGUIWidget.RenderEnabledCell(row, a, action)
        KeybindingV2IMGUIWidget.RenderEnabledCell(row, b, action)
        D.expect(controls[1].IDContext).toBe("mod-a_Enabled_action")
        D.expect(controls[2].IDContext).toBe("mod-b_Enabled_action")
        D.expect(ids).toEqual({ "mod-a_Enabled_action_TOOLTIP", "mod-b_Enabled_action_TOOLTIP" })
    end)
end)
