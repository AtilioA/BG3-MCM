---@class KeybindingV2Validator: Validator
KeybindingV2Validator = _Class:Create("KeybindingV2Validator", Validator)

---@param label string Either "Keyboard" or "Mouse"
---@param modifiers unknown
---@return boolean
local function validateModifierKeys(label, modifiers)
    if type(modifiers) ~= "table" then
        MCMWarn(0, "Validation failed: %s.ModifierKeys is not a table.", label)
        return false
    end
    ---@cast modifiers string[]
    for _, mod in ipairs(modifiers) do
        if not KeybindingManager:IsValidModifierKey(mod) then
            MCMWarn(0, "Validation failed: Invalid modifier key '%s'.", mod)
            return false
        end
    end
    return true
end

---@param keyboard KeybindingKeyboardBinding
---@param mouse KeybindingMouseBinding
---@return boolean
local function validateSingleInputSource(keyboard, mouse)
    local kbHasValue = keyboard.Key and keyboard.Key ~= ""
    local mouseHasValue = KeybindingManager:IsMouseBindingAssigned(mouse)
    if kbHasValue and mouseHasValue then
        MCMWarn(0, "Validation failed: Cannot have both Keyboard and Mouse bindings assigned. Use one or the other.")
        return false
    end
    return true
end

---@param keyboard KeybindingKeyboardBinding
---@return boolean
local function validateKeyboardBinding(keyboard)
    if keyboard.Key and keyboard.Key ~= "" and not table.contains(SDLKeys.ScanCodes, keyboard.Key) then
        MCMWarn(0, "Validation failed: Invalid key '%s'.", keyboard.Key)
        return false
    end
    if keyboard.ModifierKeys and not validateModifierKeys("Keyboard", keyboard.ModifierKeys) then return false end
    return true
end

---@param button integer
---@return boolean
local function validateMouseButton(button)
    if type(button) ~= "number" then
        MCMWarn(0, "Validation failed: Mouse.Button is not a number.")
        return false
    end
    if button ~= math.floor(button) then
        MCMWarn(0, "Validation failed: Mouse.Button must be an integer, got %s.", button)
        return false
    end
    if button < KeybindingManager.MOUSE_BUTTON_UNASSIGNED or button > KeybindingManager.MOUSE_BUTTON_MAX then
        MCMWarn(
            0,
            "Validation failed: Mouse.Button must be between 0 and %s, got %s.",
            KeybindingManager.MOUSE_BUTTON_MAX,
            button
        )
        return false
    end
    return true
end

---@param mouse KeybindingMouseBinding
---@return boolean
local function validateMouseBinding(mouse)
    if mouse.Button ~= nil and not validateMouseButton(mouse.Button) then return false end
    if mouse.ModifierKeys and not validateModifierKeys("Mouse", mouse.ModifierKeys) then return false end
    return true
end

---@param _config BlueprintSetting
---@param value MCMSettingValue
---@return boolean
function KeybindingV2Validator.Validate(_config, value)
    if type(value) ~= "table" then
        MCMWarn(0, "Validation failed: value is not a table.")
        return false
    end
    ---@cast value table

    ---@type KeybindingKeyboardBinding|nil
    local keyboard = value.Keyboard
    ---@type KeybindingMouseBinding|nil
    local mouse = value.Mouse
    local hasKeyboard = type(keyboard) == "table"
    local hasMouse = type(mouse) == "table"

    if not hasKeyboard and not hasMouse then
        MCMWarn(0, "Validation failed: Either Keyboard or Mouse binding must be present.")
        return false
    end

    if type(keyboard) == "table" and type(mouse) == "table" and not validateSingleInputSource(keyboard, mouse) then
        return false
    end
    if type(keyboard) == "table" and not validateKeyboardBinding(keyboard) then return false end
    if type(mouse) == "table" and not validateMouseBinding(mouse) then return false end

    MCMDebug(2, "Validation succeeded for keybinding configuration.")
    return true
end
