InvalidMods = {}

local NULL_UUID = "00000000-0000-0000-0000-000000000000"

--- Check whether a UUID is the null UUID.
---@param modUUID string
---@return boolean
function InvalidMods.IsModInvalid(modUUID)
    return modUUID == NULL_UUID
end

--- Returns a list of mods that have a null UUID (00000000-0000-0000-0000-000000000000)
---@param modManagerInstance ModManager
---@return Module[] invalidMods
function InvalidMods.GetInvalidModsFromLoadOrder(modManagerInstance)
    local invalidMods = {}
    local availableMods = modManagerInstance.AvailableMods or {}

    for _, mod in ipairs(availableMods) do
        ---@type Module|nil
        local modEntry = mod
        if
            modEntry
            and modEntry.Info
            and (
                InvalidMods.IsModInvalid(modEntry.Info.ModuleUUID)
                or InvalidMods.IsModInvalid(modEntry.Info.ModuleUUIDString)
            )
        then
            table.insert(invalidMods, mod)
        end
    end

    return invalidMods
end

return InvalidMods
