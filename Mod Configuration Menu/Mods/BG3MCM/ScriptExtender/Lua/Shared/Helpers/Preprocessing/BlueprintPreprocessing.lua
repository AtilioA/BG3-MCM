--- TODO: add exception handling

---@class HelperBlueprintPreprocessing
---@field currentmodUUID string|nil
---@field IsSliderSetting fun(settingType: string): boolean
---@field ValidateSliderSetting fun(self: HelperBlueprintPreprocessing, setting: BlueprintSetting): boolean
---@field ValidateVisibilityCondition fun(self: HelperBlueprintPreprocessing, condition: table, blueprint: Blueprint, elementType: string, elementId: string, conditionIndex: number): boolean
---@field VerifyTabIDUniqueness fun(self: HelperBlueprintPreprocessing, blueprint: Blueprint): boolean
---@field VerifySectionIDUniqueness fun(self: HelperBlueprintPreprocessing, blueprint: Blueprint): boolean
---@field VerifySettingIDUniqueness fun(self: HelperBlueprintPreprocessing, blueprint: Blueprint): boolean
---@field VerifySettingKeyUniqueness fun(self: HelperBlueprintPreprocessing, blueprint: Blueprint): boolean
---@field VerifyIDUniqueness fun(self: HelperBlueprintPreprocessing, blueprint: Blueprint): boolean
BlueprintPreprocessing = _Class:Create("HelperBlueprintPreprocessing", nil)
-- The UUID of the mod being currently processed
---@type string|nil
BlueprintPreprocessing.currentmodUUID = nil

-- Default step for float sliders and drags that do not define one
local DEFAULT_FLOAT_STEP = 0.1
-- A color is a table of four components: r, g, b and a
local COLOR_COMPONENT_COUNT = 4

--- Name of the mod currently being preprocessed, or its UUID when the mod is not loaded.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@return string
local function currentModName(self)
    local modUUID = self.currentmodUUID
    local mod = modUUID and Ext.Mod.GetMod(modUUID)
    if mod and mod.Info and mod.Info.Name then return mod.Info.Name end
    return tostring(modUUID)
end

--- Author of the mod currently being preprocessed, or a generic placeholder when the mod is not loaded.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@return string
local function currentModAuthor(self)
    local modUUID = self.currentmodUUID
    local mod = modUUID and Ext.Mod.GetMod(modUUID)
    if mod and mod.Info and mod.Info.Author then return mod.Info.Author end
    return "the mod author"
end

--- Builds the standard contact-the-author sentence appended to validation warnings.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@return string
local function contactAuthor(self)
    return "Please contact " .. currentModAuthor(self) .. " about this issue."
end

--- TODO: clean this up, but currently better than nothing
--- Checks if all elements in the blueprint have valid IDs
---@param blueprint Blueprint The blueprint data
---@return boolean True if all elements have valid IDs, false otherwise
function BlueprintPreprocessing.CheckValidIDs(blueprint)
    --- Check whether an element has a valid ID.
    ---@param element any
    ---@return boolean
    local function hasValidID(element)
        if not element.GetId then return true end

        ---@type unknown
        local id = element:GetId()
        return type(id) == "string" and id ~= ""
    end

    local isValid = true

    BlueprintShape:ForEachElement(blueprint, function(element)
        if not hasValidID(element) then
            isValid = false
            local elementName = "Unknown"
            if element and element.GetLocaName then elementName = element:GetLocaName() or "Unknown" end
            MCMWarn(0, "Missing ID in element: " .. elementName)
        end
    end)

    return isValid
end

--- Validate the structure of the blueprint data
---@param blueprint Blueprint The blueprint data to validate
---@return boolean True if the blueprint data is correct, false otherwise
function BlueprintPreprocessing:HasIncorrectStructure(blueprint)
    --- Check if blueprint has at least one tab
    local hasTabs = blueprint:GetTabs() and #blueprint:GetTabs() > 0

    --- Check if blueprint has at least one setting
    local hasSettings = blueprint:GetSettings() and #blueprint:GetSettings() > 0

    --- Check if blueprint does NOT have both tabs and settings
    if hasTabs and hasSettings then
        MCMWarn(
            0,
            "Blueprint for mod '"
                .. currentModName(self)
                .. "' has both tabs and settings. Please contact "
                .. currentModAuthor(self)
                .. " about this issue."
        )
        return true
    end

    if not BlueprintPreprocessing.CheckValidIDs(blueprint) then
        MCMWarn(
            0,
            "Missing IDs in blueprint for mod '"
                .. currentModName(self)
                .. "'. Please contact "
                .. currentModAuthor(self)
                .. " about this issue."
        )
        return true
    end

    if not self:ValidateTabStructure(blueprint:GetTabs()) then return true end

    for _, section in ipairs(BlueprintShape.GetSections(blueprint)) do
        if not self:ValidateTabStructure(BlueprintShape.GetTabs(section)) then return true end
    end

    return false
end

---@param tabs BlueprintTab[]|nil
---@return boolean
function BlueprintPreprocessing:ValidateTabStructure(tabs)
    if tabs == nil then return true end

    for _, tab in ipairs(tabs) do
        if tab:GetTabName() == nil or tab:GetTabName() == "" then
            MCMWarn(
                0,
                "Tab '"
                    .. tostring(tab:GetId())
                    .. "' in mod '"
                    .. currentModName(self)
                    .. "' is missing a tab name. "
                    .. "Please contact "
                    .. currentModAuthor(self)
                    .. " about this issue."
            )
            return false
        end

        local nestedTabs = BlueprintShape.GetTabs(tab)

        if not self:ValidateTabStructure(nestedTabs) then return false end

        for _, section in ipairs(BlueprintShape.GetSections(tab)) do
            if not self:ValidateTabStructure(BlueprintShape.GetTabs(section)) then return false end
        end
    end

    return true
end

--- Verify that all tabs in the blueprint have unique IDs
---@param blueprint Blueprint The blueprint data to verify
---@return boolean True if all tab IDs are unique
function BlueprintPreprocessing:VerifyTabIDUniqueness(blueprint)
    ---@type table<string, boolean>
    local tabIDs = {}

    local isValid = true
    BlueprintShape:ForEachTab(blueprint, function(tab)
        if tabIDs[tab:GetId()] then
            MCMWarn(
                0,
                "Duplicate tab ID found in blueprint for mod '"
                    .. currentModName(self)
                    .. "'. Please contact "
                    .. currentModAuthor(self)
                    .. " about this issue."
            )
            isValid = false
            return
        end
        tabIDs[tab:GetId()] = true
    end)

    return isValid
end

--- Verify that all sections in the blueprint have unique IDs
---@param blueprint Blueprint The blueprint data to verify
---@return boolean True if all section IDs are unique
function BlueprintPreprocessing:VerifySectionIDUniqueness(blueprint)
    ---@type table<string, boolean>
    local sectionIDs = {}
    local isValid = true

    BlueprintShape:ForEachSection(blueprint, function(section)
        if sectionIDs[section:GetId()] then
            MCMWarn(
                0,
                "Duplicate section ID found in blueprint for mod '"
                    .. currentModName(self)
                    .. "'. Please contact "
                    .. currentModAuthor(self)
                    .. " about this issue."
            )
            isValid = false
            return
        end
        sectionIDs[section:GetId()] = true
    end)

    return isValid
end

--- Verify that all setting IDs in the blueprint are unique
---@param blueprint Blueprint The blueprint data to verify
---@return boolean True if all setting IDs are unique
function BlueprintPreprocessing:VerifySettingIDUniqueness(blueprint)
    ---@type table<string, boolean>
    local settingIDs = {}
    local isValid = true

    BlueprintShape:ForEachSetting(blueprint, function(setting)
        if setting == nil then return end

        if settingIDs[setting:GetId()] then
            MCMWarn(
                0,
                "Duplicate setting ID '%s' found in blueprint for mod '%s'. Please contact %s about this issue.",
                setting:GetId(),
                currentModName(self),
                currentModAuthor(self)
            )
            isValid = false
            return
        end
        settingIDs[setting:GetId()] = true
    end)

    return isValid
end

--- Verify that no setting shares an ID with a sibling section or tab, because both would use the same key in the settings file
---@param blueprint Blueprint The blueprint data to verify
---@return boolean True if all setting keys are unique among siblings
function BlueprintPreprocessing:VerifySettingKeyUniqueness(blueprint)
    local isValid = true

    BlueprintShape:ForEachElement(blueprint, function(element, elementType)
        if elementType == "setting" then return end

        ---@type table<string, boolean>
        local containerIDs = {}
        for _, section in ipairs(BlueprintShape.GetSections(element)) do
            containerIDs[section:GetId()] = true
        end
        for _, tab in ipairs(BlueprintShape.GetTabs(element)) do
            containerIDs[tab:GetId()] = true
        end

        for _, setting in ipairs(BlueprintShape.GetSettings(element)) do
            if containerIDs[setting:GetId()] then
                MCMWarn(
                    0,
                    "Setting ID '%s' matches a sibling section or tab ID in blueprint for mod '%s'. Please contact %s about this issue.",
                    setting:GetId(),
                    currentModName(self),
                    currentModAuthor(self)
                )
                isValid = false
            end
        end
    end)

    return isValid
end

--- Verify all IDs in the blueprint are unique
---@param blueprint Blueprint The blueprint data to verify
---@return boolean True if all IDs are unique
function BlueprintPreprocessing:VerifyIDUniqueness(blueprint)
    return self:VerifyTabIDUniqueness(blueprint)
        and self:VerifySectionIDUniqueness(blueprint)
        and self:VerifySettingIDUniqueness(blueprint)
        and self:VerifySettingKeyUniqueness(blueprint)
end

---@type table<string, fun(self: HelperBlueprintPreprocessing, setting: BlueprintSetting): boolean>
local SETTING_TYPE_VALIDATORS = {
    enum = function(self, setting)
        return self:ValidateEnumSetting(setting)
    end,
    radio = function(self, setting)
        return self:ValidateRadioSetting(setting)
    end,
    keybinding_v2 = function(self, setting)
        return self:ValidateKeybindingV2Setting(setting)
    end,
    event_button = function(self, setting)
        return self:ValidateEventButtonSetting(setting)
    end,
    checkbox = function(_self, setting)
        return BlueprintPreprocessing.ValidateCheckboxSetting(setting)
    end,
    list_v2 = function(_self, setting)
        return BlueprintPreprocessing.ValidateListV2Setting(setting)
    end,
}

--- Runs the type-specific validator for a setting.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param setting BlueprintSetting The setting to validate
---@param settingType string The canonical setting type
---@return boolean True if the type-specific validation passes or the type has none
local function validateSettingByType(self, setting, settingType)
    ---@type (fun(self: HelperBlueprintPreprocessing, setting: BlueprintSetting): boolean)|nil
    local validator = SETTING_TYPE_VALIDATORS[settingType]
    if validator then return validator(self, setting) end
    if BlueprintPreprocessing.IsSliderSetting(settingType) then return self:ValidateSliderSetting(setting) end
    return true
end

--- Validate the setting data in the blueprint (e.g.: ensure that all IDs are unique, default values are valid, etc.)
---@param blueprint Blueprint The blueprint data to validate
---@return boolean True if the blueprint settings are valid
function BlueprintPreprocessing:ValidateBlueprintSettings(blueprint)
    local isValid = true
    local warnEnabled = MCMPrinter:IsEnabled("warn", 1)

    if BlueprintShape:HasAnySettings(blueprint) then
        BlueprintShape:ForEachSetting(blueprint, function(setting)
            if not isValid then return end

            local settingType = setting:GetType()
            ---@type string|nil
            local canonicalType = LegacyCompat.CanonicalTypeAliases[settingType]
            if canonicalType then
                if warnEnabled then
                    MCMWarn(
                        1,
                        "Setting '%s' uses deprecated type '%s'; treating it as '%s'. %s",
                        setting:GetId(),
                        settingType,
                        canonicalType,
                        contactAuthor(self)
                    )
                end
                setting.Type = canonicalType
                settingType = canonicalType
            end

            if not BlueprintContract.SettingTypes[settingType] and not LegacyCompat.Types[settingType] then
                MCMWarn(
                    0,
                    "Setting '%s' has unsupported type '%s'; skipping setting validation. %s",
                    setting:GetId(),
                    tostring(settingType),
                    contactAuthor(self)
                )
                return
            end

            if not validateSettingByType(self, setting, settingType) then
                isValid = false
                return
            end

            if not self:ValidateSettingDefault(setting) then
                isValid = false
                return
            end

            -- Validate VisibleIf for the setting
            if not self:ValidateVisibleIf(setting:GetVisibleIf(), blueprint, "Setting", setting:GetId()) then
                isValid = false
            end
        end)
    end

    if not isValid then return false end

    -- Validate VisibleIf for tabs
    if not self:ValidateTabsVisibleIf(blueprint) then return false end

    return isValid
end

--- Validate a checkbox setting.
---@param setting BlueprintSetting
---@return boolean
function BlueprintPreprocessing.ValidateCheckboxSetting(setting)
    local rawOpts = setting:GetOptions()
    local opts = {}
    if type(rawOpts) == "table" then opts = rawOpts end
    if opts["InlineTitle"] ~= nil and type(opts["InlineTitle"]) ~= "boolean" then
        MCMWarn(
            0,
            "Checkbox setting '"
                .. setting:GetId()
                .. "' has Options.InlineTitle of type '"
                .. type(opts["InlineTitle"])
                .. "'. It must be a boolean (true/false) if present."
        )
    end
    return true
end

--- Validate a list_v2 setting.
---@param setting BlueprintSetting
---@return boolean
function BlueprintPreprocessing.ValidateListV2Setting(setting)
    local opts = setting:GetOptions()
    if opts == nil then return true end
    if type(opts) ~= "table" then
        MCMWarn(0, "Options for list_v2 setting '%s' must be a table.", setting:GetId())
        return false
    end
    if opts.PageSize ~= nil and (type(opts.PageSize) ~= "number" or opts.PageSize < 1 or opts.PageSize % 1 ~= 0) then
        MCMWarn(0, "Options.PageSize for list_v2 setting '%s' must be a positive integer.", setting:GetId())
        return false
    end
    if opts.Suggestions ~= nil and not VCString:IsStringArray(opts.Suggestions) then
        MCMWarn(0, "Options.Suggestions for list_v2 setting '%s' must be an array of strings.", setting:GetId())
        return false
    end
    return true
end

--- Validate an enum setting.
---@param setting BlueprintSetting
---@return boolean
function BlueprintPreprocessing:ValidateEnumSetting(setting)
    if not self:BlueprintShouldHaveOptionsForEnum(setting) then return false end

    if not BlueprintPreprocessing.BlueprintDynamicFlagForEnumShouldBeBoolean(setting) then return false end

    if not BlueprintPreprocessing.BlueprintOptionsForEnumShouldHaveAChoicesArrayOfStrings(setting) then return false end

    return true
end

--- Validate a radio setting.
---@param setting BlueprintSetting
---@return boolean
function BlueprintPreprocessing:ValidateRadioSetting(setting)
    if not self:BlueprintShouldHaveOptionsForRadio(setting) then return false end

    if not self:BlueprintOptionsForRadioShouldHaveAChoicesArrayOfStrings(setting) then return false end

    return true
end

--- Check whether a setting type is a slider or drag type.
---@param settingType string
---@return boolean
function BlueprintPreprocessing.IsSliderSetting(settingType)
    return settingType == "slider_int"
        or settingType == "slider_float"
        or settingType == "drag_float"
        or settingType == "drag_int"
end

--- Validate a slider or drag setting.
---@param setting BlueprintSetting
---@return boolean
function BlueprintPreprocessing:ValidateSliderSetting(setting)
    if not self:BlueprintShouldHaveMinAndMaxForSlider(setting) then return false end

    if not BlueprintPreprocessing.BlueprintMinAndMaxForSliderShouldBeNumbers(setting) then return false end

    if not BlueprintPreprocessing.BlueprintMinIsLessThanMaxForSlider(setting) then return false end

    if not self:BlueprintStepShouldBeNonZeroNumber(setting) then return false end

    -- Set default Step values if not provided
    BlueprintPreprocessing.SetDefaultStepForSlider(setting)

    return true
end

--- Sets default Step value for slider settings if not provided
---@param setting BlueprintSetting The setting to set default Step for
function BlueprintPreprocessing.SetDefaultStepForSlider(setting)
    ---@type table<string, any>
    local opts = setting:GetOptions()
    if type(opts) ~= "table" then return end

    -- Only set default if Step is not already defined
    if opts.Step == nil then
        local settingType = setting:GetType()
        ---@type number|nil
        local step
        if settingType == "slider_int" or settingType == "drag_int" then
            step = 1
        elseif settingType == "slider_float" or settingType == "drag_float" then
            step = DEFAULT_FLOAT_STEP
        end
        if step ~= nil then opts.Step = step end
    end
end

--- Validates the Icon option of an event_button setting.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param settingId string The setting ID used in warnings
---@param icon unknown The Options.Icon value
---@return boolean True if the icon is valid
local function validateEventButtonIcon(self, settingId, icon)
    if type(icon) ~= "table" then
        MCMWarn(
            0,
            "Options.Icon for event_button setting '"
                .. settingId
                .. "' must be an object with a Name field. "
                .. contactAuthor(self)
        )
        return false
    end

    local isValid = true
    if type(icon.Name) ~= "string" or icon.Name == "" then
        MCMWarn(
            0,
            "Options.Icon.Name for event_button setting '"
                .. settingId
                .. "' must be a non-empty string. "
                .. contactAuthor(self)
        )
        isValid = false
    end

    if icon.Size ~= nil then
        if type(icon.Size) ~= "table" or type(icon.Size.Width) ~= "number" or type(icon.Size.Height) ~= "number" then
            MCMWarn(
                0,
                "Options.Icon.Size for event_button setting '"
                    .. settingId
                    .. "' must be a table with numeric Width and Height fields. "
                    .. contactAuthor(self)
            )
            isValid = false
        end
    end

    return isValid
end

--- Validates the ConfirmDialog option of an event_button setting.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param settingId string The setting ID used in warnings
---@param dialog table The Options.ConfirmDialog table
---@return boolean True if the dialog is valid
local function validateEventButtonConfirmDialog(self, settingId, dialog)
    for _, field in ipairs({ "Title", "Message", "ConfirmText", "CancelText" }) do
        if dialog[field] == nil then
            MCMWarn(
                0,
                string.format(
                    "Missing required field 'Options.ConfirmDialog.%s' for event_button setting '%s'. ",
                    field,
                    settingId
                ) .. contactAuthor(self)
            )
            return false
        end
    end

    local isValid = true
    local validFieldTypes = {
        Title = "string",
        Message = "string",
        ConfirmText = "string",
        CancelText = "string",
    }
    for field, expectedType in pairs(validFieldTypes) do
        if dialog[field] ~= nil and type(dialog[field]) ~= expectedType then
            MCMWarn(
                0,
                string.format(
                    "Options.ConfirmDialog.%s for event_button setting '%s' must be a %s. ",
                    field,
                    settingId,
                    expectedType
                ) .. contactAuthor(self)
            )
            isValid = false
        end
    end

    return isValid
end

--- Validates the options for an event_button setting
---@param setting BlueprintSetting The setting to validate
---@return boolean True if the setting is valid, false otherwise
function BlueprintPreprocessing:ValidateEventButtonSetting(setting)
    local rawOptions = setting:GetOptions()
    if rawOptions ~= nil and type(rawOptions) ~= "table" then
        MCMWarn(
            0,
            "Options for event_button setting '" .. setting:GetId() .. "' must be a table. " .. contactAuthor(self)
        )
        return false
    end
    local options = rawOptions or {}
    local isValid = true
    local settingId = setting:GetId()

    if options.Cooldown ~= nil and type(options.Cooldown) ~= "number" then
        MCMWarn(
            0,
            "Options.Cooldown for event_button setting '" .. settingId .. "' must be a number. " .. contactAuthor(self)
        )
        isValid = false
    end

    if options.Icon ~= nil and not validateEventButtonIcon(self, settingId, options.Icon) then isValid = false end

    if options.Label ~= nil then
        if type(options.Label) ~= "string" or options.Label == "" then
            MCMWarn(
                0,
                "Options.Label for event_button setting '"
                    .. settingId
                    .. "' must be a non-empty string. "
                    .. contactAuthor(self)
            )
            isValid = false
        end
    end

    if options.ConfirmDialog ~= nil then
        if type(options.ConfirmDialog) ~= "table" then
            MCMWarn(
                0,
                "Options.ConfirmDialog for event_button setting '"
                    .. settingId
                    .. "' must be a table. "
                    .. contactAuthor(self)
            )
            isValid = false
        elseif not validateEventButtonConfirmDialog(self, settingId, options.ConfirmDialog) then
            isValid = false
        end
    end

    return isValid
end

---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param setting BlueprintSetting The setting to validate
---@param options table The setting options
---@param optionKey string The option name to check
---@return boolean True if the option is absent or a boolean
local function validateKeybindingBooleanOption(self, setting, options, optionKey)
    if options[optionKey] ~= nil and type(options[optionKey]) ~= "boolean" then
        MCMWarn(
            0,
            "Options."
                .. optionKey
                .. " for keybinding_v2 setting '"
                .. setting:GetId()
                .. "' must be a boolean. "
                .. contactAuthor(self)
        )
        return false
    end

    return true
end

--- Validates the type, integer value and range of a keybinding_v2 mouse default button.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param setting BlueprintSetting The setting to validate
---@param mouse table The Default.Mouse table
---@return boolean True if the button is valid
local function validateMouseDefaultButton(self, setting, mouse)
    if type(mouse) ~= "table" then
        MCMWarn(
            0,
            "Default.Mouse for keybinding_v2 setting '"
                .. setting:GetId()
                .. "' must be a table. "
                .. contactAuthor(self)
        )
        return false
    end

    if mouse.Button == nil or type(mouse.Button) ~= "number" then
        MCMWarn(
            0,
            "Default.Mouse.Button for keybinding_v2 setting '"
                .. setting:GetId()
                .. "' must be a number. "
                .. contactAuthor(self)
        )
        return false
    end

    if mouse.Button ~= math.floor(mouse.Button) then
        MCMWarn(
            0,
            "Default.Mouse.Button for keybinding_v2 setting '"
                .. setting:GetId()
                .. "' must be an integer. "
                .. contactAuthor(self)
        )
        return false
    end

    if mouse.Button < KeybindingManager.MOUSE_BUTTON_MIN or mouse.Button > KeybindingManager.MOUSE_BUTTON_MAX then
        MCMWarn(
            0,
            "Default.Mouse.Button for keybinding_v2 setting '"
                .. setting:GetId()
                .. "' must be between 1 and "
                .. KeybindingManager.MOUSE_BUTTON_MAX
                .. ". "
                .. contactAuthor(self)
        )
        return false
    end

    return true
end

--- Validates and normalizes the modifier keys of a keybinding_v2 mouse default.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param setting BlueprintSetting The setting to validate
---@param mouse table The Default.Mouse table
---@return boolean True if the modifier keys are valid
local function validateMouseDefaultModifiers(self, setting, mouse)
    if mouse.ModifierKeys ~= nil and type(mouse.ModifierKeys) ~= "table" then
        MCMWarn(
            0,
            "Default.Mouse.ModifierKeys for keybinding_v2 setting '"
                .. setting:GetId()
                .. "' must be a table. "
                .. contactAuthor(self)
        )
        return false
    end

    local normalizedModifiers, invalidModifier = KeybindingManager:AdaptModifierKeys(mouse.ModifierKeys)
    if not normalizedModifiers then
        MCMWarn(
            0,
            "Invalid modifier '"
                .. tostring(invalidModifier)
                .. "' in Default.Mouse.ModifierKeys for keybinding_v2 setting '"
                .. setting:GetId()
                .. "'. Valid modifiers are: "
                .. table.concat(KeybindingManager.SUPPORTED_MODIFIERS, ", ")
                .. ". "
                .. contactAuthor(self)
        )
        return false
    end
    mouse.ModifierKeys = normalizedModifiers

    return true
end

---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param setting BlueprintSetting The setting to validate
---@return boolean True if the setting default is valid
local function validateKeybindingV2Default(self, setting)
    local default = setting.Default
    if not default or type(default) ~= "table" then return true end

    ---@type boolean|nil
    local hasKeyboard = default.Keyboard
        and type(default.Keyboard) == "table"
        and default.Keyboard.Key
        and default.Keyboard.Key ~= ""
    if hasKeyboard and KeybindingManager:IsMouseBindingAssigned(default.Mouse) then
        MCMWarn(
            0,
            "Keybinding_v2 setting '"
                .. setting:GetId()
                .. "' cannot have both Keyboard and Mouse defaults. Use one or the other. "
                .. contactAuthor(self)
        )
        return false
    end

    if default.Mouse then
        return validateMouseDefaultButton(self, setting, default.Mouse)
            and validateMouseDefaultModifiers(self, setting, default.Mouse)
    end

    return true
end

--- Validates a keybinding_v2 setting
---@param setting BlueprintSetting The setting to validate
---@return boolean True if the setting is valid, false otherwise
function BlueprintPreprocessing:ValidateKeybindingV2Setting(setting)
    local options = setting:GetOptions() or {}
    local optionTypes = BlueprintContract.OptionTypesByType.keybinding_v2 or {}

    for optionKey, optionType in pairs(optionTypes) do
        if optionType == "boolean" and not validateKeybindingBooleanOption(self, setting, options, optionKey) then
            return false
        end
    end

    return true
end

--- Validates VisibleIf conditions for all tabs and their nested sections
---@param blueprint Blueprint The blueprint data
---@return boolean True if all VisibleIf conditions are valid, false otherwise
function BlueprintPreprocessing:ValidateTabsVisibleIf(blueprint)
    local isValid = true

    BlueprintShape:ForEachTab(blueprint, function(tab)
        if not self:ValidateVisibleIf(tab:GetVisibleIf(), blueprint, "Tab", tab:GetId()) then isValid = false end
    end)

    BlueprintShape:ForEachSection(blueprint, function(section)
        if not self:ValidateVisibleIf(section:GetVisibleIf(), blueprint, "Section", section:GetId()) then
            isValid = false
        end
    end)

    return isValid
end

---@param value table
---@param allowed table<string, boolean>
---@return string[]
local function collectUnknownKeys(value, allowed)
    ---@cast value table<string|integer, any>
    local unknown = {}
    for key, _ in pairs(value) do
        if type(key) ~= "string" or not allowed[key] then table.insert(unknown, tostring(key)) end
    end
    return unknown
end

---@param condition table
---@return string
local function buildVisibleIfConditionSignature(condition)
    local expectedValueType = type(condition.ExpectedValue)
    local expectedValue = tostring(condition.ExpectedValue)
    return condition.SettingId .. "|" .. condition.Operator .. "|" .. expectedValueType .. "|" .. expectedValue
end

--- Validates that a VisibleIf.Conditions value is a non-empty, dense, 1-based array.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param conditions unknown The VisibleIf.Conditions field
---@param elementType string The type of element ("Setting", "Tab", "Section")
---@param elementId string The ID of the element being validated
---@return boolean True if conditions is a valid non-empty array
local function validateVisibleIfConditionsArray(self, conditions, elementType, elementId)
    ---@type string|nil
    local errSuffix
    if not conditions then
        errSuffix = "' has VisibleIf without Conditions array. "
    elseif type(conditions) ~= "table" then
        errSuffix = "' has invalid VisibleIf.Conditions (not an array). "
    elseif #conditions == 0 then
        errSuffix = "' has empty VisibleIf.Conditions array. "
    end
    if errSuffix then
        MCMWarn(0, elementType .. " '" .. elementId .. errSuffix .. contactAuthor(self))
        return false
    end

    local conditionCount = 0
    ---@cast conditions table<string|integer, any>
    for key, _ in pairs(conditions) do
        if type(key) ~= "number" or key < 1 or math.floor(key) ~= key then
            MCMWarn(
                0,
                elementType
                    .. " '"
                    .. elementId
                    .. "' has invalid VisibleIf.Conditions (not an array). "
                    .. contactAuthor(self)
            )
            return false
        end
        conditionCount = conditionCount + 1
    end

    if conditionCount ~= #conditions then
        MCMWarn(
            0,
            elementType
                .. " '"
                .. elementId
                .. "' has invalid VisibleIf.Conditions (sparse array). "
                .. contactAuthor(self)
        )
        return false
    end

    return true
end

--- Validates the Conditions array of a VisibleIf group.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param visibleIf VisibleIfConditionGroup The VisibleIf group to validate
---@param blueprint Blueprint The blueprint data for reference
---@param elementType string The type of element ("Setting", "Tab", "Section")
---@param elementId string The ID of the element being validated
---@return boolean True if the Conditions array is valid
local function validateVisibleIfConditions(self, visibleIf, blueprint, elementType, elementId)
    if not validateVisibleIfConditionsArray(self, visibleIf.Conditions, elementType, elementId) then return false end

    ---@type table<string, boolean>
    local conditionSignatures = {}
    for i, condition in ipairs(visibleIf.Conditions) do
        if not self:ValidateVisibilityCondition(condition, blueprint, elementType, elementId, i) then return false end

        local conditionSignature = buildVisibleIfConditionSignature(condition)
        ---@type boolean|nil
        local seenSignature = conditionSignatures[conditionSignature]
        if seenSignature then
            MCMWarn(
                0,
                elementType
                    .. " '"
                    .. elementId
                    .. "' has duplicate condition #"
                    .. i
                    .. " in VisibleIf.Conditions. "
                    .. contactAuthor(self)
            )
            return false
        end

        conditionSignatures[conditionSignature] = true
    end

    return true
end

--- Validates a VisibleIf condition group
---@param visibleIf VisibleIfDefinition|string The VisibleIf condition group to validate
---@param blueprint Blueprint The blueprint data for reference
---@param elementType string The type of element ("Setting", "Tab", "Section")
---@param elementId string The ID of the element being validated
---@return boolean True if the VisibleIf is valid or nil, false otherwise
function BlueprintPreprocessing:ValidateVisibleIf(visibleIf, blueprint, elementType, elementId)
    -- VisibleIf is optional; empty string is used as the internal "not set" default
    if visibleIf == nil or visibleIf == "" then return true end

    if type(visibleIf) ~= "table" then
        MCMWarn(0, elementType .. " '" .. elementId .. "' has invalid VisibleIf (not a table). " .. contactAuthor(self))
        return false
    end

    for _, invalidGroupKey in ipairs(collectUnknownKeys(visibleIf, BlueprintContract.AllowedKeys.VisibleIf)) do
        MCMWarn(
            0,
            elementType
                .. " '"
                .. elementId
                .. "' has unknown VisibleIf field '"
                .. invalidGroupKey
                .. "'. Only 'LogicalOperator' and 'Conditions' are defined in the schema. "
                .. contactAuthor(self)
        )
    end

    if visibleIf.LogicalOperator ~= nil then
        if type(visibleIf.LogicalOperator) ~= "string" then
            MCMWarn(
                0,
                elementType
                    .. " '"
                    .. elementId
                    .. "' has invalid VisibleIf.LogicalOperator (not a string). "
                    .. contactAuthor(self)
            )
            return false
        end
        if visibleIf.LogicalOperator ~= "and" and visibleIf.LogicalOperator ~= "or" then
            MCMWarn(
                0,
                elementType
                    .. " '"
                    .. elementId
                    .. "' has invalid VisibleIf.LogicalOperator ('"
                    .. visibleIf.LogicalOperator
                    .. "'). Must be 'and' or 'or'. "
                    .. contactAuthor(self)
            )
            return false
        end
    end

    return validateVisibleIfConditions(self, visibleIf, blueprint, elementType, elementId)
end

---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param condition table The VisibleIf condition
---@param blueprint Blueprint The blueprint data for reference
---@param where string The element and condition label used in warnings
---@return boolean True if SettingId is a non-empty string naming an existing setting
local function validateVisibleIfSettingId(self, condition, blueprint, where)
    if not condition.SettingId then
        MCMWarn(
            0,
            where .. " missing SettingId. " .. "Please contact " .. currentModAuthor(self) .. " about this issue."
        )
        return false
    end

    if type(condition.SettingId) ~= "string" or condition.SettingId == "" then
        MCMWarn(
            0,
            where
                .. " with invalid SettingId (not a non-empty string). "
                .. "Please contact "
                .. currentModAuthor(self)
                .. " about this issue."
        )
        return false
    end

    -- Validate that the referenced setting exists
    local settingExists = BlueprintShape:IsSettingId(blueprint, condition.SettingId)

    if not settingExists then
        MCMWarn(
            0,
            where
                .. " referencing non-existent SettingId '"
                .. condition.SettingId
                .. "'. "
                .. "Please contact "
                .. currentModAuthor(self)
                .. " about this issue."
        )
        return false
    end

    return true
end

---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param condition table The VisibleIf condition
---@param where string The element and condition label used in warnings
---@return boolean True if Operator is a known operator string
local function validateVisibleIfOperator(self, condition, where)
    if not condition.Operator then
        MCMWarn(
            0,
            where .. " missing Operator. " .. "Please contact " .. currentModAuthor(self) .. " about this issue."
        )
        return false
    end

    if type(condition.Operator) ~= "string" then
        MCMWarn(
            0,
            where
                .. " with invalid Operator (not a string). "
                .. "Please contact "
                .. currentModAuthor(self)
                .. " about this issue."
        )
        return false
    end

    if not BlueprintContract.VisibleIfOperators[condition.Operator] then
        MCMWarn(
            0,
            where
                .. " with invalid Operator '"
                .. condition.Operator
                .. "'. "
                .. "Must be one of: ==, !=, >, <, >=, <=. "
                .. contactAuthor(self)
        )
        return false
    end

    return true
end

---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param condition table The VisibleIf condition
---@param where string The element and condition label used in warnings
---@return boolean True if ExpectedValue is a string, boolean, or number
local function validateVisibleIfExpectedValue(self, condition, where)
    if condition.ExpectedValue == nil then
        MCMWarn(
            0,
            where .. " missing ExpectedValue. " .. "Please contact " .. currentModAuthor(self) .. " about this issue."
        )
        return false
    end

    -- According to schema, ExpectedValue must be string, boolean, or number
    local expectedValueType = type(condition.ExpectedValue)
    if expectedValueType ~= "string" and expectedValueType ~= "boolean" and expectedValueType ~= "number" then
        MCMWarn(
            0,
            where
                .. " with invalid ExpectedValue type ('"
                .. expectedValueType
                .. "'). "
                .. "Must be string, boolean, or number. "
                .. "Please contact "
                .. currentModAuthor(self)
                .. " about this issue."
        )
        return false
    end

    return true
end

--- Validates a single visibility condition
---@param condition table The condition to validate
---@param blueprint Blueprint The blueprint data for reference
---@param elementType string The type of element ("Setting", "Tab", "Section")
---@param elementId string The ID of the element being validated
---@param conditionIndex number The index of the condition in the array
---@return boolean True if the condition is valid, false otherwise
function BlueprintPreprocessing:ValidateVisibilityCondition(
    condition,
    blueprint,
    elementType,
    elementId,
    conditionIndex
)
    if type(condition) ~= "table" then
        MCMWarn(
            0,
            elementType
                .. " '"
                .. elementId
                .. "' has invalid condition #"
                .. conditionIndex
                .. " in VisibleIf.Conditions (not a table). "
                .. contactAuthor(self)
        )
        return false
    end

    local where = elementType .. " '" .. elementId .. "' has VisibleIf condition #" .. conditionIndex
    for _, invalidConditionKey in
        ipairs(collectUnknownKeys(condition, BlueprintContract.AllowedKeys.VisibleIfCondition))
    do
        MCMWarn(
            0,
            where
                .. " with unknown field '"
                .. invalidConditionKey
                .. "'. "
                .. "Only 'SettingId', 'Operator', and 'ExpectedValue' are defined in the schema. "
                .. contactAuthor(self)
        )
    end

    return validateVisibleIfSettingId(self, condition, blueprint, where)
        and validateVisibleIfOperator(self, condition, where)
        and validateVisibleIfExpectedValue(self, condition, where)
end

--- Emits the standard wrong-default-type warning.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param setting BlueprintSetting The setting to validate
---@param expected string The expected type phrase, such as "a boolean"
---@return boolean Always false
local function warnDefaultType(self, setting, expected)
    MCMWarn(
        0,
        "Default value for setting '" .. setting:GetId() .. "' must be " .. expected .. ". " .. contactAuthor(self)
    )
    return false
end

---@param value unknown
---@return boolean
local function isColorArray(value)
    if type(value) ~= "table" or #value ~= COLOR_COMPONENT_COUNT then return false end

    for i = 1, COLOR_COMPONENT_COUNT do
        if type(value[i]) ~= "number" then return false end
    end

    return true
end

--- Validates the key and modifier keys of a keybinding_v2 keyboard default.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param setting BlueprintSetting The setting to validate
---@param keyboard KeybindingKeyboardBinding The Default.Keyboard table
---@return boolean True if the key and modifier keys are valid
local function validateKeyboardDefault(self, setting, keyboard)
    local key = keyboard.Key
    if type(key) ~= "string" or (key ~= "" and not table.contains(SDLKeys.ScanCodes, key)) then
        MCMWarn(
            0,
            "Invalid key '"
                .. tostring(key)
                .. "' in Keyboard.Key for setting '"
                .. setting:GetId()
                .. "'. Valid keys are: "
                .. table.concat(SDLKeys.ScanCodes, ", ")
        )
        return false
    end

    if keyboard.ModifierKeys ~= nil and type(keyboard.ModifierKeys) ~= "table" then
        MCMWarn(0, "Keyboard.ModifierKeys must be a table. " .. contactAuthor(self))
        return false
    end

    local normalizedModifiers, invalidModifier = KeybindingManager:AdaptModifierKeys(keyboard.ModifierKeys)
    if not normalizedModifiers then
        MCMWarn(
            0,
            "Invalid modifier '"
                .. tostring(invalidModifier)
                .. "' in Keyboard.ModifierKeys for setting '"
                .. setting:GetId()
                .. "'. Valid modifiers are: "
                .. table.concat(KeybindingManager.SUPPORTED_MODIFIERS, ", ")
        )
        return false
    end
    keyboard.ModifierKeys = normalizedModifiers

    return true
end

--- Validates the default of a keybinding_v2 setting.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param setting BlueprintSetting The setting to validate
---@return boolean True if the default is valid
local function validateKeybindingV2DefaultValue(self, setting)
    local default = setting.Default
    if type(default) ~= "table" then return warnDefaultType(self, setting, "a table") end
    for _, device in ipairs({ "Keyboard", "Mouse" }) do
        if default[device] ~= nil and type(default[device]) ~= "table" then
            return warnDefaultType(self, setting, "a table with table '" .. device .. "'")
        end
    end

    if default.Enabled ~= nil and type(default.Enabled) ~= "boolean" then
        MCMWarn(
            0,
            "Default value for 'enabled' in keybinding_v2 setting '"
                .. setting:GetId()
                .. "' must be a boolean. "
                .. contactAuthor(self)
        )
        return false
    end

    local hasKeyboard = default.Keyboard ~= nil and type(default.Keyboard) == "table"
    local hasMouse = default.Mouse ~= nil and type(default.Mouse) == "table"
    if not hasKeyboard and not hasMouse then
        MCMWarn(
            0,
            "Default value for setting '"
                .. setting:GetId()
                .. "' must contain either a 'Keyboard' or 'Mouse' table. "
                .. contactAuthor(self)
        )
        return false
    end

    if not hasKeyboard then return true end

    return validateKeyboardDefault(self, setting, default.Keyboard)
end

---@param value unknown
---@return unknown
local function coerceBooleanString(value)
    if value == "true" then
        return true
    elseif value == "false" then
        return false
    end
    return value
end

--- Validates the default of a list_v2 setting and normalizes its field names.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param setting BlueprintSetting The setting to validate
---@return boolean True if the default is valid
local function validateListV2DefaultValue(self, setting)
    local default = setting.Default
    ---@cast default table<string, any>
    if type(default) == "table" then
        if default.elements == nil then default.elements = default.Elements end
        if default.enabled == nil then default.enabled = default.Enabled end
        default.Elements = nil
        default.Enabled = nil
        default.enabled = coerceBooleanString(default.enabled)
    end

    if type(default) ~= "table" or type(default.elements) ~= "table" or type(default.enabled) ~= "boolean" then
        MCMWarn(
            0,
            "Default value for setting '"
                .. setting:GetId()
                .. "' must be a table with boolean 'Enabled' and table 'Elements'. "
                .. contactAuthor(self)
        )
        return false
    end

    ---@cast default { elements: table[] }
    for _, element in ipairs(default.elements) do
        if type(element) ~= "table" or not element.name or type(element.name) ~= "string" or element.name == "" then
            MCMWarn(
                0,
                "Element "
                    .. Ext.DumpExport(element)
                    .. " for setting '"
                    .. setting:GetId()
                    .. "' must be a table with 'name' as a non-empty string and 'enabled' as a boolean."
            )
            return false
        end
        element.enabled = coerceBooleanString(element.enabled)
        if element.enabled == nil then
            element.enabled = true
        elseif type(element.enabled) ~= "boolean" then
            MCMWarn(
                0,
                "Element "
                    .. Ext.DumpExport(element)
                    .. " for setting '"
                    .. setting:GetId()
                    .. "' must be a table with 'name' as a non-empty string and 'enabled' as a boolean."
            )
            return false
        end
    end

    return SettingValidators.list_v2(setting, default)
end

local DelegatedValidators = {
    int = true,
    checkbox = true,
    text = true,
    slider_int = true,
    slider_float = true,
    drag_int = true,
    drag_float = true,
    enum = true,
    radio = true,
}

--- Validates the default of a float or color setting.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param setting BlueprintSetting The setting to validate
---@param settingType string The setting type: float, color_picker, or color_edit
---@param default unknown The setting default
---@return boolean True if the default is valid
local function validateNumericDefault(self, setting, settingType, default)
    if settingType == "float" then
        if type(default) ~= "number" then return warnDefaultType(self, setting, "a number") end
        if not SettingValidators.float(setting, default) then
            MCMWarn(
                0,
                "Default value for float setting '%s' is outside its optional Min/Max bounds. %s",
                setting:GetId(),
                contactAuthor(self)
            )
        end
        return true
    end

    if not isColorArray(default) then return warnDefaultType(self, setting, "a table of 4 numbers") end
    local colorValidator = assert(SettingValidators[settingType])
    if not colorValidator(setting, default) then
        MCMWarn(
            0,
            "Default color for setting '%s' has channel(s) outside [0, 1]. %s",
            setting:GetId(),
            contactAuthor(self)
        )
    end
    return true
end

--- Validates the default of every other setting type that has a default check.
---@param self HelperBlueprintPreprocessing The preprocessing instance
---@param setting BlueprintSetting The setting to validate
---@param settingType string The setting type
---@param default unknown The setting default
---@return boolean True if the default is valid
local function validateDefaultByType(self, setting, settingType, default)
    if settingType == "list_v2" then return validateListV2DefaultValue(self, setting) end
    if settingType == "keybinding_v2" then
        return validateKeybindingV2DefaultValue(self, setting) and validateKeybindingV2Default(self, setting)
    end
    if settingType == "keybinding" then
        if not SettingValidators.keybinding(setting, default) then
            if MCMPrinter:IsEnabled("warn", 1) then
                MCMWarn(
                    1,
                    "Legacy keybinding setting '%s' has an invalid default value. %s",
                    setting:GetId(),
                    contactAuthor(self)
                )
            end
        end
    elseif settingType ~= "list" and DelegatedValidators[settingType] then
        local delegatedValidator = assert(SettingValidators[settingType])
        if not delegatedValidator(setting, default) then
            MCMWarn(
                0,
                "Invalid default value for %s setting '%s'. %s",
                settingType,
                setting:GetId(),
                contactAuthor(self)
            )
            return false
        end
    end
    return true
end

--- Validates that a setting's blueprint Default matches its type and constraints.
---@param setting BlueprintSetting The setting to validate
---@return boolean True if the default is valid
function BlueprintPreprocessing:ValidateSettingDefault(setting)
    local settingType = setting.Type
    if settingType == "event_button" then return true end

    if setting.Default == nil then
        MCMWarn(0, "Setting '" .. setting:GetId() .. "' is missing a 'Default' value. " .. contactAuthor(self))
        return false
    end

    local default = setting.Default

    if settingType == "float" or settingType == "color_picker" or settingType == "color_edit" then
        return validateNumericDefault(self, setting, settingType, default)
    end

    return validateDefaultByType(self, setting, settingType, default)
end

--- Check that a slider setting's Step, if present, is a non-zero number.
---@param setting BlueprintSetting
---@return boolean
function BlueprintPreprocessing:BlueprintStepShouldBeNonZeroNumber(setting)
    local opts = setting:GetOptions()
    if type(opts) == "table" and opts.Step ~= nil and (type(opts.Step) ~= "number" or opts.Step == 0) then
        MCMWarn(
            0,
            "Step value for setting '"
                .. setting:GetId()
                .. "' must be a non-zero number. Please contact "
                .. currentModAuthor(self)
                .. " about this issue."
        )
        return false
    end
    return true
end

---@param self HelperBlueprintPreprocessing
---@param setting BlueprintSetting
---@param label string
---@return boolean
local function checkRequiredOptions(self, setting, label)
    local requiredKeys = BlueprintContract.RequiredOptionsByType[setting:GetType()]
    if not requiredKeys then return true end

    local opts = setting:GetOptions()
    if type(opts) ~= "table" then
        MCMWarn(
            0,
            "%s setting '%s' must have Options (%s) defined. %s",
            label,
            setting:GetId(),
            table.concat(requiredKeys, ", "),
            contactAuthor(self)
        )
        return false
    end

    for _, key in ipairs(requiredKeys) do
        if opts[key] == nil then
            MCMWarn(
                0,
                "%s setting '%s' must have 'Options.%s' defined. %s",
                label,
                setting:GetId(),
                key,
                contactAuthor(self)
            )
            return false
        end
    end

    return true
end

--- Check that an enum setting has the required options and a valid default choice.
---@param setting BlueprintSetting
---@return boolean
function BlueprintPreprocessing:BlueprintShouldHaveOptionsForEnum(setting)
    if not checkRequiredOptions(self, setting, "Enum") then return false end
    local opts = setting:GetOptions()
    if type(opts.Choices) ~= "table" then
        MCMWarn(0, "Enum setting '%s' must have 'Options.Choices' defined. %s", setting:GetId(), contactAuthor(self))
        return false
    end

    if #opts.Choices == 0 then
        if opts.Dynamic ~= true then
            MCMWarn(
                0,
                "Enum setting '"
                    .. setting:GetId()
                    .. "' has an empty Choices array but Options.Dynamic is not set to true. "
                    .. "If choices will be injected at runtime via MCM.Enum.SetChoices, set Options.Dynamic = true."
            )
        end
        return true
    end

    if opts.Dynamic == true then return true end

    if not table.contains(opts.Choices, setting.Default) then
        MCMWarn(
            0,
            "Enum setting '%s' must have a 'Default' value that is one of the 'Options.Choices'. %s",
            setting:GetId(),
            contactAuthor(self)
        )
        return false
    end
    return true
end

--- Check that an enum setting's Dynamic option, if present, is a boolean.
---@param setting BlueprintSetting
---@return boolean
function BlueprintPreprocessing.BlueprintDynamicFlagForEnumShouldBeBoolean(setting)
    local opts = setting:GetOptions()
    if type(opts) == "table" and opts.Dynamic ~= nil and type(opts.Dynamic) ~= "boolean" then
        MCMWarn(0, "Options.Dynamic for enum setting '" .. setting:GetId() .. "' must be a boolean.")
        return false
    end

    return true
end

--- Check that a radio setting has Choices options and a default among them.
---@param setting BlueprintSetting
---@return boolean
function BlueprintPreprocessing:BlueprintShouldHaveOptionsForRadio(setting)
    if not checkRequiredOptions(self, setting, "Radio") then return false end
    local opts = setting:GetOptions()
    if type(opts.Choices) ~= "table" or #opts.Choices == 0 then
        MCMWarn(0, "Radio setting '" .. setting:GetId() .. "' must have 'Options.Choices' defined.")
        return false
    end

    -- Radio choices are static, so the default must be one of them, as with enum settings.
    if not table.contains(opts.Choices, setting.Default) then
        MCMWarn(
            0,
            "Radio setting '%s' must have a 'Default' value that is one of the 'Options.Choices'. %s",
            setting:GetId(),
            contactAuthor(self)
        )
        return false
    end

    return true
end

--- Check that an enum setting's Choices, if present, is an array of strings.
---@param setting BlueprintSetting
---@return boolean
function BlueprintPreprocessing.BlueprintOptionsForEnumShouldHaveAChoicesArrayOfStrings(setting)
    ---@type { Choices?: string[] }
    local opts = setting:GetOptions()
    if type(opts) == "table" and type(opts.Choices) == "table" then
        for _, choice in ipairs(opts.Choices) do
            if type(choice) ~= "string" then
                MCMWarn(0, "Options.Choices for enum setting '%s' must be an array of strings.", setting:GetId())
                return false
            end
        end
    end
    return true
end

--- Check that a radio setting has Choices defined as an array of strings.
---@param setting BlueprintSetting
---@return boolean
function BlueprintPreprocessing:BlueprintOptionsForRadioShouldHaveAChoicesArrayOfStrings(setting)
    ---@type { Choices?: string[] }
    local opts = setting:GetOptions()
    if type(opts) ~= "table" or type(opts.Choices) ~= "table" then
        MCMWarn(
            0,
            "Radio setting '%s' must have 'Options.Choices' defined. Please contact %s about this issue.",
            setting:GetId(),
            currentModAuthor(self)
        )
        return false
    end

    for _, choice in pairs(opts.Choices) do
        if type(choice) ~= "string" then
            MCMWarn(0, "Options.Choices for radio setting '%s' must be an array of strings.", setting:GetId())
            return false
        end
    end

    return true
end

--- Check that a slider setting has Min and Max options defined.
---@param setting BlueprintSetting
---@return boolean
function BlueprintPreprocessing:BlueprintShouldHaveMinAndMaxForSlider(setting)
    return checkRequiredOptions(self, setting, "Slider")
end

--- Check that a slider setting's Min and Max options are numbers.
---@param setting BlueprintSetting
---@return boolean
function BlueprintPreprocessing.BlueprintMinAndMaxForSliderShouldBeNumbers(setting)
    local opts = setting:GetOptions()
    if type(opts) == "table" and (type(opts.Min) ~= "number" or type(opts.Max) ~= "number") then
        MCMWarn(0, "Slider setting '%s' must have 'Options.Min' and 'Options.Max' defined as numbers.", setting:GetId())
        return false
    end
    return true
end

--- Check that a slider setting's Min is less than its Max.
---@param setting BlueprintSetting
---@return boolean
function BlueprintPreprocessing.BlueprintMinIsLessThanMaxForSlider(setting)
    if not setting then
        MCMWarn(0, "Slider setting is missing")
        return false
    end

    local opts = setting:GetOptions()
    if type(opts) ~= "table" then
        MCMWarn(0, "Slider setting '%s' is missing Options", setting:GetId())
        return false
    end

    if type(opts.Min) ~= "number" or type(opts.Max) ~= "number" then
        MCMWarn(0, "Slider setting '%s' is missing Options.Min or Options.Max", setting:GetId())
        return false
    end

    if opts.Min >= opts.Max then
        MCMWarn(0, "Slider setting '%s' must have 'Options.Min' less than 'Options.Max'.", setting:GetId())
        return false
    end

    return true
end

--- Sanitizes blueprint data by validating structure, IDs, and settings.
---@param blueprint Blueprint The blueprint data to sanitize
---@param modUUID string The mod's unique identifier
---@return Blueprint|nil blueprint Nil when the blueprint is invalid
function BlueprintPreprocessing:SanitizeBlueprint(blueprint, modUUID)
    self.currentmodUUID = modUUID
    if not self:HasSchemaVersionsEntry(blueprint) then return end

    if self:HasIncorrectStructure(blueprint) then
        ---@type Module|nil
        local mod = Ext.Mod.GetMod(modUUID)
        local modName = modUUID
        if mod and mod.Info.Name then modName = mod.Info.Name end
        MCMWarn(0, "Blueprint for mod '%s' has incorrect structure and can't be used. %s", modName, contactAuthor(self))
        return
    end

    if not self:VerifyIDUniqueness(blueprint) then
        ---@type Module|nil
        local mod = Ext.Mod.GetMod(modUUID)
        local modName = modUUID
        if mod and mod.Info.Name then modName = mod.Info.Name end
        MCMWarn(0, "Blueprint for mod '%s' has duplicate IDs and can't be used. %s", modName, contactAuthor(self))
        return
    end

    if not self:ValidateBlueprintSettings(blueprint) then
        ---@type Module|nil
        local mod = Ext.Mod.GetMod(modUUID)
        local modName = modUUID
        if mod and mod.Info.Name then modName = mod.Info.Name end
        MCMWarn(0, "Blueprint for mod '%s' has invalid settings and can't be used. %s", modName, contactAuthor(self))
        return
    end

    return blueprint
end

--- Sanitize all blueprints for a given set of mods
---@param mods table<string, table> The mods data to sanitize
function BlueprintPreprocessing:SanitizeBlueprints(mods)
    for modUUID, mcmTable in pairs(mods) do
        -- Isolate per-mod blueprint sanitization errors so one malformed mod does not block others.
        local ok, sanitized = pcall(self.SanitizeBlueprint, self, mcmTable.blueprint, modUUID)
        if not ok or not sanitized then
            mods[modUUID] = nil
            ---@type Module|nil
            local mod = Ext.Mod.GetMod(modUUID)
            local modName = modUUID
            local modAuthor = "the mod author"
            if mod and mod.Info then
                modName = mod.Info.Name
                modAuthor = mod.Info.Author
            end
            if not ok then
                MCMWarn(
                    0,
                    "Blueprint sanitization threw an error for mod %s (%s). Please contact %s about this issue.",
                    modName,
                    tostring(sanitized),
                    modAuthor
                )
            else
                MCMWarn(
                    0,
                    "Blueprint validation failed for mod: %s. Please contact %s about this issue.",
                    modName,
                    modAuthor
                )
            end
        end
    end
end

--- Check if the data table has a SchemaVersions table and validate its contents
---@param data table The item data to check
---@return boolean True if the data table has a SchemaVersions table and it is valid, false otherwise
function BlueprintPreprocessing:HasSchemaVersionsEntry(data)
    if not data.SchemaVersion then
        MCMWarn(
            0,
            "No 'SchemaVersion' section found in data for mod: %s. Please contact %s about this issue.",
            currentModName(self),
            currentModAuthor(self)
        )
        return false
    elseif type(data.SchemaVersion) ~= "number" then
        MCMWarn(
            0,
            "Invalid 'SchemaVersion' section (not a number) found in data for mod: %s. Please contact %s about this issue.",
            currentModName(self),
            currentModAuthor(self)
        )
        return false
    end
    return true
end
