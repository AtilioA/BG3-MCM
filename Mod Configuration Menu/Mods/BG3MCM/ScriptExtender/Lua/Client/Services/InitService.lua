--- Client initialization service responsible for one-time setup and config loading

local LoadOrderHealthCheckToggles = Ext.Require("Shared/Helpers/LoadOrderHealthCheck/LoadOrderHealthCheckToggles.lua")

---@type boolean
local _initialized = false

local function applyOpenOnStartFirstRunMigration()
    if not MCM.Store then
        MCMWarn(0, "Store API unavailable; skipping open_on_start first-run migration")
        return
    end

    MCM.Store.RegisterVar("open_on_start_first_run_handled", {
        type = "boolean",
        default = false,
        storage = "json",
    })

    if MCM.Get({ settingId = "open_on_start" }) == false then
        MCMDebug(1, "open_on_start is already false, marking first-run migration as handled")
        MCM.Store.Set({ var = "open_on_start_first_run_handled", value = true })
        return
    end

    if MCM.Store.Get("open_on_start_first_run_handled") == true then return end

    if not MCMClientState or not MCMClientState.UIReady then
        MCMWarn(0, "UIReady unavailable; skipping open_on_start first-run migration")
        return
    end

    ---@type Subscription|nil
    local subscription
    subscription = MCMClientState.UIReady:Subscribe(function(isReady)
        if not isReady then return end

        local success = MCM.Set({ settingId = "open_on_start", value = false, shouldEmitEvent = true })
        if not success then
            MCMWarn(0, "Failed to disable open_on_start during first-run migration")
            return
        end

        MCM.Store.Set({ var = "open_on_start_first_run_handled", value = true })
        local currentSubscription = subscription
        if currentSubscription and not currentSubscription._unsubscribed then currentSubscription:Unsubscribe() end
    end)
end

--- Initialize Client MCM once
function InitClientMCM()
    if MCMProxy.IsMainMenu() then
        -- Run load order checks when on main menu, then reuse bootstrap-loaded configs when present
        LoadOrderHealthCheckToggles.RunAllChecks()

        if not MCMAPI._configsLoaded then MCMAPI:LoadConfigs() end
        ---@type table|table<string, ModConfigData>
        local mods = MCMAPI.mods
        ---@cast mods table<string, ModSettings>
        MCMClientState:LoadMods(mods)
    elseif _initialized then
        MCMDebug(1, "Client MCM already initialized, not reinitializing.")
        return
    else
        -- In-game: request configs from server, client will update via net listeners
        NetChannels.MCM_CLIENT_REQUEST_CONFIGS:RequestToServer(
            { message = "Client reset has completed. Requesting MCM settings from server." },
            function(response)
                if response.success then
                    MCMDebug(1, "Successfully requested configs from server after reset")
                else
                    MCMWarn(
                        0,
                        "Failed to request configs from server after reset: %s",
                        response.error or "Unknown error"
                    )
                end
            end
        )
    end

    applyOpenOnStartFirstRunMigration()

    _initialized = true
end
