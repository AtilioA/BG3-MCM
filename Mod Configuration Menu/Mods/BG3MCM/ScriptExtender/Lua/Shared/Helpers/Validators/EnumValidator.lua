---@class EnumValidator: Validator
EnumValidator = _Class:Create("EnumValidator", Validator)

--- Validates an enum setting value.
---@param config BlueprintSetting The setting to validate
---@param value MCMSettingValue The value to validate
---@return boolean True if the value is valid
function EnumValidator.Validate(config, value)
    return EnumChoicesHelper.IsValueValid(config, value)
end
