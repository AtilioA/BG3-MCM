---@class KeybindingValidator: Validator
KeybindingValidator = _Class:Create("KeybindingValidator", Validator)

---@param _config BlueprintSetting The setting to validate
---@param value Keybinding
---@return boolean
function KeybindingValidator.Validate(_config, value)
    if type(value) ~= "table" then return false end

    local isScanCodeString = type(value.ScanCode) == "string"
    if not isScanCodeString then return false end

    local validScanCode = table.contains(SDLKeys.ScanCodes, value.ScanCode)
    local validModifier = value.Modifier == nil
        or value.Modifier == ""
        or table.contains(SDLKeys.Modifiers, value.Modifier)

    return validScanCode and validModifier
end
