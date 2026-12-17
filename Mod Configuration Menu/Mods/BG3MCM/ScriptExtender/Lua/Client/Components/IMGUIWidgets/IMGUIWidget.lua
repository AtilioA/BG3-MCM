-- This became a factory of sorts cause OOP in Lua is a mess
-- TODO: ADD modUUID TO ALL IDCONTEXTS SINCE THEY MIGHT NOT BE UNIQUE ACROSS DIFFERENT MODS

---@class ExtuiInputWidget : ExtuiStyledRenderable
---@field OnChange? fun(...)

local RESET_SLOT_PADDING = 8
local RESET_SLOT_RIGHT_GAP = 12
local RESET_STRIP_CELL_PADDING = 4

---@class IMGUIWidget
---@field Widget ExtuiInputWidget|nil The actual IMGUI widget object (e.g. SliderInt, Checkbox, etc.)
---@field _group ExtuiTreeParent|nil The parent IMGUI container for this widget
---@field _currentValue MCMSettingValue The current value of the widget (for internal use)
---@field _defaultValue MCMSettingValue The default value of the widget (for internal use)
---@field _resetButton ExtuiButton|ExtuiImageButton|nil The reset button IMGUI object (for internal use)
---@field _originalUpdateCurrentValue (fun(self: IMGUIWidget, value: MCMSettingValue))|nil The original UpdateCurrentValue method before interception
---@field _needsOnChangeIntercept boolean|nil Whether OnChange should be intercepted after initialization
---@field UserData table|nil Optional metadata attached by widget subclasses
---@field EstimateIconSize fun(height: integer): number
---@field GetIconSizes fun(multiplier?: number): vec2
---@field new fun(self: IMGUIWidget, _group: ExtuiTreeParent, _setting: BlueprintSetting, _initialValue: MCMSettingValue, _modUUID: string): IMGUIWidget|nil
---@field Create fun(self: IMGUIWidget, group: ExtuiTreeParent, setting: BlueprintSetting, initialValue: MCMSettingValue, modUUID: string, widgetClass: IMGUIWidget, compactCheckbox?: boolean): IMGUIWidget|nil
---@field UpdateCurrentValue fun(self: IMGUIWidget, _value: MCMSettingValue)
---@field ApplyWidgetStyle fun(self: IMGUIWidget, styleName: string)
---@field GetOnChangeValue fun(self: IMGUIWidget, _value: unknown): MCMSettingValue
---@field ExtractValueFromWidgetEvent fun(widget: IMGUIWidget, eventValue: unknown): MCMSettingValue
---@field UpdateResetButtonVisibility fun(self: IMGUIWidget)
---@field _resetPlaceholder ExtuiDummy|nil Reserves the reset slot at the default value
---@field IsValueEqualToDefault fun(self: IMGUIWidget, currentValue: unknown, defaultValue: unknown): boolean
---@field CreateTitle fun(group: ExtuiTreeParent, titleText: string): ExtuiText|nil
---@field InitializeWidget fun(widget: IMGUIWidget, group: ExtuiTreeParent, setting: BlueprintSetting): ExtuiText|nil
---@field BindTitleHover fun(group: ExtuiTreeParent, title: ExtuiText|nil, description: ExtuiText|nil)
---@field AddResetButton fun(self: IMGUIWidget, group: ExtuiTreeParent, setting: BlueprintSetting, modUUID: string, slot?: ExtuiTreeParent): nil
---@field SetupTooltip fun(self: IMGUIWidget, widget: unknown, setting: unknown): ExtuiStyledRenderable|nil
---@field SetupDescription fun(widget: ExtuiStyledRenderable, group: ExtuiTreeParent, setting: BlueprintSetting): ExtuiText|nil
---@field ApplyDisabledStyle fun(self: IMGUIWidget, element: ExtuiStyledRenderable): nil
IMGUIWidget = _Class:Create("IMGUIWidget", nil, {
    Widget = nil,
    _currentValue = nil,
    _defaultValue = nil,
    _resetButton = nil,
})

-- Icon size grows with viewport height, then rounds to a whole pixel.
local ICON_SIZE_HEIGHT_FACTOR = 0.0194
local ICON_SIZE_BASE = 0.048
local ROUNDING_OFFSET = 0.5
-- "Medium" is our reference font size.
local REFERENCE_FONT_SIZE = 32
-- Grey used for text and widgets that a dependency has disabled.
local DISABLED_TEXT_COLOR = { 140, 140, 140, 1 }

-- Function to estimate icon size based on viewport size
-- This is used to scale the icon size based on the resolution, so that it looks good on all resolutions
---@param height integer The height of the viewport
---@return number iconSize The estimated icon size
function IMGUIWidget.EstimateIconSize(height)
    -- Base icon size calculation from viewport height
    local baseIconSize = ICON_SIZE_HEIGHT_FACTOR * height + ICON_SIZE_BASE
    return math.floor(baseIconSize + ROUNDING_OFFSET)
end

--- Get the icon sizes for the widget, taking font size into account
--- This is used to set the size of the icon for the widget
--- @param multiplier? number The multiplier to apply to the icon size
---@return vec2 A table containing the icon sizes, e.g. { 32, 32 }
function IMGUIWidget.GetIconSizes(multiplier)
    multiplier = multiplier or 1
    -- Calculate font size scaling
    local fontSizeScaling = 1.0
    ---@type string|number|nil
    local currentFontSize = MCMClientState.GetMCMFontSize()
    local referenceSize = REFERENCE_FONT_SIZE

    if currentFontSize and Font and Font.GetSizeValue then
        local sizeValue = Font.GetSizeValue(currentFontSize)
        if sizeValue then fontSizeScaling = sizeValue / referenceSize end
    end

    local iconSize = referenceSize * fontSizeScaling * multiplier

    return { iconSize, iconSize }
end

---@param _group ExtuiTreeParent
---@param _setting BlueprintSetting
---@param _initialValue MCMSettingValue
---@param _modUUID string
---@return IMGUIWidget|nil
function IMGUIWidget:new(_group, _setting, _initialValue, _modUUID)
    error(
        "This is an abstract class and cannot be instantiated directly. IMGUIWidget:New() must be overridden in a derived class"
    )
end

---@param _owner IMGUIWidget
---@param group ExtuiTreeParent
---@param setting BlueprintSetting
---@param widgetName string
---@param settingType string
---@return ExtuiText|nil
local function createSettingTitle(_owner, group, setting, widgetName, settingType)
    if settingType == "checkbox" then
        local options = setting:GetOptions()
        -- Only create normal title if InlineTitle is explicitly false
        if options and options.InlineTitle == false then return IMGUIWidget.CreateTitle(group, widgetName) end
        return nil
    end
    if settingType == "event_button" then
        -- For event_button, avoid duplicate text: if neither Label nor Icon are provided, do not create a separate title.
        local hasLabel = EventButtonIMGUIWidget:HasLabel(setting)
        local hasIcon = EventButtonIMGUIWidget:HasIcon(setting)
        if hasLabel or hasIcon then return IMGUIWidget.CreateTitle(group, widgetName) end
        return nil
    end
    return IMGUIWidget.CreateTitle(group, widgetName)
end

---@param widget IMGUIWidget
local function interceptUpdateCurrentValue(widget)
    if widget._originalUpdateCurrentValue then return end
    local originalUpdateCurrentValue = widget.UpdateCurrentValue
    widget._originalUpdateCurrentValue = originalUpdateCurrentValue
    widget.UpdateCurrentValue = function(self, value)
        -- Update internal value tracking
        self._currentValue = value

        -- Call the original method
        originalUpdateCurrentValue(self, value)

        -- Update reset button visibility
        self:UpdateResetButtonVisibility()
    end
end

---@param owner IMGUIWidget
---@param widget IMGUIWidget
local function interceptOnChange(owner, widget)
    if not widget.Widget then return end
    local originalOnChange = widget.Widget.OnChange
    if not originalOnChange then return end
    widget.Widget.OnChange = function(value)
        -- Update internal tracking before executing original handler
        local actualValue = owner.ExtractValueFromWidgetEvent(widget, value)
        widget._currentValue = actualValue

        -- Call original handler
        originalOnChange(value)

        -- Update visibility after value change
        widget:UpdateResetButtonVisibility()
    end
end

-- TODO: add this annotation to all IMGUIWidget subclasses
--- Create a new IMGUI widget
---@param group ExtuiTreeParent The IMGUI group to add the widget to
---@param setting BlueprintSetting The Setting object that this widget will be responsible for
---@param initialValue MCMSettingValue The initial value of the widget
---@param modUUID string The UUID of the mod that owns this widget
---@param widgetClass IMGUIWidget The class of the widget to create
---@param compactCheckbox? boolean Keep Reset in its own cell in either checkbox grid
---@return IMGUIWidget|nil widget The created widget instance
-- bg3-lint: allow BG3-TOO-MANY-PARAMS -- Fixed factory signature with an optional trailing flag.
function IMGUIWidget:Create(group, setting, initialValue, modUUID, widgetClass, compactCheckbox)
    local widgetName = setting:GetLocaName()
    if widgetName == nil or widgetName == "" then widgetName = setting:GetId() end

    -- Kludge since class instantiation and rendering are coupled in the code;
    -- That prohibits knowing class details before rendering. This is a workaround to avoid a major refactoring.
    local settingType = setting:GetType()
    local title = createSettingTitle(self, group, setting, widgetName, settingType)

    local inputGroup = group
    ---@type ExtuiTreeParent|nil
    local resetSlot = nil
    if compactCheckbox and settingType == "checkbox" then
        local iconWidth = IMGUIWidget.GetIconSizes()[1]
        local slotWidth = iconWidth + RESET_SLOT_PADDING + RESET_SLOT_RIGHT_GAP
        local strip = group:AddTable(group.IDContext .. "_InputAndReset", 2)
        ---@cast strip ResponsiveCheckboxTable
        strip.NoSavedSettings = true
        strip:SetStyle("CellPadding", RESET_STRIP_CELL_PADDING, 0)
        strip:AddColumn("", "WidthStretch")
        strip:AddColumn("", "WidthFixed", slotWidth)
        local row = strip:AddRow()
        inputGroup = row:AddCell()
        resetSlot = row:AddCell()
    end

    local widget = widgetClass:new(inputGroup, setting, initialValue, modUUID)
    ---@cast widget IMGUIWidget
    if widget == nil then return nil end

    local inputStyleName = UIStyle.InputStyleByType[settingType]
    if inputStyleName then widget:ApplyWidgetStyle(inputStyleName) end

    local inputWidget = widget.Widget
    ---@cast inputWidget ExtuiInputWidget
    inputWidget.IDContext = modUUID .. "_" .. setting:GetId()

    widget._group = group

    -- Store essential information for reset functionality
    widget._currentValue = initialValue
    widget._defaultValue = setting:GetDefault()

    interceptUpdateCurrentValue(widget)

    -- Store a reference to handle OnChange interception after widget is fully created
    widget._needsOnChangeIntercept = true

    -- Add reset button after we've set up the widget
    widget:AddResetButton(group, setting, modUUID, resetSlot)

    local description = IMGUIWidget.InitializeWidget(widget, group, setting)
    IMGUIWidget.BindTitleHover(group, title or (widget.UserData and widget.UserData.LabelWidget), description)

    -- Now intercept OnChange handlers if needed
    -- We do this after initialization because some widgets might set up their OnChange handlers during initialization
    if widget._needsOnChangeIntercept and inputWidget then
        interceptOnChange(self, widget)
        widget._needsOnChangeIntercept = nil
    end

    -- Apply initial visibility
    widget:UpdateResetButtonVisibility()

    return widget
end

--- Updates the widget from a new setting value; subclasses must override this.
---@param _value unknown
function IMGUIWidget:UpdateCurrentValue(_value)
    error("IMGUIWidget:UpdateCurrentValue must be overridden in a derived class")
end

--- Apply the named input style to the underlying IMGUI element.
--- Subclasses holding multiple elements (e.g. radio button arrays) override this.
---@param styleName string
function IMGUIWidget:ApplyWidgetStyle(styleName)
    local widget = self.Widget
    ---@cast widget ExtuiInputWidget
    IMGUIHelpers:ApplyInputStyle(widget, styleName)
end

--- Extract the value from the widget's OnChange event
--- This must be implemented by each widget subclass to properly handle its specific event structure
--- @param _value unknown The value from the OnChange event
--- @return MCMSettingValue The extracted value
function IMGUIWidget:GetOnChangeValue(_value)
    error("IMGUIWidget:GetOnChangeValue must be overridden in a derived class")
end

--- Extract the actual value from a widget event
--- Delegate to the widget subclass for its event structure
--- @param widget IMGUIWidget The widget instance
--- @param eventValue unknown The value from the OnChange event
--- @return MCMSettingValue The extracted value
function IMGUIWidget.ExtractValueFromWidgetEvent(widget, eventValue)
    return widget:GetOnChangeValue(eventValue)
end

--- Updates the visibility of the reset button based on whether current value equals default value
--- This method doesn't require any parameters as it uses the widget's internal state
function IMGUIWidget:UpdateResetButtonVisibility()
    if not self._resetButton then return end

    -- Compare current value with default value
    local isAtDefaultValue = self:IsValueEqualToDefault(self._currentValue, self._defaultValue)

    -- Update visibility
    self._resetButton.Visible = not isAtDefaultValue
    if self._resetPlaceholder then self._resetPlaceholder.Visible = isAtDefaultValue end
end

--- Compares two values to check if they are equal, handling different types appropriately
---@param currentValue unknown The current value
---@param defaultValue unknown The default value
---@return boolean True if the values are equal
function IMGUIWidget:IsValueEqualToDefault(currentValue, defaultValue)
    if currentValue == nil or defaultValue == nil then return currentValue == defaultValue end

    if type(currentValue) ~= "table" then return currentValue == defaultValue end

    -- For tables, compare all values
    if type(defaultValue) ~= "table" then return false end
    ---@cast currentValue table<string|number, string|number|boolean|table>
    ---@cast defaultValue table<string|number, string|number|boolean|table>

    -- Check if all table keys/values match
    for k, v in pairs(currentValue) do
        if defaultValue[k] == nil or not self:IsValueEqualToDefault(v, defaultValue[k]) then return false end
    end

    -- Check for extra keys in defaultValue
    for k, _ in pairs(defaultValue) do
        if currentValue[k] == nil then return false end
    end

    return true
end

--- Create a title for the widget
---@param group ExtuiTreeParent The IMGUI group to add the title to
---@param titleText string The text to display as the title
---@return ExtuiText|nil
function IMGUIWidget.CreateTitle(group, titleText)
    if not titleText or titleText == "" then return end

    local widgetNameText = group:AddText(titleText)
    widgetNameText.TextWrapPos = 0
    IMGUIHelpers.ApplyTextStyle(widgetNameText, "SettingTitle")
    return widgetNameText
end

--- Sets up the widget tooltip and description; subclasses may override this to customize tooltip placement.
---@param widget IMGUIWidget
---@param group ExtuiTreeParent
---@param setting BlueprintSetting
---@return ExtuiText|nil
function IMGUIWidget.InitializeWidget(widget, group, setting)
    local inputWidget = widget.Widget
    ---@cast inputWidget ExtuiInputWidget
    widget:SetupTooltip(inputWidget, setting)

    return IMGUIWidget.SetupDescription(inputWidget, group, setting)
end

--- Brighten the title and description while the setting group is hovered
---@param group ExtuiTreeParent
---@param title ExtuiText|nil
---@param description ExtuiText|nil
function IMGUIWidget.BindTitleHover(group, title, description)
    if not title and not description then return end
    ---@type function|nil
    local onEnter = group.OnHoverEnter
    ---@type function|nil
    local onLeave = group.OnHoverLeave
    group.OnHoverEnter = function(...)
        if title then IMGUIHelpers.ApplyTextStyle(title, "SettingTitleHovered") end
        if description then IMGUIHelpers.ApplyTextStyle(description, "SettingDescriptionHovered") end
        if onEnter then onEnter(...) end
    end
    group.OnHoverLeave = function(...)
        if title then IMGUIHelpers.ApplyTextStyle(title, "SettingTitle") end
        if description then IMGUIHelpers.ApplyTextStyle(description, "SettingDescription") end
        if onLeave then onLeave(...) end
    end
end

--- Add a reset button to the widget
---@param group ExtuiTreeParent The IMGUI group to add the button to
---@param setting BlueprintSetting The Setting object that this widget will be responsible for
---@param modUUID string The UUID of the mod that owns this widget
---@param slot? ExtuiTreeParent Dedicated reset cell, if the setting is in a compact grid
---@return nil
---@see IMGUIAPI:ResetSettingValue
function IMGUIWidget:AddResetButton(group, setting, modUUID, slot)
    local resetParent = slot or group
    local iconSize = IMGUIWidget.GetIconSizes()
    ---@type ExtuiButton|ExtuiImageButton
    local resetButton = resetParent:AddImageButton(
        Ext.Loca.GetTranslatedString("h8be200f84a794856bf872e571f4410f19479"),
        ClientGlobals.RESET_SETTING_BUTTON_ICON,
        iconSize
    )
    if not resetButton.Image or resetButton.Image.Icon == "" then
        resetButton:Destroy()
        -- Reuse the icon cell without widening it or adding a line under the checkbox.
        ---@type string
        local fallbackLabel
        if slot then
            fallbackLabel = "[R]"
        else
            fallbackLabel = Ext.Loca.GetTranslatedString("hf6cf844cd5fb40d3aca640d5584ed6d47459")
                or Ext.Loca.GetTranslatedString("h8be200f84a794856bf872e571f4410f19479")
        end
        resetButton = resetParent:AddButton(fallbackLabel)
    end
    if slot then
        -- Keep the same outer footprint as a normal reset button at the default value.
        self._resetPlaceholder = slot:AddDummy(iconSize[1] + RESET_SLOT_PADDING, iconSize[2] + RESET_SLOT_PADDING)
    end

    resetButton.IDContext = modUUID .. "_" .. "ResetButton_" .. setting:GetId()

    local tooltipText =
        VCString:InterpolateLocalizedMessage("h132d4b2d4cd044c8a3956a77f7e3499d0737", self._defaultValue)

    IMGUIHelpers.AddTooltip(resetButton, tooltipText, modUUID .. "_" .. "ResetButton_" .. setting:GetId() .. "_TOOLTIP")

    -- Override the OnClick handler to update internal values after reset
    resetButton.OnClick = function()
        IMGUIAPI:ResetSettingValue(setting:GetId(), modUUID)

        -- It's a reset button, so we'll soon have default == current
        -- Let's hook into the event system to update our tracking when the reset completes
        ModEventManager:Subscribe(EventChannels.MCM_SETTING_SAVED, function(data)
            if data.modUUID == modUUID and data.settingId == setting:GetId() then
                -- Update our internal value tracking
                self._currentValue = data.value

                -- Update visibility
                self:UpdateResetButtonVisibility()
            end
        end)
    end
    resetButton.SameLine = slot == nil

    -- Store the reset button reference
    self._resetButton = resetButton

    -- Initial visibility will be set by the caller in Create()
end

--- Adds the setting tooltip to the widget.
---@param widget ExtuiStyledRenderable
---@param setting BlueprintSetting
---@return ExtuiStyledRenderable|nil
function IMGUIWidget:SetupTooltip(widget, setting)
    return IMGUIHelpers.AddSettingTooltip(widget, setting)
end

--- Add a slightly faded description text below the widget
---@param widget ExtuiStyledRenderable
---@param group ExtuiTreeParent
---@param setting BlueprintSetting
---@return ExtuiText|nil
function IMGUIWidget.SetupDescription(widget, group, setting)
    if not setting:GetDescription() or setting:GetDescription() == "" then
        MCMDebug(2, "No description found for setting: %s", setting:GetId())
        return
    end

    if not widget then
        MCMWarn(0, "Widget is nil for setting: %s", setting:GetId())
        return
    end

    local descriptionText = VCString:ReplaceBrWithNewlines(setting:GetDescription() or "")

    local addedDescription = group:AddText(descriptionText)
    addedDescription.TextWrapPos = 0

    addedDescription.IDContext = group.IDContext .. "_Description"

    IMGUIHelpers.ApplyTextStyle(addedDescription, "SettingDescription")
    return addedDescription
end

--- Applies a disabled style to an IMGUI element
---@param element ExtuiStyledRenderable The IMGUI element to style
---@return nil
function IMGUIWidget:ApplyDisabledStyle(element)
    element:SetColor("Text", Color.NormalizedRGBA(table.unpack(DISABLED_TEXT_COLOR)))
end
