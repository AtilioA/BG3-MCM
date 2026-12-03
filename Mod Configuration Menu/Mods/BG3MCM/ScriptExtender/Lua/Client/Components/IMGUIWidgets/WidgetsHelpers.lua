WidgetHelpers = {}

---@class SliderStepButtonOptions
---@field settingId string The setting ID for unique ID context
---@field increment number The increment value (positive for next, negative for previous)
---@field tooltip string|nil The tooltip text
---@field min number The minimum value for clamping
---@field max number The maximum value for clamping
---@field getCurrentValueCallback fun(): number Function to call to get the current widget value
---@field setMCMValueCallback fun(value: number) Function to call to set the MCM setting value

--- Create an increment/decrement button for slider widgets
---@param group ExtuiTreeParent The Widget group to add the button to
---@param options SliderStepButtonOptions
---@return ExtuiButton|ExtuiImageButton The created button
function WidgetHelpers.CreateSliderStepButton(group, options)
    local settingId = options.settingId
    local increment = options.increment
    local tooltip = options.tooltip
    local min = options.min
    local max = options.max
    local getCurrentValueCallback = options.getCurrentValueCallback
    local setMCMValueCallback = options.setMCMValueCallback
    ---@type string|nil
    local label
    ---@type string|nil
    local icon
    if increment < 0 then
        label = " < "
        icon = ClientGlobals.DECREMENT_BUTTON_ICON
    else
        label = " > "
        icon = ClientGlobals.INCREMENT_BUTTON_ICON
    end

    ---@type ExtuiButton|ExtuiImageButton
    local button = group:AddImageButton(label, icon, IMGUIWidget:GetIconSizes())

    if not button.Image or button.Image.Icon == "" then
        button:Destroy()
        button = group:AddButton(label)
    end

    local buttonPrefix = "NextButton_"
    if increment < 0 then buttonPrefix = "PreviousButton_" end
    button.IDContext = buttonPrefix .. settingId
    button.OnClick = function()
        local currentValue = getCurrentValueCallback()
        local newValue = math.max(min, math.min(max, currentValue + increment))
        setMCMValueCallback(newValue)
    end

    if tooltip then IMGUIHelpers.AddTooltip(button, tooltip, "ButtonTooltip_" .. settingId) end

    return button
end

return WidgetHelpers
