---@class TextValidator: Validator
TextValidator = _Class:Create("TextValidator", Validator)

--- Validates a text setting value.
---@param _config BlueprintSetting The setting to validate
---@param value MCMSettingValue The value to validate
---@return boolean True if the value is valid
function TextValidator.Validate(_config, value)
    return type(value) == "string"
end
