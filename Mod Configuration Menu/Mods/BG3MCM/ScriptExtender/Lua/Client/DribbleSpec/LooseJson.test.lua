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
end)
