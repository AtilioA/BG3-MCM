--------------------------------------------
-- HeaderActions Module
-- Manages the header action buttons independently.
--------------------------------------------

---@class HeaderActions
---@field group ExtuiGroup
---@field expandBtn ExtuiButton|ExtuiImageButton
---@field collapseBtn ExtuiButton|ExtuiImageButton
---@field detachBtn ExtuiButton|ExtuiImageButton
---@field reattachBtn ExtuiButton|ExtuiImageButton
---@field keybindingsIndicator ExtuiButton|ExtuiImageButton
---@field _kbSubscription any
---@field New fun(parent: unknown): HeaderActions
---@field CreateActionButton fun(self: HeaderActions, text: string, icon: string|nil, tooltip: string|nil, multiplier: number): ExtuiButton|ExtuiImageButton
---@field UpdateToggleButtons fun(self: HeaderActions, isCollapsed: unknown)
---@field UpdateDetachButtons fun(self: HeaderActions, modUUID: unknown)
---@field UpdateKeybindingIndicator fun(self: HeaderActions, modUUID: string|nil)
HeaderActions = {}
HeaderActions.__index = HeaderActions

-- Header action buttons are larger than the standard button.
local ACTION_BUTTON_SIZE_MULTIPLIER = 1.5
local ACTION_BUTTON_FRAME_ROUNDING = 3.0
-- Space between the toggle buttons and the remaining header actions.
local HEADER_ACTIONS_LEADING_SPACE = 15

-- REFACTOR: replace DualPane.rightPane calls with encapsulation

--- Create the header action buttons in the parent content window.
---@param parent unknown
---@return HeaderActions
function HeaderActions.New(parent)
    local self = setmetatable({}, HeaderActions)
    self.group = parent:AddGroup("HeaderActions")

    -- Create toggle buttons and set their OnClick to call DualPane:ToggleSidebar()
    self.expandBtn = self:CreateActionButton(
        Ext.Loca.GetTranslatedString("h9db97044cb044d15b12a4edf05f463154812"),
        ICON_TOGGLE_EXPAND,
        VCString:InterpolateLocalizedMessage(
            "hbb483085e7f04700beb8cc5bf94a98b4g6ac",
            KeyPresentationMapping:GetViewKeyForSetting("toggle_mcm_sidebar_keybinding", ModuleUUID)
        ),
        ACTION_BUTTON_SIZE_MULTIPLIER
    )
    self.expandBtn.SameLine = true
    self.collapseBtn = self:CreateActionButton(
        Ext.Loca.GetTranslatedString("h8f387f7585c44277893ec0714a67c13f4g18"),
        ICON_TOGGLE_COLLAPSE,
        VCString:InterpolateLocalizedMessage(
            "h4e0e208daa6a439ca5ba95a668a7ac36d882",
            KeyPresentationMapping:GetViewKeyForSetting("toggle_mcm_sidebar_keybinding", ModuleUUID)
        ),
        ACTION_BUTTON_SIZE_MULTIPLIER
    )
    self.collapseBtn.SameLine = true
    self.expandBtn.OnClick = function()
        DualPane:ToggleSidebar()
    end
    self.collapseBtn.OnClick = function()
        DualPane:ToggleSidebar()
    end

    if DualPane and DualPane.isCollapsed then
        self.expandBtn.Visible = true
        self.collapseBtn.Visible = false
    else
        self.expandBtn.Visible = false
        self.collapseBtn.Visible = true
    end

    local dummy = self.group:AddDummy(HEADER_ACTIONS_LEADING_SPACE, 0)
    dummy.SameLine = true

    self.detachBtn = self:CreateActionButton(
        Ext.Loca.GetTranslatedString("h861b52b0eba84565aa41b19875c087d1fea6"),
        ICON_DETACH,
        Ext.Loca.GetTranslatedString("h5270f62d04b243b6b9ea0473bd610aa72b0e"),
        ACTION_BUTTON_SIZE_MULTIPLIER
    )
    self.detachBtn.SameLine = true
    self.detachBtn.OnClick = function()
        if DualPane.rightPane.currentMod.group and DualPane.rightPane.currentMod.modUUID then
            local modUUID = DualPane.rightPane.currentMod.modUUID
            DualPane.rightPane:DetachModGroup(modUUID)
            self:UpdateDetachButtons(modUUID)
        end
    end

    self.reattachBtn = self:CreateActionButton(
        Ext.Loca.GetTranslatedString("he66f0182055744419b01312c1d04dc85e906"),
        "input_dropDownArrow_d",
        Ext.Loca.GetTranslatedString("hc2133fbab6fb47a9a4f71e83a715780237e1"),
        ACTION_BUTTON_SIZE_MULTIPLIER
    )
    self.reattachBtn.SameLine = true
    self.reattachBtn.Visible = false
    self.reattachBtn.OnClick = function()
        if DualPane.rightPane.currentMod.group and DualPane.rightPane.currentMod.modUUID then
            local modUUID = DualPane.rightPane.currentMod.modUUID
            DualPane.rightPane:ReattachModGroup(modUUID)
            self:UpdateDetachButtons(modUUID)
        end
    end

    -- Keybinding indicator: shows when current mod has assigned hotkeys.
    self.keybindingsIndicator = self:CreateActionButton(
        "[" .. Ext.Loca.GetTranslatedString("hc4b1b51egaec4g4a29g9c3egf175645b417c") .. "]",
        nil,
        Ext.Loca.GetTranslatedString("hdbcd16c5f55e4e9c800e7284ebef8b0f5372"),
        1
    )
    self.keybindingsIndicator.SameLine = true
    self.keybindingsIndicator.Disabled = false
    self.keybindingsIndicator.Visible = false
    self.keybindingsIndicator.OnClick = function()
        local modUUID = DualPane.rightPane.currentMod.modUUID
        if not modUUID or modUUID == "" then return end

        -- Navigate to the Hotkeys page
        -- TODO: focus the mod
        DualPane:OpenKeybindingsPage(modUUID)
    end

    -- React to keybindings registry updates so the indicator stays in sync.
    self._kbSubscription = KeybindingsRegistry:GetSubject():Subscribe(function()
        self:UpdateKeybindingIndicator()
    end)

    -- Initial state for indicator.
    self:UpdateKeybindingIndicator()

    return self
end

---@param text string
---@param icon string|nil
---@param tooltip string|nil
---@param multiplier number
---@return ExtuiButton|ExtuiImageButton
function HeaderActions:CreateActionButton(text, icon, tooltip, multiplier)
    ---@type ExtuiButton|ExtuiImageButton|nil
    local button
    if icon and icon ~= "" then button = self.group:AddImageButton(text, icon, IMGUIWidget.GetIconSizes(multiplier)) end

    -- Fall back to a text button if no icon was given or the icon failed to load
    if not button or not button.Image or button.Image.Icon == "" then
        if button then button:Destroy() end
        button = self.group:AddButton(text)
    else
        button:SetStyle("FramePadding", 1, 1)
    end
    button:SetStyle("FrameRounding", ACTION_BUTTON_FRAME_ROUNDING, ACTION_BUTTON_FRAME_ROUNDING)

    button.IDContext = "HeaderAction_" .. text .. "_BUTTON"
    if tooltip and tooltip ~= "" then IMGUIHelpers.AddTooltip(button, tooltip, "HeaderAction_" .. text) end
    return button
end

-- Update the visibility of toggle buttons based on whether the sidebar is collapsed.
-- If isCollapsed is true then show the expand button; otherwise, show the collapse button.
function HeaderActions:UpdateToggleButtons(isCollapsed)
    if isCollapsed then
        self.expandBtn.Visible = true
        self.collapseBtn.Visible = false
    else
        self.expandBtn.Visible = false
        self.collapseBtn.Visible = true
    end
end

-- Update the detach/reattach buttons based on the current mod's detachment state
-- This function should be called whenever switching mods or changing detachment state
function HeaderActions:UpdateDetachButtons(modUUID)
    -- If no modUUID is provided, use the current mod
    if not modUUID then modUUID = DualPane.rightPane.currentMod.modUUID end

    if not modUUID then return end

    -- Check if the mod is detached
    local isDetached = DualPane.rightPane.detachedWindows[modUUID] ~= nil

    -- Update button visibility
    self.detachBtn.Visible = not isDetached
    self.reattachBtn.Visible = isDetached

    MCMDebug(2, "Updated detach buttons for mod %s, isDetached: %s", modUUID, isDetached)
end

--- Updates the keybinding indicator visibility and tooltip for the current or provided mod
---@param modUUID string|nil
function HeaderActions:UpdateKeybindingIndicator(modUUID)
    -- The registry emits during header construction, before DualPane is assigned.
    if not modUUID and DualPane then modUUID = DualPane.rightPane.currentMod.modUUID end

    if not modUUID then
        self.keybindingsIndicator.Visible = false
        return
    end

    local hasAssigned = KeybindingsRegistry.HasKeybindings(modUUID)

    if not hasAssigned then
        self.keybindingsIndicator.Visible = false
        return
    end

    -- Generate acronym from mod name and set button label
    local modName = assert(MCMClientState:GetModName(modUUID) or modUUID)
    if modName ~= "" then
        local acronym = VCString:GenerateAcronym(modName)
        local label = VCString:InterpolateLocalizedMessage("h1574a7787caa4e5f933e2f03125a539c1139", acronym)
        self.keybindingsIndicator.Label = label
    else
        self.keybindingsIndicator.Label = "[Hotkeys]"
    end

    -- If we have assigned hotkeys, show the indicator and ensure tooltip is informative
    self.keybindingsIndicator.Visible = true

    -- Count assigned actions to enrich tooltip
    -- local count = 0
    -- local filtered = KeybindingsRegistry.GetFilteredRegistry and KeybindingsRegistry.GetFilteredRegistry() or {}
    -- local nActions = #filtered[modUUID] or 0

    -- local modName = (MCMClientState and MCMClientState.GetModName and MCMClientState:GetModName(modUUID)) or modUUID
    -- local tooltip = string.format("%s has %d assigned hotkey%s. Click to open Hotkeys.", tostring(modName), nActions, nActions == 1 and "" or "s")
    -- IMGUIHelpers.AddTooltip(self.keybindingsIndicator, tooltip, "HeaderAction_[Hotkeys]")
end
