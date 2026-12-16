---@alias MessageBoxMode "ok"|"okcancel"|"yesno"|"yesnocancel"
---@type { Ok: MessageBoxMode, OkCancel: MessageBoxMode, YesNo: MessageBoxMode, YesNoCancel: MessageBoxMode }
MessageBoxMode = {
    Ok = "ok",
    OkCancel = "okcancel",
    YesNo = "yesno",
    YesNoCancel = "yesnocancel",
}

---@class MessageBox
---@field Title string The title of the message box
---@field Message string The message to display
---@field Mode MessageBoxMode The mode of the message box (determines which buttons are shown)
---@field PopupDialog ExtuiPopup? The IMGUI popup group
---@field PopupGeneration integer Counts created popups, so an old button cannot close a replacement
---@field OkCallback function|nil Callback function for the OK button
---@field CancelCallback function|nil Callback function for the Cancel button
---@field YesCallback function|nil Callback function for the Yes button
---@field NoCallback function|nil Callback function for the No button
---@field OkLabel string|nil The text for the OK button
---@field CancelLabel string|nil The text for the Cancel button
---@field YesLabel string|nil The text for the Yes button
---@field NoLabel string|nil The text for the No button
---@field ModUUID string|nil The UUID of the mod that owns this message box (for context ID generation)
---@field ContextId string|nil A custom context ID for this message box
---@field Create fun(self: MessageBox, title: string, message: string, mode: MessageBoxMode, modUUID: string|nil, contextId: string|nil): MessageBox
---@field SetOkCallback fun(self: MessageBox, callback: function): MessageBox
---@field SetCancelCallback fun(self: MessageBox, callback: function): MessageBox
---@field SetYesCallback fun(self: MessageBox, callback: function): MessageBox
---@field SetNoCallback fun(self: MessageBox, callback: function): MessageBox
---@field SetOkLabel fun(self: MessageBox, label: string): MessageBox
---@field SetCancelLabel fun(self: MessageBox, label: string): MessageBox
---@field SetYesLabel fun(self: MessageBox, label: string): MessageBox
---@field SetNoLabel fun(self: MessageBox, label: string): MessageBox
---@field Show fun(self: MessageBox, parentGroup: any|nil): MessageBox|nil
---@field AddOkButton fun(self: MessageBox): ExtuiButton
---@field AddCancelButton fun(self: MessageBox): ExtuiButton
---@field AddYesButton fun(self: MessageBox): ExtuiButton
---@field AddNoButton fun(self: MessageBox): ExtuiButton
---@field Close fun(self: MessageBox)
MessageBox = {}

-- Largest side of the popup; the message text wraps inside it.
local POPUP_MAX_SIZE = 600
-- Gap between the controls of the popup.
local POPUP_ITEM_SPACING_X = 8
local POPUP_ITEM_SPACING_Y = 6
-- Space above the button row.
local BUTTONS_TOP_SPACING = 5
-- Upper bound of the random part of a generated context ID.
local CONTEXT_ID_RANDOM_MAX = 1000000
-- Text and button colours: white title, dimmed message, olive OK button.
local TITLE_TEXT_COLOR = { 255, 255, 255, 1 }
local MESSAGE_TEXT_COLOR = { 200, 200, 200, 0.9 }
local OK_BUTTON_COLOR = { 117, 140, 74, 0.33 }

---Creates a click handler that runs a response, then closes the popup that owns the button
---@param box MessageBox
---@param callbackField string The MessageBox field that holds the response callback
---@return function
local function CreateResponseHandler(box, callbackField)
    local generation = box.PopupGeneration
    return function()
        ---@type function|nil
        local callback = box[callbackField]
        if callback then callback() end
        -- The callback may have shown a replacement popup, which must stay open
        local currentGeneration = box.PopupGeneration
        if currentGeneration == generation then box:Close() end
    end
end

---Creates a new MessageBox instance
---@param title string The title of the message box
---@param message string The message to display
---@param mode MessageBoxMode The mode of the message box (determines which buttons are shown)
---@param modUUID string|nil The UUID of the mod that owns this message box
---@param contextId string|nil A custom context ID for this message box
---@return MessageBox
function MessageBox:Create(title, message, mode, modUUID, contextId)
    local instance = {
        Title = title or Ext.Loca.GetTranslatedString("h652b98e111884533a0ec00fd94ecc386f717") or "Confirmation",
        Message = message or "",
        Mode = mode or MessageBoxMode.Ok,
        PopupGroup = nil,
        PopupGeneration = 0,
        OkCallback = nil,
        CancelCallback = nil,
        YesCallback = nil,
        NoCallback = nil,
        OkLabel = nil,
        CancelLabel = nil,
        YesLabel = nil,
        NoLabel = nil,
        ModUUID = modUUID or ModuleUUID,
        ContextId = contextId or ("MessageBox_" .. tostring(math.random(CONTEXT_ID_RANDOM_MAX))),
    }

    setmetatable(instance, { __index = self })
    ---@cast instance MessageBox
    return instance
end

---Sets the callback function for the OK button
---@param callback function The callback function
---@return MessageBox
function MessageBox:SetOkCallback(callback)
    self.OkCallback = callback
    return self
end

---Sets the callback function for the Cancel button
---@param callback function The callback function
---@return MessageBox
function MessageBox:SetCancelCallback(callback)
    self.CancelCallback = callback
    return self
end

---Sets the callback function for the Yes button
---@param callback function The callback function
---@return MessageBox
function MessageBox:SetYesCallback(callback)
    self.YesCallback = callback
    return self
end

---Sets the callback function for the No button
---@param callback function The callback function
---@return MessageBox
function MessageBox:SetNoCallback(callback)
    self.NoCallback = callback
    return self
end

---@param label string The text for the OK button
---@return MessageBox
function MessageBox:SetOkLabel(label)
    if not label or label == "" then return self end
    self.OkLabel = label
    return self
end

---@param label string The text for the Cancel button
---@return MessageBox
function MessageBox:SetCancelLabel(label)
    if not label or label == "" then return self end
    self.CancelLabel = label
    return self
end

---@param label string The text for the Yes button
---@return MessageBox
function MessageBox:SetYesLabel(label)
    if not label or label == "" then return self end
    self.YesLabel = label
    return self
end

---@param label string The text for the No button
---@return MessageBox
function MessageBox:SetNoLabel(label)
    if not label or label == "" then return self end
    self.NoLabel = label
    return self
end

---Shows the message box
---@param parentGroup any|nil The parent IMGUI group to attach the popup to
---@return MessageBox|nil
function MessageBox:Show(parentGroup)
    -- FIXME: If a popup is already shown, destroy it first (not working)
    local previousPopup = self.PopupDialog
    self:Close()

    -- Create the popup group - either attached to a parent or as a standalone popup
    local group = parentGroup
    if not group then
        self.PopupDialog = previousPopup
        MCMError(0, "No parent group provided for MessageBox.")
        return nil
    end

    self.PopupDialog = group:AddPopup(self.ContextId .. "_Popup")
    self.PopupGeneration = self.PopupGeneration + 1
    self.PopupDialog:SetSizeConstraints({ POPUP_MAX_SIZE, POPUP_MAX_SIZE })
    self.PopupDialog:SetStyle("ItemSpacing", POPUP_ITEM_SPACING_X, POPUP_ITEM_SPACING_Y)
    self.PopupDialog.IDContext = self.ModUUID .. "_" .. self.ContextId

    -- Add title text
    local titleText = self.PopupDialog:AddText(self.Title)
    titleText:SetColor("Text", Color.NormalizedRGBA(table.unpack(TITLE_TEXT_COLOR)))
    titleText.TextWrapPos = 0

    -- Add separator
    self.PopupDialog:AddSeparator()

    -- Add message text
    local messageText = self.PopupDialog:AddText(self.Message)
    messageText:SetColor("Text", Color.NormalizedRGBA(table.unpack(MESSAGE_TEXT_COLOR)))
    messageText.TextWrapPos = 0

    self.PopupDialog:AddDummy(0, BUTTONS_TOP_SPACING)

    -- Add buttons based on mode
    if self.Mode == MessageBoxMode.Ok then
        self:AddOkButton()
    elseif self.Mode == MessageBoxMode.OkCancel then
        self:AddOkButton()
        self:AddCancelButton()
    elseif self.Mode == MessageBoxMode.YesNo then
        self:AddYesButton()
        self:AddNoButton()
    elseif self.Mode == MessageBoxMode.YesNoCancel then
        self:AddYesButton()
        self:AddNoButton()
        self:AddCancelButton()
    end

    -- Open the popup
    self.PopupDialog:Open()

    return self
end

---Adds an OK button to the popup
---@return ExtuiButton The button object
function MessageBox:AddOkButton()
    local buttonText = self.OkLabel or Ext.Loca.GetTranslatedString("hf03356ba46684764b32d26ff28d3e709af5a") or "OK"
    local popupDialog = self.PopupDialog
    ---@cast popupDialog ExtuiPopup
    local button = popupDialog:AddButton(buttonText)
    button.IDContext = self.ModUUID .. "_" .. self.ContextId .. "_OkButton"
    button.Size = { -1, 0 }
    button:SetColor("Button", Color.NormalizedRGBA(table.unpack(OK_BUTTON_COLOR)))
    button.OnClick = CreateResponseHandler(self, "OkCallback")
    return button
end

---Adds a Cancel button to the popup
---@return ExtuiButton The button object
function MessageBox:AddCancelButton()
    local buttonText = self.CancelLabel
        or Ext.Loca.GetTranslatedString("he43ef9b250584bc2840b8b291c73e4b53cb4")
        or "Cancel"
    local popupDialog = self.PopupDialog
    ---@cast popupDialog ExtuiPopup
    local button = popupDialog:AddButton(buttonText)
    button.IDContext = self.ModUUID .. "_" .. self.ContextId .. "_CancelButton"
    button.Size = { -1, 0 }
    button.OnClick = CreateResponseHandler(self, "CancelCallback")
    return button
end

---Adds a Yes button to the popup
---@return ExtuiButton The button object
function MessageBox:AddYesButton()
    local buttonText = self.YesLabel or Ext.Loca.GetTranslatedString("ha639028d9ca54b76a72e88059e3d24acd9a7") or "Yes"
    local popupDialog = self.PopupDialog
    ---@cast popupDialog ExtuiPopup
    local button = popupDialog:AddButton(buttonText)
    button.IDContext = self.ModUUID .. "_" .. self.ContextId .. "_YesButton"
    button.Size = { -1, 0 }
    button.OnClick = CreateResponseHandler(self, "YesCallback")
    return button
end

---Adds a No button to the popup
---@return ExtuiButton The button object
function MessageBox:AddNoButton()
    local buttonText = self.NoLabel or Ext.Loca.GetTranslatedString("h2f7a7913be50404cbbdd9878ee774cca2113") or "No"
    local popupDialog = self.PopupDialog
    ---@cast popupDialog ExtuiPopup
    local button = popupDialog:AddButton(buttonText)
    button.IDContext = self.ModUUID .. "_" .. self.ContextId .. "_NoButton"
    button.Size = { -1, 0 }
    button.OnClick = CreateResponseHandler(self, "NoCallback")
    return button
end

---Closes the message box
function MessageBox:Close()
    if self.PopupDialog then
        -- A cached box can outlive its parent, and IMGUI exposes no destroy event, so the handle can be dead.
        -- A failed Destroy keeps the reference, so a later Close can retry.
        xpcall(function()
            self.PopupDialog:Destroy()
            self.PopupDialog = nil
        end, function(_err) end)
    end
end

return MessageBox
