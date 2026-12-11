---@class CheckboxValidator: Validator
CheckboxValidator = _Class:Create("CheckboxValidator", Validator)

--- Validates a checkbox setting value.
---@param _config BlueprintSetting The setting to validate
---@param value MCMSettingValue The value to validate
---@return boolean True if the value is valid
function CheckboxValidator.Validate(_config, value)
    return type(value) == "boolean"
end
