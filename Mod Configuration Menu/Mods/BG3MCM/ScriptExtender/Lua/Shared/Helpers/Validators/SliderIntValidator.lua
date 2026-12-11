---@class SliderIntValidator: Validator
SliderIntValidator = _Class:Create("SliderIntValidator", Validator)

--- Better validation could truncate the value to an integer
---@param config BlueprintSetting The setting to validate
---@param value MCMSettingValue The value to validate
---@return boolean True if the value is valid
function SliderIntValidator.Validate(config, value)
    if type(value) ~= "number" then return false end

    local isValueInteger = math.floor(value) == value
    if not isValueInteger then return false end

    local options = config:GetOptions()
    local isValueWithinRange = value >= options.Min and value <= options.Max
    return isValueWithinRange
end
