---@class DialogService
---@field cache table<string, MessageBox>
---@field Confirm fun(self: DialogService, options: DialogConfirmOptions): MessageBox
---@field Destroy fun(self: DialogService, modUUID: string, key: string)
DialogService = {
    cache = {},
}

---@class DialogConfirmOptions
---@field modUUID string
---@field key string context key for caching
---@field parentGroup ExtuiTreeParent|table
---@field title string|nil
---@field message string|nil
---@field onOk function
---@field onCancel function

---Show or re-open a confirmation dialog
---@param options DialogConfirmOptions
---@return MessageBox MessageBox instance
function DialogService:Confirm(options)
    local id = options.modUUID .. "_" .. options.key
    ---@type MessageBox|nil
    local box = self.cache[id]
    if box then
        box:Show(options.parentGroup)
        return box
    end
    box = MessageBox:Create(
        options.title or Ext.Loca.GetTranslatedString("h652b98e111884533a0ec00fd94ecc386f717") or "Confirm",
        options.message or "",
        MessageBoxMode.OkCancel,
        options.modUUID,
        options.key
    )
    box:SetOkCallback(options.onOk):SetCancelCallback(options.onCancel)
    self.cache[id] = box
    box:Show(options.parentGroup)
    return box
end

---Destroy a confirmation dialog
---@param modUUID string
---@param key string
function DialogService:Destroy(modUUID, key)
    local id = modUUID .. "_" .. key
    ---@type MessageBox|nil
    local box = self.cache[id]
    if box then
        box:Close()
        self.cache[id] = nil
    end
end

return DialogService
