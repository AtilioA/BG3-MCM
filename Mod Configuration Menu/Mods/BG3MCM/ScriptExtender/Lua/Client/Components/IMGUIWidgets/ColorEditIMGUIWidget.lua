---@class ColorEditIMGUIWidget: IMGUIWidget
---@field Widget ExtuiColorEdit
ColorEditIMGUIWidget = _Class:Create("ColorEditIMGUIWidget", IMGUIWidget)

-- Colour edits take the red, green and blue components only; blue is the third.
local RGB_BLUE_INDEX = 3

---@param group ExtuiGroup
---@param setting BlueprintSetting
---@param initialValue RGBAColor
---@param modUUID string
---@return ColorEditIMGUIWidget
function ColorEditIMGUIWidget:new(group, setting, initialValue, modUUID)
    local instance = setmetatable({}, { __index = ColorEditIMGUIWidget })
    ---@cast instance ColorEditIMGUIWidget
    local rgb = { initialValue[1], initialValue[2], initialValue[RGB_BLUE_INDEX] }
    instance.Widget = group:AddColorEdit("", rgb)
    instance.Widget.OnChange = function(value)
        IMGUIAPI:SetSettingValue(setting:GetId(), value.Color, modUUID)
    end
    return instance
end

---@param value vec4
function ColorEditIMGUIWidget:UpdateCurrentValue(value)
    self.Widget.Color = value
end

---@param value { Color: RGBAColor }
---@return RGBAColor
function ColorEditIMGUIWidget:GetOnChangeValue(value)
    return value.Color
end
