local NativeKeybindings = Ext.Require("Client/Helpers/Keybindings/NativeKeybindings.lua")

---@class KeybindingConflictService
KeybindingConflictService = _Class:Create("KeybindingConflictService", nil)

---Checks MCM and native bindings for a conflict.
---@param keybinding KeybindingKeyboardBinding|KeybindingMouseBinding|KeybindingV2Value|nil
---@param currentMod KeybindingUIMod
---@param currentAction KeybindingUIAction
---@param inputType string
---@param nativeData? NativeKeybindingsResult Shared catalog for one table refresh; fetched when nil
---@return table|nil
function KeybindingConflictService:CheckForConflicts(keybinding, currentMod, currentAction, inputType, nativeData)
    if
        inputType ~= "KeyboardMouse"
        or currentAction.AllowConflict
        or not KeybindingManager:GetActiveV2Binding(keybinding)
    then
        return nil
    end
    return self.CheckMCMForConflicts(keybinding, currentAction, currentMod and currentMod.ModUUID)
        or self.CheckNativeForConflicts(keybinding, nativeData)
end

---Checks MCM-defined bindings for a conflict.
---@param keybinding KeybindingKeyboardBinding|KeybindingMouseBinding|KeybindingV2Value|nil
---@param currentAction KeybindingUIAction
---@param currentModUUID? string
---@return table|nil
function KeybindingConflictService.CheckMCMForConflicts(keybinding, currentAction, currentModUUID)
    local registry = KeybindingsRegistry.GetRegistry()
    local currentActionId = currentAction.ActionId
    for modUUID, actions in pairs(registry) do
        for actionId, action in
            pairs(actions --[[@as table<string, KeybindingRegistryEntry>]])
        do
            if
                actionId ~= "_keybindingSortMode"
                and not (modUUID == currentModUUID and actionId == currentActionId)
                and action.allowConflict ~= true
            then
                local actionBinding = KeybindingManager:GetActiveV2Binding({
                    Mouse = action.mouseBinding,
                    Keyboard = action.keyboardBinding,
                })
                if actionBinding and KeybindingManager:AreBindingsEqual(keybinding, actionBinding) then
                    return { ActionName = action.actionName, Keybinding = actionBinding }
                end
            end
        end
    end
    return nil
end

---Checks confidently mapped live native bindings for an exact conflict.
---@param keybinding KeybindingKeyboardBinding|KeybindingMouseBinding|KeybindingV2Value|nil
---@param nativeData? NativeKeybindingsResult Shared catalog for one table refresh; fetched when nil
---@return table|nil
function KeybindingConflictService.CheckNativeForConflicts(keybinding, nativeData)
    local active = KeybindingManager:GetActiveV2Binding(keybinding)
    if not active then return nil end
    ---@type string|nil
    local activeKey = active.Key
    ---@type integer|nil
    local activeButton = active.Button

    nativeData = nativeData or NativeKeybindings.GetAll()
    local publicActions = nativeData.Public

    for i = 1, #publicActions do
        local nativeAction = publicActions[i]
        local bindings = nativeAction.Bindings or {}
        for j = 1, #bindings do
            local binding = bindings[j]
            ---@type KeybindingKeyboardBinding|KeybindingMouseBinding|nil
            local transformed = nil
            if activeKey and binding.InputType == "Keyboard" then
                local inputId = tostring(binding.InputId)
                if inputId == activeKey then
                    transformed = {
                        Key = inputId,
                        ModifierKeys = KeybindingManager:GetActiveModifiers(binding.Modifiers),
                    }
                end
            elseif activeButton and binding.InputType == "Mouse" then
                ---@type integer|nil
                local button = NativeKeybindings.GetVerifiedMouseButton(binding.InputId)
                if button ~= nil and button == activeButton then
                    transformed =
                        { Button = button, ModifierKeys = KeybindingManager:GetActiveModifiers(binding.Modifiers) }
                end
            end

            if transformed and KeybindingManager:AreBindingsEqual(active, transformed) then
                return { ActionName = nativeAction.EventName, Keybinding = transformed }
            end
        end
    end
    return nil
end

return KeybindingConflictService
