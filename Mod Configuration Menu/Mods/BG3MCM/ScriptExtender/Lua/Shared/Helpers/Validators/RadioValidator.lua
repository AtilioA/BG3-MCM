---@class RadioValidator: Validator
RadioValidator = _Class:Create("RadioValidator", Validator)

--- Validates a radio setting value.
---@param config BlueprintSetting The setting to validate
---@param value MCMSettingValue The value to validate
---@return boolean True if the value is valid
function RadioValidator.Validate(config, value)
    ---@type string[]
    local availableOptions = config:GetOptions().Choices
    local isOptionValid = table.contains(availableOptions, value)
    return isOptionValid
end
