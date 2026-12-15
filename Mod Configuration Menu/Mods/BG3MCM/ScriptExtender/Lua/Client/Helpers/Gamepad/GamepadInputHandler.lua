-- Handles gamepad input for MCM navigation
-- TODO: delegate to dualpane

---@class GamepadInputHandler
---@field __index GamepadInputHandler
---@field New fun(): GamepadInputHandler
---@field RegisterGamepadHandlers fun()
---@field HandleGamepadInput fun(e: EclLuaControllerButtonEventParams)
---@field HandleBackButton fun(e: EclLuaControllerButtonEventParams)
---@field GetCurrentModTabBar fun(): ExtuiTabBar|nil
---@field GetActiveTabIndex fun(tabBar: GamepadTabBar|ExtuiTabBar|nil): integer|nil, GamepadTabItem|ExtuiStyledRenderable|nil
---@field NavigateToTab fun(tabBar: GamepadTabBar|ExtuiTabBar|nil, newIndex: integer): boolean
---@field HandleLeftShoulder fun(e: EclLuaControllerButtonEventParams)
---@field HandleRightShoulder fun(e: EclLuaControllerButtonEventParams)
GamepadInputHandler = _Class:Create("GamepadInputHandler", nil, {})
GamepadInputHandler.__index = GamepadInputHandler

--- Creates a gamepad input handler and registers its handlers.
--- @return GamepadInputHandler
function GamepadInputHandler.New()
    local handler = setmetatable({}, GamepadInputHandler)
    GamepadInputHandler.RegisterGamepadHandlers()
    return handler
end

--- Subscribes to controller button input for MCM navigation.
function GamepadInputHandler.RegisterGamepadHandlers()
    Ext.Events.ControllerButtonInput:Subscribe(function(e)
        ---@cast e EclLuaControllerButtonEventParams
        if not IMGUIAPI:IsMCMWindowOpen() then return end

        if e.Event == KeybindingsRegistry.EVENT_KEY_DOWN and e.Pressed then
            GamepadInputHandler.HandleGamepadInput(e)
        end
    end)
end

--- Routes a controller button press to the matching handler.
--- @param e EclLuaControllerButtonEventParams
function GamepadInputHandler.HandleGamepadInput(e)
    -- Handle Back button to toggle sidebar
    if e.Button == "Back" then
        GamepadInputHandler.HandleBackButton(e)
        return
    end

    -- Handle shoulder buttons for tab navigation
    if e.Button == "LeftShoulder" then
        GamepadInputHandler.HandleLeftShoulder(e)
        return
    end

    if e.Button == "RightShoulder" then
        GamepadInputHandler.HandleRightShoulder(e)
        return
    end
end

--- Toggles the sidebar on Back button.
--- @param e EclLuaControllerButtonEventParams
function GamepadInputHandler.HandleBackButton(e)
    e:PreventAction()

    DualPane:ToggleSidebar()
    MCMDebug(2, "Gamepad: Toggled sidebar with Back button")
end

--- Returns the current mod's tab bar, if any.
--- @return ExtuiTabBar|nil
function GamepadInputHandler.GetCurrentModTabBar()
    local currentMod = DualPane.rightPane.currentMod
    if not currentMod.modUUID then return nil end

    return DualPane.rightPane:GetModTabBar(currentMod.modUUID)
end

---@class GamepadTabItem
---@field SetSelected boolean
---@field StatusFlags? string[]
---@field OnActivate? fun()

---@class GamepadTabBar
---@field Children GamepadTabItem[]?

---@param tabBar GamepadTabBar|ExtuiTabBar|nil
---@return integer|nil, GamepadTabItem|ExtuiStyledRenderable|nil
function GamepadInputHandler.GetActiveTabIndex(tabBar)
    -- FIXME: not working with subtab restoration

    if not tabBar or not tabBar.Children then return nil, nil end

    for index, tab in ipairs(tabBar.Children) do
        if tab.SetSelected == true then return index, tab end
    end

    return nil, nil
end

---@param tabBar GamepadTabBar|ExtuiTabBar|nil
---@param newIndex integer
---@return boolean
function GamepadInputHandler.NavigateToTab(tabBar, newIndex)
    if not tabBar or not tabBar.Children or newIndex < 1 or newIndex > #tabBar.Children then return false end

    local targetTab = tabBar.Children[newIndex]
    if not targetTab then return false end

    -- Deselect all tabs first
    for _, tab in ipairs(tabBar.Children) do
        tab.SetSelected = false
    end

    -- Select the target tab
    targetTab.SetSelected = true

    -- Set focus on the tab (IMGUI object doesn't have that method)
    -- if targetTab.SetFocus then
    -- targetTab:SetFocus()
    targetTab.StatusFlags = { "Focused" }

    -- Trigger the tab's OnActivate callback if it exists
    if targetTab.OnActivate then targetTab.OnActivate() end

    MCMDebug(2, "Gamepad: Navigated to tab index %s", newIndex)
    return true
end

--- Navigates to the previous tab on LeftShoulder.
--- @param e EclLuaControllerButtonEventParams
function GamepadInputHandler.HandleLeftShoulder(e)
    e:PreventAction()

    local tabBar = GamepadInputHandler.GetCurrentModTabBar()
    if not tabBar then
        MCMDebug(2, "Gamepad: No tab bar found for current mod")
        return
    end

    local currentIndex, _ = GamepadInputHandler.GetActiveTabIndex(tabBar)
    if not currentIndex then
        -- No tab selected, select the first one
        GamepadInputHandler.NavigateToTab(tabBar, 1)
        return
    end

    -- Navigate to previous tab (wrap around to end if at first tab)
    local newIndex = currentIndex - 1
    if newIndex < 1 then newIndex = #tabBar.Children end

    GamepadInputHandler.NavigateToTab(tabBar, newIndex)
end

--- Navigates to the next tab on RightShoulder.
--- @param e EclLuaControllerButtonEventParams
function GamepadInputHandler.HandleRightShoulder(e)
    e:PreventAction()

    local tabBar = GamepadInputHandler.GetCurrentModTabBar()
    if not tabBar then
        MCMDebug(2, "Gamepad: No tab bar found for current mod")
        return
    end

    local currentIndex, _ = GamepadInputHandler.GetActiveTabIndex(tabBar)
    if not currentIndex then
        -- No tab selected, select the first one
        GamepadInputHandler.NavigateToTab(tabBar, 1)
        return
    end

    -- Navigate to next tab (wrap around to start if at last tab)
    local newIndex = currentIndex + 1
    if newIndex > #tabBar.Children then newIndex = 1 end

    GamepadInputHandler.NavigateToTab(tabBar, newIndex)
end

-- Initialize the gamepad input handler
GamepadHandler = GamepadInputHandler.New()

return GamepadHandler
