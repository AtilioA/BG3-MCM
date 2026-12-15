---@class LoadOrderHealthCheck
---@field NPAKMWarned boolean
LoadOrderHealthCheck = _Class:Create("LoadOrderHealthCheck", nil, {
    NPAKMWarned = false,
})

-- Upper bounds for the randomized example notification options
local EXAMPLE_DURATION_MAX_SEC = 10
local EXAMPLE_COUNTDOWN_MAX_SEC = 7

-- Evaluates mod conflicts and shows notifications for any issues found.
function LoadOrderHealthCheck.WarnAboutModConflicts()
    local issues = ConflictCheck.EvaluateLoadOrderConflicts() or {}
    for _, issue in ipairs(issues) do
        local conflictTitle = VCString:InterpolateLocalizedMessage(
            "h0acfde6fg6f34g4904g8526g6f1e1c0865e3",
            issue.modName,
            issue.conflictName
        )
        NotificationManager:CreateIMGUINotification({
            id = issue.id,
            severity = issue.severity,
            title = conflictTitle,
            message = issue.resultMessage,
            options = { dontShowAgainButton = true },
            modUUID = ModuleUUID,
        })
    end
end

-- Checks if a compatibility warning for "No Press Any Key Menu" should be shown.
function LoadOrderHealthCheck.ShouldWarnAboutNPAKM()
    local NoPressAnyKeyMenuUUID = "2bae5aa8-bf6a-d196-069c-4269f71d22a3"
    local NoPressAnyKeyMenuMCMUUID = "eb263453-0cc2-4f0c-2375-f4e0f60e8a12"
    local NoPressAnyKeyMenuPTSDUUID = "8c417ab1-195a-2c2a-abbf-70a2da9166da"

    if Ext.Mod.IsModLoaded(NoPressAnyKeyMenuUUID) or Ext.Mod.IsModLoaded(NoPressAnyKeyMenuPTSDUUID) then return true end

    -- Also double-check with the MCM-specific version, in case it's loaded instead.
    if Ext.Mod.IsModLoaded(NoPressAnyKeyMenuMCMUUID) then return false end
end

-- Creates a notification for missing NPAKM compatibility patch.
function LoadOrderHealthCheck:CreateNPAKMIMGUIWarning()
    if not self.NPAKMWarned then
        local id = "NPAKM_MCM_Compatibility_Patch_Missing"
        NotificationManager:CreateIMGUINotification({
            id = id,
            severity = "error",
            title = VCString:InterpolateLocalizedMessage("h0967f545c53f4796bd25d550fe05e234c1ga"),
            message = VCString:InterpolateLocalizedMessage("h41e2dbf1773848eca2001fde456cca4d0156"),
            options = {},
            modUUID = ModuleUUID,
        })
        self.NPAKMWarned = true
    end
end

-- Checks whether to warn about NPAKM and, if so, creates an IMGUI notification and logs a warning.
function LoadOrderHealthCheck:WarnAboutNPAKM()
    if not self.ShouldWarnAboutNPAKM() then return end

    self:CreateNPAKMIMGUIWarning()
    MCMWarn(
        0,
        "You're using 'No Press Any Key Menu' without the compatibility patch for MCM. "
            .. "Please replace it with the patched version available at its mod page."
    )
end

-- Evaluates load order dependencies (via DependencyCheck) and shows notifications for any issues.
function LoadOrderHealthCheck.WarnAboutLoadOrderDependencies()
    local issues = DependencyCheck.EvaluateLoadOrderDependencies()
    for _, issue in ipairs(issues) do
        local dependencyIssueTitle = VCString:InterpolateLocalizedMessage(
            "he1d69e96b7e44957b6d9373635ef69100180",
            issue.modName,
            issue.dependencyName
        )
        NotificationManager:CreateIMGUINotification({
            id = issue.id,
            severity = issue.severity,
            title = dependencyIssueTitle,
            message = issue.resultMessage,
            options = { dontShowAgainButton = true },
            modUUID = ModuleUUID,
        })

        MCMWarn(0, issue.resultMessage)
    end
end

-- Scans for mods with a "null" UUID (00000000-0000-0000-0000-000000000000) and warns the user.
function LoadOrderHealthCheck.WarnAboutInvalidUUIDs()
    ---@type Module[]
    local invalidMods = {}
    local modManager = Ext.Mod.GetModManager()
    if not modManager then return invalidMods end

    invalidMods = InvalidMods.GetInvalidModsFromLoadOrder(modManager)

    -- Show a notification for each invalid mod found
    for _, mod in ipairs(invalidMods) do
        local invalidModVersion = table.concat(mod.Info.ModVersion, ".")
        local modName = mod.Info.Name or "Unknown"
        local title =
            VCString:InterpolateLocalizedMessage("h5a5567961e334edab3671aaf24c2cabfafef", modName, invalidModVersion)
        local message = VCString:InterpolateLocalizedMessage(
            "h7b007dd3e4cb4a978d05af7938aa3a5bf14g",
            modName,
            mod.Info.ModuleUUID or mod.Info.ModuleUUIDString
        )

        NotificationManager:CreateIMGUINotification({
            id = "InvalidUUID_" .. modName,
            severity = "error",
            title = title,
            message = message,
            options = { dontShowAgainButton = true },
            modUUID = ModuleUUID,
        })

        MCMWarn(0, message)
    end
end

-- Example function that creates one notification of each severity level.
function LoadOrderHealthCheck.CreateNotificationForEachLevel()
    -- Info
    local infoId = "MCM_Dependency_Info"
    local infoOptions = {
        dontShowAgainButton = (math.random(0, 1) == 1),
        dontShowAgainButtonCountdownInSec = math.random(2, EXAMPLE_COUNTDOWN_MAX_SEC),
        buttons = {
            ["More Info"] = function()
                NotificationManager:CreateIMGUINotification({
                    id = "Info_More_Info",
                    severity = "info",
                    title = "More Info",
                    message = "Here is more information about the notification.",
                    options = {},
                    modUUID = ModuleUUID,
                })
            end,
            ["View Details"] = function()
                NotificationManager:CreateIMGUINotification({
                    id = "Success_View_Details",
                    severity = "success",
                    title = "Details",
                    message = "Here are the details of the success notification.",
                    options = {},
                    modUUID = ModuleUUID,
                })
            end,
        },
    }
    NotificationManager:CreateIMGUINotification({
        id = infoId,
        severity = "info",
        title = "Information",
        message = "This is an informational notification.",
        options = infoOptions,
        modUUID = ModuleUUID,
    })

    -- Success
    local successId = "MCM_Dependency_Success"
    local successOptions = {
        duration = math.random(2, EXAMPLE_DURATION_MAX_SEC),
        dontShowAgainButton = (math.random(0, 1) == 1),
        dontShowAgainButtonCountdownInSec = math.random(2, EXAMPLE_COUNTDOWN_MAX_SEC),
    }
    NotificationManager:CreateIMGUINotification({
        id = successId,
        severity = "success",
        title = "Success",
        message = "This is a success notification.",
        options = successOptions,
        modUUID = ModuleUUID,
    })

    -- Warning
    local warningId = "MCM_Dependency_Warning"
    local warningOptions = {
        duration = math.random(2, EXAMPLE_DURATION_MAX_SEC),
        dontShowAgainButton = (math.random(0, 1) == 1),
        dontShowAgainButtonCountdownInSec = math.random(2, EXAMPLE_COUNTDOWN_MAX_SEC),
        buttons = {
            ["Take Action"] = function()
                NotificationManager:CreateIMGUINotification({
                    id = "Warning_Take_Action",
                    severity = "warning",
                    title = "Action Required",
                    message = "Please take action regarding this warning.",
                    options = {},
                    modUUID = ModuleUUID,
                })
            end,
        },
    }
    NotificationManager:CreateIMGUINotification({
        id = warningId,
        severity = "warning",
        title = "Warning",
        message = "This is a warning notification.",
        options = warningOptions,
        modUUID = ModuleUUID,
    })

    -- Error
    local errorId = "MCM_Dependency_Error"
    local errorOptions = {
        duration = math.random(2, EXAMPLE_DURATION_MAX_SEC),
        dontShowAgainButton = true,
        dontShowAgainButtonCountdownInSec = math.random(2, EXAMPLE_COUNTDOWN_MAX_SEC),
        buttons = {
            ["Retry"] = function()
                MCMDebug(1, "Retrying the operation related to the error.")
            end,
        },
    }
    NotificationManager:CreateIMGUINotification({
        id = errorId,
        severity = "error",
        title = "Error",
        message = "This is an error notification.",
        options = errorOptions,
        modUUID = ModuleUUID,
    })
end

function LoadOrderHealthCheck.WarnAboutMCMPrecedence()
    local mcmUUID = ModuleUUID
    local violations = MCMPrecedenceCheck.GetPrecedenceViolations()
    for _, uuid in ipairs(violations) do
        local modInfo = assert(Ext.Mod.GetMod(uuid)).Info
        local title = VCString:InterpolateLocalizedMessage("hbb05ad5f055141f5846365e1d6175ae74fb4", modInfo.Name, false)
        local message = VCString:InterpolateLocalizedMessage(
            "h695e89a6bc5e4064b183454101463d0e3g4e",
            modInfo.Name,
            modInfo.Name,
            false
        )
        NotificationManager:CreateIMGUINotification({
            id = "MCM_PRECEDENCE_WARNING_" .. uuid,
            severity = "warning",
            title = title,
            message = message,
            options = { dontShowAgainButton = true },
            modUUID = mcmUUID,
        })
        MCMWarn(0, message)
    end
end

return LoadOrderHealthCheck
