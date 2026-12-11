---@class DragFloatIMGUIWidget.Widget : ExtuiDragScalar

---@class DragFloatIMGUIWidget: IMGUIWidget
---@field Widget DragFloatIMGUIWidget.Widget
---@field new fun(self: DragFloatIMGUIWidget, group: ExtuiGroup, setting: BlueprintSetting, initialValue: number, modUUID: string): DragFloatIMGUIWidget
---@field UpdateCurrentValue fun(self: DragFloatIMGUIWidget, value: unknown)
---@field GetOnChangeValue fun(self: DragFloatIMGUIWidget, value: unknown): number
---@field SetupTooltip fun(self: DragFloatIMGUIWidget, widget: unknown, setting: unknown)
DragFloatIMGUIWidget = _Class:Create("DragFloatIMGUIWidget", IMGUIWidget)

-- Shortest interval between change callbacks while the user drags.
local CHANGE_THROTTLE_MS = 33

---@param group ExtuiGroup
---@param setting BlueprintSetting
---@param initialValue number
---@param modUUID string
---@return DragFloatIMGUIWidget
function DragFloatIMGUIWidget:new(group, setting, initialValue, modUUID)
    local instance = setmetatable({}, { __index = DragFloatIMGUIWidget })
    ---@cast instance DragFloatIMGUIWidget
    local options = setting:GetOptions()
    instance.Widget = group:AddDrag("", initialValue, options.Min, options.Max) --[[@as DragFloatIMGUIWidget.Widget]]
    instance.Widget.OnChange = VCTimer:Throttle(CHANGE_THROTTLE_MS, function(value)
        IMGUIAPI:SetSettingValue(setting:GetId(), value.Value[1], modUUID)
    end)
    return instance
end

--- Sets the drag value without firing OnChange.
---@param value number
function DragFloatIMGUIWidget:UpdateCurrentValue(value)
    self.Widget.Value = { value, value, value, value }
end

---@param value { Value: number[] }
---@return number
function DragFloatIMGUIWidget:GetOnChangeValue(value)
    return value.Value[1]
end

--- Adds the setting tooltip and value range to the drag widget.
---@param widget ExtuiDragScalar
---@param setting BlueprintSetting
---@return ExtuiStyledRenderable|nil
function DragFloatIMGUIWidget:SetupTooltip(widget, setting)
    return IMGUIHelpers.AddTooltipWithRange(widget, setting, "%.2f")
end
