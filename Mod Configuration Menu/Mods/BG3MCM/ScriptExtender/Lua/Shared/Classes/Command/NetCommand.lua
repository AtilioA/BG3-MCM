--- @class NetCommand
--- @field callback fun(data: table, peerId: integer): table|nil
--- @field __index table
--- @field new fun(self: NetCommand, callback: function): NetCommand
--- @field execute fun(self: NetCommand, data: table, peerId: any): table
--- Represents a (net) command that can be executed.
--- Modernized for NetChannel API - uses SetRequestHandler pattern
NetCommand = {}
NetCommand.__index = NetCommand

--- Creates a new NetCommand instance.
--- @param callback function The callback function to be executed when the command is executed.
--- @return NetCommand
function NetCommand:new(callback)
    local cmd = setmetatable({}, self)
    ---@cast cmd NetCommand
    cmd.callback = callback
    return cmd
end

--- Executes the command.
--- Modernized signature for NetChannel: receives parsed data directly
--- @param data table The parsed data payload from the request.
--- @param peerId any The peer ID of the command.
--- @return table The response with { success = boolean, data = any, error = string? }
function NetCommand:execute(data, peerId)
    local result = self.callback(data, peerId)

    -- Ensure standard response format
    if type(result) == "table" and result.success ~= nil then
        return result
    else
        return { success = true, data = result }
    end
end

return NetCommand
