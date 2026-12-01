---@class DialogService
---@field cache table<string, MessageBox>
DialogService = {
    cache = {},
}

---Show or re-open a confirmation dialog
---@param modUUID string
---@param key string context key for caching
---@param parentGroup ExtuiTreeParent|table
---@param title string
---@param message string
---@param onOk function
---@param onCancel function
---@return MessageBox MessageBox instance
function DialogService:Confirm(modUUID, key, parentGroup, title, message, onOk, onCancel)
    local id = modUUID .. "_" .. key
    ---@type MessageBox|nil
    local box = self.cache[id]
    if not box then
        box = MessageBox:Create(
            title or Ext.Loca.GetTranslatedString("h652b98e111884533a0ec00fd94ecc386f717") or "Confirm",
            message or "",
            MessageBoxMode.OkCancel,
            modUUID,
            key
        )
        box:SetOkCallback(onOk):SetCancelCallback(onCancel)
        self.cache[id] = box
    end
    box:Show(parentGroup)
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
