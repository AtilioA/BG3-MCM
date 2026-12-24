Noesis = {}

-- MCM button press tracker: this many presses inside the window open MCM.
local BUTTON_PRESS_LIMIT = 4
local BUTTON_PRESS_WINDOW_MS = 5000
local BUTTON_PRESS_MESSAGE_REVERT_MS = 15000

MCM_BUTTON_HANDLE_ORIGINAL_CONTENT = Ext.Loca.GetTranslatedString("h8e2c39a3f3c040aebfb9ad10339dd4ff89f7")

Ext.UI.RegisterType("MCMButtonDC", { CustomEvent = { Type = "Command" } })

--- Thanks Norbyte for these!
---@param element NoesisVisual|nil
---@param name string
---@return NoesisVisual|nil
local function findNoesisElementByName(element, name)
    if not element then return nil end

    if element:GetProperty("Name") == name then return element end

    for i = 1, element.VisualChildrenCount do
        local foundElement = findNoesisElementByName(element:VisualChild(i), name)
        if foundElement then return foundElement end
    end

    return nil
end

-- TODO: move this to a separate file
---@type boolean
local isMessageUpdated = false
--- Updates the MCM button message and reverts it after a delay.
---@param newMessage string
---@param revertTime integer
local function updateButtonMessage(newMessage, revertTime)
    if isMessageUpdated then return end
    isMessageUpdated = true

    Ext.Loca.UpdateTranslatedString("h8e2c39a3f3c040aebfb9ad10339dd4ff89f7", newMessage)
    -- Revert to original message after revertTime
    Ext.Timer.WaitFor(revertTime, function()
        Ext.Loca.UpdateTranslatedString("h8e2c39a3f3c040aebfb9ad10339dd4ff89f7", MCM_BUTTON_HANDLE_ORIGINAL_CONTENT)
        isMessageUpdated = false
    end)
end

-- REFACTOR: remove hasServer
---@param hasServer boolean
---@return function
local function createMCMButtonPressTracker(hasServer)
    local pressCount = 0

    local function resetPressCount()
        pressCount = 0
    end

    return function()
        pressCount = pressCount + 1
        if pressCount == 1 then Ext.Timer.WaitFor(BUTTON_PRESS_WINDOW_MS, resetPressCount) end
        if pressCount > BUTTON_PRESS_LIMIT then
            MCMWarn(
                0,
                "Trying to open MCM window. If you don't see it, please see the troubleshooting steps in the mod description."
            )
            updateButtonMessage(
                Ext.Loca.GetTranslatedString("h354808a337024c99b6149d5d1b11934bd36e"),
                BUTTON_PRESS_MESSAGE_REVERT_MS
            )
            if hasServer then NetChannels.MCM_CLIENT_SHOW_TROUBLESHOOTING_NOTIFICATION:SendToServer({}) end
        else
            MCMPrint(
                1,
                "Opening MCM window. If you don't see it, please see the troubleshooting steps in the mod description."
            )
        end
    end
end

-- MCM button per menu widget; MCM injects the buttons via its XAML overrides.
local GAME_MENU_BUTTON = { name = "MCMButton", hideSetting = "hide_game_menu_mcm_button", hasServer = true }
local MAIN_MENU_BUTTON = { name = "MCMMainMenuButton", hideSetting = "hide_main_menu_mcm_button", hasServer = false }
local MCM_BUTTONS = {
    GameMenu = GAME_MENU_BUTTON,
    GameMenu_c = GAME_MENU_BUTTON,
    MainMenu = MAIN_MENU_BUTTON,
    MainMenu_c = MAIN_MENU_BUTTON,
}
---@type boolean
local isBindScheduled = false
---@type boolean
local isSubscribing = false
---@type NoesisFrameworkElement|nil
local subscribedRoot = nil
-- Tracks widgets bound in this Lua VM generation so surviving widgets rebind after a client reset.
---@type table<string, boolean>
local boundWidgets = {}

local MARGIN_LEFT = 1
local MARGIN_TOP = 2
local MARGIN_BOTTOM = 4
local MAIN_MENU_BUTTONS_VISIBLE_MARGIN = { Left = 458, Bottom = 280 }
local MAIN_MENU_BUTTONS_HIDDEN_MARGIN = { Left = 480, Bottom = 380 }
-- Negative top margin larger than CurrentGameInfo collapses its StackPanel desired height to 0.
local CURRENT_GAME_INFO_OVERLAY_TOP_MARGIN = -600

---@class NoesisMenuWidget : NoesisVisual
---@field Name string

---@class NoesisChildContainer : NoesisBaseComponent
---@field ChildrenCount integer
---@field Child fun(self: NoesisChildContainer, index: integer): NoesisMenuWidget

--- Calls fn(widget, button, buttonConfig) for each MCM button in the open menu widgets. Run inside Ext.UI.Defer.
---@param fn fun(widget: NoesisMenuWidget, button: NoesisVisual, buttonConfig: { name: string, hideSetting: string, hasServer: boolean })
local function forEachMCMButton(fn)
    -- bg3-lint: allow BG3-NOESIS-DEFER -- every caller runs inside an Ext.UI.Defer callback (bindMCMButtons)
    local root = Ext.UI.GetRoot()
    local contentRoot = root and root:Find("ContentRoot")
    if not contentRoot then return end
    ---@cast contentRoot NoesisChildContainer
    for i = 1, contentRoot.ChildrenCount do
        local widget = contentRoot:Child(i)
        ---@type { name: string, hideSetting: string, hasServer: boolean }|nil
        local buttonConfig = MCM_BUTTONS[widget.Name]
        local button = buttonConfig and findNoesisElementByName(widget, buttonConfig.name)
        if button and buttonConfig then fn(widget, button, buttonConfig) end
    end
end

---@param button NoesisVisual
---@param isHidden boolean
local function setButtonHidden(button, isHidden)
    local visibility = "Visible"
    if isHidden then visibility = "Collapsed" end
    button:SetProperty("Visibility", visibility)
end

--- Floats CurrentGameInfo upward with zero StackPanel height when a mod wraps MainButtons in a top-aligned container.
---@param mainButtons NoesisVisual
local function floatCurrentGameInfo(mainButtons)
    local info = findNoesisElementByName(mainButtons, "CurrentGameInfo")
    if not info then return end
    ---@type number[]|nil
    local margin = info:GetProperty("Margin")
    if not margin or type(margin) ~= "table" then return end
    if margin[MARGIN_TOP] ~= CURRENT_GAME_INFO_OVERLAY_TOP_MARGIN then
        margin[MARGIN_TOP] = CURRENT_GAME_INFO_OVERLAY_TOP_MARGIN
        info:SetProperty("Margin", margin)
    end
    info:SetProperty("VerticalAlignment", "Bottom")
    info:SetProperty("IsHitTestVisible", false)
end

--- Applies MCM's main menu layout fixes at runtime for vanilla MainMenuGrid and top-anchored third-party layouts. For compatibility.
---@param widget NoesisMenuWidget
---@param isHidden boolean
local function syncMainMenuLayout(widget, isHidden)
    local mainButtons = findNoesisElementByName(widget, "MainButtons")
    if not mainButtons then return end
    local parent = mainButtons.VisualParent
    if not parent then return end

    if parent:GetProperty("Name") == "MainMenuGrid" then
        ---@type number[]|nil
        local margin = mainButtons:GetProperty("Margin")
        if not margin or type(margin) ~= "table" then return end
        local target = MAIN_MENU_BUTTONS_VISIBLE_MARGIN
        if isHidden then target = MAIN_MENU_BUTTONS_HIDDEN_MARGIN end
        if margin[MARGIN_LEFT] == target.Left and margin[MARGIN_BOTTOM] == target.Bottom then return end
        margin[MARGIN_LEFT] = target.Left
        margin[MARGIN_BOTTOM] = target.Bottom
        mainButtons:SetProperty("Margin", margin)
        return
    end

    if mainButtons:GetProperty("VerticalAlignment") ~= "Bottom" then floatCurrentGameInfo(mainButtons) end
end

--- Binds each MCM button that does not have MCM's DataContext yet and syncs its visibility.
local function bindMCMButtons()
    isBindScheduled = false
    forEachMCMButton(function(widget, button, buttonConfig)
        local widgetName = widget.Name
        local isHidden = MCM.Get(buttonConfig.hideSetting) == true
        setButtonHidden(button, isHidden)
        if widgetName == "MainMenu" then syncMainMenuLayout(widget, isHidden) end
        if boundWidgets[widgetName] and button.DataContext and button.DataContext.Type == "se::MCMButtonDC" then
            return
        end

        local ctx = Ext.UI.Instantiate("se::MCMButtonDC")
        if not ctx then return end
        local onButtonPress = createMCMButtonPressTracker(buttonConfig.hasServer)
        ctx.CustomEvent:SetHandler(function()
            onButtonPress()
            IMGUIAPI:ToggleMCMWindow(false)
        end)
        button.DataContext = ctx
        boundWidgets[widgetName] = true
        MCMDebug(1, "Bound MCM button in %s", widgetName)
    end)
end

--- Event sources have no name and expire before the next Defer, so each burst schedules one lookup pass.
local function scheduleBind()
    if isBindScheduled then return end
    isBindScheduled = true
    Ext.UI.Defer(bindMCMButtons)
end

--- Calls Noesis.ListenForMCMButtons when the subscribed UI root unloads (e.g. KBM/gamepad mode switch).
---@param sender NoesisBaseComponent
---@param args { Source: NoesisBaseComponent }|nil
local function onRootUnloaded(sender, args)
    if not subscribedRoot or sender ~= subscribedRoot or (args and args.Source ~= sender) then return end
    subscribedRoot = nil
    boundWidgets = {}
    Noesis.ListenForMCMButtons()
end

--- Binds MCM's main menu and game menu buttons whenever their menu opens, however it was opened.
--- Noesis access outside Ext.UI.Defer can crash, hence the Defer.
--- Do not call at script load; a subscription made during LoadModule receives no LSElementAttached events.
function Noesis.ListenForMCMButtons()
    scheduleBind()
    if isSubscribing then return end
    isSubscribing = true
    local function subscribeWhenRootIsReady()
        local root = Ext.UI.GetRoot()
        if not root then
            Ext.UI.Defer(subscribeWhenRootIsReady)
            return
        end
        isSubscribing = false
        if root ~= subscribedRoot then
            root:Subscribe("LSElementAttached", scheduleBind)
            root:Subscribe("Unloaded", onRootUnloaded)
            subscribedRoot = root
        end
        bindMCMButtons()
    end
    Ext.UI.Defer(subscribeWhenRootIsReady)
end

ModEventManager:Subscribe(EventChannels.MCM_INTERNAL_SETTING_SAVED, function(payload)
    ---@type string
    local settingId = payload.settingId
    if
        payload.modUUID ~= ModuleUUID
        or (settingId ~= GAME_MENU_BUTTON.hideSetting and settingId ~= MAIN_MENU_BUTTON.hideSetting)
    then
        return
    end
    scheduleBind()
end)

MCMAPI.ConfigsLoaded:Subscribe(function(loaded)
    if loaded then scheduleBind() end
end)

ModEventManager:Subscribe(EventChannels.MCM_PROFILE_ACTIVATED, function()
    scheduleBind()
end)
