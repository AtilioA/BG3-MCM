---@class DragIntValidator: Validator
DragIntValidator = _Class:Create("DragIntValidator", Validator)

--- Validates a drag-int setting value.
---@param config BlueprintSetting The setting to validate
---@param value MCMSettingValue The value to validate
---@return boolean True if the value is valid
function DragIntValidator.Validate(config, value)
    if type(value) ~= "number" or math.floor(value) ~= value then return false end

    local options = config:GetOptions()
    if type(options) ~= "table" or type(options.Min) ~= "number" or type(options.Max) ~= "number" then return false end

    return value >= options.Min and value <= options.Max
end
