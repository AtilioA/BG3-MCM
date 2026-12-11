---@class SliderIntIMGUIWidget.Widget : ExtuiSliderInt

---@class SliderIntIMGUIWidget: IMGUIWidget
---@field Widget SliderIntIMGUIWidget.Widget
---@field PreviousButton ExtuiButton|ExtuiImageButton
---@field NextButton ExtuiButton|ExtuiImageButton
---@field new fun(self: SliderIntIMGUIWidget, group: ExtuiGroup, setting: BlueprintSetting, initialValue: integer, modUUID: string): SliderIntIMGUIWidget
---@field UpdateCurrentValue fun(self: SliderIntIMGUIWidget, value: unknown)
---@field SetupTooltip fun(self: SliderIntIMGUIWidget, widget: ExtuiStyledRenderable, setting: BlueprintSetting): ExtuiStyledRenderable|nil
---@field GetOnChangeValue fun(self: SliderIntIMGUIWidget, value: unknown): integer
SliderIntIMGUIWidget = _Class:Create("SliderIntIMGUIWidget", IMGUIWidget)

-- Shortest interval between change callbacks while the user drags.
local CHANGE_THROTTLE_MS = 33

---@param group ExtuiGroup
---@param setting BlueprintSetting
---@param initialValue integer
---@param modUUID string
---@return SliderIntIMGUIWidget
function SliderIntIMGUIWidget:new(group, setting, initialValue, modUUID)
    local instance = setmetatable({}, { __index = SliderIntIMGUIWidget })
    ---@cast instance SliderIntIMGUIWidget

    local options = setting:GetOptions()
    local settingId = setting:GetId()

    -- Get step value from options, default to 1 if not specified
    local step = options.Step or 1

    ---@return integer
    local getCurrentValue = function()
        return instance.Widget.Value[1] --[[@as integer]]
    end
    ---@param newValue number
    local setMCMValue = function(newValue)
        IMGUIAPI:SetSettingValue(settingId, newValue, modUUID)
    end

    -- Decrement button
    instance.PreviousButton = WidgetHelpers.CreateSliderStepButton(group, {
        settingId = settingId,
        increment = -step,
        tooltip = VCString:InterpolateLocalizedMessage(
            "h0dab893ad8cc4f1a93e417c7524addecggc4",
            setting:GetLocaName(),
            step
        ),
        min = options.Min --[[@as number]],
        max = options.Max --[[@as number]],
        getCurrentValueCallback = getCurrentValue,
        setMCMValueCallback = setMCMValue,
    })

    -- Actual slider
    instance.Widget = group:AddSliderInt("", initialValue, options.Min, options.Max) --[[@as SliderIntIMGUIWidget.Widget]]
    instance.Widget.OnChange = VCTimer:Throttle(CHANGE_THROTTLE_MS, function(value)
        IMGUIAPI:SetSettingValue(settingId, value.Value[1], modUUID)
    end)
    instance.Widget.SameLine = true
    instance.Widget.AlwaysClamp = true
    instance.Widget.ClampOnInput = true

    -- Increment button
    instance.NextButton = WidgetHelpers.CreateSliderStepButton(group, {
        settingId = settingId,
        increment = step,
        tooltip = VCString:InterpolateLocalizedMessage(
            "heed976f6e50046c2a583040d9abb6ce6c8g1",
            setting:GetLocaName(),
            step
        ),
        min = options.Min --[[@as number]],
        max = options.Max --[[@as number]],
        getCurrentValueCallback = getCurrentValue,
        setMCMValueCallback = setMCMValue,
    })
    instance.NextButton.SameLine = true

    return instance
end

--- Sets the slider value without firing OnChange.
---@param value integer
function SliderIntIMGUIWidget:UpdateCurrentValue(value)
    self.Widget.Value = { value, value, value, value }
end

--- @param widget ExtuiStyledRenderable
--- @param setting BlueprintSetting
--- @return ExtuiStyledRenderable|nil
function SliderIntIMGUIWidget:SetupTooltip(widget, setting)
    return IMGUIHelpers.AddTooltipWithRange(widget, setting, "%s")
end

---@param value { Value: integer[] }
---@return integer
function SliderIntIMGUIWidget:GetOnChangeValue(value)
    return value.Value[1]
end
