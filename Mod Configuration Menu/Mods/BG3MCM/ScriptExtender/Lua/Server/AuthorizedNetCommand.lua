-- Authorized NetCommand interface
---@class AuthorizedNetCommand : NetCommand
---@field callback function
---@field new fun(self: AuthorizedNetCommand, callback: function): AuthorizedNetCommand
---@field IsUserAuthorized fun(self: AuthorizedNetCommand, userId: integer): boolean
---@field execute fun(self: AuthorizedNetCommand, data: table, peerId: number): table
AuthorizedNetCommand = setmetatable({}, { __index = NetCommand })
AuthorizedNetCommand.__index = AuthorizedNetCommand

--- Creates a new AuthorizedCommand instance.
---@param callback function The callback function to be executed.
---@return AuthorizedNetCommand The new AuthorizedNetCommand instance.
function AuthorizedNetCommand:new(callback)
    local cmd = setmetatable(NetCommand:new(callback), self)
    ---@cast cmd AuthorizedNetCommand
    return cmd
end

--- Checks if the user is authorized to execute the command.
---@param userId integer The user ID.
---@return boolean True if the user is authorized, false otherwise.
function AuthorizedNetCommand:IsUserAuthorized(userId)
    local onlyAllowHost = MCMAPI:GetSettingValue("host-only_mode", ModuleUUID)

    if not onlyAllowHost then
        MCMDebug(2, "Host-only mode is disabled. All users, including guests, are authorized to send requests.")
        return true
    end

    local isHost = MCMUtils:IsUserHost(userId)
    if isHost then
        if MCMPrinter:IsEnabled("debug", 2) then
            MCMDebug(2, "Host user %s is authorized to send requests.", Osi.GetUserName(userId))
        end
        return true
    end

    return false
end

--- Executes the command if the user is authorized.
---@param data table The parsed data payload from the request.
---@param peerId number The peer ID of the user.
---@return table The response with { success = boolean, data = any, error = string? }
function AuthorizedNetCommand:execute(data, peerId)
    ---@type integer
    local userId = MCMUtils:PeerToUserID(peerId)
    if not self:IsUserAuthorized(userId) then
        MCMWarn(
            0,
            "Unauthorized user %s tried to send a request. Only the host can send requests in host-only mode.",
            Osi.GetUserName(userId)
        )
        return { success = false, error = "Unauthorized: Only host can perform this action in host-only mode." }
    else
        ---@type table<string, any>
        local result = self.callback(data, userId)

        -- Ensure standard response format
        if type(result) == "table" and result.success ~= nil then
            return result
        else
            return { success = true, data = result }
        end
    end
end

return AuthorizedNetCommand
