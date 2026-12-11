---@class SliderFloatIMGUIWidget.Widget : ExtuiSliderScalar

---@class SliderFloatIMGUIWidget: IMGUIWidget
---@field Widget SliderFloatIMGUIWidget.Widget
---@field PreviousButton ExtuiButton|ExtuiImageButton
---@field NextButton ExtuiButton|ExtuiImageButton
---@field new fun(self: SliderFloatIMGUIWidget, group: ExtuiGroup, setting: BlueprintSetting, initialValue: number, modUUID: string): SliderFloatIMGUIWidget
---@field UpdateCurrentValue fun(self: SliderFloatIMGUIWidget, value: unknown)
---@field GetOnChangeValue fun(self: SliderFloatIMGUIWidget, value: unknown): number
---@field SetupTooltip fun(self: SliderFloatIMGUIWidget, widget: unknown, setting: unknown)
SliderFloatIMGUIWidget = _Class:Create("SliderFloatIMGUIWidget", IMGUIWidget)

-- Shortest interval between change callbacks while the user drags.
local CHANGE_THROTTLE_MS = 33
-- Step used when the setting's options do not declare one.
local DEFAULT_STEP = 0.1

---@param group ExtuiGroup
---@param setting BlueprintSetting
---@param initialValue number
---@param modUUID string
---@return SliderFloatIMGUIWidget
function SliderFloatIMGUIWidget:new(group, setting, initialValue, modUUID)
    local instance = setmetatable({}, { __index = SliderFloatIMGUIWidget })
    ---@cast instance SliderFloatIMGUIWidget

    local options = setting:GetOptions()
    local settingId = setting:GetId()

    -- Get step value from options, default to 0.1 if not specified
    local step = options.Step or DEFAULT_STEP

    ---@return number
    local getCurrentValue = function()
        return instance.Widget.Value[1] --[[@as number]]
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
    instance.Widget = group:AddSlider("", initialValue, options.Min, options.Max) --[[@as SliderFloatIMGUIWidget.Widget]]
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
---@param value number
function SliderFloatIMGUIWidget:UpdateCurrentValue(value)
    self.Widget.Value = { value, value, value, value }
end

---@param value { Value: number[] }
---@return number
function SliderFloatIMGUIWidget:GetOnChangeValue(value)
    return value.Value[1]
end

--- Adds the setting tooltip and value range to the slider.
---@param widget ExtuiSliderScalar
---@param setting BlueprintSetting
---@return ExtuiStyledRenderable|nil
function SliderFloatIMGUIWidget:SetupTooltip(widget, setting)
    return IMGUIHelpers.AddTooltipWithRange(widget, setting, "%.2f")
end
