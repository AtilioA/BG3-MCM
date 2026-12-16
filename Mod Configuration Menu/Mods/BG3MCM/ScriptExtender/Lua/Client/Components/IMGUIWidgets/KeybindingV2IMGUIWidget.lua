-- TODO: add another column to 'ignore conflicts'?

---@type NativeKeybindings
local NativeKeybindings = Ext.Require("Client/Helpers/Keybindings/NativeKeybindings.lua")

---@class KeybindingV2DynamicElements
---@field ModHeaders ExtuiTree[]
---@field NoResultsText ExtuiText?
---@field ModPageHintText ExtuiText?

---@class KeybindingV2WidgetState
---@field Group ExtuiGroup
---@field SearchText string
---@field FilteredActions KeybindingUIMod[]
---@field CollapsedMods table<string, boolean>
---@field DynamicElements KeybindingV2DynamicElements

---@class KeybindingV2Checkbox : ExtuiCheckbox

---@class KeybindingV2IMGUIWidget: IMGUIWidget
---@field Widget KeybindingV2WidgetState
---@field SearchSubject ReplaySubject|nil
---@field _searchSubscription Subscription|nil
---@field _registrySubscription Subscription|nil
---@field _captureSession KeybindingCaptureSession|nil
---@field _captureButton table|nil
---@field new fun(self: KeybindingV2IMGUIWidget, group: ExtuiGroup): KeybindingV2IMGUIWidget
---@field StoreKeybinding fun(modData: KeybindingUIMod, action: KeybindingUIAction, payload: KeybindingV2Value): boolean
---@field BuildActionValue fun(action: KeybindingUIAction, enabled: boolean, allowConflict: boolean): KeybindingV2Value
---@field FilterActions fun(self: KeybindingV2IMGUIWidget)
---@field SortFilteredActions fun(self: KeybindingV2IMGUIWidget)
---@field RenderKeybindingTables fun(self: KeybindingV2IMGUIWidget)
---@field RenderEnabledCell fun(row: ExtuiTableRow, mod: KeybindingUIMod, action: KeybindingUIAction)
---@field RenderActionNameCell fun(self: KeybindingV2IMGUIWidget, row: ExtuiTableRow, mod: KeybindingUIMod, action: KeybindingUIAction, isDisabled: boolean)
---@field RenderBindingCell fun(self: KeybindingV2IMGUIWidget, row: ExtuiTableRow, mod: KeybindingUIMod, action: KeybindingUIAction, isDisabled: boolean): ExtuiTableCell, ExtuiButton
---@field RenderAllowConflictCell fun(self: KeybindingV2IMGUIWidget, row: ExtuiTableRow, mod: KeybindingUIMod, action: KeybindingUIAction, isDisabled: boolean)
---@field RenderResetButton fun(self: KeybindingV2IMGUIWidget, kbCell: ExtuiTableCell, row: ExtuiTableRow, mod: KeybindingUIMod, action: KeybindingUIAction, isDisabled: boolean)
---@field RenderConflictWarning fun(kbCell: ExtuiTableCell, kbButton: ExtuiButton, mod: KeybindingUIMod, action: KeybindingUIAction, nativeData?: NativeKeybindingsResult)
---@field RenderKeybindingTable fun(self: KeybindingV2IMGUIWidget, modGroup: ExtuiTreeParent, mod: KeybindingUIMod, nativeData?: NativeKeybindingsResult)
---@field StartListeningForInput fun(self: KeybindingV2IMGUIWidget, mod: KeybindingUIMod, action: KeybindingUIAction, inputType: string, button: ExtuiButton)
---@field CancelKeybinding fun(self: KeybindingV2IMGUIWidget)
---@field UpdateCapturePreview fun(self: KeybindingV2IMGUIWidget)
---@field NotifyAssignmentConflict fun(binding: KeybindingKeyboardBinding|KeybindingMouseBinding, modData: KeybindingUIMod, action: KeybindingUIAction, inputType: string)
---@field GetBindingLabel fun(action: table): string
---@field GetDefaultBindingLabel fun(action: table): string
---@field IsDefaultBinding fun(action: table): boolean
---@field ResetBinding fun(self: KeybindingV2IMGUIWidget, modUUID: string, actionId: string)
---@field RefreshUI fun(self: KeybindingV2IMGUIWidget)
---@field ClearDynamicElements fun(self: KeybindingV2IMGUIWidget)
---@field Destroy fun(self: KeybindingV2IMGUIWidget)
---@field UpdateCurrentValue fun(self: KeybindingV2IMGUIWidget, _value: unknown)
---@field ApplyDisabledStyle fun(self: KeybindingV2IMGUIWidget, element: ExtuiStyledRenderable, row: ExtuiTableRow|nil)
KeybindingV2IMGUIWidget = _Class:Create("KeybindingV2IMGUIWidget", IMGUIWidget)

-- Dark plate behind the binding label, one colour per button state.
local BINDING_BUTTON_COLORS = {
    idle = { 18, 18, 18, 0.8 },
    active = { 18, 18, 18, 1 },
    hovered = { 18, 18, 18, 0.5 },
}
-- Grey text and band that mark a row whose setting is disabled.
local DISABLED_TEXT_COLOR = { 140, 140, 140, 1 }
local DISABLED_ROW_BG_COLOR = { 50, 50, 50, 1 }
-- Enabled, Action, Keybinding and Conflict.
local COLUMN_COUNT = 4
local ENABLED_COLUMN_WIDTH = 80
local CONFLICT_COLUMN_WIDTH = 280

---@param action KeybindingUIAction
---@return KeybindingKeyboardBinding|KeybindingMouseBinding|nil
local function getActiveActionBinding(action)
    local keyboard = action.KeyboardMouseBinding
    ---@type KeybindingKeyboardBinding
    local keyboardBinding = { Key = "", ModifierKeys = {} }
    if type(keyboard) == "table" then keyboardBinding = keyboard end
    ---@type { Keyboard: KeybindingKeyboardBinding, Mouse: KeybindingMouseBinding }
    local activeBindingValue = {
        Keyboard = keyboardBinding,
        Mouse = action.MouseBinding,
    }
    return KeybindingManager:GetActiveV2Binding(activeBindingValue)
end

---Creates a new instance of KeybindingV2IMGUIWidget
---@param group ExtuiGroup The IMGUI group to attach this widget to
---@return KeybindingV2IMGUIWidget
function KeybindingV2IMGUIWidget:new(group)
    local instance = setmetatable({}, { __index = KeybindingV2IMGUIWidget })
    ---@cast instance KeybindingV2IMGUIWidget
    instance.Widget = {
        Group = group,
        SearchText = "",
        FilteredActions = {},
        CollapsedMods = {},
        DynamicElements = {
            ModHeaders = {},
            NoResultsText = nil,
            ModPageHintText = nil,
        },
    }
    -- Use the global search subject if available
    instance.SearchSubject = KeybindingsUI.SearchBar and KeybindingsUI.SearchBar.SearchSubject

    if instance.SearchSubject then
        -- Subscribe to search text changes
        instance._searchSubscription = instance.SearchSubject:Subscribe(function(searchText)
            instance.Widget.SearchText = searchText or ""
            instance:FilterActions()
            instance:RefreshUI()
        end)
    end

    -- Subscribe to registry changes so UI updates automatically.
    instance._registrySubscription = KeybindingsRegistry:GetSubject():Subscribe(function(_newRegistry)
        if instance._captureSession then return end
        instance:FilterActions()
        instance:RefreshUI()
    end)

    return instance
end

---Stores a keybinding in the registry
---@param modData KeybindingUIMod The mod data containing ModUUID and ModName
---@param action KeybindingUIAction The action data containing ActionId
---@param payload KeybindingV2Value The payload containing the keybinding data
---@return boolean success Whether the operation was successful
function KeybindingV2IMGUIWidget.StoreKeybinding(modData, action, payload)
    local success = KeybindingsRegistry.UpdateBinding(modData.ModUUID, action.ActionId, payload, true)
    if not success then
        local mcmMod = Ext.Mod.GetMod(ModuleUUID)
        local author = (mcmMod and mcmMod.Info and mcmMod.Info.Author) or "the mod author"
        MCMWarn(
            0,
            "Failed to update binding in registry for mod '%s', action '%s'. Please contact %s about this issue.",
            modData.ModName,
            action.ActionId,
            author
        )
    end
    return success
end

---Builds a complete value for an action while changing its flags.
---@param action KeybindingUIAction
---@param enabled boolean
---@param allowConflict boolean
---@return KeybindingV2Value
function KeybindingV2IMGUIWidget.BuildActionValue(action, enabled, allowConflict)
    if KeybindingManager:IsMouseBindingAssigned(action.MouseBinding) then
        return KeybindingsRegistry.BuildMousePayload(action.MouseBinding, enabled, allowConflict)
    end
    return KeybindingsRegistry.BuildKeyboardPayload(
        action.KeyboardMouseBinding or { Key = "", ModifierKeys = {} },
        enabled,
        allowConflict
    )
end

---@param binding KeybindingRegistryEntry
---@param searchText string
---@return boolean
local function bindingInputMatches(binding, searchText)
    local matchesKeyboard = binding.keyboardBinding
        and binding.keyboardBinding.Key
        and VCString:FuzzyMatch(binding.keyboardBinding.Key:upper(), searchText)
        and binding.keyboardBinding.ModifierKeys
    local matchesPresentationKeyboard = binding.keyboardBinding
        and binding.keyboardBinding.Key
        and VCString:FuzzyMatch(KeyPresentationMapping:GetKBViewKey(binding.keyboardBinding):upper(), searchText)
    local matchesMouse = binding.mouseBinding
        and binding.mouseBinding.Button
        and VCString:FuzzyMatch(KeyPresentationMapping:GetMouseViewKey(binding.mouseBinding):upper(), searchText)
    if matchesKeyboard or matchesPresentationKeyboard or matchesMouse then return true end
    return false
end

---@param modName string
---@param binding KeybindingRegistryEntry
---@param searchText string
---@return boolean
local function actionMatchesSearch(modName, binding, searchText)
    local matchesModName = VCString:FuzzyMatch(modName:upper(), searchText)
    local matchesActionName = VCString:FuzzyMatch(binding.actionName:upper(), searchText)
    local matchesTooltip = VCString:FuzzyMatch((binding.tooltip or ""):upper(), searchText)
    local matchesInput = bindingInputMatches(binding, searchText)
    if searchText == "" or matchesModName or matchesActionName or matchesInput or matchesTooltip then return true end
    return false
end

---@param modUUID string
---@param actionId string
---@param binding KeybindingRegistryEntry
---@return KeybindingUIAction
local function buildFilteredAction(modUUID, actionId, binding)
    return {
        ModUUID = modUUID,
        ActionName = binding.actionName,
        ActionId = actionId,
        Enabled = binding.enabled,
        DefaultEnabled = binding.defaultEnabled,
        KeyboardMouseBinding = binding.keyboardBinding or ClientGlobals.UNASSIGNED_KEYBOARD_MOUSE_STRING,
        DefaultKeyboardMouseBinding = binding.defaultKeyboardBinding,
        MouseBinding = binding.mouseBinding or { Button = 0, ModifierKeys = {} },
        DefaultMouseBinding = binding.defaultMouseBinding or { Button = 0, ModifierKeys = {} },
        DefaultAllowConflict = binding.defaultAllowConflict,
        Description = binding.description,
        AllowConflict = binding.allowConflict,
        Tooltip = binding.tooltip,
        SortOrder = binding.sortOrder,
    }
end

---Filters actions using the centralized registry based on the current search text
function KeybindingV2IMGUIWidget:FilterActions()
    local filteredMods = {}
    local searchText = self.Widget.SearchText:upper()
    local registry = KeybindingsRegistry.GetFilteredRegistry()

    for modUUID, actions in pairs(registry) do
        local sortMode = actions._keybindingSortMode or KeybindingSortMode.DEFAULT
        local modName = MCMClientState:GetModName(modUUID)
        if not modName then
            MCMWarn(0, "Mod name not found for UUID: %s", modUUID)
            modName = "MISSING_NAME"
        end
        local filteredActions = {}
        for actionId, binding in
            pairs(actions --[[@as table<string, KeybindingRegistryEntry>]])
        do
            if actionId ~= "_keybindingSortMode" and actionMatchesSearch(modName, binding, searchText) then
                table.insert(filteredActions, buildFilteredAction(modUUID, actionId, binding))
            end
        end

        if #filteredActions > 0 then
            table.insert(filteredMods, {
                ModName = modName,
                ModUUID = modUUID,
                Actions = filteredActions,
                KeybindingSortMode = sortMode,
            })
        end
    end

    self.Widget.FilteredActions = filteredMods
end

---Sorts the filtered actions with MCM first, then alphabetically by mod name
function KeybindingV2IMGUIWidget:SortFilteredActions()
    table.sort(self.Widget.FilteredActions, function(a, b)
        if a.ModUUID == ModuleUUID then
            return true
        elseif b.ModUUID == ModuleUUID then
            return false
        else
            local modAName = MCMClientState:GetModName(a.ModUUID) or ""
            local modBName = MCMClientState:GetModName(b.ModUUID) or ""
            return modAName < modBName
        end
    end)

    -- For each mod, sort its actions by ActionName or index.
    for _, mod in ipairs(self.Widget.FilteredActions) do
        local sortMode = mod.KeybindingSortMode or KeybindingSortMode.DEFAULT
        if sortMode == KeybindingSortMode.BLUEPRINT then
            table.sort(mod.Actions, function(a, b)
                local orderA = a.SortOrder or math.huge
                local orderB = b.SortOrder or math.huge
                return orderA < orderB
            end)
        else
            table.sort(mod.Actions, function(a, b)
                return a.ActionName < b.ActionName
            end)
        end
    end
end

---Renders the keybinding tables for all filtered mods
function KeybindingV2IMGUIWidget:RenderKeybindingTables()
    local group = self.Widget.Group
    self:ClearDynamicElements()

    -- FIXME: display a "No results" message when #self.Widget.FilteredActions == 0
    -- local noResultsText = group:AddText(Ext.Loca.GetTranslatedString("hd3bbec3b1be2455986b5da92492f445d4296"))
    -- noResultsText.TextWrapPos = 0

    self:SortFilteredActions()

    -- One native catalog read for all rows below; rows reuse it via the conflict check.
    local nativeData = NativeKeybindings.GetAll()

    -- Add hint text before rendering MCM keybindings (no native keybindings here)
    if #self.Widget.FilteredActions > 0 then
        local hintText = group:AddText(Ext.Loca.GetTranslatedString("haafdc7e359944b89905c4d536bfed7cda1gf"))
        hintText.TextWrapPos = 0
        IMGUIHelpers.StyleLabel(hintText, "Hint")
        self.Widget.DynamicElements.ModPageHintText = hintText
    end

    for _, mod in ipairs(self.Widget.FilteredActions) do
        local modHeader = group:AddTree(mod.ModName)
        modHeader.CollapsingHeader = true
        modHeader.DefaultOpen = true
        modHeader.IDContext = mod.ModUUID .. "_CollapsingHeader"
        modHeader.OnRightClick = function()
            IMGUIAPI:OpenModPage(nil, mod.ModUUID, true)
        end
        self:RenderKeybindingTable(modHeader, mod, nativeData)
        table.insert(self.Widget.DynamicElements.ModHeaders, modHeader)
    end
end

---Renders the Enabled checkbox cell.
---@param row ExtuiTableRow
---@param mod KeybindingUIMod
---@param action KeybindingUIAction
function KeybindingV2IMGUIWidget.RenderEnabledCell(row, mod, action)
    local enabledCell = row:AddCell()
    local enabledCheckbox = enabledCell:AddCheckbox("") --[[@as KeybindingV2Checkbox]]
    IMGUIHelpers:ApplyInputStyle(enabledCheckbox, "checkbox")
    IMGUIHelpers.AddTooltip(
        enabledCheckbox,
        Ext.Loca.GetTranslatedString("h6fd6de5f403d4d5b8a7ba0a8b353b97f7b09"),
        mod.ModUUID .. "_Enabled_" .. action.ActionId .. "_TOOLTIP"
    )
    enabledCheckbox.Checked = action.Enabled ~= false
    enabledCheckbox.IDContext = mod.ModUUID .. "_Enabled_" .. action.ActionId
    enabledCheckbox.OnChange = function(checkbox)
        KeybindingV2IMGUIWidget.StoreKeybinding(
            mod,
            action,
            KeybindingV2IMGUIWidget.BuildActionValue(action, checkbox.Checked, action.AllowConflict)
        )
    end
end

---Renders the action name and description cell.
---@param row ExtuiTableRow
---@param mod KeybindingUIMod
---@param action KeybindingUIAction
---@param isDisabled boolean
function KeybindingV2IMGUIWidget:RenderActionNameCell(row, mod, action, isDisabled)
    local nameCell = row:AddCell()
    local nameText = nameCell:AddText(action.ActionName)
    IMGUIHelpers.StyleLabel(nameText, "SettingTitle")
    nameText.TextWrapPos = 0

    if action.Description and action.Description ~= "" then
        local descriptionText = nameCell:AddText(VCString:ReplaceBrWithNewlines(action.Description))
        IMGUIHelpers.ApplyTextStyle(descriptionText, "SettingDescription")
        descriptionText.TextWrapPos = 0
        nameText.IDContext = mod.ModUUID .. "_ActionName_" .. action.ActionId
        descriptionText.IDContext = mod.ModUUID .. "_ActionDesc_" .. action.ActionId
        if isDisabled then self:ApplyDisabledStyle(descriptionText, row) end
    end

    if isDisabled then self:ApplyDisabledStyle(nameText, row) end

    local tooltipText = action.Description
    if action.Tooltip ~= "" then tooltipText = action.Tooltip end
    IMGUIHelpers.AddTooltip(
        nameText,
        VCString:ReplaceBrWithNewlines(tooltipText),
        mod.ModUUID .. "_ActionName_" .. action.ActionId .. "_TOOLTIP"
    )
end

---Renders the keybinding cell and its capture button.
---@param row ExtuiTableRow
---@param mod KeybindingUIMod
---@param action KeybindingUIAction
---@param isDisabled boolean
---@return ExtuiTableCell kbCell
---@return ExtuiButton kbButton
function KeybindingV2IMGUIWidget:RenderBindingCell(row, mod, action, isDisabled)
    local kbCell = row:AddCell()
    local bindingLabel = KeybindingV2IMGUIWidget.GetBindingLabel(action)
    local kbButton = kbCell:AddButton(bindingLabel)
    kbButton:SetColor("Button", Color.NormalizedRGBA(table.unpack(BINDING_BUTTON_COLORS.idle)))
    kbButton:SetColor("ButtonActive", Color.NormalizedRGBA(table.unpack(BINDING_BUTTON_COLORS.active)))
    kbButton:SetColor("ButtonHovered", Color.NormalizedRGBA(table.unpack(BINDING_BUTTON_COLORS.hovered)))

    kbButton.IDContext = mod.ModUUID .. "_KBMouse_" .. action.ActionId
    kbButton.OnClick = function()
        self:StartListeningForInput(mod, action, "KeyboardMouse", kbButton)
    end
    -- kbButton.SameLine = true
    IMGUIHelpers.AddTooltip(
        kbButton,
        Ext.Loca.GetTranslatedString("h232887313a904f9b8a0818632bb3a418ad0e"),
        mod.ModUUID .. "_KBMouse_" .. action.ActionId .. "_TOOLTIP"
    )

    if isDisabled then self:ApplyDisabledStyle(kbButton, row) end

    return kbCell, kbButton
end

---Renders the AllowConflict checkbox cell.
---@param row ExtuiTableRow
---@param mod KeybindingUIMod
---@param action KeybindingUIAction
---@param isDisabled boolean
function KeybindingV2IMGUIWidget:RenderAllowConflictCell(row, mod, action, isDisabled)
    local conflictCell = row:AddCell()
    local conflictCheckbox =
        conflictCell:AddCheckbox(Ext.Loca.GetTranslatedString("ha7dbcb7a64404859b1f9c8a6efa96b304d06")) --[[@as KeybindingV2Checkbox]]
    IMGUIHelpers:ApplyInputStyle(conflictCheckbox, "checkbox")

    IMGUIHelpers.AddTooltip(
        conflictCheckbox,
        Ext.Loca.GetTranslatedString("h35a1d92d0e8e404f906a4b087020f9e6g3dg"),
        mod.ModUUID .. "_Conflict_" .. action.ActionId .. "_TOOLTIP"
    )

    conflictCheckbox.Checked = action.AllowConflict == true
    conflictCheckbox.IDContext = mod.ModUUID .. "_Conflict_" .. action.ActionId
    conflictCheckbox.OnChange = function(checkbox)
        KeybindingV2IMGUIWidget.StoreKeybinding(
            mod,
            action,
            KeybindingV2IMGUIWidget.BuildActionValue(action, action.Enabled, checkbox.Checked)
        )
    end

    if isDisabled then self:ApplyDisabledStyle(conflictCheckbox, row) end
end

---Renders the reset button in the keybinding cell.
---@param kbCell ExtuiTableCell
---@param row ExtuiTableRow
---@param mod KeybindingUIMod
---@param action KeybindingUIAction
---@param isDisabled boolean
function KeybindingV2IMGUIWidget:RenderResetButton(kbCell, row, mod, action, isDisabled)
    -- local resetCell = row:AddCell()
    local resetButton = kbCell:AddImageButton(
        Ext.Loca.GetTranslatedString("hf6cf844cd5fb40d3aca640d5584ed6d47459"),
        ClientGlobals.RESET_SETTING_BUTTON_ICON,
        IMGUIWidget.GetIconSizes()
    )
    resetButton.IDContext = mod.ModUUID .. "_Reset_" .. action.ActionId
    resetButton.OnClick = function()
        self:ResetBinding(mod.ModUUID, action.ActionId)
    end
    resetButton.SameLine = true

    -- Hide reset button if the binding is set to default
    resetButton.Visible = not self.IsDefaultBinding(action)

    IMGUIHelpers.AddTooltip(
        resetButton,
        VCString:InterpolateLocalizedMessage(
            "h497bb04f93734d52a265956df140e77a7add",
            KeybindingV2IMGUIWidget.GetDefaultBindingLabel(action),
            { updateHandle = false }
        ),
        mod.ModUUID .. "_Reset_" .. action.ActionId .. "_TOOLTIP"
    )

    if isDisabled then self:ApplyDisabledStyle(resetButton, row) end
end

---Colors the keybinding button red and shows conflict details when the action has a conflict.
---Stays silent when AllowConflict is enabled for this keybinding.
---@param kbCell ExtuiTableCell
---@param kbButton ExtuiButton
---@param mod KeybindingUIMod
---@param action KeybindingUIAction
---@param nativeData? NativeKeybindingsResult
function KeybindingV2IMGUIWidget.RenderConflictWarning(kbCell, kbButton, mod, action, nativeData)
    ---@type table|nil
    local conflictKB = KeybindingConflictService:CheckForConflicts(
        getActiveActionBinding(action),
        mod,
        action,
        "KeyboardMouse",
        nativeData
    )
    if conflictKB and not action.AllowConflict then
        kbButton:SetColor("Text", UIStyle.TextStyles.Error)

        -- Add conflict text below the button
        local conflictText =
            VCString:InterpolateLocalizedMessage("h919dc9b46db144ed8c330d1abb728459aea3", conflictKB.ActionName)

        -- Add the conflict text below the keybinding button
        local conflictLabel = kbCell:AddText(conflictText)
        conflictLabel.TextWrapPos = 0
        conflictLabel:SetColor("Text", UIStyle.TextStyles.Error)
    end
end

---Renders the keybinding table for a specific mod
---@param modGroup ExtuiTreeParent The IMGUI group to render the table in
---@param mod KeybindingUIMod The mod data containing actions to render
---@param nativeData? NativeKeybindingsResult Shared catalog from the table refresh; fetched per row when nil
function KeybindingV2IMGUIWidget:RenderKeybindingTable(modGroup, mod, nativeData)
    -- Expects an error while rendering one keybinding table; the handler logs it and rendering continues.
    xpcall(function()
        local columns = COLUMN_COUNT
        local imguiTable = modGroup:AddTable("", columns)
        imguiTable.BordersOuter = true
        imguiTable.BordersInner = true
        imguiTable.RowBg = true

        -- Define the columns: Enabled, Action, Keybinding, and Conflict.
        imguiTable:AddColumn(
            Ext.Loca.GetTranslatedString("ha7d3826dfe234bf3955d5b2306057c33gbc4") or "Enabled",
            "WidthFixed",
            ENABLED_COLUMN_WIDTH
        )
        imguiTable:AddColumn(
            Ext.Loca.GetTranslatedString("h037fe64fb38a45dfb6e3d27ad038f48028a3") or "Action",
            "WidthStretch"
        )
        imguiTable:AddColumn(
            Ext.Loca.GetTranslatedString("h68057d690e2f44ae98c31cb07f8074fb7134") or "Keybinding",
            "WidthStretch"
        )
        imguiTable:AddColumn(
            Ext.Loca.GetTranslatedString("hdf6d7d2620f041c2afc116ebf15accc1be5g") or "Conflict",
            "WidthFixed",
            CONFLICT_COLUMN_WIDTH
        )

        for _, action in ipairs(mod.Actions) do
            local row = imguiTable:AddRow()
            local isDisabled = action.Enabled == false

            self.RenderEnabledCell(row, mod, action)
            self:RenderActionNameCell(row, mod, action, isDisabled)
            local kbCell, kbButton = self:RenderBindingCell(row, mod, action, isDisabled)
            self:RenderAllowConflictCell(row, mod, action, isDisabled)
            self:RenderResetButton(kbCell, row, mod, action, isDisabled)

            if not isDisabled then
                KeybindingV2IMGUIWidget.RenderConflictWarning(kbCell, kbButton, mod, action, nativeData)
            end
        end
    end, function(err)
        if not modGroup or not err then return end

        MCMError(0, "Error in RenderKeybindingTable: %s", err)

        local errorText =
            modGroup:AddText(VCString:InterpolateLocalizedMessage("hd8524a99cb1f41059b7e2aa9c543e68ad7g7", err))
        errorText:SetColor("Text", UIStyle.TextStyles.Error)
    end)
end

---Starts one keyboard or mouse capture session.
---Resolves the live registry entry for the action being captured, if any. Capture must read `enabled`/`allowConflict` from the registry
---@param current table|nil
---@return KeybindingRegistryEntry|nil
local function getRegistryAction(current)
    if not current or not current.Mod or not current.Action then return nil end
    local modRegistry = KeybindingsRegistry.GetRegistry()[current.Mod.ModUUID]
    return modRegistry and modRegistry[current.Action.ActionId]
end

---@param mod KeybindingUIMod
---@param action KeybindingUIAction
---@param inputType string
---@param button ExtuiButton
function KeybindingV2IMGUIWidget:StartListeningForInput(mod, action, inputType, button)
    if self._captureSession or KeybindingCaptureSession.IsActive() then return end

    local session
    session = KeybindingCaptureSession.Start({
        OnComplete = function(outcome)
            if self._captureSession ~= session then return end
            self._captureSession = nil
            self._captureButton = nil

            if outcome.kind == "binding" and outcome.binding then
                local binding = outcome.binding
                ---@cast binding KeybindingKeyboardBinding|KeybindingMouseBinding
                KeybindingV2IMGUIWidget.NotifyAssignmentConflict(binding, mod, action, inputType)
                local registryAction = getRegistryAction({ Mod = mod, Action = action })
                local enabled = registryAction and registryAction.enabled
                if enabled == nil then enabled = action.Enabled end
                local allowConflict = registryAction and registryAction.allowConflict
                if allowConflict == nil then allowConflict = action.AllowConflict end
                ---@type KeybindingV2Value
                local payload
                if binding.Button then
                    ---@cast binding KeybindingMouseBinding
                    payload = KeybindingsRegistry.BuildMousePayload(binding, enabled, allowConflict)
                else
                    ---@cast binding KeybindingKeyboardBinding
                    payload = KeybindingsRegistry.BuildKeyboardPayload(binding, enabled, allowConflict)
                end
                KeybindingV2IMGUIWidget.StoreKeybinding(mod, action, payload)
            end

            if outcome.reason ~= KeybindingCaptureSession.Reason.Destroyed then
                self:FilterActions()
                self:RefreshUI()
            end
        end,
        OnModifiersChanged = function()
            self:UpdateCapturePreview()
        end,
    })
    if not session then return end

    self._captureSession = session
    self._captureButton = button
    self:UpdateCapturePreview()
    button.Label = ClientGlobals.LISTENING_INPUT_STRING
    button.Disabled = true
end

---Cancels this widget's active capture session.
function KeybindingV2IMGUIWidget:CancelKeybinding()
    if self._captureSession then self._captureSession:Cancel("cancelled") end
end

---Refreshes the capture button label with the currently held modifiers.
function KeybindingV2IMGUIWidget:UpdateCapturePreview()
    local button = self._captureButton
    if not button then return end
    local held = InputCallbackManager.GetHeldModifiers()
    if #held == 0 then
        button.Label = ClientGlobals.LISTENING_INPUT_STRING
        return
    end
    local parts = {}
    for _, modifier in ipairs(held) do
        table.insert(parts, "[" .. (KeyPresentationMapping.Mapping[modifier] or modifier) .. "]")
    end
    button.Label = table.concat(parts, " + ") .. " + " .. ClientGlobals.LISTENING_INPUT_STRING
end

---Warns when a newly selected combo exactly conflicts with another action.
---@param binding KeybindingKeyboardBinding|KeybindingMouseBinding
---@param modData KeybindingUIMod
---@param action KeybindingUIAction
---@param inputType string
function KeybindingV2IMGUIWidget.NotifyAssignmentConflict(binding, modData, action, inputType)
    local registry = KeybindingsRegistry.GetRegistry()
    local modEntries = registry[modData.ModUUID]
    local registryAction = modEntries and modEntries[action.ActionId]
    local allowConflict = false
    if registryAction and registryAction.allowConflict then allowConflict = registryAction.allowConflict end
    local effectiveAction = table.deepcopy(action)
    effectiveAction.AllowConflict = allowConflict
    local conflictAction = KeybindingConflictService:CheckForConflicts(binding, modData, effectiveAction, inputType)
    if not conflictAction then return end
    local conflictTitle =
        VCString:InterpolateLocalizedMessage("hac5a1fd7d223410b8a5fab04951eb428adde", action.ActionName)
    local conflictStr = VCString:InterpolateLocalizedMessage(
        "h0f52923132fa41c1a269a7eb647068d8d2ee",
        KeyPresentationMapping:GetKBViewKey(binding) or "",
        action.ActionName,
        conflictAction.ActionName
    )
    KeybindingsRegistry.NotifyConflict(conflictTitle, conflictStr)
end

---Gets the display label for a binding (keyboard or mouse)
---@param action table The action containing binding data
---@return string The display label
function KeybindingV2IMGUIWidget.GetBindingLabel(action)
    if KeybindingManager:IsMouseBindingAssigned(action.MouseBinding) then
        return KeyPresentationMapping:GetMouseViewKey(action.MouseBinding)
            or ClientGlobals.UNASSIGNED_KEYBOARD_MOUSE_STRING
    end
    return KeyPresentationMapping:GetKBViewKey(action.KeyboardMouseBinding)
        or ClientGlobals.UNASSIGNED_KEYBOARD_MOUSE_STRING
end

---Gets the display label for a default binding (keyboard or mouse)
---@param action table The action containing default binding data
---@return string The display label
function KeybindingV2IMGUIWidget.GetDefaultBindingLabel(action)
    if KeybindingManager:IsMouseBindingAssigned(action.DefaultMouseBinding) then
        return KeyPresentationMapping:GetMouseViewKey(action.DefaultMouseBinding)
            or ClientGlobals.UNASSIGNED_KEYBOARD_MOUSE_STRING
    end
    return KeyPresentationMapping:GetKBViewKey(action.DefaultKeyboardMouseBinding)
        or ClientGlobals.UNASSIGNED_KEYBOARD_MOUSE_STRING
end

---Checks if a keybinding is set to its default value.
---@param action { KeyboardMouseBinding?: KeybindingKeyboardBinding, MouseBinding?: KeybindingMouseBinding, DefaultKeyboardMouseBinding?: KeybindingKeyboardBinding, DefaultMouseBinding?: KeybindingMouseBinding, Enabled?: boolean, DefaultEnabled?: boolean, AllowConflict?: boolean, DefaultAllowConflict?: boolean } The action to check
---@return boolean True if the binding is set to its default value, false otherwise
function KeybindingV2IMGUIWidget.IsDefaultBinding(action)
    local currentValue = {
        Keyboard = action.KeyboardMouseBinding,
        Mouse = action.MouseBinding,
    }
    ---@cast currentValue KeybindingV2Value
    local defaultValue = {
        Keyboard = action.DefaultKeyboardMouseBinding,
        Mouse = action.DefaultMouseBinding,
    }
    ---@cast defaultValue KeybindingV2Value
    return KeybindingManager:AreBindingsEqual(currentValue, defaultValue)
            and action.Enabled == action.DefaultEnabled
            and action.AllowConflict == action.DefaultAllowConflict
        or false
end

---Resets a binding to its default value
---@param modUUID string The UUID of the mod
---@param actionId string The ID of the action to reset
function KeybindingV2IMGUIWidget:ResetBinding(modUUID, actionId)
    local registry = KeybindingsRegistry.GetFilteredRegistry()
    ---@type KeybindingRegistryEntry|nil
    local binding = registry[modUUID] and registry[modUUID][actionId]
    if binding then
        ---@type KeybindingV2Value
        local resetPayload

        if KeybindingManager:IsMouseBindingAssigned(binding.defaultMouseBinding) then
            local defaultMouseBinding = binding.defaultMouseBinding
            ---@cast defaultMouseBinding KeybindingMouseBinding
            resetPayload = KeybindingsRegistry.BuildMousePayload(
                defaultMouseBinding,
                binding.defaultEnabled,
                binding.defaultAllowConflict
            )
        else
            local resetKeybinding = binding.defaultKeyboardBinding --[[@as KeybindingKeyboardBinding]]
            resetPayload = KeybindingsRegistry.BuildKeyboardPayload(
                resetKeybinding,
                binding.defaultEnabled,
                binding.defaultAllowConflict
            )
        end

        local success = KeybindingsRegistry.UpdateBinding(modUUID, actionId, resetPayload, true)
        if not success then
            MCMError(0, "Failed to reset binding for mod '%s', action '%s'.", modUUID, actionId)
            self:RefreshUI()
        end
    end
end

---Refreshes the UI to reflect the current state
function KeybindingV2IMGUIWidget:RefreshUI()
    self:RenderKeybindingTables()
end

---Clears all dynamically created UI elements
function KeybindingV2IMGUIWidget:ClearDynamicElements()
    for _, modHeader in ipairs(self.Widget.DynamicElements.ModHeaders) do
        modHeader:Destroy()
    end
    self.Widget.DynamicElements.ModHeaders = {}
    if self.Widget.DynamicElements.NoResultsText then
        self.Widget.DynamicElements.NoResultsText:Destroy()
        self.Widget.DynamicElements.NoResultsText = nil
    end
    if self.Widget.DynamicElements.ModPageHintText then
        self.Widget.DynamicElements.ModPageHintText:Destroy()
        self.Widget.DynamicElements.ModPageHintText = nil
    end
end

---Cleans up resources when the widget is destroyed
function KeybindingV2IMGUIWidget:Destroy()
    if self._captureSession then self._captureSession:Cancel("destroyed") end
    self:ClearDynamicElements()
    if self._registrySubscription then
        self._registrySubscription:Unsubscribe()
        self._registrySubscription = nil
    end
    if self._searchSubscription then
        self._searchSubscription:Unsubscribe()
        self._searchSubscription = nil
    end
    self.Widget.Group:Destroy()
end

---Updates the current value (not used)
---@param _value unknown The new value (unused)
function KeybindingV2IMGUIWidget:UpdateCurrentValue(_value)
    -- Not used.
end

--- Greys out the element and, when a row is given, the table row background.
---@param element ExtuiStyledRenderable
---@param row ExtuiTableRow|nil
function KeybindingV2IMGUIWidget:ApplyDisabledStyle(element, row)
    element:SetColor("Text", Color.NormalizedRGBA(table.unpack(DISABLED_TEXT_COLOR)))
    if row then
        row:SetColor("TableRowBg", Color.NormalizedRGBA(table.unpack(DISABLED_ROW_BG_COLOR)))
        row:SetColor("TableRowBgAlt", Color.NormalizedRGBA(table.unpack(DISABLED_ROW_BG_COLOR)))
    end
end

return KeybindingV2IMGUIWidget
