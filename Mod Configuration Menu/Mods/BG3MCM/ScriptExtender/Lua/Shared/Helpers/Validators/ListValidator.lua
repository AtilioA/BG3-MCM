---@class ListValidator: Validator
ListValidator = _Class:Create("ListValidator", Validator)

--- Validates a list setting value.
---@param _config BlueprintSetting The setting to validate
---@param _value MCMSettingValue The value to validate
---@return boolean True if the value is valid
function ListValidator.Validate(_config, _value)
    -- return type(value) == "string"
    -- TODO: perform actual validation
    return true
end
