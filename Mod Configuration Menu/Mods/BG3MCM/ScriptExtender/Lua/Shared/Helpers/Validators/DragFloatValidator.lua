---@class DragFloatValidator: Validator
DragFloatValidator = _Class:Create("DragFloatValidator", Validator)

--- Validates a drag-float setting value.
---@param config BlueprintSetting The setting to validate
---@param value MCMSettingValue The value to validate
---@return boolean True if the value is valid
function DragFloatValidator.Validate(config, value)
    if type(value) ~= "number" then return false end
    local options = config:GetOptions()
    ---@type number|nil, number|nil
    local min, max = options.Min, options.Max
    return FloatUtils.isWithinEpsilon(value, min, max)
end
