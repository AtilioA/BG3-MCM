local function updateLoca()
    for _, file in ipairs({ "BG3MCM_English.loca" }) do
        local fileName = string.format("Localization/English/%s.xml", file)
        ---@type string|nil
        local contents

        -- Catches other LoadFile IO errors; a missing file returns nil. The error is dropped, see the disabled log below.
        local success, _err = pcall(function()
            contents = Ext.IO.LoadFile(fileName, "data")
        end)

        if not success then
            -- MCMWarn(2, "Error loading loca file: " .. err)
            return
        end

        if not contents then
            -- MCMWarn(1, "Failed to load loca file: " .. fileName)
            return
        end

        for line in string.gmatch(contents, "([^\r\n]+)\r*\n") do
            ---@type string|nil, string|nil
            local handle, value = string.match(line, '<content contentuid="(%w+)".->(.+)</content>')
            if handle ~= nil and value ~= nil then
                value = (
                    value:gsub("&%a+;", {
                        ["&lt;"] = "<",
                        ["&gt;"] = ">",
                        ["&amp;"] = "&",
                        ["&quot;"] = '"',
                        ["&apos;"] = "'",
                    }) --[[@as string]]
                )
                if Ext.Loca.GetTranslatedString(handle) ~= value then Ext.Loca.UpdateTranslatedString(handle, value) end
            end
        end
    end
end

if Ext.Debug.IsDeveloperMode() then updateLoca() end

---Ext.Require files at the path
---@param path string
---@param files string[]
function RequireFiles(path, files)
    for _, file in pairs(files) do
        Ext.Require(string.format("%s%s.lua", path, file))
    end
end

-- Import NotiFramework for both server and clients
RequireFiles("NotiFramework/", {
    "_Init",
})

RequireFiles("Lib/reactivex/", { "_init" })

RequireFiles("Shared/", {
    "Types",
    "MetaClass",
    "Helpers/_Init",
    "Classes/_Init",
    "Tests/TestConstants",
    "DribbleSpec/_Init",
    "DynamicSettings/_Init",
})

local mcmMod = Ext.Mod.GetMod(ModuleUUID)
local MODVERSION = mcmMod and mcmMod.Info and mcmMod.Info.ModVersion
if MODVERSION == nil then
    MCMWarn(0, "Volitio's Baldur's Gate 3 Mod Configuration Menu loaded (version unknown)")
else
    -- Remove the last element (build/revision number) from the MODVERSION table
    table.remove(MODVERSION)

    local versionNumber = table.concat(MODVERSION, ".")
    local SEVersionNumber = Ext.Utils.Version()
    MCMPrint(
        0,
        "Volitio's Baldur's Gate 3 Mod Configuration Menu version %s loaded (SE version %s)",
        versionNumber,
        SEVersionNumber
    )
end

MCMAPI = MCMAPI:New({})
if Config:getCfg().DEBUG.level > 2 then
    -- Add debug wrapper to BG3MCM (very useful for logging writes and reads)
    MCMAPI = _MetaClass._Debug(MCMAPI)
end

-- Unfortunately needed since postponing this will cause problems with mods that need to use the API during script initialization
MCMAPI:LoadConfigs()
BlueprintCache:ApplyMCMSettings()
