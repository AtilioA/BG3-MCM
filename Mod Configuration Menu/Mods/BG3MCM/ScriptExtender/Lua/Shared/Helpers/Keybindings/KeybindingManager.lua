---@class Keybinding
---@field public ScanCode string
---@field public Modifier string

KeybindingManager = {}

KeybindingManager.MOUSE_BUTTON_MIN = 1
KeybindingManager.MOUSE_BUTTON_MAX = 10
KeybindingManager.MOUSE_BUTTON_UNASSIGNED = 0
---@type string
KeybindingManager.MODIFIER_NONE = "NONE"

-- These are the supported modifier values; NONE represents an empty/unmodified binding.
---@type string[]
KeybindingManager.SUPPORTED_MODIFIERS = {
    KeybindingManager.MODIFIER_NONE,
    "LShift",
    "RShift",
    "LCtrl",
    "RCtrl",
    "LAlt",
    "RAlt",
}

---@type table<string, boolean>
local allowedActiveModifiers = {}
for _, modifier in ipairs(KeybindingManager.SUPPORTED_MODIFIERS) do
    if modifier ~= KeybindingManager.MODIFIER_NONE then allowedActiveModifiers[modifier:upper()] = true end
end

-- Checks if a table is a keybinding table
function KeybindingManager.IsKeybindingTable(value)
    return type(value) == "table" and value.ScanCode ~= nil and value.Modifier ~= nil
end

-- Returns true if the given key is an allowed modifier.
---@param key unknown
---@return boolean
function KeybindingManager.IsActiveModifier(key)
    if type(key) ~= "string" then return false end

    ---@type string
    local normalizedKey = key:upper()
    local isActive = allowedActiveModifiers[normalizedKey] or false
    return isActive
end

---@param modifier any
---@return boolean
function KeybindingManager:IsValidModifierKey(modifier)
    if type(modifier) ~= "string" then return false end

    ---@type string
    local normalizedModifier = modifier:upper()
    return normalizedModifier == self.MODIFIER_NONE or self.IsActiveModifier(normalizedModifier)
end

---@param modifier any
---@return boolean
function KeybindingManager:IsModifierNull(modifier)
    if modifier == nil then return true end
    if type(modifier) ~= "string" then return false end
    ---@type string
    local normalized = modifier:upper()
    return normalized == "" or normalized == self.MODIFIER_NONE
end

---Normalizes a modifier list for persistence and exact comparisons.
---@param modifiers string[]|nil
---@return string[]
function KeybindingManager:NormalizeModifiers(modifiers)
    local normalized = {}
    ---@type table<string, boolean>
    local seen = {}
    for _, modifier in ipairs(modifiers or {}) do
        local value = tostring(modifier):upper()
        if not self:IsModifierNull(value) and not seen[value] then
            seen[value] = true
            table.insert(normalized, value)
        end
    end
    table.sort(normalized)
    return normalized
end

---Returns the active modifiers from live input, sorted
---@param modifiers string[]|nil
---@return string[]
function KeybindingManager:GetActiveModifiers(modifiers)
    local active = {}
    for _, modifier in ipairs(modifiers or {}) do
        if self.IsActiveModifier(modifier) then table.insert(active, modifier) end
    end
    return self:NormalizeModifiers(active)
end

---Adapts author and legacy modifier input to the canonical internal list.
---@param modifiers any
---@return string[]|nil canonicalModifiers
---@return any? invalidModifier
function KeybindingManager:AdaptModifierKeys(modifiers)
    if modifiers == nil then return {} end
    if type(modifiers) ~= "table" then return nil, modifiers end

    ---@cast modifiers string[]
    for _, modifier in ipairs(modifiers) do
        if not self:IsModifierNull(modifier) and not self:IsValidModifierKey(modifier) then return nil, modifier end
    end

    return self:NormalizeModifiers(modifiers)
end

---Returns whether a keyboard binding has an assigned primary key.
---@param binding unknown
---@return boolean
function KeybindingManager.IsKeyboardBindingAssigned(binding)
    return type(binding) == "table" and binding.Key ~= nil and tostring(binding.Key) ~= ""
end

---Returns whether a mouse binding has an assigned button.
---@param binding unknown
---@return boolean
function KeybindingManager:IsMouseBindingAssigned(binding)
    return type(binding) == "table"
        and type(binding.Button) == "number"
        and binding.Button == math.floor(binding.Button)
        and binding.Button >= self.MOUSE_BUTTON_MIN
        and binding.Button <= self.MOUSE_BUTTON_MAX
end

---Returns the one assigned keyboard or mouse binding from a value or binding table.
---@param value any
---@return KeybindingKeyboardBinding|KeybindingMouseBinding|nil
function KeybindingManager:GetActiveV2Binding(value)
    if type(value) ~= "table" then return nil end
    if self:IsMouseBindingAssigned(value.Mouse or {}) then return value.Mouse end
    if self.IsKeyboardBindingAssigned(value.Keyboard or {}) then return value.Keyboard end
    if self:IsMouseBindingAssigned(value) then
        ---@cast value KeybindingMouseBinding
        return value
    end
    if self.IsKeyboardBindingAssigned(value) then
        ---@cast value KeybindingKeyboardBinding
        return value
    end
    return nil
end

---Returns one device-aware identity for an assigned keyboard or mouse binding.
---@param value any
---@return string|nil
function KeybindingManager:GetBindingIdentity(value)
    local active = self:GetActiveV2Binding(value)
    if not active then return nil end

    local modifiers = table.concat(self:NormalizeModifiers(active.ModifierKeys), "+")
    if self:IsMouseBindingAssigned(active) then
        ---@cast active KeybindingMouseBinding
        return "mouse:" .. tostring(active.Button) .. ":" .. modifiers
    end

    ---@cast active KeybindingKeyboardBinding
    return "keyboard:" .. tostring(active.Key):upper() .. ":" .. modifiers
end

---Compares complete values or bindings by assigned device, primary input, and modifier identity.
---@param value1 any
---@param value2 any
---@return boolean
function KeybindingManager:AreBindingsEqual(value1, value2)
    return self:GetBindingIdentity(value1) == self:GetBindingIdentity(value2)
end

---Canonicalizes a complete keybinding value to one device and complete flags.
---@param value KeybindingV2Input|KeybindingV2Value|nil
---@param fallback? { Enabled?: boolean, AllowConflict?: boolean } Flags used when value omits them
---@return KeybindingV2Value
function KeybindingManager:CanonicalizeV2Value(value, fallback)
    ---@type KeybindingV2Input|table
    local canonicalValue = value or {}
    fallback = fallback or {}
    local enabled = canonicalValue.Enabled
    if enabled == nil then enabled = fallback.Enabled end
    if enabled == nil then enabled = true end
    local allowConflict = canonicalValue.AllowConflict
    if allowConflict == nil then allowConflict = fallback.AllowConflict end
    if allowConflict == nil then allowConflict = false end

    ---@type KeybindingV2Value
    local canonical = { Enabled = enabled, AllowConflict = allowConflict, Keyboard = { Key = "", ModifierKeys = {} } }
    local active = self:GetActiveV2Binding(canonicalValue)
    if self:IsMouseBindingAssigned(active) then
        ---@cast active KeybindingMouseBinding
        canonical.Mouse = {
            Button = active.Button,
            ModifierKeys = self:NormalizeModifiers(active.ModifierKeys),
        }
        canonical.Keyboard = nil
    elseif self.IsKeyboardBindingAssigned(active) then
        ---@cast active KeybindingKeyboardBinding
        canonical.Keyboard = {
            Key = tostring(active.Key):upper(),
            ModifierKeys = self:NormalizeModifiers(active.ModifierKeys),
        }
    else
        canonical.Keyboard = { Key = "", ModifierKeys = {} }
    end
    return canonical
end

return KeybindingManager
