D.describe("global IMGUI font", { tags = { "font", "client" } }, function()
    D.test("keeps translated word order and treats substituted values as literal text", function()
        ---@type MCMTextSpan
        local version = { text = "1.0", style = "italic" }
        ---@type MCMTextSpan
        local author = { text = "100% [2]", style = "bold" }
        local spans = IMGUIHelpers.LocalizedSpans("[2] by [1] ([3])", { author, version })
        D.expect(spans).toEqual({ version, { text = " by " }, author, { text = " ([3])" } })
    end)

    D.test("rejects an unknown typeface", function()
        local success, errorMessage = Font.ApplySettings("NotARealTypeface", 36, true)
        D.expect(success).toBe(false)
        D.expect(errorMessage).toBe("Unknown font typeface 'NotARealTypeface'")
    end)

    D.test("rejects invalid pixel sizes before loading fonts", function()
        for _, size in ipairs({ 15, 65, 24.5, "Default" }) do
            D.expect(Font.ApplySettings("", size, true)).toBe(false)
        end
    end)
end)
