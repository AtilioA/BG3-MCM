-- Server-only operations extend the shared MCMUtils table.

-- The host's user ID, derived from the host peer ID
local HOST_USER_ID = 65537

--- Returns whether the user is the host.
--- @param userId integer The user ID to check.
--- @return boolean
function MCMUtils:IsUserHost(userId)
    if userId == HOST_USER_ID then return true end

    local character = self.GetUserCharacter(userId)
    if Osi.GetHostCharacter() == character then return true end

    return false
end

--- Play a sound effect on the host character (don't know if this works for multiplayer, would probably require getting the player character)
--- @param userid integer
--- @param id GUIDSTRING
function MCMUtils:PlaySound(userid, id)
    local character = self.GetUserCharacter(userid) or Osi.GetHostCharacter()
    if character == nil then return end

    Osi.PlayEffect(character, id)
    Osi.PlaySound(character, id)
    Osi.PlaySoundResource(character, id)
end

return MCMUtils
