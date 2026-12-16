--------------------------------------------
-- RightPane Module
-- Manages the mod-specific content area (tabs, groups, etc.)
--------------------------------------------

---@class RightPaneCurrentMod
---@field group? ExtuiGroup
---@field modUUID? string

---@class ModGroupUserData
---@field modNameWidget? ExtuiSeparatorText

---@class DetachedWindowUserData
---@field originalParent? ExtuiChildWindow
---@field modUUID? string
---@field originalHandle? uint64

---@class RightPaneDetachedWindow : ExtuiWindow
---@field OnClose fun()

---@class RightPane
---@field parent ExtuiChildWindow
---@field contentGroups table<string, ExtuiGroup|nil>
---@field detachedWindows table<string, ExtuiWindow|nil>
---@field currentMod RightPaneCurrentMod
---@field FocusModContentChildWindow fun(self: RightPane): boolean
---@field GetModGroup fun(self: RightPane, modUUID: string): ExtuiGroup|nil
---@field New fun(parent: ExtuiChildWindow): RightPane
---@field CreateModGroup fun(self: RightPane, modUUID: string, modName: string|nil, modDescription?: string, hasTabBar?: boolean): ExtuiGroup
---@field GetModTabBar fun(self: RightPane, modUUID: string): nil|ExtuiTabBar
---@field CreateTab fun(self: RightPane, modUUID: string, tabName: string|nil, tabId?: string): ExtuiTabItem|nil
---@field InsertTab fun(self: RightPane, modUUID: string, tabName: string|nil, callback: fun(tab: ExtuiTabItem)|nil, skipDisclaimer?: boolean, tabId?: string): ExtuiTabItem|nil
---@field SetVisibleGroup fun(self: RightPane, modUUID: string)
---@field DetachModGroup fun(self: RightPane, modUUID: string)
---@field ReattachModGroup fun(self: RightPane, modUUID: string)
---@field IsCurrentModDetached fun(self: RightPane): boolean
---@field UpdateDetachButtons fun(self: RightPane)
---@field __index RightPane
RightPane = _Class:Create("RightPane", nil, {
    parent = nil,
    contentGroups = nil,
    detachedWindows = nil,
    currentMod = nil,
})
RightPane.__index = RightPane

-- Space between a mod's description and its first setting group.
local DESCRIPTION_BOTTOM_SPACING = 5
-- Detached windows start at one sixth of the viewport in each direction.
local DETACHED_WINDOW_SIZE_DIVISOR = 6
-- Log level for the per-tab trace messages.
local LOG_LEVEL_VERBOSE = 3
-- A tab bar's IDContext always ends with this suffix.
local TAB_BAR_ID_SUFFIX = "_TABS"
local TAB_BAR_ID_SUFFIX_LENGTH = -#TAB_BAR_ID_SUFFIX

--- Create the right pane content host.
---@param parent ExtuiChildWindow
---@return RightPane
function RightPane.New(parent)
    local self = setmetatable({}, RightPane)
    -- Should:tm: be the contentScrollChildWindow
    self.parent = parent
    self.contentGroups = {}
    -- Table to track detached windows keyed by mod UUID (not by handle)
    self.detachedWindows = {}
    -- Will hold the currently active mod group info
    self.currentMod = { group = nil, modUUID = nil }
    return self
end

--- Focuses the first focusable element in a tab's content
function RightPane:FocusModContentChildWindow()
    self.parent:SetFocus()
    return true
end

---@param modUUID string
---@param modName string|nil
---@param modDescription? string
---@param hasTabBar? boolean
---@return ExtuiGroup
function RightPane:CreateModGroup(modUUID, modName, modDescription, hasTabBar)
    local group = self.parent:AddGroup(modUUID)
    local modNameWidget = group:AddSeparatorText(modName or modUUID)
    IMGUIHelpers.StyleLabel(modNameWidget, "PageTitle")
    group.UserData = group.UserData or {}
    group.UserData.modNameWidget = modNameWidget
    if modDescription and modDescription ~= "" then
        local desc = group:AddText(VCString:AddFullStop(modDescription))
        desc.TextWrapPos = 0
        IMGUIHelpers.ApplyTextStyle(desc, "Lead")
        group:AddDummy(0, DESCRIPTION_BOTTOM_SPACING)
    end
    self.contentGroups[modUUID] = group
    self.currentMod = { group = group, modUUID = modUUID }

    if hasTabBar ~= false then
        local modTabBar = group:AddTabBar(modUUID .. "_TABS")
        modTabBar.IDContext = modUUID .. "_TABS"
    end

    return group
end

--- Get the TabBar for the specified modUUID
--- @param modUUID string
--- @return nil|ExtuiTabBar
function RightPane:GetModTabBar(modUUID)
    local group = self.contentGroups[modUUID]
    if not group then return nil end

    if table.isEmpty(group.Children) then return nil end

    for _, child in ipairs(group.Children) do
        ---@type ExtuiStyledRenderable
        local styledChild = child
        if styledChild.IDContext and styledChild.IDContext:sub(TAB_BAR_ID_SUFFIX_LENGTH) == TAB_BAR_ID_SUFFIX then
            return child --[[@as ExtuiTabBar]]
        end
    end
    return nil
end

---@param modUUID string
---@return ExtuiGroup|nil
function RightPane:GetModGroup(modUUID)
    ---@type ExtuiGroup|nil
    return self.contentGroups[modUUID]
end

---Matches normalized stored tab ID or name against normalized target ID or name; empty targets never match.
---@param userData any
---@param normalizedTargetId string
---@param normalizedTargetName string
---@return boolean
local function storedTabMatches(userData, normalizedTargetId, normalizedTargetName)
    if type(userData) ~= "table" then return false end
    local storedId = DualPaneController:NormalizeTabName(userData.tabId)
    if normalizedTargetId ~= "" and storedId == normalizedTargetId then return true end
    if normalizedTargetName ~= "" and storedId == normalizedTargetName then return true end
    if type(userData.tabName) ~= "string" then return false end

    local storedName = DualPaneController:NormalizeTabName(userData.tabName)
    if storedName == "" then return false end
    return storedName == normalizedTargetId or storedName == normalizedTargetName
end

---@param tab ExtuiTabItem
---@param targetId string
---@param targetName string|nil
---@return boolean
local function doesTabMatchCriteria(tab, targetId, targetName)
    local normalizedTargetId = DualPaneController:NormalizeTabName(targetId)
    local normalizedTargetName = DualPaneController:NormalizeTabName(targetName)

    if normalizedTargetId == "" and normalizedTargetName == "" then return false end

    local candidateId = DualPaneController:NormalizeTabName(tab.IDContext)
    if normalizedTargetId ~= "" and candidateId == normalizedTargetId then return true end

    return storedTabMatches(tab.UserData, normalizedTargetId, normalizedTargetName)
end

---@param modTabBar ExtuiTabBar
---@param tabId string
---@return ExtuiTabItem|nil
local function findTabById(modTabBar, tabId)
    local normalizedTabId = DualPaneController:NormalizeTabName(tabId)
    for _, existingTab in ipairs(modTabBar.Children) do
        ---@cast existingTab ExtuiTabItem
        if
            existingTab.UserData
            and DualPaneController:NormalizeTabName(existingTab.UserData.tabId) == normalizedTabId
        then
            return existingTab
        end
    end
    return nil
end

--- Return the mod tab matching tabId (checked first) or tabName; create it from tabName if none matches.
---@param modUUID string
---@param tabName string|nil Display name; required only when the tab does not exist yet
---@param tabId? string Blueprint TabId of the target tab
---@return ExtuiTabItem|nil
function RightPane:CreateTab(modUUID, tabName, tabId)
    local group = self:GetModGroup(modUUID)
    local modTabBar = self:GetModTabBar(modUUID)
    if not group or not modTabBar then return nil end

    if tabId then
        local tabWithId = findTabById(modTabBar, tabId)
        if tabWithId then return tabWithId end
    end

    if not tabName then
        if tabId then
            MCMWarn(1, "No tab with TabId '%s' for mod %s; pass tabName to create a new tab", tabId, modUUID)
        else
            MCMWarn(1, "Cannot insert a tab for mod %s: pass tabId or tabName", modUUID)
        end
        return nil
    end

    local generatedTabId = DualPaneController:GenerateTabId(modUUID, tabName)
    for _, existingTab in ipairs(modTabBar.Children) do
        ---@cast existingTab ExtuiTabItem
        if doesTabMatchCriteria(existingTab, generatedTabId, tabName) then return existingTab end
    end

    local tab = modTabBar:AddTabItem(tabName)
    tab.IDContext = generatedTabId
    tab.UserData = tab.UserData or {}
    tab.UserData.tabId = tabId or generatedTabId
    tab.UserData.tabName = tabName

    tab.OnActivate = function()
        MCMDebug(LOG_LEVEL_VERBOSE, "Activating tab %s", tabName)

        -- self:FocusModContentChildWindow()

        ModEventManager:Emit(EventChannels.MCM_MOD_SUBTAB_ACTIVATED, {
            modUUID = modUUID,
            tabName = tabName,
        }, true)
    end

    return tab
end

---@param modUUID string
---@param tabName string|nil Display name; required only when the tab does not exist yet
---@param callback fun(tab: ExtuiTabItem)|nil
---@param skipDisclaimer? boolean
---@param tabId? string Blueprint TabId of the target tab
---@return ExtuiTabItem|nil
function RightPane:InsertTab(modUUID, tabName, callback, skipDisclaimer, tabId)
    local tab = self:CreateTab(modUUID, tabName, tabId)
    if not tab then return nil end

    local resolvedTabName = tab.UserData.tabName or tabName

    if callback then
        tab.UserData.Callback = callback
        local mod = Ext.Mod.GetMod(modUUID)
        local modName = (mod and mod.Info and mod.Info.Name) or modUUID
        local modAuthor = (mod and mod.Info and mod.Info.Author) or modName
        -- Expects an error thrown by a tab callback; the handler logs it so the UI keeps running.
        xpcall(function()
            callback(tab)
        end, function(err)
            local traceback = debug.traceback("", 2)
            MCMError(
                0,
                "Callback failed for mod %s: %s\nPlease contact %s about this issue.",
                modName,
                err .. traceback,
                modAuthor
            )
        end)
        IMGUIHelpers:ApplyCustomTabStyles(tab)
        ModEventManager:Emit(EventChannels.MCM_MOD_TAB_ADDED, {
            modUUID = modUUID,
            tabName = resolvedTabName,
            skipDisclaimer = skipDisclaimer,
        })
    end
    return tab
end

-- Set visible groups and update header detach/reattach buttons based on the current mod.
---@param modUUID string
function RightPane:SetVisibleGroup(modUUID)
    -- Update visibility for all content groups
    for uuid, group in pairs(self.contentGroups) do
        -- Skip visibility update for detached groups
        if not self.detachedWindows[uuid] then
            -- Only make the requested mod visible
            group.Visible = (uuid == modUUID)

            -- Debug info
            MCMDebug(LOG_LEVEL_VERBOSE, "Setting visibility for mod %s to %s", uuid, group.Visible)
        else
            MCMDebug(LOG_LEVEL_VERBOSE, "Skipping visibility update for detached mod %s", uuid)
        end
    end

    -- Update current mod reference
    if self.contentGroups[modUUID] then
        self.currentMod = {
            group = self.contentGroups[modUUID],
            modUUID = modUUID,
        }

        -- Use HeaderActions to update detach/reattach buttons based on current mod
        HeaderActionsInstance:UpdateDetachButtons(modUUID)
        -- Also refresh keybinding indicator for the newly selected mod
        HeaderActionsInstance:UpdateKeybindingIndicator(modUUID)
    end
end

-- Get the display name for a mod or special page
local function getDisplayName(identifier)
    -- Handle special cases
    if identifier == ClientGlobals.MCM_HOTKEYS then return "Hotkeys" end

    if identifier == ClientGlobals.MCM_PROFILES then return "Profiles" end
    -- For regular mods, get the mod name
    local mod = Ext.Mod.GetMod(identifier)
    if mod then return mod.Info.Name end
    -- Fallback
    return identifier
end

--- Create an empty detached window with the MCM font.
---@param name string
---@return ExtuiWindow
local function createDetachedWindow(name)
    local detachedWindow = Ext.IMGUI.NewWindow(name)
    local minSize = Ext.IMGUI.GetViewportSize()
    detachedWindow:SetStyle(
        "WindowMinSize",
        minSize[1] / DETACHED_WINDOW_SIZE_DIVISOR,
        minSize[2] / DETACHED_WINDOW_SIZE_DIVISOR
    )
    detachedWindow.Font = Font.WindowName

    return detachedWindow
end

---@param modUUID string
function RightPane:DetachModGroup(modUUID)
    local group = self.contentGroups[modUUID]
    if not group then
        MCMError(0, "Tried to detach non-existent mod group for %s", modUUID)
        return
    end

    if self.detachedWindows[modUUID] then
        MCMError(0, "Mod group %s is already detached.", modUUID)
        return
    end

    -- Hide modNameWidget when detached
    ---@type ModGroupUserData|nil
    local groupUserData = group.UserData
    if groupUserData and groupUserData.modNameWidget then groupUserData.modNameWidget.Visible = false end

    local newWindow = createDetachedWindow(getDisplayName(modUUID))
    ---@type ExtuiTreeParent
    local parent = group.ParentElement --[[@as ExtuiTreeParent]]

    -- Store parent reference and mod UUID in the window's UserData for proper reattachment
    newWindow.UserData = {
        originalParent = parent,
        modUUID = modUUID,
        originalHandle = group.Handle, -- Store the original handle for verification
    }

    MCMDebug(1, "Detaching mod group %s with handle %s", modUUID, group.Handle)
    parent:DetachChild(group)
    newWindow:AttachChild(group)
    -- A group of a non-selected mod is hidden, and SetVisibleGroup skips detached groups
    group.Visible = true
    self.detachedWindows[modUUID] = newWindow
    newWindow.Closeable = true
    local treeWindow = newWindow --[[@as RightPaneDetachedWindow]]
    treeWindow.OnClose = function()
        self:ReattachModGroup(modUUID)
    end

    -- Update button visibility through HeaderActions
    HeaderActionsInstance:UpdateDetachButtons(modUUID)

    DualPane:Expand()
end

-- Reattach the mod content group from its detached window back to the parent.
---@param modUUID string
function RightPane:ReattachModGroup(modUUID)
    local group = self.contentGroups[modUUID]
    if not group then
        MCMError(0, "Tried to reattach non-existent mod group for %s", modUUID)
        return
    end

    local detachedWin = self.detachedWindows[modUUID]
    if not detachedWin then
        MCMWarn(0, "Mod group %s is not detached.", modUUID)
        return
    end

    -- Show modNameWidget when reattached
    ---@type ModGroupUserData|nil
    local groupUserData = group.UserData
    if groupUserData and groupUserData.modNameWidget then groupUserData.modNameWidget.Visible = true end

    local tabBar = nil

    -- Find the tab bar before detachment to preserve reference
    if #group.Children > 0 then
        for _, child in ipairs(group.Children) do
            ---@type ExtuiStyledRenderable
            local styledChild = child
            if styledChild.IDContext and styledChild.IDContext:sub(TAB_BAR_ID_SUFFIX_LENGTH) == TAB_BAR_ID_SUFFIX then
                tabBar = child
                break
            end
        end
    end

    MCMDebug(1, "Reattaching mod group %s with handle %s", modUUID, group.Handle)

    -- Get the correct parent to reattach to
    local targetParent = self.parent
    ---@type DetachedWindowUserData|nil
    local detachedUserData = detachedWin.UserData
    local originalParent = detachedUserData and detachedUserData.originalParent
    if originalParent then targetParent = originalParent end

    -- Store children count before detaching
    local childrenBefore = #group.Children
    MCMDebug(1, "Children before detach: %s, tabBar: %s", childrenBefore, tabBar ~= nil)

    -- Detach from window and reattach to original parent
    detachedWin:DetachChild(group)
    targetParent:AttachChild(group)

    -- Check if children were preserved
    local childrenAfter = #group.Children
    MCMDebug(1, "Children after reattach: %s", childrenAfter)

    -- Make sure the group visibility is set correctly based on current mod
    group.Visible = (modUUID == self.currentMod.modUUID)

    -- Destroy the detached window and clean up references
    detachedWin:Destroy()
    self.detachedWindows[modUUID] = nil

    -- Update button visibility through HeaderActions
    HeaderActionsInstance:UpdateDetachButtons(modUUID)
end

--- Checks if the currently active mod's content is detached.
--- @return boolean true if the current mod is detached, false otherwise.
function RightPane:IsCurrentModDetached()
    if self.currentMod.modUUID then return self.detachedWindows[self.currentMod.modUUID] ~= nil end
    return false
end

-- Update header buttons visibility based on detachment state
-- Legacy function, use HeaderActions:UpdateDetachButtons instead
function RightPane:UpdateDetachButtons()
    if self.currentMod.modUUID then HeaderActionsInstance:UpdateDetachButtons(self.currentMod.modUUID) end
end
