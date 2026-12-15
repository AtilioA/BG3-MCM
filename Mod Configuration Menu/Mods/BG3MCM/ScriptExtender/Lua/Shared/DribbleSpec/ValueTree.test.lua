local tree = Ext.Require("Shared/DynamicSettings/ValueTree.lua")

D.describe("Value tree", { tags = { "modvar_browser", "unit" } }, function()
    D.test("formats mixed naming conventions without losing acronym and index boundaries", function()
        D.expect(tree.Label("fetchedOldBooks")).toBe("Fetched Old Books")
        D.expect(tree.Label("readBooks")).toBe("Read Books")
        D.expect(tree.Label("HTTPServerURL")).toBe("HTTP Server URL")
        D.expect(tree.Label("enable_UI.debug-mode")).toBe("Enable UI Debug Mode")
        D.expect(tree.Label(7)).toBe("[7]")
        D.expect(tree.Label("7")).toBe("7")
    end)

    D.test("edits a nested boolean without mutating the source or confusing numeric and text keys", function()
        local roots = { options = { [1] = { enabled = true }, ["1"] = "one", count = 7 } }
        ---@type StorageValue
        local updated = tree.Replace(roots, { "options", 1, "enabled" }, true, false)
        D.expect(updated).toEqual({ [1] = { enabled = false }, ["1"] = "one", count = 7 })
        D.expect(roots.options[1].enabled).toBe(true)
    end)

    D.test("preserves false and rejects stale, missing or incompatible leaves", function()
        local roots = { toggle = true, limit = 4, scale = 0.75 }
        D.expect(tree.Replace(roots, { "toggle" }, true, false)).toBe(false)
        D.expect(tree.Replace(roots, { "scale" }, 0.75, 0.5)).toBe(0.5)
        D.expect(math.type(tree.Replace(roots, { "scale" }, 0.75, 1))).toBe("float")
        D.expect(tree.ValidEdit(0.75, tonumber("1e999"))).toBe(false)
        D.expect(tree.ValidEdit("text", "a\0b")).toBe(false)
        D.expect(tree.Replace(roots, { "limit" }, 3, 5)).toBeNil()
        D.expect(tree.Replace(roots, { "limit" }, 4, 5.1)).toBeNil()
        D.expect(tree.Replace(roots, { "limit" }, 4, "5")).toBeNil()
        D.expect(tree.Replace(roots, { "limit" }, 4, math.huge)).toBeNil()
        D.expect(tree.Replace(roots, { "missing" }, nil, "new")).toBeNil()
    end)

    D.test("pages a mixed map in numeric then text order without serializing descendants", function()
        ---@type table<ValueKey, any>
        local values = { ["1"] = false, nested = {}, unsupported = function() end }
        values.nested.loop = values
        values.custom = setmetatable({}, {})
        for i = 20, 1, -1 do
            values[i] = i
        end
        ---@type ValuePage
        local first = tree.Page(values, 1)
        ---@cast first ValuePage&{ rows: { [10]: ValueRow } }
        D.expect(first.rows[10].key).toBe(10)
        D.expect(first.skipped).toBe(2)
        ---@type ValuePage
        local last = tree.Page(values, 3)
        D.expect(last.page).toBe(2)
        D.expect(last.rows).toEqual({
            { key = "1", kind = "boolean", value = false },
            { key = "nested", kind = "table" },
        })
    end)

    D.test("inlines leaf-only groups, keeps branches lazy and marks groups without values", function()
        local values = {
            group = { z = "last", a = 2, enabled = true },
            branch = { child = { value = 1 }, leaf = "yes" },
            empty = {},
            unsupported = { fn = function() end },
        }
        ---@type ValuePage
        local page = tree.Page(values, 1)
        ---@type table<ValueKey, ValueRow>
        local rows = {}
        for _, row in ipairs(page.rows) do
            rows[row.key] = row
        end
        D.expect(rows.group).toEqual({
            key = "group",
            kind = "table",
            children = {
                { key = "a", kind = "number", value = 2 },
                { key = "enabled", kind = "boolean", value = true },
                { key = "z", kind = "string", value = "last" },
            },
        })
        D.expect(rows.branch).toEqual({ key = "branch", kind = "table" })
        D.expect(rows.empty).toEqual({ key = "empty", kind = "table", empty = true })
        D.expect(rows.unsupported).toEqual({ key = "unsupported", kind = "table", empty = true })
        D.expect(page.skipped).toBe(1)
    end)

    D.test("keeps large flat tables as lazy drill-down rows instead of inlining all entries", function()
        ---@type table<string, integer>
        local largeFlat = {}
        for i = 1, 25 do
            largeFlat["k" .. i] = i
        end
        ---@type ValuePage
        local page = tree.Page({ largeFlat = largeFlat }, 1)
        D.expect(page.rows).toEqual({ { key = "largeFlat", kind = "table" } })
        D.expect(page.skipped).toBe(0)
    end)
end)
