---@class EnumIMGUIWidgetCombo : ExtuiCombo
---@field UserData { OptionsLookup: table<string, MCMSettingValue> }

---@class EnumIMGUIWidget : IMGUIWidget
---@field Widget EnumIMGUIWidgetCombo
---@field Setting BlueprintSetting
---@field optionsLabels string[]
---@field new fun(self: EnumIMGUIWidget, group: ExtuiGroup, setting: BlueprintSetting, initialValue: string, modUUID: string): EnumIMGUIWidget
---@field createOptionLabels fun(self: EnumIMGUIWidget, setting: unknown): string[]
---@field getLocalizedValue fun(setting: BlueprintSetting, index: integer): string
---@field setInitialSelection fun(self: EnumIMGUIWidget, initialValue: unknown)
---@field setOnChangeCallback fun(self: EnumIMGUIWidget, setting: unknown, modUUID: unknown)
---@field UpdateCurrentValue fun(self: EnumIMGUIWidget, value: unknown)
---@field RefreshChoices fun(self: EnumIMGUIWidget, value: unknown)
---@field GetOnChangeValue fun(self: EnumIMGUIWidget, value: unknown): MCMSettingValue
EnumIMGUIWidget = _Class:Create("EnumIMGUIWidget", IMGUIWidget)

---@param group ExtuiGroup
---@param setting BlueprintSetting
---@param initialValue string
---@param modUUID string
---@return EnumIMGUIWidget
function EnumIMGUIWidget:new(group, setting, initialValue, modUUID)
    local instance = setmetatable({}, { __index = EnumIMGUIWidget })
    ---@cast instance EnumIMGUIWidget
    instance.Setting = setting
    instance.Widget = group:AddCombo("") --[[@as EnumIMGUIWidgetCombo]]
    instance.Widget.UserData = {
        OptionsLookup = {},
    }
    instance.optionsLabels = instance:createOptionLabels(setting)
    instance.Widget.Options = instance.optionsLabels

    instance:setInitialSelection(initialValue)
    instance:setOnChangeCallback(setting, modUUID)

    return instance
end

--- Builds the localized labels for the setting's choices and their value lookup.
---@param setting BlueprintSetting
---@return string[]
function EnumIMGUIWidget:createOptionLabels(setting)
    ---@type MCMSettingValue[]
    local options = setting:GetOptions().Choices or {}
    local optionsLabels = {}
    self.Widget.UserData.OptionsLookup = {}
    for i, value in ipairs(options) do
        local localizedValue = EnumIMGUIWidget.getLocalizedValue(setting, i)
        table.insert(optionsLabels, localizedValue)
        self.Widget.UserData.OptionsLookup[localizedValue] = value
    end
    return optionsLabels
end

---@param setting BlueprintSetting
---@param index integer
---@return string
function EnumIMGUIWidget.getLocalizedValue(setting, index)
    local settingHandles = setting:GetHandles()
    ---@type string[]|nil
    local choices = setting:GetOptions().Choices
    ---@type string|nil
    local handle = settingHandles and settingHandles.ChoicesHandles and settingHandles.ChoicesHandles[index]
    return VCString:ResolveBlueprintText(handle, choices and choices[index]) --[[@as string]]
end

--- Selects the option whose underlying value matches the initial value.
---@param initialValue unknown
function EnumIMGUIWidget:setInitialSelection(initialValue)
    self.Widget.SelectedIndex = -1
    for i, value in ipairs(self.optionsLabels) do
        if self.Widget.UserData.OptionsLookup[value] == initialValue then
            self.Widget.SelectedIndex = i - 1
            break
        end
    end
end

--- Saves the underlying value of the selected option on change.
---@param setting BlueprintSetting
---@param modUUID string
function EnumIMGUIWidget:setOnChangeCallback(setting, modUUID)
    self.Widget.OnChange = function(value)
        IMGUIAPI:SetSettingValue(
            setting:GetId(),
            self.Widget.UserData.OptionsLookup[value.Options[value.SelectedIndex + 1]],
            modUUID
        )
    end
end

--- Selects the option whose underlying value matches the new value.
---@param value MCMSettingValue
function EnumIMGUIWidget:UpdateCurrentValue(value)
    -- Match by the underlying option value
    for i, label in ipairs(self.optionsLabels) do
        if self.Widget.UserData.OptionsLookup[label] == value then
            self.Widget.SelectedIndex = i - 1
            return
        end
    end
end

--- Rebuilds the option labels and selects the option matching the new value.
---@param value MCMSettingValue
function EnumIMGUIWidget:RefreshChoices(value)
    self.optionsLabels = self:createOptionLabels(self.Setting)
    self.Widget.Options = self.optionsLabels
    self:setInitialSelection(value)
end

---@param value EnumIMGUIWidgetCombo
---@return MCMSettingValue
function EnumIMGUIWidget:GetOnChangeValue(value)
    return self.Widget.UserData.OptionsLookup[value.Options[value.SelectedIndex + 1]]
end
