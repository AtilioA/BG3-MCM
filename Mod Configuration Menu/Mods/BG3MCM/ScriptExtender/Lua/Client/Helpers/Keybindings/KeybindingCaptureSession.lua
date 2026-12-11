---@alias KeybindingCaptureDevice "Keyboard"|"Mouse"
---@alias KeybindingCaptureOutcomeKind "binding"|"cancelled"
---@alias KeybindingCaptureState "listening"|"awaiting-release"|"closed"
---@alias KeybindingCaptureReason "selected"|"released"|"escape"|"unsupported-button"|"cancelled"|"destroyed"|"timeout"|"window-closed"|"game-state"|"reset"|"input-reset"

---@class KeybindingCaptureOutcome
---@field kind KeybindingCaptureOutcomeKind
---@field binding? KeybindingKeyboardBinding|KeybindingMouseBinding
---@field reason KeybindingCaptureReason

---@class KeybindingCaptureOptions
---@field OnComplete fun(outcome: KeybindingCaptureOutcome)
---@field OnModifiersChanged? fun(held: string[])

---@class KeybindingCaptureSession
---@field State KeybindingCaptureState
---@field ClaimedInput? { Device: KeybindingCaptureDevice, Input: string|integer }
---@field PendingOutcome? KeybindingCaptureOutcome
---@field Subscriptions table
---@field Window? table
---@field PreviousNoMouseInputs boolean
---@field OnComplete? fun(outcome: KeybindingCaptureOutcome)
---@field OnModifiersChanged? fun(held: string[])
---@field Start fun(options: KeybindingCaptureOptions): KeybindingCaptureSession|nil
---@field IsActive fun(): boolean
---@field ConsumeClaimedRelease fun(device: KeybindingCaptureDevice, input: string|integer, isRelease: boolean): boolean
---@field Reset fun(reason?: KeybindingCaptureReason)
---@field RegisterSubscriptions fun(self: KeybindingCaptureSession)
---@field UnregisterSubscriptions fun(self: KeybindingCaptureSession)
---@field AwaitRelease fun(self: KeybindingCaptureSession, device: KeybindingCaptureDevice, input: string|integer, outcome: KeybindingCaptureOutcome)
---@field NotifyModifiersChanged fun(self: KeybindingCaptureSession)
---@field HandleKeyInput fun(self: KeybindingCaptureSession, e: EclLuaKeyInputEventParams)
---@field HandleMouseInput fun(self: KeybindingCaptureSession, e: EclLuaMouseButtonEventParams)
---@field Close fun(self: KeybindingCaptureSession, reason: KeybindingCaptureReason): boolean
---@field Cancel fun(self: KeybindingCaptureSession, reason?: KeybindingCaptureReason)
KeybindingCaptureSession = {}
KeybindingCaptureSession.__index = KeybindingCaptureSession

---@type KeybindingCaptureDevice
KeybindingCaptureSession.DEVICE_KEYBOARD = "Keyboard"
---@type KeybindingCaptureDevice
KeybindingCaptureSession.DEVICE_MOUSE = "Mouse"

---@type table<string, KeybindingCaptureState>
local CaptureState = { Listening = "listening", AwaitingRelease = "awaiting-release", Closed = "closed" }

---@type table<string, KeybindingCaptureReason>
KeybindingCaptureSession.Reason = {
    Selected = "selected",
    Released = "released",
    Escape = "escape",
    UnsupportedButton = "unsupported-button",
    Cancelled = "cancelled",
    Destroyed = "destroyed",
    Timeout = "timeout",
    WindowClosed = "window-closed",
    GameState = "game-state",
    Reset = "reset",
    InputReset = "input-reset",
}
local Reason = KeybindingCaptureSession.Reason

---@type KeybindingCaptureSession|nil
local activeSession = nil
---@type table<KeybindingCaptureDevice, { Input: string|integer, Expires: number }|nil>
local releaseClaims = { Keyboard = nil, Mouse = nil }
local CAPTURE_TIMEOUT_MS = 10000
local RELEASE_CLAIM_TIMEOUT_MS = 30000

---@param e EclLuaKeyInputEventParams|EclLuaMouseButtonEventParams
local function claimEvent(e)
    e:PreventAction()
    e:StopPropagation()
end

---@param device KeybindingCaptureDevice
---@param input string|integer
local function claimRelease(device, input)
    releaseClaims[device] = {
        Input = input,
        Expires = Ext.Timer.MonotonicTime() + RELEASE_CLAIM_TIMEOUT_MS,
    }
end

---Starts the one active capture session.
---@param options KeybindingCaptureOptions
---@return KeybindingCaptureSession|nil session
function KeybindingCaptureSession.Start(options)
    if activeSession then return nil end
    if type(options) ~= "table" or type(options.OnComplete) ~= "function" then
        error("KeybindingCaptureSession.Start requires an OnComplete callback")
    end

    local session = setmetatable({
        State = CaptureState.Listening,
        Subscriptions = {},
        Window = MCM_WINDOW,
        PreviousNoMouseInputs = MCM_WINDOW and MCM_WINDOW.NoMouseInputs == true or false,
        OnComplete = options.OnComplete,
        OnModifiersChanged = options.OnModifiersChanged,
    }, KeybindingCaptureSession)
    activeSession = session

    if session.Window then session.Window.NoMouseInputs = true end
    session:RegisterSubscriptions()
    return session
end

---Returns whether capture currently owns raw input.
---@return boolean
function KeybindingCaptureSession.IsActive()
    return activeSession ~= nil
end

---Consumes a release retained after capture cleanup.
---@param device KeybindingCaptureDevice
---@param input string|integer
---@param isRelease boolean
---@return boolean claimed
function KeybindingCaptureSession.ConsumeClaimedRelease(device, input, isRelease)
    ---@type { Input: string|integer, Expires: number }|nil
    local claim = releaseClaims[device]
    if claim and Ext.Timer.MonotonicTime() > claim.Expires then
        releaseClaims[device] = nil
        claim = nil
    end
    if not isRelease or not claim or claim.Input ~= input then return false end

    releaseClaims[device] = nil
    return true
end

---Closes active capture and clears retained releases during input lifecycle resets.
---@param reason? KeybindingCaptureReason
function KeybindingCaptureSession.Reset(reason)
    local session = activeSession
    if session then session:Close(reason or Reason.Reset) end
    releaseClaims.Keyboard = nil
    releaseClaims.Mouse = nil
end

---Registers all temporary resources owned by this session.
function KeybindingCaptureSession:RegisterSubscriptions()
    ---@type table<string, integer|nil>
    local subscriptions = self.Subscriptions
    subscriptions.KeyInput = Ext.Events.KeyInput:Subscribe(function(e)
        ---@cast e EclLuaKeyInputEventParams
        self:HandleKeyInput(e)
    end)
    subscriptions.MouseButtonInput = Ext.Events.MouseButtonInput:Subscribe(function(e)
        ---@cast e EclLuaMouseButtonEventParams
        self:HandleMouseInput(e)
    end)
    subscriptions.WindowClosed = ModEventManager:Subscribe(EventChannels.MCM_WINDOW_CLOSED, function()
        self:Close(Reason.WindowClosed)
    end)
    subscriptions.GameStateChanged = Ext.Events.GameStateChanged:Subscribe(function(e)
        if InputCallbackManager.IsInputCleanupGameState(e.ToState) then self:Close(Reason.GameState) end
    end)
    subscriptions.Timeout = Ext.Timer.WaitFor(CAPTURE_TIMEOUT_MS, function()
        subscriptions.Timeout = nil
        self:Close(Reason.Timeout)
    end)
end

---Releases every temporary resource owned by this session.
function KeybindingCaptureSession:UnregisterSubscriptions()
    ---@type table<string, integer|nil>
    local subscriptions = self.Subscriptions
    ---@type integer|nil
    local keyInputSubscription = subscriptions.KeyInput
    if keyInputSubscription then
        Ext.Events.KeyInput:Unsubscribe(keyInputSubscription)
        subscriptions.KeyInput = nil
    end
    ---@type integer|nil
    local mouseButtonSubscription = subscriptions.MouseButtonInput
    if mouseButtonSubscription then
        Ext.Events.MouseButtonInput:Unsubscribe(mouseButtonSubscription)
        subscriptions.MouseButtonInput = nil
    end
    ---@type integer|nil
    local windowClosedSubscription = subscriptions.WindowClosed
    if windowClosedSubscription then
        ModEventManager:Unsubscribe(EventChannels.MCM_WINDOW_CLOSED, windowClosedSubscription)
        subscriptions.WindowClosed = nil
    end
    ---@type integer|nil
    local gameStateSubscription = subscriptions.GameStateChanged
    if gameStateSubscription then
        Ext.Events.GameStateChanged:Unsubscribe(gameStateSubscription)
        subscriptions.GameStateChanged = nil
    end
    ---@type integer|nil
    local timeoutSubscription = subscriptions.Timeout
    if timeoutSubscription then
        Ext.Timer.Cancel(timeoutSubscription)
        subscriptions.Timeout = nil
    end
end

---@param device KeybindingCaptureDevice
---@param input string|integer
---@param outcome KeybindingCaptureOutcome
function KeybindingCaptureSession:AwaitRelease(device, input, outcome)
    self.State = CaptureState.AwaitingRelease
    self.ClaimedInput = { Device = device, Input = input }
    self.PendingOutcome = outcome
    claimRelease(device, input)
end

---Notifies the owner that held modifiers changed while listening.
function KeybindingCaptureSession:NotifyModifiersChanged()
    if self.State ~= CaptureState.Listening then return end
    if self.OnModifiersChanged then self.OnModifiersChanged(InputCallbackManager.GetHeldModifiers()) end
end

---Handles keyboard capture and records one binding or cancellation outcome.
---@param e EclLuaKeyInputEventParams
function KeybindingCaptureSession:HandleKeyInput(e)
    local key = tostring(e.Key):upper()
    local claimed = self.ClaimedInput
    if
        claimed
        and claimed.Device == KeybindingCaptureSession.DEVICE_KEYBOARD
        and e.Event == KeybindingsRegistry.EVENT_KEY_UP
        and key == claimed.Input
    then
        claimEvent(e)
        self:Close(Reason.Released)
        return
    end

    if KeybindingManager.IsActiveModifier(key) then
        if
            (e.Event == KeybindingsRegistry.EVENT_KEY_DOWN or e.Event == KeybindingsRegistry.EVENT_KEY_UP)
            and not e.Repeat
        then
            self:NotifyModifiersChanged()
        end
        return
    end

    if self.State ~= CaptureState.Listening or e.Event ~= KeybindingsRegistry.EVENT_KEY_DOWN or e.Repeat then return end

    claimEvent(e)
    if key == "ESCAPE" then
        self:AwaitRelease(KeybindingCaptureSession.DEVICE_KEYBOARD, key, { kind = "cancelled", reason = Reason.Escape })
        return
    end

    ---@type KeybindingKeyboardBinding
    local binding
    if key == "BACKSPACE" then
        binding = { Key = "", ModifierKeys = {} }
    else
        binding = { Key = key, ModifierKeys = InputCallbackManager.GetHeldModifiers() }
    end
    self:AwaitRelease(
        KeybindingCaptureSession.DEVICE_KEYBOARD,
        key,
        { kind = "binding", binding = binding, reason = Reason.Selected }
    )
end

---Handles mouse capture and records one binding outcome.
---@param e EclLuaMouseButtonEventParams
function KeybindingCaptureSession:HandleMouseInput(e)
    local claimed = self.ClaimedInput
    if
        claimed
        and claimed.Device == KeybindingCaptureSession.DEVICE_MOUSE
        and not e.Pressed
        and e.Button == claimed.Input
    then
        claimEvent(e)
        self:Close(Reason.Released)
        return
    end
    if self.State ~= CaptureState.Listening or not e.Pressed then return end

    -- Unsupported buttons bind to nothing. Claim both edges so the click never reaches the game.
    if e.Button < KeybindingManager.MOUSE_BUTTON_MIN or e.Button > KeybindingManager.MOUSE_BUTTON_MAX then
        claimEvent(e)
        self:AwaitRelease(
            KeybindingCaptureSession.DEVICE_MOUSE,
            e.Button,
            { kind = "cancelled", reason = Reason.UnsupportedButton }
        )
        return
    end

    claimEvent(e)
    self:AwaitRelease(KeybindingCaptureSession.DEVICE_MOUSE, e.Button, {
        kind = "binding",
        binding = { Button = e.Button, ModifierKeys = InputCallbackManager.GetHeldModifiers() },
        reason = Reason.Selected,
    })
end

---Close the session and report one outcome.
---@param reason KeybindingCaptureReason
---@return boolean closed
function KeybindingCaptureSession:Close(reason)
    if self.State == CaptureState.Closed then return false end
    self.State = CaptureState.Closed
    self:UnregisterSubscriptions()
    if self.Window then self.Window.NoMouseInputs = self.PreviousNoMouseInputs end
    if activeSession == self then activeSession = nil end

    local outcome = self.PendingOutcome or { kind = "cancelled", reason = reason }
    ---@cast outcome KeybindingCaptureOutcome
    if outcome.reason == Reason.Selected then outcome.reason = reason end
    self.ClaimedInput = nil
    self.PendingOutcome = nil
    self.Window = nil
    local onComplete = self.OnComplete
    self.OnComplete = nil
    if onComplete then onComplete(outcome) end
    return true
end

---Cancels capture through the same cleanup path.
---@param reason? KeybindingCaptureReason
function KeybindingCaptureSession:Cancel(reason)
    self:Close(reason or Reason.Cancelled)
end

return KeybindingCaptureSession
