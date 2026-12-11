---@class IntValidator: Validator
IntValidator = _Class:Create("IntValidator", Validator)

---@param _config BlueprintSetting The setting to validate
---@param value number
---@return boolean
function IntValidator.Validate(_config, value)
    local isValueNumber = type(value) == "number"
    if not isValueNumber then return false end

    local isValueInteger = math.floor(value) == value
    if not isValueInteger then return false end

    return true
end
