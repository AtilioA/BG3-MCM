local json = Ext.Require("Client/Services/LooseJson.lua")

D.describe("Loose JSON editing", { tags = { "loose_json", "client", "unit" } }, function()
    D.test("edits just the selected token across nulls, escaped keys, siblings and arrays", function()
        local source = [=[{"a":{"a\"b":[null,{"x":false}]},"b":{"a\"b":[null,{"x":false}]},"empty":[],"map":{}}]=]
        ---@type string?
        local result = json.Patch(source, { "b", 'a"b', 2, "x" }, true)
        D.expect(result)
            .toBe([=[{"a":{"a\"b":[null,{"x":false}]},"b":{"a\"b":[null,{"x":true}]},"empty":[],"map":{}}]=])
    end)

    D.test("keeps whitespace, quoted delimiters and unedited numeric spelling", function()
        local source = [=[ [1.00e-2, {"2":"a,}[]:\"b"}, "tail"] ]=]
        ---@type string?
        local result = json.Patch(source, { 2, "2" }, "new")
        D.expect(result).toBe([=[ [1.00e-2, {"2":"new"}, "tail"] ]=])
        D.expect(json.Patch(source, { 2, 2 }, "wrong key")).toBeNil()
    end)

    D.test("patches nested unescaped keys without altering sibling values", function()
        local source = [=[{"section":{"flag":true,"count":10},"other":{"flag":false}}]=]
        ---@type string?
        local result = json.Patch(source, { "section", "count" }, 42)
        D.expect(result).toBe([=[{"section":{"flag":true,"count":42},"other":{"flag":false}}]=])
    end)

    D.test("classifies loose JSON paths into configs, presets, dumps and other", function()
        D.expect(json.ClassifyPath("STAV/config.json")).toBe("configs")
        D.expect(json.ClassifyPath("notification_preferences.json")).toBe("configs")
        D.expect(json.ClassifyPath("Armory/Armory_Vanity_Mod_Presets.json")).toBe("presets")
        D.expect(json.ClassifyPath("backups/logging/config.json")).toBe("dumps")
        D.expect(json.ClassifyPath("template-name-to-uuid-4703411.json")).toBe("dumps")
        D.expect(json.ClassifyPath("CombatExtender.json")).toBe("other")
    end)
end)
