--------------------------------------------
-- DualPaneController (Facade)
-- Manages the dual-pane interface and wires together the left
-- and right panes.
-- It supports adding mod-specific content and menu sections, facilitating a structured presentation of mod configurations.
--------------------------------------------

local SettingsViews = Ext.Require("Client/Components/SettingsViews.lua")

---@alias SidebarAnimation "expand"|"collapse"

---@class DualPaneController
---@field window any
---@field isNarrow boolean? True once the measured width is below the compact breakpoint
---@field collapseOnResizePending boolean? Width-driven collapse deferred by a sidebar hold
---@field collapsedByResize boolean? True while the sidebar is collapsed solely due to a narrow resize
---@field leftPane LeftPane
---@field rightPane RightPane
---@field isCollapsed boolean
---@field isHovered boolean
---@field userHasInteracted boolean
---@field hoverSubscription any
---@field currentAnimationState string|nil
---@field currentAnimation SidebarAnimation|nil
---@field menuScrollChildWindow ExtuiChildWindow
---@field showMain fun()
---@field contentScrollChildWindow ExtuiChildWindow
---@field mainLayoutTable ExtuiTable
---@field menuCell ExtuiTableCell
---@field contentCell ExtuiTableCell
---@field lastExpandedWidth number
---@field animationGeneration number|nil Invalidates superseded width animations
---@field fadeGeneration number|nil Invalidates pending fade callbacks
---@field sidebarHolds table<string, boolean>? Active sidebar hold keys
---@field windowOpacity number Base alpha of the sidebar when fully shown (window_opacity setting)
---@field InsertModTab fun(self: DualPaneController, modUUID: string, tabName: string|nil, callback: fun(tab: ExtuiTabItem)|nil, skipDisclaimer?: boolean, tabId?: string): ExtuiTabItem|nil
---@field CreateTabWithDisclaimer fun(self: DualPaneController, modUUID: string, tabName: string|nil, disclaimerLocaKey: string, tabId?: string): ExtuiTabItem|nil, ExtuiText|nil
---@field SetVisibleFrame fun(self: DualPaneController, modUUID: string, shouldEmitEvent?: boolean)
---@field _shouldSkipCollapseOrFade fun(self: DualPaneController): boolean
---@field HoldSidebar fun(self: DualPaneController, key: string, held: boolean)
---@field _isPointerInSidebar fun(self: DualPaneController): boolean
---@field _afterPointerLeaves fun(self: DualPaneController, onLeft: fun())
---@field _startLeaveCountdown fun(self: DualPaneController)
---@field animateSidebar fun(self: DualPaneController, targetWidth: number, targetAlphaFactor: number, expectedState: SidebarAnimation, onComplete: fun()|nil): nil
---@field SetWindowOpacity fun(self: DualPaneController, opacity: number): nil
---@field setupHoverHandlers fun(self: DualPaneController, targetWindow: unknown, onEnter: unknown, onLeave: unknown)
---@field InitWithWindow fun(self: DualPaneController, window: unknown): DualPaneController
---@field initLayout fun(self: DualPaneController)
---@field NormalizeTabName fun(self: DualPaneController, str: string|nil): string
---@field GenerateTabId fun(self: DualPaneController, modUUID: string, tabName: string|nil): string
---@field AttachHoverListeners fun(self: DualPaneController)
---@field FadeSidebarOutAlpha fun(self: DualPaneController, durationInS: number): nil
---@field CancelAutoCollapse fun(self: DualPaneController)
---@field ScheduleAutoCollapse fun(self: DualPaneController)
---@field Expand fun(self: DualPaneController)
---@field Collapse fun(self: DualPaneController)
---@field ToggleSidebar fun(self: DualPaneController)
---@field OnWindowResize fun(self: DualPaneController)
---@field TryResizeCollapse fun(self: DualPaneController): boolean
---@field CreateModTab fun(self: DualPaneController, modUUID: string, tabName: string|nil, tabId?: string): ExtuiTabItem|nil
---@field FindTab fun(self: DualPaneController, modUUID: string, tabIdentifier: string|nil): ExtuiTabItem|nil
---@field ActivateTab fun(self: DualPaneController, modUUID: string, targetTab: ExtuiTabItem, shouldOpenWindow: boolean|nil)
---@field HandleSidebarStateChange fun(self: DualPaneController, keepSidebarState: unknown)
---@field UnselectTabAfterDelay fun(self: DualPaneController, targetTab: unknown)
---@field OpenModPage fun(self: DualPaneController, modUUID: string, tabIdentifier: string|nil, shouldEmitEvent: boolean|nil, keepSidebarState: boolean|nil, shouldOpenWindow: boolean|nil)
---@field _getContentGroup fun(self: DualPaneController, identifier: string): ExtuiGroup|nil
---@field _findKeybindingsGroup fun(self: DualPaneController, hotkeysGroup: KeybindingsGroupNode|ExtuiGroup|nil): KeybindingsGroupNode|ExtuiStyledRenderable|nil
---@field _computeTargetHeaderId fun(self: DualPaneController, modUUID: string|nil): string|nil
---@field _toggleCollapsingHeaders fun(self: DualPaneController, group: KeybindingsGroupNode|ExtuiGroup|ExtuiStyledRenderable|nil, targetHeaderId: string|nil)
---@field OpenKeybindingsPage fun(self: DualPaneController, modUUID: string|nil)
---@field SwitchVisibleContent fun(self: DualPaneController, _button: unknown, uuid: string)
---@field DoesModPageExist fun(self: DualPaneController, ID: string): boolean
---@field AddMenuSection fun(self: DualPaneController, sectionName: string, pageName: string, identifier: string)
---@field CreateContentGroup fun(self: DualPaneController, identifier: string): ExtuiGroup
---@field AddMenuSectionWithContent fun(self: DualPaneController, sectionName: string, pageName: string, identifier: string): ExtuiGroup
---@field ANIMATION_EXPAND SidebarAnimation
---@field ANIMATION_COLLAPSE SidebarAnimation
---@field __index DualPaneController
DualPaneController = _Class:Create("DualPaneController", nil, {
    window = nil,
    leftPane = nil,
    rightPane = nil,
    isCollapsed = false,
    isHovered = false,
    userHasInteracted = false,
    hoverSubscription = nil,
    currentAnimation = nil,
    menuScrollChildWindow = nil,
    contentScrollChildWindow = nil,
    mainLayoutTable = nil,
    menuCell = nil,
    contentCell = nil,
    lastExpandedWidth = nil,
    windowOpacity = 1,
})
DualPaneController.__index = DualPaneController

---@type SidebarAnimation
DualPaneController.ANIMATION_EXPAND = "expand"
---@type SidebarAnimation
DualPaneController.ANIMATION_COLLAPSE = "collapse"

-- Constants
ICON_TOGGLE_COLLAPSE = "panner_left_d"
ICON_TOGGLE_EXPAND = "ico_menu_h"
ICON_DOCS = "ico_secret_h"
ICON_DETACH = "ico_popup_d"

-- Get proportion of screen size based on working number for 4K
-- TODO: Generate dynamic expanded target when SE adds support for calculating text width
-- Blueprint defaults, used if a setting value is missing or not a number.
local DEFAULT_SIDEBAR_WIDTH = 400
-- BG3SE's default UI scale is viewport height / 1610.
-- Leave about 640 unscaled units to the right of the configured sidebar, plus window padding.
local BASE_UI_HEIGHT = 1610
local MIN_REMAINING_WIDTH = 660
local DEFAULT_ANIMATION_DURATION_MS = 200

-- Blueprint setting is hidden until ExtuiWindow.OnResize lands upstream; missing setting keeps resize collapse enabled.
-- TODO:
---@return boolean
local function IsResizeCollapseEnabled()
    return MCMAPI:GetSettingValue("enable_resize_collapse", ModuleUUID) ~= false
end

-- Blueprint setting is hidden until ExtuiWindow.OnResize lands upstream; missing setting keeps resize reopen disabled.
---@return boolean
local function IsResizeReopenEnabled()
    return MCMAPI:GetSettingValue("enable_resize_reopen", ModuleUUID) == true
end

---@return number
TARGET_WIDTH_EXPANDED = function()
    local width = MCM.Get("sidebar_width")
    if type(width) ~= "number" then return DEFAULT_SIDEBAR_WIDTH end
    return width
end
TARGET_WIDTH_COLLAPSED = 0
HOVER_DELAY_MS = 5000

local SIDEBAR_FADE_END_FACTOR = 0.33
local MILLISECONDS_PER_SECOND = 1000
-- Log level for the diagnostics that explain a skipped collapse or fade.
local LOG_LEVEL_VERBOSE = 3
-- Orange text that marks the disclaimer of a mod tab.
local DISCLAIMER_TEXT_COLOR = { 255, 165, 0, 1 }

--- @type HeaderActions
HeaderActionsInstance = nil --[[@as HeaderActions]]

---@type { TimerScheduler: TimerScheduler }
local RX = {
    TimerScheduler = Ext.Require("Lib/reactivex/schedulers/timerscheduler.lua"),
}

---@return number
function GetAnimationDuration()
    local duration = MCM.Get("animation_duration")
    if type(duration) ~= "number" then return DEFAULT_ANIMATION_DURATION_MS end
    return duration
end

---@return number
local function GetMenuColumnWidth()
    return MCM.Get("sidebar_width") --[[@as number]]
end

-- Helper: Check if collapse or fade should be skipped due to a detached right pane or a held sidebar
---@return boolean
function DualPaneController:_shouldSkipCollapseOrFade()
    return next(self.sidebarHolds or {}) ~= nil or self.rightPane:IsCurrentModDetached()
end

--- Keep the sidebar expanded and opaque while a sidebar interaction, such as a drag or a folder dialog, is active
---@param key string Interaction that holds the sidebar
---@param held boolean
function DualPaneController:HoldSidebar(key, held)
    self.sidebarHolds = self.sidebarHolds or {}
    local wasHeld = self.sidebarHolds[key] == true
    self.sidebarHolds[key] = held or nil
    if wasHeld and not held and self:TryResizeCollapse() then return end
    if held then
        self:CancelAutoCollapse()
        self.menuScrollChildWindow:SetStyle("Alpha", self.windowOpacity)
    elseif wasHeld and not self.isHovered and not self:_shouldSkipCollapseOrFade() then
        self:_afterPointerLeaves(function()
            self:ScheduleAutoCollapse()
            if key == "drag" then
                local generation = self.fadeGeneration
                Ext.Timer.WaitFor(HOVER_DELAY_MS, function()
                    local currentGeneration = self.fadeGeneration
                    if
                        generation == currentGeneration
                        and not self.isHovered
                        and not self:_shouldSkipCollapseOrFade()
                    then
                        self:FadeSidebarOutAlpha(HOVER_DELAY_MS / MILLISECONDS_PER_SECOND)
                    end
                end)
            else
                self:FadeSidebarOutAlpha(HOVER_DELAY_MS / MILLISECONDS_PER_SECOND)
            end
        end)
    end
end

--- Default hover turns false on a click or open popup; HoveredRect stays true until the pointer leaves the sidebar
---@return boolean
function DualPaneController:_isPointerInSidebar()
    ---@type unknown
    local statusFlags = self.menuScrollChildWindow.StatusFlags
    ---@cast statusFlags GuiItemStatusFlags[]
    for _, flag in ipairs(statusFlags) do
        if flag == "HoveredRect" then return true end
    end
    return false
end

--- Keep the sidebar opaque until the pointer is outside it, then run onLeft; sidebar activity cancels the wait
---@param onLeft fun()
function DualPaneController:_afterPointerLeaves(onLeft)
    self:CancelAutoCollapse()
    local generation = self.fadeGeneration
    local function check()
        local currentGeneration = self.fadeGeneration
        if generation ~= currentGeneration then return end
        if self:_isPointerInSidebar() then
            self.menuScrollChildWindow:SetStyle("Alpha", self.windowOpacity)
            Ext.Timer.WaitFor(0, check)
        else
            onLeft()
        end
    end
    check()
end

--- Start the collapse countdown and fade once the pointer has really left the sidebar
function DualPaneController:_startLeaveCountdown()
    self:_afterPointerLeaves(function()
        self:ScheduleAutoCollapse()
        self:FadeSidebarOutAlpha(HOVER_DELAY_MS / MILLISECONDS_PER_SECOND)
    end)
end

-- Helper: Generic animation for sidebar transitions
-- This function animates both the width (of the column) and the alpha (of the menuScrollChildWindow)
-- It stops if the current animation state no longer matches the expected state.
---@param targetWidth number
---@param targetAlphaFactor number Sidebar alpha relative to windowOpacity
---@param expectedState SidebarAnimation
---@param onComplete fun()|nil
---@return nil
function DualPaneController:animateSidebar(targetWidth, targetAlphaFactor, expectedState, onComplete)
    local colDef = assert(self.mainLayoutTable.ColumnDefs[1])
    self.animationGeneration = (self.animationGeneration or 0) + 1
    local generation = self.animationGeneration

    -- Capture starting state
    local startWidth = colDef.Width
    local startAlphaFactor = assert(self.menuScrollChildWindow:GetStyle("Alpha")) / self.windowOpacity
    local startTime = Ext.Timer.MonotonicTime()

    local function step()
        -- Guard: Stop if state changed (user clicked something else)
        local currentGeneration = self.animationGeneration
        if self.currentAnimation ~= expectedState or generation ~= currentGeneration then return end

        local now = Ext.Timer.MonotonicTime()
        local elapsed = now - startTime

        -- Calculate progress (0.0 to 1.0)
        local progress = math.min(elapsed / GetAnimationDuration(), 1.0)

        -- Apply easing
        local t = Animation.EaseOutQuad(progress)

        -- Update width and alpha
        colDef.Width = Animation.Lerp(startWidth, targetWidth, t)

        self.menuScrollChildWindow:SetStyle(
            "Alpha",
            Animation.Lerp(startAlphaFactor, targetAlphaFactor, t) * self.windowOpacity
        )

        if progress < 1.0 then
            -- Schedule next frame (0 delay waits for next tick)
            Ext.Timer.WaitFor(0, step)
        else
            -- Ensure exact final values
            colDef.Width = targetWidth
            self.menuScrollChildWindow:SetStyle("Alpha", targetAlphaFactor * self.windowOpacity)
            if onComplete then onComplete() end
        end
    end

    step()
end

--- Updates pane opacity while preserving the sidebar's current fade or transition progress.
---@param opacity number Validated window_opacity setting (greater than zero)
---@return nil
function DualPaneController:SetWindowOpacity(opacity)
    local alphaFactor = assert(self.menuScrollChildWindow:GetStyle("Alpha")) / self.windowOpacity
    self.windowOpacity = opacity
    self.contentScrollChildWindow:SetStyle("Alpha", opacity)
    self.menuScrollChildWindow:SetStyle("Alpha", alphaFactor * opacity)
end

-- Setup hover event handlers
---@param _self DualPaneController
---@param targetWindow unknown
---@param onEnter unknown
---@param onLeave unknown
function DualPaneController.setupHoverHandlers(_self, targetWindow, onEnter, onLeave)
    targetWindow.OnHoverEnter = onEnter
    targetWindow.OnHoverLeave = onLeave
end

--- Create the controller and panes for the MCM window.
---@param _self DualPaneController
---@param window unknown
---@return DualPaneController
function DualPaneController.InitWithWindow(_self, window)
    local self = setmetatable({}, DualPaneController)
    self.window = window
    self:initLayout()
    self.rightPane = RightPane.New(self.contentScrollChildWindow)
    -- Every close path emits this; OPENED also fires while MCM stays open
    ModEventManager:Subscribe(EventChannels.MCM_WINDOW_CLOSED, function()
        self.leftPane:StartRankingSession()
    end)

    -- Check if we should start collapsed
    local startCollapsed = MCMAPI:GetSettingValue("collapsed_by_default", ModuleUUID) == true
    self.isCollapsed = startCollapsed
    self.isHovered = false
    self.userHasInteracted = false
    self.hoverSubscription = nil
    self.currentAnimation = nil
    self.lastExpandedWidth = GetMenuColumnWidth()

    -- Initialize the UI state based on the collapsed setting
    if startCollapsed then
        self.menuScrollChildWindow.Visible = false
        assert(self.mainLayoutTable.ColumnDefs[1]).Width = TARGET_WIDTH_COLLAPSED
        self.menuScrollChildWindow:SetStyle("Alpha", 0)
    end

    -- Attach hover listeners initially (menu is expanded by default unless collapsed_by_default is true)
    self:AttachHoverListeners()
    -- Older Script Extender builds reject unknown ExtUI properties.
    local resizeSupported, resizeError = pcall(function()
        self.window.OnResize = function()
            self:OnWindowResize()
        end
    end)
    if not resizeSupported and MCMDebug then
        MCMDebug(LOG_LEVEL_VERBOSE, "Sidebar resize notifications unavailable: %s", tostring(resizeError))
    end
    return self
end

function DualPaneController:initLayout()
    self.mainLayoutTable = self.window:AddTable("MainLayout", 2)
    self.mainLayoutTable:AddColumn("Menu", "WidthFixed", GetMenuColumnWidth())
    self.mainLayoutTable:AddColumn("Content", "WidthStretch")

    self.mainLayoutTable:SetStyle("CellPadding", 2)
    local row = self.mainLayoutTable:AddRow()
    local menuCell = row:AddCell()
    local contentCell = row:AddCell()

    local contentWindow = contentCell:AddChildWindow("MainContentScrollChildWindow")

    HeaderActionsInstance = HeaderActions.New(contentWindow)

    self.menuScrollChildWindow = menuCell:AddChildWindow("MenuScrollChildWindow")
    -- Important to set as, by default, the style (alpha) would be unknown when calling GetStyle
    self.menuScrollChildWindow:SetStyle("Alpha", 1)
    ---@type ExtuiChildWindow, fun()
    local menu, showMain = SettingsViews.Attach(self, contentCell, contentWindow)
    self.showMain = showMain
    self.leftPane = LeftPane.New(menu)
    self.contentScrollChildWindow = contentWindow:AddChildWindow("ContentScrollChildWindow")
end

--- Normalize a tab name or ID for matching.
---@param _self DualPaneController
---@param str string|nil
---@return string
function DualPaneController.NormalizeTabName(_self, str)
    if not str or str == "" then return "" end

    return string.lower(str:gsub(" ", "_"))
end

--- Whether a tab matches the identifier by stored ID suffix or stored name.
---@param modUUID string
---@param identifier string|nil
---@param tab ExtuiStyledRenderable
---@return boolean
local function isMatchingTab(modUUID, identifier, tab)
    ---@type { tabId?: string, tabName?: string }|nil
    local userData = tab.UserData
    local storedId = (userData and userData.tabId) or ""
    local normalizedIdentifier = DualPaneController:NormalizeTabName(identifier)
    local normalizedTabIdSuffix = storedId:sub(#modUUID + 2)
    local tabName = (userData and userData.tabName) or ""
    local normalizedStoredName = DualPaneController:NormalizeTabName(tabName)

    return normalizedTabIdSuffix == normalizedIdentifier
        or normalizedStoredName == normalizedIdentifier
        or DualPaneController:NormalizeTabName(storedId):find(normalizedIdentifier, 1, true) ~= nil
end

---@param modUUID string
---@param tabName string|nil
---@return string
function DualPaneController:GenerateTabId(modUUID, tabName)
    return modUUID .. "_" .. self:NormalizeTabName(tabName)
end

-- Attach hover listeners to either the menuScrollChildWindow (if expanded/visible) or the expand button (if collapsed)
function DualPaneController:AttachHoverListeners()
    local enabledHover = MCMAPI:GetSettingValue("enable_hover", ModuleUUID)
    if not enabledHover then return end

    if self.menuScrollChildWindow.Visible then
        self:setupHoverHandlers(self.menuScrollChildWindow, function()
            self.isHovered = true
            self.userHasInteracted = true
            -- Hover enter fires only without an open popup, so no menu row can still be hovered
            self:HoldSidebar("menuRow", false)
            self:CancelAutoCollapse()
            self.menuScrollChildWindow:SetStyle("Alpha", self.windowOpacity)
        end, function()
            local enabledAutoCollapse = MCMAPI:GetSettingValue("enable_auto_collapse", ModuleUUID)
            if not enabledAutoCollapse then return end
            self.isHovered = false
            self:_startLeaveCountdown()
        end)
    else
        self:setupHoverHandlers(HeaderActionsInstance.expandBtn, function()
            local hoverEnabled = MCMAPI:GetSettingValue("enable_hover", ModuleUUID)
            if not hoverEnabled or (self.isNarrow and IsResizeCollapseEnabled()) then return end
            self.isHovered = true
            self.userHasInteracted = true
            self:CancelAutoCollapse()
            self:Expand()
        end, nil)
    end
end

-- Gradually fade the menuScrollChildWindow's alpha to a target value over a given duration (in seconds).
-- Used for auto collapse.
---@param durationInS number
---@return nil
function DualPaneController:FadeSidebarOutAlpha(durationInS)
    local enabledAutoCollapse = MCMAPI:GetSettingValue("enable_auto_collapse", ModuleUUID)
    if not enabledAutoCollapse then return end

    -- Prevent fade out if the right pane content is detached
    if self:_shouldSkipCollapseOrFade() then
        MCMDebug(LOG_LEVEL_VERBOSE, "Right pane is detached, skipping sidebar fade out.")
        self.menuScrollChildWindow:SetStyle("Alpha", self.windowOpacity)
        return
    end

    if self.isHovered or self.currentAnimation then return end

    self.fadeGeneration = (self.fadeGeneration or 0) + 1
    local generation = self.fadeGeneration
    local startAlphaFactor = self.menuScrollChildWindow:GetStyle("Alpha") / self.windowOpacity
    local durationMs = durationInS * MILLISECONDS_PER_SECOND
    local startTime = Ext.Timer.MonotonicTime()

    local function stepFade()
        -- If the user re-enters before fade-out completes, cancel further fade steps.
        local currentGeneration = self.fadeGeneration
        if
            generation ~= currentGeneration
            or self.isHovered
            or self.currentAnimation
            or not MCMAPI:GetSettingValue("enable_auto_collapse", ModuleUUID)
            or self:_shouldSkipCollapseOrFade()
        then
            return
        end

        -- A popup blocks hover enter, so a pointer that returns must be detected here
        if self:_isPointerInSidebar() then
            self:_startLeaveCountdown()
            return
        end

        local now = Ext.Timer.MonotonicTime()
        local elapsed = now - startTime
        local progress = math.min(elapsed / durationMs, 1.0)

        -- Calculate new Alpha
        local currentAlpha = Animation.Lerp(startAlphaFactor, SIDEBAR_FADE_END_FACTOR, progress) * self.windowOpacity
        self.menuScrollChildWindow:SetStyle("Alpha", currentAlpha)

        if progress < 1.0 then
            Ext.Timer.WaitFor(0, stepFade)
        else
            self.menuScrollChildWindow:SetStyle("Alpha", SIDEBAR_FADE_END_FACTOR * self.windowOpacity)
        end
    end

    stepFade()
end

function DualPaneController:CancelAutoCollapse()
    self.fadeGeneration = (self.fadeGeneration or 0) + 1
    if self.hoverSubscription then
        self.hoverSubscription:_unsubscribe()
        self.hoverSubscription = nil
    end
end

-- Schedule auto-collapse after HOVER_DELAY_MS if not hovered and if the user has already interacted
function DualPaneController:ScheduleAutoCollapse()
    local enabledAutoCollapse = MCMAPI:GetSettingValue("enable_auto_collapse", ModuleUUID)
    if not enabledAutoCollapse or not self.userHasInteracted then return end

    -- Prevent auto-collapse if the right pane content is detached
    if self:_shouldSkipCollapseOrFade() then
        MCMDebug(LOG_LEVEL_VERBOSE, "Right pane is detached, skipping auto-collapse.")
        return
    end

    -- If a subscription already exists, cancel it before creating a new one
    self:CancelAutoCollapse()

    local scheduler = RX.TimerScheduler.Create()
    self.hoverSubscription = scheduler:Schedule(function()
        if self.isHovered then return end
        if self:_isPointerInSidebar() then
            self:_startLeaveCountdown()
        else
            self:Collapse()
        end
    end, HOVER_DELAY_MS)
end

-- Expand the sidebar (menu pane) 'asynchronously'
function DualPaneController:Expand()
    self.collapsedByResize = false
    self:CancelAutoCollapse()
    -- Set the current animation to expand. This cancels any ongoing collapse animation.
    self.currentAnimation = DualPaneController.ANIMATION_EXPAND
    HeaderActionsInstance:UpdateToggleButtons(false)
    self.menuScrollChildWindow.Visible = true
    self.menuScrollChildWindow:SetFocus()
    local targetWidth = GetMenuColumnWidth()

    self:animateSidebar(targetWidth, 1, DualPaneController.ANIMATION_EXPAND, function()
        self.isCollapsed = false
        HeaderActionsInstance:UpdateToggleButtons(self.isCollapsed)
        self:AttachHoverListeners()
        self.currentAnimation = nil
        -- self.mainLayoutTable.Resizable = true
    end)
end

function DualPaneController:Collapse()
    if self.sidebarHolds and self.sidebarHolds.settingsSource then return end
    self.collapsedByResize = false
    self:CancelAutoCollapse()
    -- self.mainLayoutTable.Resizable = false

    -- Store the current width before collapsing. Not working since Width is not updating correctly?
    -- self.lastExpandedWidth = self.mainLayoutTable.ColumnDefs[1].Width

    self.currentAnimation = DualPaneController.ANIMATION_COLLAPSE
    HeaderActionsInstance:UpdateToggleButtons(true)
    self:animateSidebar(TARGET_WIDTH_COLLAPSED, 0, DualPaneController.ANIMATION_COLLAPSE, function()
        self.menuScrollChildWindow.Visible = false
        self.isCollapsed = true
        HeaderActionsInstance:UpdateToggleButtons(self.isCollapsed)
        self:AttachHoverListeners()
        self.currentAnimation = nil
    end)
end

--- Collapse once on entering the narrow layout. Reopen on leaving it only when resize reopen is enabled and resize closed it.
function DualPaneController:OnWindowResize()
    if not self.window.Open or not self.window.Visible then return end
    if not IsResizeCollapseEnabled() then
        self.isNarrow = false
        self.collapseOnResizePending = false
        self.collapsedByResize = false
        return
    end
    local width = self.window.LastSize[1] --[[@as number]]
    local viewportHeight = Ext.IMGUI.GetViewportSize()[2]
    if width <= 0 or viewportHeight <= 0 then return end

    local narrow = width < (TARGET_WIDTH_EXPANDED() + MIN_REMAINING_WIDTH) * viewportHeight / BASE_UI_HEIGHT
    if narrow ~= self.isNarrow then
        self.isNarrow = narrow
        self.collapseOnResizePending = narrow
    end
    if not narrow then
        if self.collapsedByResize and IsResizeReopenEnabled() then
            self.collapsedByResize = false
            if self.isCollapsed or self.currentAnimation == DualPaneController.ANIMATION_COLLAPSE then self:Expand() end
        end
        return
    end
    self:TryResizeCollapse()
end

--- Honor existing drag, popup and detached-page guards.
function DualPaneController:TryResizeCollapse()
    if
        not self.collapseOnResizePending
        or not IsResizeCollapseEnabled()
        or not self.window.Open
        or not self.window.Visible
    then
        return false
    end
    if self:_shouldSkipCollapseOrFade() then return false end
    self.collapseOnResizePending = false
    if self.currentAnimation == DualPaneController.ANIMATION_COLLAPSE then return true end
    if not self.isCollapsed or self.currentAnimation == DualPaneController.ANIMATION_EXPAND then
        self:Collapse()
        self.collapsedByResize = true
        return true
    end
    return false
end

-- Toggle the sidebar, canceling any in-progress animation if needed.
function DualPaneController:ToggleSidebar()
    self.collapseOnResizePending = false
    self.collapsedByResize = false
    self.userHasInteracted = true

    -- If we are collapsing (:skull:), cancel and start expanding, vice versa
    if self.currentAnimation == DualPaneController.ANIMATION_COLLAPSE then
        self:Expand()
        return
    elseif self.currentAnimation == DualPaneController.ANIMATION_EXPAND then
        self:Collapse()
        return
    end

    if self.isCollapsed then
        self:Expand()
    else
        self:Collapse()
    end
end

-- Tab management API; delegates to RightPane.
---@param modUUID string The UUID of the mod
---@param tabName string|nil The display name, required only when the tab does not exist yet
---@param tabId? string Blueprint TabId of the target tab
---@return ExtuiTabItem|nil
function DualPaneController:CreateModTab(modUUID, tabName, tabId)
    if MCMClientState then MCMClientState:EnsureModPageRendered(modUUID) end
    return self.rightPane:CreateTab(modUUID, tabName, tabId)
end

---@param modUUID string The UUID of the mod
---@param tabName string|nil The display name, required only when the tab does not exist yet
---@param disclaimerLocaKey string Localization handle for the main-menu disclaimer text
---@param tabId? string Blueprint TabId of the target tab
---@return ExtuiTabItem|nil tab
---@return ExtuiText|nil disclaimerElement
function DualPaneController:CreateTabWithDisclaimer(modUUID, tabName, disclaimerLocaKey, tabId)
    local tab = self:CreateModTab(modUUID, tabName, tabId)
    ---@type ExtuiText|nil
    local disclaimerElement = nil

    if tab then
        local text = Ext.Loca.GetTranslatedString(disclaimerLocaKey)
        text = VCString:ReplaceBrWithNewlines(text)
        disclaimerElement = tab:AddText(text)
        disclaimerElement:SetColor("Text", Color.NormalizedRGBA(table.unpack(DISCLAIMER_TEXT_COLOR)))
        disclaimerElement.TextWrapPos = 0
    end

    return tab, disclaimerElement
end

---@param modUUID string
---@param tabName string|nil Display name; required only when the tab does not exist yet
---@param callback fun(tab: ExtuiTabItem)|nil
---@param skipDisclaimer? boolean
---@param tabId? string Blueprint TabId of the target tab
---@return ExtuiTabItem|nil
function DualPaneController:InsertModTab(modUUID, tabName, callback, skipDisclaimer, tabId)
    if MCMClientState then MCMClientState:EnsureModPageRendered(modUUID) end
    return self.rightPane:InsertTab(modUUID, tabName, callback, skipDisclaimer, tabId)
end

-- Returns whether the mod uses a tabless special page.
---@param modUUID string The UUID of the mod to find the tab in
---@return boolean isSpecialPage Whether the page is rendered without a tab bar (hotkeys, profiles, etc)
local function isTablessSpecialPage(modUUID)
    return modUUID == ClientGlobals.MCM_HOTKEYS or modUUID == ClientGlobals.MCM_PROFILES
end

--- Find a mod tab by identifier, rendering the page first when needed.
---@param modUUID string
---@param tabIdentifier string|nil
---@return ExtuiTabItem|nil
function DualPaneController:FindTab(modUUID, tabIdentifier)
    if modUUID == ClientGlobals.MCM_HOTKEYS then
        KeybindingsUI.EnsurePopulated()
    elseif MCMClientState then
        MCMClientState:EnsureModPageRendered(modUUID)
    end
    local modTabBar = self.rightPane:GetModTabBar(modUUID)
    if not modTabBar then
        if tabIdentifier ~= nil and tabIdentifier ~= "" and not isTablessSpecialPage(modUUID) then
            MCMWarn(1, "Tab bar not found for mod %s", modUUID)
        end
        return nil
    end
    for _, tab in ipairs(modTabBar.Children) do
        if isMatchingTab(modUUID, tabIdentifier, tab) then
            MCMSuccess(1, "Found tab for mod %s", modUUID)
            ---@type ExtuiTabItem
            return tab
        end
    end
    return nil
end

-- Helper to activate a tab and open window if needed
---@param modUUID string The UUID of the mod to activate
---@param targetTab ExtuiTabItem The tab to activate
---@param shouldOpenWindow boolean|nil If true, opens the MCM window
function DualPaneController:ActivateTab(modUUID, targetTab, shouldOpenWindow)
    targetTab.SetSelected = true
    if MCM_WINDOW and MCM_WINDOW.Visible then self.rightPane:FocusModContentChildWindow() end
    ModEventManager:Emit(EventChannels.MCM_MOD_SUBTAB_ACTIVATED, {
        modUUID = modUUID,
        tabName = targetTab.UserData.tabName --[[@as string|nil]],
    }, true)
    if shouldOpenWindow ~= false then IMGUIAPI:OpenMCMWindow(false) end
end

-- Helper to handle sidebar expansion or collapse
function DualPaneController:HandleSidebarStateChange(keepSidebarState)
    if keepSidebarState == true or self:TryResizeCollapse() then return end
    local enableAutoCollapse = MCMAPI:GetSettingValue("enable_auto_collapse", ModuleUUID)
    if enableAutoCollapse == true then
        self:Collapse()
    elseif not (self.isNarrow and IsResizeCollapseEnabled()) then
        self:Expand()
    end
end

-- Helper to avoid select lockdown by unselecting the tab after a few ticks
--- Unselect a tab after a few ticks to avoid select lockdown.
---@param _self DualPaneController
---@param targetTab unknown
function DualPaneController.UnselectTabAfterDelay(_self, targetTab)
    VCTimer:OnTicks(2, function()
        if not targetTab then return end
        targetTab.SetSelected = false
    end)
end

-- Open a specific mod page and optionally a tab
---@param modUUID string The UUID of the mod to open
---@param tabIdentifier string|nil The identifier of the tab to open
---@param shouldEmitEvent boolean|nil If true (default), will emit events; if false, won't emit events
---@param keepSidebarState boolean|nil If true, retains current sidebar state (expanded/collapsed)
---@param shouldOpenWindow boolean|nil If true, opens the MCM window
function DualPaneController:OpenModPage(modUUID, tabIdentifier, shouldEmitEvent, keepSidebarState, shouldOpenWindow)
    if MCMClientState then MCMClientState:EnsureModPageRendered(modUUID) end
    local targetTab = self:FindTab(modUUID, tabIdentifier)
    if targetTab then
        self:ActivateTab(modUUID, targetTab, shouldOpenWindow)
    elseif tabIdentifier then
        MCMWarn(2, "Tab not immediately found for mod %s: %s", modUUID, tabIdentifier)
    end
    self:SetVisibleFrame(modUUID, shouldEmitEvent)

    self:HandleSidebarStateChange(keepSidebarState)
    self:UnselectTabAfterDelay(targetTab)
end

---@param identifier string
---@return ExtuiGroup|nil
function DualPaneController:_getContentGroup(identifier)
    ---@type ExtuiGroup|nil
    return self.rightPane.contentGroups[identifier]
end

---@class KeybindingsGroupNode
---@field IDContext? string
---@field Children? KeybindingsGroupNode[]
---@field SetOpen? fun(self: unknown, open: boolean, cond?: string)
---@field Selected? boolean

---@param _self DualPaneController
---@param hotkeysGroup KeybindingsGroupNode|ExtuiGroup|nil
---@return KeybindingsGroupNode|ExtuiStyledRenderable|nil
function DualPaneController._findKeybindingsGroup(_self, hotkeysGroup)
    if not hotkeysGroup or not hotkeysGroup.Children then return nil end
    for _, child in ipairs(hotkeysGroup.Children) do
        if child.IDContext == "MCM Keybindings" then return child end
    end

    for _, child in ipairs(hotkeysGroup.Children) do
        if child.Children then
            for _, sub in ipairs(child.Children) do
                local idContext = sub.IDContext
                if idContext ~= nil and string.find(idContext, "_CollapsingHeader", 1, true) ~= nil then
                    return child
                end
            end
        end
    end
    return nil
end

--- Collapsing header ID for a mod keybindings section, or nil without a mod.
---@param _self DualPaneController
---@param modUUID string|nil
---@return string|nil
function DualPaneController._computeTargetHeaderId(_self, modUUID)
    if modUUID then return modUUID .. "_CollapsingHeader" end
    return nil
end

---@param _self DualPaneController
---@param group KeybindingsGroupNode|ExtuiGroup|ExtuiStyledRenderable|nil
---@param targetHeaderId string|nil
function DualPaneController._toggleCollapsingHeaders(_self, group, targetHeaderId)
    if not group or not group.Children then return end
    for _, elem in ipairs(group.Children) do
        local idContext = elem.IDContext
        if idContext ~= nil and string.find(idContext, "_CollapsingHeader", 1, true) ~= nil then
            MCMDebug(2, "Found collapsing header: %s", idContext)
            local isTarget = (targetHeaderId ~= nil) and (idContext == targetHeaderId)
            elem:SetOpen(isTarget, "Always")
            elem.Selected = isTarget
        end
    end
end

-- Open the Hotkeys page and focus the collapsing header for a given mod (if provided)
---@param modUUID string|nil Optional mod UUID to focus in the Hotkeys page; defaults to current mod
function DualPaneController:OpenKeybindingsPage(modUUID)
    -- Resolve target mod UUID
    if not modUUID then modUUID = self.rightPane.currentMod.modUUID end

    IMGUIAPI:OpenMCMWindow(false)

    self:OpenModPage(ClientGlobals.MCM_HOTKEYS, nil, false, nil, true)
    KeybindingsUI.EnsurePopulated()

    -- Locate the Hotkeys content group and Keybindings group
    local hotkeysGroup = self:_getContentGroup(ClientGlobals.MCM_HOTKEYS)
    if not hotkeysGroup or not hotkeysGroup.Children then
        MCMDebug(0, "Hotkeys content group not found or has no children; cannot focus collapsing header.")
        return
    end

    local mcmBindingsGroup = self:_findKeybindingsGroup(hotkeysGroup)
    if not mcmBindingsGroup or not mcmBindingsGroup.Children then
        MCMDebug(0, "MCM Keybindings group not found or empty; cannot focus collapsing header.")
        return
    end

    -- Compute target header and toggle the appropriate collapsing header
    local targetHeaderId = self:_computeTargetHeaderId(modUUID)
    if not targetHeaderId then return end
    self:_toggleCollapsingHeaders(mcmBindingsGroup, targetHeaderId)

    -- Respect auto-collapse/expand preferences for the sidebar
    self:HandleSidebarStateChange(nil)
end

-- FIXME: Here or on Mod Uninstaller: not triggering tab callback for some reason even if event is emitted
-- Sets the visible frame for a mod UUID
---@param modUUID string The UUID of the mod to show
---@param shouldEmitEvent boolean|nil If true (default), will emit events; if false, won't emit events (prevents recursive loops)
function DualPaneController:SetVisibleFrame(modUUID, shouldEmitEvent)
    self.showMain()
    if modUUID == ClientGlobals.MCM_HOTKEYS then
        KeybindingsUI.EnsurePopulated()
    elseif MCMClientState then
        MCMClientState:EnsureModPageRendered(modUUID)
    end
    -- Set the visible group in the right pane
    self.leftPane:SetActiveItem(modUUID)
    self.rightPane:SetVisibleGroup(modUUID)

    -- Default to true if not specified
    if shouldEmitEvent == nil then shouldEmitEvent = true end

    if shouldEmitEvent then ModEventManager:Emit(EventChannels.MCM_MOD_TAB_ACTIVATED, { modUUID = modUUID }, true) end

    if MCM_WINDOW and MCM_WINDOW.Visible then self.rightPane:FocusModContentChildWindow() end
end

-- Helper called from LeftPane buttons.
---@param _button unknown
---@param uuid string
function DualPaneController:SwitchVisibleContent(_button, uuid)
    self:SetVisibleFrame(uuid)
    self.leftPane:SetActiveItem(uuid)
end

--- Whether a mod page exists or is pending render.
---@param ID string
---@return boolean
function DualPaneController:DoesModPageExist(ID)
    local modTabBar = self.rightPane:GetModTabBar(ID)
    return modTabBar ~= nil or (MCMClientState ~= nil and MCMClientState:HasPendingModPage(ID))
end

--- Add a new menu section with a separator and button
---@param sectionName string The name of the section to add
---@param pageName string The name of the page
---@param identifier string The unique identifier for this section
function DualPaneController:AddMenuSection(sectionName, pageName, identifier)
    self.leftPane:AddMenuSeparator(sectionName)
    self.leftPane:CreateMenuButton(pageName, nil, identifier)
end

--- Create a content group for a menu section
---@param identifier string The unique identifier for the content group
---@return ExtuiGroup The created content group
function DualPaneController:CreateContentGroup(identifier)
    local contentGroup = self.contentScrollChildWindow:AddGroup(identifier)
    self.rightPane.contentGroups[identifier] = contentGroup
    return contentGroup
end

--- Add a new menu section with associated content group
---@param sectionName string The name of the section to add
---@param pageName string The name of the page
---@param identifier string The unique identifier for this section
---@return ExtuiGroup The created content group
function DualPaneController:AddMenuSectionWithContent(sectionName, pageName, identifier)
    self:AddMenuSection(sectionName, pageName, identifier)
    return self:CreateContentGroup(identifier)
end
