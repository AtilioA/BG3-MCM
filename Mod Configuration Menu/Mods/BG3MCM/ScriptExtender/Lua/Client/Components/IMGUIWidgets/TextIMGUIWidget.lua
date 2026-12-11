---@class TextIMGUIWidget: IMGUIWidget
---@field Widget ExtuiInputText
---@field new fun(self: TextIMGUIWidget, group: ExtuiGroup, setting: BlueprintSetting, initialValue: string, modUUID: string): TextIMGUIWidget
---@field SetupTooltip fun(self: TextIMGUIWidget, widget: unknown, setting: unknown)
---@field UpdateCurrentValue fun(self: TextIMGUIWidget, value: unknown)
---@field GetOnChangeValue fun(self: TextIMGUIWidget, value: unknown): string
TextIMGUIWidget = _Class:Create("TextIMGUIWidget", IMGUIWidget)

---@param group ExtuiGroup
---@param setting BlueprintSetting
---@param initialValue string
---@param modUUID string
---@return TextIMGUIWidget
function TextIMGUIWidget:new(group, setting, initialValue, modUUID)
    local instance = setmetatable({}, { __index = TextIMGUIWidget })
    ---@cast instance TextIMGUIWidget

    instance.Widget = group:AddInputText("", initialValue)
    instance.Widget.OnDeactivate = function(value)
        IMGUIAPI:SetSettingValue(setting:GetId(), value.Text, modUUID)
    end

    instance.Widget.AutoSelectAll = true

    local options = setting:GetOptions()
    if options and options.Multiline then instance.Widget.Multiline = true end

    return instance
end

--- Adds the setting tooltip, then a separator and a note that Enter saves the text.
---@param widget ExtuiInputText
---@param setting BlueprintSetting
function TextIMGUIWidget:SetupTooltip(widget, setting)
    local tt = IMGUIWidget:SetupTooltip(widget, setting)

    if not tt then return end
    ---@cast tt ExtuiTooltip

    if not table.isEmpty(tt.Children) then
        local tooltipSeparator = tt:AddSeparator()
        tooltipSeparator:SetColor("Separator", UIStyle.UnofficialColors["TooltipSeparator"])
    end

    local localizedText = Ext.Loca.GetTranslatedString("h37e3d35cef6a43468bb71a253982d5634de8")
    tt:AddText(localizedText)
end

--- Sets the input text without firing OnDeactivate.
---@param value string
function TextIMGUIWidget:UpdateCurrentValue(value)
    self.Widget.Text = value
end

---@param value { Text: string }
---@return string
function TextIMGUIWidget:GetOnChangeValue(value)
    return value.Text
end
