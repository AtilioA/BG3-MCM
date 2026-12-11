---@class KeybindingCombo : ExtuiCombo

---@class KeybindingIMGUIWidget: IMGUIWidget
---@field Widget { Modifier?: string, ScanCode?: string, ModifierWidget: KeybindingCombo, ScanCodeWidget: KeybindingCombo }
---@field new fun(self: KeybindingIMGUIWidget, group: ExtuiGroup, setting: BlueprintSetting, initialValue: table, modUUID: string): KeybindingIMGUIWidget
---@field UpdateCurrentValue fun(self: KeybindingIMGUIWidget, value: unknown)
---@field UpdateKeybindingValue fun(setting: BlueprintSetting, newValue: table, modUUID: string)
KeybindingIMGUIWidget = _Class:Create("KeybindingIMGUIWidget", IMGUIWidget)

---@param group ExtuiGroup
---@param setting BlueprintSetting
---@param initialValue { Modifier?: string, ScanCode?: string }
---@param modUUID string
---@return KeybindingIMGUIWidget
function KeybindingIMGUIWidget:new(group, setting, initialValue, modUUID)
    local instance = setmetatable({}, { __index = KeybindingIMGUIWidget })
    ---@cast instance KeybindingIMGUIWidget
    local settingId = setting:GetId()

    -- Create the combo box for the modifier
    group:AddText(Ext.Loca.GetTranslatedString("h88508a0d202548d39742531d1ecadb2e911e") or "Modifier (optional)")
    local modifierWidget = group:AddCombo("") --[[@as KeybindingCombo]]
    modifierWidget.IDContext = settingId .. "_Modifier"
    modifierWidget.Options = SDLKeys.Modifiers

    -- Create the combo box for the scan code
    group:AddText(Ext.Loca.GetTranslatedString("h494d0797cc724b3481b61f0f7f99b5d4b3gb") or "Key")
    local scanCodeWidget = group:AddCombo("") --[[@as KeybindingCombo]]
    scanCodeWidget.IDContext = settingId .. "_ScanCode"
    scanCodeWidget.Options = SDLKeys.ScanCodes

    instance.Widget = {
        Modifier = nil,
        ScanCode = nil,
        ModifierWidget = modifierWidget,
        ScanCodeWidget = scanCodeWidget,
    }

    -- Set initial selection
    for i, value in ipairs(instance.Widget.ModifierWidget.Options) do
        if value == initialValue.Modifier then
            instance.Widget.ModifierWidget.SelectedIndex = i - 1
            break
        end
    end

    for i, value in ipairs(instance.Widget.ScanCodeWidget.Options) do
        if value == initialValue.ScanCode then
            instance.Widget.ScanCodeWidget.SelectedIndex = i - 1
            break
        end
    end

    -- Update the keybinding value when the user changes modifier or scan code
    instance.Widget.ModifierWidget.OnChange = function(value)
        KeybindingIMGUIWidget.UpdateKeybindingValue(setting, {
            ScanCode = instance.Widget.ScanCodeWidget.Options[instance.Widget.ScanCodeWidget.SelectedIndex + 1],
            Modifier = value.Options[value.SelectedIndex + 1] or "NONE",
        }, modUUID)
    end

    instance.Widget.ScanCodeWidget.OnChange = function(value)
        ---@cast value ExtuiCombo
        KeybindingIMGUIWidget.UpdateKeybindingValue(setting, {
            ScanCode = value.Options[value.SelectedIndex + 1],
            Modifier = instance.Widget.ModifierWidget.Options[instance.Widget.ModifierWidget.SelectedIndex + 1]
                or "NONE",
        }, modUUID)
    end

    return instance
end

--- Selects the modifier and scan code matching the new value.
---@param value { Modifier?: string, ScanCode?: string }
function KeybindingIMGUIWidget:UpdateCurrentValue(value)
    for i, option in ipairs(self.Widget.ModifierWidget.Options) do
        if option == value.Modifier then
            self.Widget.ModifierWidget.SelectedIndex = i - 1
            break
        end
    end

    for i, option in ipairs(self.Widget.ScanCodeWidget.Options) do
        if option == value.ScanCode then
            self.Widget.ScanCodeWidget.SelectedIndex = i - 1
            break
        end
    end
end

---@param setting BlueprintSetting
---@param newValue table
---@param modUUID string
function KeybindingIMGUIWidget.UpdateKeybindingValue(setting, newValue, modUUID)
    IMGUIAPI:SetSettingValue(setting:GetId(), newValue, modUUID)
end
