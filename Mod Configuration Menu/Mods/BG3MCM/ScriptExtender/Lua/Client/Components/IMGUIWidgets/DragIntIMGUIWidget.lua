---@class DragIntIMGUIWidget.Widget : ExtuiDragInt

---@class DragIntIMGUIWidget: IMGUIWidget
---@field Widget DragIntIMGUIWidget.Widget
---@field new fun(self: DragIntIMGUIWidget, group: ExtuiGroup, setting: BlueprintSetting, initialValue: integer, modUUID: string): DragIntIMGUIWidget
---@field UpdateCurrentValue fun(self: DragIntIMGUIWidget, value: unknown)
---@field GetOnChangeValue fun(self: DragIntIMGUIWidget, value: unknown): integer
---@field SetupTooltip fun(self: DragIntIMGUIWidget, widget: unknown, setting: unknown)
DragIntIMGUIWidget = _Class:Create("DragIntIMGUIWidget", IMGUIWidget)

-- Shortest interval between change callbacks while the user drags.
local CHANGE_THROTTLE_MS = 33

---@param group ExtuiGroup
---@param setting BlueprintSetting
---@param initialValue integer
---@param modUUID string
---@return DragIntIMGUIWidget
function DragIntIMGUIWidget:new(group, setting, initialValue, modUUID)
    local instance = setmetatable({}, { __index = DragIntIMGUIWidget })
    ---@cast instance DragIntIMGUIWidget
    local options = setting:GetOptions()
    instance.Widget = group:AddDragInt("", initialValue, options.Min, options.Max) --[[@as DragIntIMGUIWidget.Widget]]
    instance.Widget.OnChange = VCTimer:Throttle(CHANGE_THROTTLE_MS, function(value)
        IMGUIAPI:SetSettingValue(setting:GetId(), value.Value[1], modUUID)
    end)
    return instance
end

--- Sets the drag value without firing OnChange.
---@param value integer
function DragIntIMGUIWidget:UpdateCurrentValue(value)
    self.Widget.Value = { value, value, value, value }
end

---@param value { Value: integer[] }
---@return integer
function DragIntIMGUIWidget:GetOnChangeValue(value)
    return value.Value[1]
end

--- Adds the setting tooltip and value range to the drag widget.
---@param widget ExtuiDragInt
---@param setting BlueprintSetting
---@return ExtuiStyledRenderable|nil
function DragIntIMGUIWidget:SetupTooltip(widget, setting)
    return IMGUIHelpers.AddTooltipWithRange(widget, setting, "%s")
end
