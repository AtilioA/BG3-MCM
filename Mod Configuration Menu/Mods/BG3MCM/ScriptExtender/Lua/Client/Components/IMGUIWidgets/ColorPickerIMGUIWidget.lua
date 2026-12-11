---@class ColorPickerIMGUIWidget.Widget : ExtuiColorPicker

---@class ColorPickerIMGUIWidget: IMGUIWidget
---@field Widget ColorPickerIMGUIWidget.Widget
---@field new fun(self: ColorPickerIMGUIWidget, group: ExtuiGroup, setting: BlueprintSetting, initialValue: RGBAColor, modUUID: string): ColorPickerIMGUIWidget
---@field UpdateCurrentValue fun(self: ColorPickerIMGUIWidget, value: vec4)
---@field GetOnChangeValue fun(self: ColorPickerIMGUIWidget, value: unknown): vec4
ColorPickerIMGUIWidget = _Class:Create("ColorPickerIMGUIWidget", IMGUIWidget)

-- Colour pickers take the red, green and blue components only; blue is the third.
local RGB_BLUE_INDEX = 3

---@param group ExtuiGroup
---@param setting BlueprintSetting
---@param initialValue RGBAColor
---@param modUUID string
---@return ColorPickerIMGUIWidget
function ColorPickerIMGUIWidget:new(group, setting, initialValue, modUUID)
    local instance = setmetatable({}, { __index = ColorPickerIMGUIWidget })
    ---@cast instance ColorPickerIMGUIWidget
    local rgb = { initialValue[1], initialValue[2], initialValue[RGB_BLUE_INDEX] }
    instance.Widget = group:AddColorPicker("", rgb) --[[@as ColorPickerIMGUIWidget.Widget]]
    instance.Widget.OnChange = function(value)
        IMGUIAPI:SetSettingValue(setting:GetId(), value.Color, modUUID)
    end
    return instance
end

---@param value vec4
function ColorPickerIMGUIWidget:UpdateCurrentValue(value)
    self.Widget.Color = value
end

---@param value { Color: vec4 }
---@return vec4
function ColorPickerIMGUIWidget:GetOnChangeValue(value)
    return value.Color
end
