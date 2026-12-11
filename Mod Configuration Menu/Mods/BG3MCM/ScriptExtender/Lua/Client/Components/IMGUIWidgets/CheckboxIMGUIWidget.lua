---@class CheckboxIMGUIWidget.Widget : ExtuiCheckbox

---@class CheckboxIMGUIWidget: IMGUIWidget
---@field Widget CheckboxIMGUIWidget.Widget
---@field UserData { ModUUID: string, LabelWidget: ExtuiText|nil }
---@field new fun(self: CheckboxIMGUIWidget, group: ExtuiGroup, setting: BlueprintSetting, initialValue: boolean, modUUID: string): CheckboxIMGUIWidget
---@field _addLabelWidget fun(self: CheckboxIMGUIWidget, group: ExtuiGroup, setting: BlueprintSetting, modUUID: string)
---@field UpdateCurrentValue fun(self: CheckboxIMGUIWidget, value: unknown)
---@field GetOnChangeValue fun(self: CheckboxIMGUIWidget, value: unknown): boolean
---@field SetupTooltip fun(self: CheckboxIMGUIWidget, widget: unknown, setting: unknown)
CheckboxIMGUIWidget = _Class:Create("CheckboxIMGUIWidget", IMGUIWidget)

---@param group ExtuiGroup
---@param setting BlueprintSetting
---@param initialValue boolean
---@param modUUID string
---@return CheckboxIMGUIWidget
function CheckboxIMGUIWidget:new(group, setting, initialValue, modUUID)
    -- Ensure Widget is an instance-specific property. This is some Lua nonsense that I don't understand. Try designing a better language next time. /hj
    local instance = setmetatable({}, { __index = CheckboxIMGUIWidget })
    ---@cast instance CheckboxIMGUIWidget

    instance.UserData = {
        ModUUID = modUUID,
        LabelWidget = nil,
    }

    instance.Widget = group:AddCheckbox("", initialValue) --[[@as CheckboxIMGUIWidget.Widget]]
    instance.Widget.OnChange = function(value)
        IMGUIAPI:SetSettingValue(setting:GetId(), value.Checked, modUUID)
    end
    instance.Widget.SameLine = false

    local opts = setting:GetOptions() or {}
    if opts["InlineTitle"] ~= false then instance:_addLabelWidget(group, setting, modUUID) end

    return instance
end

--- Adds a title text to the checkbox that can be clicked to toggle the checkbox.
---@param group ExtuiGroup
---@param setting BlueprintSetting
---@param modUUID string
function CheckboxIMGUIWidget:_addLabelWidget(group, setting, modUUID)
    local LabelWidget = setting:GetLocaName() or setting:GetId()
    if LabelWidget == "" then return end

    local checkboxLabelWidget = group:AddText(LabelWidget)

    checkboxLabelWidget.OnClick = function()
        IMGUIAPI:SetSettingValue(setting:GetId(), not self.Widget.Checked, modUUID)
    end

    checkboxLabelWidget.OnHoverEnter = function()
        self.Widget:SetColor("FrameBg", UIStyle.Colors["FrameBgHovered"])
    end

    checkboxLabelWidget.OnHoverLeave = function()
        self.Widget:SetColor("FrameBg", UIStyle.Colors["FrameBg"])
    end

    checkboxLabelWidget.TextWrapPos = 0
    checkboxLabelWidget.SameLine = true
    IMGUIHelpers.ApplyTextStyle(checkboxLabelWidget, "SettingTitle")

    self.UserData.LabelWidget = checkboxLabelWidget
end

--- Sets the checkbox state without firing OnChange.
---@param value boolean
function CheckboxIMGUIWidget:UpdateCurrentValue(value)
    self.Widget.Checked = value
end

---@param value { Checked: boolean }
---@return boolean
function CheckboxIMGUIWidget:GetOnChangeValue(value)
    return value.Checked
end

--- Adds the setting tooltip to the label (when present) and to the checkbox.
---@param widget ExtuiCheckbox
---@param setting BlueprintSetting
---@return ExtuiStyledRenderable|nil
function CheckboxIMGUIWidget:SetupTooltip(widget, setting)
    IMGUIWidget:SetupTooltip(self.UserData.LabelWidget, setting)
    return IMGUIWidget:SetupTooltip(widget, setting)
end
