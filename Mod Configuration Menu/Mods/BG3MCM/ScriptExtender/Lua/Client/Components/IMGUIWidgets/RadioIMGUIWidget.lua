---@class RadioIMGUIWidget: IMGUIWidget
---@field Widget ExtuiRadioButton[]
---@field new fun(self: RadioIMGUIWidget, group: ExtuiGroup, setting: BlueprintSetting, initialValue: string, modUUID: string): RadioIMGUIWidget|nil
---@field ApplyWidgetStyle fun(self: RadioIMGUIWidget, styleName: string)
---@field CreateRadioButtons fun(group: ExtuiGroup, setting: BlueprintSetting, initialValue: any): ExtuiRadioButton[]
---@field getLocalizedValue fun(setting: BlueprintSetting, index: integer): string|nil
---@field SetRadioButtonCallbacks fun(self: RadioIMGUIWidget, buttons: ExtuiRadioButton[], setting: BlueprintSetting, modUUID: string)
---@field UncheckOtherRadioButtons fun(buttons: ExtuiRadioButton[], activeButton: any)
---@field UpdateCurrentValue fun(self: RadioIMGUIWidget, value: unknown)
---@field GetOnChangeValue fun(self: RadioIMGUIWidget, value: { UserData?: { OriginalValue: string }, Label: string }): string
---@field SetupTooltip fun(self: RadioIMGUIWidget, widget: ExtuiRadioButton[], setting: BlueprintSetting)
RadioIMGUIWidget = _Class:Create("RadioIMGUIWidget", IMGUIWidget)

---@param group ExtuiGroup
---@param setting BlueprintSetting
---@param initialValue string
---@param modUUID string
---@return RadioIMGUIWidget|nil
function RadioIMGUIWidget:new(group, setting, initialValue, modUUID)
    if not group or not setting or not modUUID then return nil end

    local instance = setmetatable({}, { __index = RadioIMGUIWidget })
    ---@cast instance RadioIMGUIWidget
    instance.Widget = RadioIMGUIWidget.CreateRadioButtons(group, setting, initialValue)
    instance:SetRadioButtonCallbacks(instance.Widget, setting, modUUID)
    return instance
end

--- Radio holds an array of buttons, so the style is applied to each button.
---@param styleName string
function RadioIMGUIWidget:ApplyWidgetStyle(styleName)
    for _, button in ipairs(self.Widget) do
        IMGUIHelpers:ApplyInputStyle(button, styleName)
    end
end

---@param group ExtuiGroup The IMGUI group to add the radio buttons to
---@param setting BlueprintSetting The setting containing the radio button options
---@param initialValue any The current value of the setting
---@return ExtuiRadioButton[]
function RadioIMGUIWidget.CreateRadioButtons(group, setting, initialValue)
    local buttons = {}
    ---@type MCMSettingValue[]
    local options = { table.unpack(setting:GetOptions().Choices) }
    for i, option in ipairs(options) do
        local isActive = option == initialValue
        local localizedValue = RadioIMGUIWidget.getLocalizedValue(setting, i)
        ---@cast localizedValue string
        local radioButton = group:AddRadioButton(localizedValue, isActive)
        radioButton.UserData = { OriginalValue = option }
        radioButton.IDContext = string.format("radioButton_%s_%s", setting:GetId(), i)
        if i > 1 then radioButton.SameLine = true end
        table.insert(buttons, radioButton)
    end
    return buttons
end

---@param setting BlueprintSetting
---@param index integer
---@return string|nil
function RadioIMGUIWidget.getLocalizedValue(setting, index)
    local settingHandles = setting:GetHandles()
    ---@type string[]|nil
    local choices = setting:GetOptions().Choices
    ---@type string|nil
    local handle = settingHandles and settingHandles.ChoicesHandles and settingHandles.ChoicesHandles[index]
    return VCString:ResolveBlueprintText(handle, choices and choices[index])
end

---@param buttons ExtuiRadioButton[] The radio buttons to set callbacks for
---@param setting BlueprintSetting The setting containing the radio button options
---@param modUUID string The UUID of the mod
function RadioIMGUIWidget:SetRadioButtonCallbacks(buttons, setting, modUUID)
    for _, button in ipairs(buttons) do
        button.OnChange = function(value)
            ---@cast value ExtuiRadioButton
            ---@type string|nil
            local originalValue = button.UserData and button.UserData.OriginalValue
            if value and originalValue ~= nil then
                IMGUIAPI:SetSettingValue(setting:GetId(), originalValue, modUUID)
                RadioIMGUIWidget.UncheckOtherRadioButtons(buttons, button)
                self:UpdateCurrentValue(originalValue)
            end
        end
    end
end

---@param buttons ExtuiRadioButton[] The radio buttons to uncheck
---@param activeButton any The currently active radio button
function RadioIMGUIWidget.UncheckOtherRadioButtons(buttons, activeButton)
    activeButton.Active = true
    for _, button in ipairs(buttons) do
        if button ~= activeButton then button.Active = false end
    end
end

--- Checks the button whose underlying value matches the new value, and unchecks the rest.
---@param value string
function RadioIMGUIWidget:UpdateCurrentValue(value)
    for _, button in ipairs(self.Widget) do
        button.Active = button.UserData and button.UserData.OriginalValue == value
    end
end

---@param value { UserData?: { OriginalValue: string }, Label: string }
---@return string
function RadioIMGUIWidget:GetOnChangeValue(value)
    ---@type { OriginalValue: string }|nil
    local userData = value.UserData
    if userData and userData.OriginalValue then return userData.OriginalValue end
    return value.Label
end

---@param widget ExtuiRadioButton[]
---@param setting BlueprintSetting
function RadioIMGUIWidget:SetupTooltip(widget, setting)
    local radioOptions = widget
    ---@type string|nil
    local tooltipText = setting:GetTooltip()
    if not tooltipText or tooltipText == "" then return end
    local tooltipId = IMGUIHelpers.GetModScopedSettingId(setting)

    for _, button in ipairs(radioOptions) do
        local tt = IMGUIHelpers.AddTooltip(button, tooltipText, tooltipId)
        if not tt then return end
    end
end
