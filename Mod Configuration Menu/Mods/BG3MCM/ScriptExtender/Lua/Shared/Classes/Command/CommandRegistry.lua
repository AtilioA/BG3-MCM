-- Command registry, used to register and execute commands
---@class CommandRegistry
---@field commands table<string, (table|function)?>
---@field new fun(self: CommandRegistry): CommandRegistry
---@field register fun(self: CommandRegistry, channel: string, command: table|function)
---@field execute fun(self: CommandRegistry, channel: string, payload: table, peerId?: integer)
CommandRegistry = {}
CommandRegistry.__index = CommandRegistry

---@return CommandRegistry
function CommandRegistry:new()
    local registry = _MetaClass.New(self, {})
    registry.commands = {}
    return registry
end

---@param channel string
---@param command table|function
function CommandRegistry:register(channel, command)
    self.commands[channel] = command
end

---@param channel string
---@param payload table
---@param peerId? integer
function CommandRegistry:execute(channel, payload, peerId)
    local command = self.commands[channel]
    if command then command:execute(channel, payload, peerId) end
end

return CommandRegistry
