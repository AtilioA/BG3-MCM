---@param columns unknown
---@param secondType string
---@return BlueprintSection
local function preprocessSection(columns, secondType)
    ---@type string|boolean
    local default = true
    if secondType == "text" then default = "" end
    return assert(DataPreprocessing:PreprocessSection({
        SectionId = "features",
        SectionName = "Features",
        Options = { CheckboxColumns = columns, IsCollapsible = true },
        Settings = {
            { Id = "first", Name = "First", Tooltip = "First toggle", Type = "checkbox", Default = false },
            {
                Id = "second",
                Name = "Second",
                Tooltip = "Second value",
                Type = secondType,
                Default = default,
            },
        },
    }, ModuleUUID))
end

D.describe("Checkbox grid options", { tags = { "checkbox-grid", "preprocessing", "unit" } }, function()
    D.test("preserves explicit columns, legacy checkbox aliases, and independent defaults", function()
        for _, columns in ipairs({ 2.0, 3 }) do
            local section = preprocessSection(columns, "bool")
            D.expect(section:GetOptions().CheckboxColumns).toBe(columns)
            D.expect(section:GetSettings()[1]:GetDefault()).toBe(false)
            D.expect(section:GetSettings()[2]:GetDefault()).toBe(true)
        end
    end)

    D.test("ignores unsupported options without dropping the section or settings", function()
        for _, columns in ipairs({ 0, 1, 4, 2.5, "2", false, {} }) do
            local section = preprocessSection(columns, "checkbox")
            D.expect(section:GetOptions().CheckboxColumns).toBeNil()
            D.expect(section:GetOptions().IsCollapsible).toBe(true)
            D.expect(#section:GetSettings()).toBe(2)
        end
        D.expect(preprocessSection(nil, "checkbox"):GetOptions().CheckboxColumns).toBeNil()
        D.expect(preprocessSection(2, "text"):GetOptions().CheckboxColumns).toBeNil()
    end)
end)
