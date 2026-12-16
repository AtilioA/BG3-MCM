local tree = Ext.Require("Shared/DynamicSettings/ValueTree.lua")
local ValueTreeWidget = {}
local INT_MIN, INT_MAX = -2147483648, 2147483647
local APPLY_SPACE = 5
local DISABLED_BUTTON_COLOR = { 50, 50, 50, 0.5 }
local DISABLED_ICON_TINT = { 140, 140, 140, 0.6 }

---@class ValueTreeIMGUIWidgetControl : ExtuiStyledRenderable
---@field OnChange? fun(...)

---@param element ExtuiStyledRenderable
local function disableButton(element)
    element.Disabled = true
    IMGUIWidget:ApplyDisabledStyle(element)
    element:SetColor("Button", Color.NormalizedRGBA(table.unpack(DISABLED_BUTTON_COLOR)))
end

---@param button ExtuiImageButton
local function disableImageButton(button)
    disableButton(button)
    button.Tint = Color.NormalizedRGBA(table.unpack(DISABLED_ICON_TINT))
end

---@param parent ExtuiTreeParent
---@param row ValueRow
---@param id string
---@param changed fun(value:ValueScalar?)
local function input(parent, row, id, changed)
    local value = row.value
    ---@type string
    local label = tree.Label(row.key)
    local width = -IMGUIWidget.GetIconSizes()[1] * APPLY_SPACE
    if type(value) == "boolean" or value == "true" or value == "false" then
        local check = parent:AddCheckbox(label, value == true or value == "true")
        check.IDContext = id
        check:Tooltip():AddText(tostring(row.key))
        if type(value) == "string" then
            check:Tooltip():AddText(Ext.Loca.GetTranslatedString("h416eac47g204eg4a36ga721g1f8dfa9bb601"))
        end
        ---@type ValueTreeIMGUIWidgetControl
        local control = check --[[@as ValueTreeIMGUIWidgetControl]]
        control.OnChange = function()
            if type(value) == "string" then
                changed(tostring(check.Checked))
            else
                changed(check.Checked)
            end
        end
    elseif type(value) == "number" and math.type(value) == "integer" and value >= INT_MIN and value <= INT_MAX then
        parent:AddText(label):Tooltip():AddText(tostring(row.key))
        ---@cast value integer
        local integerInput = parent:AddInputInt("", value)
        integerInput.IDContext = id
        integerInput.ItemWidth = width
        ---@type ValueTreeIMGUIWidgetControl
        local control = integerInput --[[@as ValueTreeIMGUIWidgetControl]]
        control.OnChange = function()
            changed(integerInput.Value[1])
        end
    else
        parent:AddText(label):Tooltip():AddText(tostring(row.key))
        local text = tostring(value)
        if type(value) == "number" and math.type(value) == "float" then text = string.format("%.17g", value) end
        local field = parent:AddInputText("", text)
        field.IDContext = id
        field.ItemWidth = width
        field.Multiline = text:find("\n", 1, true) ~= nil
        ---@type ValueTreeIMGUIWidgetControl
        local control = field --[[@as ValueTreeIMGUIWidgetControl]]
        control.OnChange = function()
            if row.kind == "number" then
                changed(tonumber(field.Text))
            else
                changed(field.Text)
            end
        end
    end
end

---@param parent ExtuiTreeParent
---@param row ValueRow
---@param id string
---@param prefix ValueKey[]
---@param apply fun(prefix:ValueKey[], row:ValueRow, value:ValueScalar?, saved:fun())
local function scalarRow(parent, row, id, prefix, apply)
    ---@type ValueScalar?
    local draft
    ---@type ExtuiButton
    local button
    input(parent, row, "Value" .. id, function(value)
        draft = value
        button.Visible = draft ~= row.value
    end)
    button = parent:AddButton(Ext.Loca.GetTranslatedString("h1646a69dgc933g4f14g8f0bg5c22bf5e025c"))
    button.IDContext = "Apply" .. id
    button.Visible = false
    button.SameLine = true
    button.OnClick = function()
        local value = draft
        apply(prefix, row, value, function()
            row.value = value
            button.Visible = draft ~= value
        end)
    end
end

---@param group ExtuiTreeParent
---@param result ValuePage
---@param navigate fun(page:integer, key?:ValueKey)
---@param apply fun(prefix:ValueKey[], row:ValueRow, value:ValueScalar?, saved:fun())
function ValueTreeWidget.Render(group, result, navigate, apply)
    if result.skipped > 0 then
        group:AddText(Ext.Loca.GetTranslatedString("h25796af2g8e83g42f7g8981gf008d5cd8c64") .. " " .. result.skipped)
    end
    if #result.rows == 0 then group:AddText(Ext.Loca.GetTranslatedString("h609dd2b9g4d1fg48dag8494g3a4ada1dfce4")) end
    if result.pages > 1 then
        local prev = group:AddImageButton("##PreviousPage", "input_slider_arrowL_d", IMGUIWidget.GetIconSizes())
        if result.page == 1 then disableImageButton(prev) end
        prev.OnClick = function()
            navigate(result.page - 1)
        end
        group:AddText(result.page .. " / " .. result.pages).SameLine = true
        local nextPage = group:AddImageButton("##NextPage", "input_slider_arrowR_d", IMGUIWidget.GetIconSizes())
        nextPage.SameLine = true
        if result.page == result.pages then disableImageButton(nextPage) end
        nextPage.OnClick = function()
            navigate(result.page + 1)
        end
    end
    for i, row in ipairs(result.rows) do
        local field = group:AddGroup("Entry" .. i)
        if row.kind == "table" then
            ---@type string
            local label = tree.Label(row.key)
            if row.empty then
                local arrow = field:AddImageButton("##Browse" .. i, "ico_browse", IMGUIWidget.GetIconSizes())
                disableImageButton(arrow)
                local button = field:AddButton(label)
                button.SameLine = true
                button.IDContext = "Child" .. i
                disableButton(button)
                local tooltip = button:Tooltip()
                tooltip:AddText(tostring(row.key))
                tooltip:AddText(Ext.Loca.GetTranslatedString("h609dd2b9g4d1fg48dag8494g3a4ada1dfce4"))
            elseif row.children then
                local header = field:AddCollapsingHeader(label)
                header.IDContext = "Group" .. i
                header.DefaultOpen = false
                header:Tooltip():AddText(tostring(row.key))
                for j, child in ipairs(row.children) do
                    scalarRow(header, child, i .. "_" .. j, { row.key }, apply)
                end
            else
                local arrow = field:AddImageButton("##Browse" .. i, "ico_browse", IMGUIWidget.GetIconSizes())
                local labelButton = field:AddButton(label)
                labelButton.SameLine = true
                labelButton.IDContext = "Child" .. i
                labelButton:Tooltip():AddText(tostring(row.key))
                local function enter()
                    navigate(1, row.key)
                end
                arrow.OnClick = enter
                labelButton.OnClick = enter
            end
        else
            scalarRow(field, row, tostring(i), {}, apply)
        end
        group:AddSpacing()
    end
end

return ValueTreeWidget
