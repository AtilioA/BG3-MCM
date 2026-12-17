if Mods.Dribbles then
    ---@type table
    local modEnv = _ENV
    local modDir = Ext.Mod.GetMod(ModuleUUID).Info.Directory
    ---@type table<string, any>
    local loadedTestModules = {}

    ---@type fun(requireTest: fun(path: string): any)[]
    local testLoaders = {}
    ---@type boolean
    local testsLoaded = false

    ---@param relPath string
    ---@return any
    local function loadInModEnv(relPath)
        if loadedTestModules[relPath] ~= nil then return loadedTestModules[relPath] end
        local fullPath = string.format("Mods/%s/ScriptExtender/Lua/%s", modDir, relPath)
        local source = Ext.IO.LoadFile(fullPath, "data")
        assert(source, "Failed to load DribbleSpec file: " .. fullPath)
        local testExt = setmetatable({
            Require = function(a, b)
                if b ~= nil then return Ext.Require(a, b) end
                if type(a) == "string" and a:find("DribbleSpec/", 1, true) then return loadInModEnv(a) end
                return Ext.Require(ModuleUUID, a)
            end,
        }, { __index = Ext })
        local testEnv = setmetatable({ Ext = testExt }, { __index = modEnv, __newindex = modEnv })
        ---@diagnostic disable-next-line: param-type-mismatch -- BG3SE sandboxed load() takes (chunk, env).
        local chunk, err = load(source, testEnv)
        if not chunk then error(err) end
        ---@type any
        local result = chunk()
        if result ~= nil then
            loadedTestModules[relPath] = result
        else
            loadedTestModules[relPath] = true
        end
        return result
    end

    ---@param loader fun(requireTest: fun(path: string): any)
    function RegisterMCMDribbleSpecLoader(loader)
        if testsLoaded then
            loader(loadInModEnv)
            return
        end
        testLoaders[#testLoaders + 1] = loader
    end

    local function ensureTestsLoaded()
        if testsLoaded then return end
        testsLoaded = true
        for _, loader in ipairs(testLoaders) do
            loader(loadInModEnv)
        end
    end

    ---@param _options table
    ---@return fun()
    local function SuppressMCMTestLogs(_options)
        ensureTestsLoaded()
        local previousDebugLevel = MCMPrinter.DebugLevel
        MCMPrinter.DebugLevel = -1

        return function()
            MCMPrinter.DebugLevel = previousDebugLevel
        end
    end

    D = Mods.Dribbles.RegisterTestGlobals({
        commandAlias = "mcm_d",
        ownerModuleUUID = ModuleUUID,
        beforeRun = SuppressMCMTestLogs,
    })

    RegisterMCMDribbleSpecLoader(function(requireTest)
        requireTest("Shared/DribbleSpec/ValueTree.test.lua")
        requireTest("Shared/DribbleSpec/BlueprintShape.test.lua")
        requireTest("Shared/DribbleSpec/BlueprintContractParity.test.lua")
        requireTest("Shared/DribbleSpec/CheckboxGridOptions.test.lua")
        requireTest("Shared/DribbleSpec/BlueprintValidationHardening.test.lua")
        requireTest("Shared/DribbleSpec/EnumChoicesHelper.test.lua")
        requireTest("Shared/DribbleSpec/ConfigDefinition.test.lua")
        requireTest("Shared/DribbleSpec/BlueprintCache.test.lua")
        requireTest("Shared/DribbleSpec/DataPreprocessing.test.lua")
        requireTest("Shared/DribbleSpec/BlueprintHiddenFromList.test.lua")
        requireTest("Shared/DribbleSpec/JsonLayer.test.lua")
        requireTest("Shared/DribbleSpec/Validators.test.lua")
        requireTest("Shared/DribbleSpec/PathValidator.test.lua")
        requireTest("Shared/DribbleSpec/ValidateAndFixSettings.test.lua")
        requireTest("Shared/DribbleSpec/MCMAPI.test.lua")
        requireTest("Shared/DribbleSpec/ModConfig.test.lua")
        requireTest("Shared/DribbleSpec/LoadedSettingsRepair.test.lua")
        requireTest("Shared/DribbleSpec/EventButton.test.lua")
        requireTest("Shared/DribbleSpec/StorageSyncService.test.lua")
        requireTest("Shared/DribbleSpec/StoreFileName.test.lua")
        requireTest("Shared/DribbleSpec/StoreUnreadableFile.test.lua")
        requireTest("Shared/DribbleSpec/StoreSaveFailure.test.lua")
        requireTest("Shared/DribbleSpec/StorageSyncRegistration.test.lua")
        requireTest("Shared/DribbleSpec/StorageSyncLocalOnly.test.lua")
        requireTest("Shared/DribbleSpec/StoreModVarDefaults.test.lua")
        requireTest("Shared/DribbleSpec/StoreValues.test.lua")
        requireTest("Shared/DribbleSpec/SettingsServiceValidation.test.lua")
        requireTest("Shared/DribbleSpec/InternalAPIGuard.test.lua")
        requireTest("Shared/DribbleSpec/ResolveBlueprintText.test.lua")
        if D.property and D.gen and D.stateful then
            requireTest("Shared/DribbleSpec/ValidatorProperties.test.lua")
            requireTest("Shared/DribbleSpec/SettingsProperties.test.lua")
            requireTest("Shared/DribbleSpec/KeybindingProperties.test.lua")
            requireTest("Shared/DribbleSpec/JsonProperties.test.lua")
            requireTest("Shared/DribbleSpec/ProfileProperties.test.lua")
        else
            Ext.Utils.PrintWarning("MCM property tests require DribbleSpec with D.property, D.gen and D.stateful")
        end
    end)
end
