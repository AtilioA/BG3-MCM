---@class FloatIMGUIWidget.Widget : ExtuiInputScalar

---@class FloatIMGUIWidget: IMGUIWidget
---@field Widget FloatIMGUIWidget.Widget
---@field new fun(self: FloatIMGUIWidget, group: ExtuiGroup, setting: BlueprintSetting, initialValue: number, modUUID: string): FloatIMGUIWidget
---@field UpdateCurrentValue fun(self: FloatIMGUIWidget, value: unknown)
---@field GetOnChangeValue fun(self: FloatIMGUIWidget, value: unknown): number
FloatIMGUIWidget = _Class:Create("FloatIMGUIWidget", IMGUIWidget)

-- Wait for this long after the last keystroke before saving the typed value.
local INPUT_DEBOUNCE_MS = 200

---@param group ExtuiGroup
---@param setting BlueprintSetting
---@param initialValue number
---@param modUUID string
---@return FloatIMGUIWidget
function FloatIMGUIWidget:new(group, setting, initialValue, modUUID)
    local instance = setmetatable({}, { __index = FloatIMGUIWidget })
    ---@cast instance FloatIMGUIWidget
    instance.Widget = group:AddInputScalar("", initialValue) --[[@as FloatIMGUIWidget.Widget]]
    instance.Widget.OnChange = VCTimer:Debounce(INPUT_DEBOUNCE_MS, function(value)
        IMGUIAPI:SetSettingValue(setting:GetId(), value.Value[1], modUUID)
    end)
    return instance
end

--- Sets the input value without firing OnChange.
---@param value number
function FloatIMGUIWidget:UpdateCurrentValue(value)
    self.Widget.Value = { value, value, value, value }
end

---@param value { Value: number[] }
---@return number
function FloatIMGUIWidget:GetOnChangeValue(value)
    return value.Value[1]
end
