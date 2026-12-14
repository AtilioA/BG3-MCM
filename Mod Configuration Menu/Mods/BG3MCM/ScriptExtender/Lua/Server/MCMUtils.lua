-- Server-only operations extend the shared MCMUtils table.

-- The host's user ID, derived from the host peer ID
local HOST_USER_ID = 65537

--- Returns whether the user is the host.
--- @param userId integer The user ID to check.
--- @return boolean
function MCMUtils:IsUserHost(userId)
    if userId == HOST_USER_ID then return true end

    ---@type string?
    local character = self.GetUserCharacter(userId)
    if character and Osi.GetHostCharacter() == character then return true end

    return false
end

return MCMUtils
