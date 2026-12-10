-- Indefinite duration for notifications
local DEFAULT_DURATION = nil

-- Global registry for all notifications
local notificationRegistry = NotificationRegistry:New()

local DEFAULT_DONT_SHOW_AGAIN_BUTTON = true
local DEFAULT_DONT_SHOW_AGAIN_BUTTON_COUNTDOWN = 5

local FADE_OUT_DURATION = 2
-- 60 FPS; timer intervals must be whole milliseconds
local FRAME_INTERVAL = 16
local ICON_SIZE = 64

local MS_PER_SECOND = 1000
local BUTTON_SPACING = 10
local BUTTON_GROUP_SPACING = 20
local WINDOW_BG_GRAY = 18
local COUNTDOWN_BUTTON_GRAY = 50
local COUNTDOWN_BUTTON_ALPHA = 0.5
local COLOR_CHANNEL_MAX = 255
local DEBUG_LEVEL_DETAIL = 3

---@class NotificationManager : MetaClass
---@field IMGUIwindow ExtuiWindow|nil
---@field id string
---@field notificationSeverity NotificationSeverity
---@field message string
---@field title string
---@field options NotificationOptions
---@field private _alpha number
---@field private _timer number|nil
---@field modUUID string
---@field GetWindows fun(self: NotificationManager): ExtuiWindow[]
---@field GetAvailableNotificationOptions fun(self: NotificationManager): table<string, string>
---@field new fun(self: NotificationManager, spec: NotificationSpec): NotificationManager
---@field InitializeNotificationWindow fun(self: NotificationManager)
---@field CreateCustomButtons fun(self: NotificationManager, buttons: table<string, function>): nil
---@field Destroy fun(self: NotificationManager): nil, nil
---@field HandleDisplayOnceOnly fun(self: NotificationManager): nil
---@field ResetFadeOutTimer fun(self: NotificationManager): nil, nil
---@field StartFadeOutTimer fun(self: NotificationManager): nil
---@field ConfigureWindowStyle fun(self: NotificationManager): nil
---@field CreateMessageGroup fun(self: NotificationManager): nil
---@field CreateDontShowAgainButton fun(self: NotificationManager, countdownTimeInSec: number?): nil
---@field CreateIMGUIDontShowAgainButton fun(self: NotificationManager, countdown: number, label: string): ExtuiButton
---@field SetupDontShowAgainButtonOnClick fun(self: NotificationManager, button: ExtuiButton): nil
---@field StartButtonCountdown fun(self: NotificationManager, button: unknown, countdown: unknown)
---@field CreateIMGUINotification fun(self: NotificationManager, spec: unknown)
---@field InjectNotificationManagerToModTable fun(self: NotificationManager, modUUID: unknown)
---@field CreateNotificationFunctions fun(self: NotificationManager, modUUID: unknown)
NotificationManager = _Class:Create("NotificationManager", nil, {
    IMGUIwindow = nil,
    notificationSeverity = "info",
    message = "",
    title = "Info",
    options = {
        duration = DEFAULT_DURATION,
        dontShowAgainButton = DEFAULT_DONT_SHOW_AGAIN_BUTTON,
        dontShowAgainButtonCountdownInSec = DEFAULT_DONT_SHOW_AGAIN_BUTTON_COUNTDOWN,
        displayOnceOnly = false,
    },
    _alpha = 1.0,
    _timer = nil,
})

--- Returns the live windows created through MCM's notification manager.
---@return ExtuiWindow[]
function NotificationManager:GetWindows()
    return notificationRegistry:GetWindows()
end

--- Returns a table of all possible NotificationOptions fields
--- The keys will be the possible fields from NotificationOptions
---@return table<string, string>
function NotificationManager:GetAvailableNotificationOptions()
    return {
        duration = "integer|nil",
        dontShowAgainButton = "boolean|nil",
        dontShowAgainButtonCountdownInSec = "integer|nil",
        displayOnceOnly = "boolean|nil",
    }
end

---@class NotificationSpec
---@field id string The unique identifier for the notification
---@field severity NotificationSeverity The severity level (info, success, warning, error)
---@field title string The notification title
---@field message string The notification message
---@field options? NotificationOptions Configuration options for the notification
---@field modUUID string The UUID of the mod creating the notification

--- Creates a new warning IMGUIwindow
---@param spec NotificationSpec The notification specification
---@return NotificationManager instance The notification instance created by the manager
function NotificationManager:new(spec)
    -- Preprocess options for validity
    local options = NotificationOptions:PreprocessOptions(spec.options)
    local dontShowAgainButton = options.dontShowAgainButton
    if dontShowAgainButton == nil then dontShowAgainButton = DEFAULT_DONT_SHOW_AGAIN_BUTTON end

    local instance = _MetaClass.New(NotificationManager, {
        id = spec.id,
        notificationSeverity = spec.severity,
        title = spec.title,
        message = spec.message,
        modUUID = spec.modUUID,
        options = {
            duration = options.duration,
            -- This shouldn't even be needed, but this is Lua after all
            dontShowAgainButton = dontShowAgainButton,
            dontShowAgainButtonCountdownInSec = options.dontShowAgainButtonCountdownInSec
                or DEFAULT_DONT_SHOW_AGAIN_BUTTON_COUNTDOWN,
            displayOnceOnly = options.displayOnceOnly,
            buttons = options.buttons,
        },
    })
    instance:InitializeNotificationWindow()
    return instance
end

--- Initializes the notification window and sets up its components
---@return nil
-- bg3-lint: context client -- only CreateIMGUINotification reaches this, after its server return
function NotificationManager:InitializeNotificationWindow()
    self.IMGUIwindow = Ext.IMGUI.NewWindow(self.title)
    self.IMGUIwindow.IDContext = self.modUUID .. self.id
    self:ConfigureWindowStyle()
    self:CreateMessageGroup()
    self:CreateDontShowAgainButton()
    self:CreateCustomButtons(self.options.buttons)

    -- Also missing from the SE IMGUI API
    -- self.IMGUIwindow:OnClose(function()
    --     -- or HandleDisplayOnceOnly?
    --     self:Destroy()
    -- end)

    -- On hover or something like that. Can't be done with current API
    -- self:ResetFadeOutTimer()

    self:StartFadeOutTimer()
end

--- Creates custom buttons from the options, if provided, and assigns their callbacks
---@param buttons table<string, function> The button labels and their callbacks
---@return nil
function NotificationManager:CreateCustomButtons(buttons)
    if not buttons then return end
    if table.isEmpty(buttons) then return end

    local hasDontShowAgainButton = self.options.dontShowAgainButton

    local buttonCallbacksGroup = self.IMGUIwindow:AddGroup("button_callbacks_group")

    if hasDontShowAgainButton then
        buttonCallbacksGroup:AddDummy(0, BUTTON_GROUP_SPACING)
        buttonCallbacksGroup.SameLine = true
    end

    local isFirstButton = true
    for label, callback in pairs(buttons) do
        local button = self.IMGUIwindow:AddButton(label)

        if isFirstButton and not hasDontShowAgainButton then
            buttonCallbacksGroup:AddDummy(0, BUTTON_SPACING)
            button.SameLine = false
        else
            button.SameLine = hasDontShowAgainButton ~= nil
        end

        button.OnClick = function()
            callback()
            -- self:Destroy()
        end
        isFirstButton = false
    end
end

--- Cleans up and destroys the IMGUIwindow, also handling the show once parameter
---@return nil
--- Cleans up and destroys the IMGUIwindow, also handling the show once parameter
---@return nil
function NotificationManager:Destroy()
    -- Remove from registry
    notificationRegistry:Remove(self)

    -- Clean up window if it exists
    if self.IMGUIwindow then
        self.IMGUIwindow.Visible = false
        self.IMGUIwindow:SetCollapsed(true)
        self.IMGUIwindow:Destroy()
        self.IMGUIwindow = nil
    end

    self:HandleDisplayOnceOnly()
end

--- Stores the user preference to not show the notification again, if the option is enabled
---@return nil
function NotificationManager:HandleDisplayOnceOnly()
    if self.options.displayOnceOnly == true then
        NotificationPreferences:StoreUserDontShowPreference(self.modUUID, self.id)
    end
end

--- Resets the fade-out timer and alpha when the notification is activated (unused)
---@return nil
---@return nil
function NotificationManager:ResetFadeOutTimer()
    if not self.IMGUIwindow then return end

    self.IMGUIwindow.Visible = true
    self._alpha = 1.0
    self._timer = Ext.Utils.MonotonicTime()
    self.IMGUIwindow:SetStyle("Alpha", self._alpha)

    self:StartFadeOutTimer()
end

--- Starts the fade-out effect and the auto-close of the notification window
---@return nil
function NotificationManager:StartFadeOutTimer()
    if not self.options or not self.options.duration then return end
    local notificationDuration = self.options.duration
    local fadeStartTime = notificationDuration - FADE_OUT_DURATION

    local startTime = self._timer or Ext.Utils.MonotonicTime()

    local function updateAlpha()
        -- TODO: update title with remaining duration?
        self._timer = Ext.Utils.MonotonicTime()
        local timePassed = (self._timer - startTime) / MS_PER_SECOND

        if timePassed >= fadeStartTime then
            local fadeRatio = (notificationDuration - timePassed) / FADE_OUT_DURATION
            if fadeRatio > 0 then
                self._alpha = fadeRatio
            else
                self._alpha = 0
            end
            if self.IMGUIwindow then self.IMGUIwindow:SetStyle("Alpha", self._alpha) end
        end

        if timePassed >= notificationDuration then
            self:Destroy()
            MCMDebug(1, "Notification window closed after %s seconds.", notificationDuration)
            return true
        end
        return false
    end

    VCTimer:CallWithInterval(updateAlpha, FRAME_INTERVAL, notificationDuration * MS_PER_SECOND)
end

--- Configures the style of the notification window
---@return nil
function NotificationManager:ConfigureWindowStyle()
    self.IMGUIwindow:SetStyle("Alpha", 1.0)
    self.IMGUIwindow:SetColor("WindowBg", Color.NormalizedRGBA(WINDOW_BG_GRAY, WINDOW_BG_GRAY, WINDOW_BG_GRAY, 1))
    self.IMGUIwindow:SetColor("Text", Color.NormalizedRGBA(COLOR_CHANNEL_MAX, COLOR_CHANNEL_MAX, COLOR_CHANNEL_MAX, 1))
    self.IMGUIwindow.AlwaysAutoResize = true
    -- self.IMGUIwindow:SetSize({500, 250})
    self.IMGUIwindow.Closeable = false
    self.IMGUIwindow.Visible = true
    self.IMGUIwindow.Open = true
    self.IMGUIwindow.NoCollapse = true

    self.IMGUIwindow:SetColor("TitleBg", NotificationStyles:GetStyleTitleBg(self.notificationSeverity))
    self.IMGUIwindow:SetColor("TitleBgActive", NotificationStyles:GetStyleTitleBg(self.notificationSeverity))
    self.IMGUIwindow:SetColor("TitleBgCollapsed", NotificationStyles:GetStyleTitleBg(self.notificationSeverity))
end

--- Creates a message group within the notification window
---@return nil
function NotificationManager:CreateMessageGroup()
    local messageGroup = self.IMGUIwindow:AddGroup("message_group")
    local borderColor = NotificationStyles:GetStyleBorderColor(self.notificationSeverity)
    local icon = NotificationStyles:GetStyleIcon(self.notificationSeverity)

    local itemIcon = messageGroup:AddImage(icon, { ICON_SIZE, ICON_SIZE })
    if itemIcon then
        itemIcon.SameLine = true
        itemIcon.Border = borderColor
        itemIcon.IDContext = "WarningIcon"
    end

    local messageText = messageGroup:AddText(self.message)
    messageText:SetColor("Text", borderColor)
    messageText.SameLine = true
    -- messageText.TextWrapPos = 0
end

--- Creates a "Don't show again" button in the notification window
---@param countdownTimeInSec number? Optional countdown time for the button
---@return nil
function NotificationManager:CreateDontShowAgainButton(countdownTimeInSec)
    if self.options.dontShowAgainButton ~= true then return end

    self.IMGUIwindow:AddDummy(0, BUTTON_SPACING)

    local countdown = (countdownTimeInSec or self.options.dontShowAgainButtonCountdownInSec) + 1
    local dontShowAgainButtonLocalizedLabel = Ext.Loca.GetTranslatedString("h8fdf52dfb8b14895a479a2bb6bd2a4af9d4f")
    local dontShowAgainButton = self:CreateIMGUIDontShowAgainButton(countdown, dontShowAgainButtonLocalizedLabel)

    self:SetupDontShowAgainButtonOnClick(dontShowAgainButton)
    self:StartButtonCountdown(dontShowAgainButton, countdown)
end

--- Creates a button for the notification
---@param countdown number The countdown time for the button
---@param label string The label for the button
---@return ExtuiButton button The created button
function NotificationManager:CreateIMGUIDontShowAgainButton(countdown, label)
    local buttonLabel = label
    if countdown then buttonLabel = buttonLabel .. " (" .. countdown .. ")" end

    local button = self.IMGUIwindow:AddButton(buttonLabel)
    button.UserData = button.UserData or {}
    button.UserData.originalColor = button:GetColor("Button")
    button.SameLine = false
    button.Disabled = true
    return button
end

--- Sets up the "Don't show again" button's click behavior
---@param button ExtuiButton The button to set up
---@return nil
function NotificationManager:SetupDontShowAgainButtonOnClick(button)
    button.OnClick = function()
        MCMDebug(1, "Saving user preference to suppress notification: %s.", self.id)
        NotificationPreferences:StoreUserDontShowPreference(self.modUUID, self.id)
        self:Destroy()
    end
end

--- Starts the countdown for the button and updates its label
---@param button ExtuiButton The button to start the countdown on
---@param countdown number|nil The initial countdown time
---@return nil
-- bg3-lint: context client -- countdowns are started only while creating client notification windows
function NotificationManager:StartButtonCountdown(button, countdown)
    if not countdown then return end
    local originalLabel = button.Label
    local localizedLabel = Ext.Loca.GetTranslatedString("h8fdf52dfb8b14895a479a2bb6bd2a4af9d4f")
    ---@param element ExtuiButton The button being counted down
    ---@param remaining number Seconds left
    ---@return boolean
    local function onTick(element, remaining)
        element.Disabled = true
        element:SetColor(
            "Button",
            Color.NormalizedRGBA(
                COUNTDOWN_BUTTON_GRAY,
                COUNTDOWN_BUTTON_GRAY,
                COUNTDOWN_BUTTON_GRAY,
                COUNTDOWN_BUTTON_ALPHA
            )
        )
        element.Label = localizedLabel .. " (" .. remaining .. ")"
        return false
    end
    local function onComplete(element)
        element.Disabled = false
        element.Label = originalLabel
        self.IMGUIwindow.Closeable = true
        element:SetColor("Button", UIStyle.Colors.Button)
    end
    CooldownHelper:StartCooldown(button, countdown, onTick, onComplete)
end

--- Creates a new IMGUI notification or returns an existing one with the same title and message
---@param spec NotificationSpec The notification specification
---@return NotificationManager|nil The created notification or an existing one with matching title/message
-- bg3-lint: allow BG3-MOVABLE -- Shared code notifies on both sides; TODO: send server notifications to clients over a net channel
function NotificationManager:CreateIMGUINotification(spec)
    if Ext.IsServer() then
        -- TODO: Ext.Net.PostMessageToClient
        return nil
    end

    local id = spec.id
    local title = spec.title
    local message = spec.message
    local modUUID = spec.modUUID

    -- Check if we should show this notification based on preferences
    if not NotificationPreferences:ShouldShowNotification(id, modUUID) then return nil end

    -- Check for existing notification with same title but different message
    local existingNotification = notificationRegistry:FindByTitle(title)
    if existingNotification then
        -- If message is different, modify the title with a random number
        if existingNotification.message ~= message then
            title = string.format("%s##%s", title, tostring(Ext.Math.Random()))
            MCMDebug(2, "Notification with same title but different message found. Using modified title: %s", title)
        else
            -- Exact duplicate found, return the existing one
            MCMDebug(
                2,
                "Notification suppressed - exact duplicate found (ID: %s, Title: %s, Message: %s)",
                id,
                title,
                message
            )
            return existingNotification
        end
    end

    -- Create and register new notification
    local newNotification = NotificationManager:new({
        id = id,
        severity = spec.severity,
        title = title,
        message = message,
        options = spec.options,
        modUUID = modUUID,
    })
    if newNotification then
        notificationRegistry:Add(newNotification)
        MCMDebug(
            DEBUG_LEVEL_DETAIL,
            "Created new notification (ID: %s, Title: %s, Active notifications: %d)",
            id,
            title,
            notificationRegistry:Count()
        )
    end

    return newNotification
end

-- bg3-lint: allow BG3-MOVABLE -- mod tables are injected on both sides; TODO: inject on the server once server notifications exist
function NotificationManager:InjectNotificationManagerToModTable(modUUID)
    if Ext.IsServer() then return end
    if modUUID == ModuleUUID then return end

    MCMPrint(2, "Injecting NotificationManager to mod table for modUUID: %s", modUUID)

    ---@type string|nil
    local modTableName = ModUUIDToModTableName[modUUID]
    MCMPrint(2, "Mod table name: %s", modTableName)
    ---@type table|nil
    local modTable = Mods[modTableName]
    if not modTable then
        MCMWarn(2, "Mod table not found for modUUID: %s", modUUID)
        return
    end

    if modTable.NotificationManager then
        MCMPrint(
            1,
            "NotificationManager already exists in mod table for modUUID: %s. Skipping metatable injection.",
            modUUID
        )
        return
    end

    modTable.NotificationManager = self:CreateNotificationFunctions(modUUID)
    modTable.NotificationManager.NotificationOptions = NotificationManager:GetAvailableNotificationOptions()

    MCMSuccess(2, "Successfully injected NotificationManager to mod table for modUUID: %s", modUUID)
end

function NotificationManager:CreateNotificationFunctions(modUUID)
    return {
        --- Displays a warning message to the user
        ---@param id string The unique identifier for the notification
        ---@param title string The title of the warning IMGUIwindow
        ---@param message string The message to display
        ---@param options NotificationOptions The options for the warning
        ---@return nil
        ShowInfo = function(id, title, message, options)
            NotificationManager:CreateIMGUINotification({
                id = id,
                severity = "info",
                title = title,
                message = message,
                options = options,
                modUUID = modUUID,
            })
        end,
        ---@param id string The unique identifier for the notification
        ---@param title string The title of the warning IMGUIwindow
        ---@param message string The message to display
        ---@param options NotificationOptions The options for the warning
        ---@return nil
        ShowSuccess = function(id, title, message, options)
            NotificationManager:CreateIMGUINotification({
                id = id,
                severity = "success",
                title = title,
                message = message,
                options = options,
                modUUID = modUUID,
            })
        end,
        ---@param id string The unique identifier for the notification
        ---@param title string The title of the warning IMGUIwindow
        ---@param message string The message to display
        ---@param options NotificationOptions The options for the warning
        ---@return nil
        ShowWarning = function(id, title, message, options)
            NotificationManager:CreateIMGUINotification({
                id = id,
                severity = "warning",
                title = title,
                message = message,
                options = options,
                modUUID = modUUID,
            })
        end,
        ---@param id string The unique identifier for the notification
        ---@param title string The title of the warning IMGUIwindow
        ---@param message string The message to display
        ---@param options NotificationOptions The options for the warning
        ---@return nil
        ShowError = function(id, title, message, options)
            NotificationManager:CreateIMGUINotification({
                id = id,
                severity = "error",
                title = title,
                message = message,
                options = options,
                modUUID = modUUID,
            })
        end,
    }
end
