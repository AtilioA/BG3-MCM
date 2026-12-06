-- Server-only tests; Shared/DribbleSpec/_Init.lua registers the D globals first.
if Mods.Dribbles then
    RegisterMCMDribbleSpecLoader(function(requireTest)
        requireTest("Server/DribbleSpec/MCMAPIServer.test.lua")
        requireTest("Server/DribbleSpec/StorageSyncServer.test.lua")
    end)
end
