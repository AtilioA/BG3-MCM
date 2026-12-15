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

---@class ValueTreeRenderOptions
---@field onDraft? fun(prefix:ValueKey[], row:ValueRow, value:ValueScalar?)
---@field getDraft? fun(prefix:ValueKey[], row:ValueRow): ValueScalar?

---@class ValueTreeRenderContext
---@field iconSize number[]
---@field inputWidth number
---@field applyText string
---@field emptyText string
---@field stringBoolWarning string
---@field apply fun(prefix:ValueKey[], row:ValueRow, value:ValueScalar?, saved:fun())
---@field onDraft? fun(prefix:ValueKey[], row:ValueRow, value:ValueScalar?)
---@field getDraft? fun(prefix:ValueKey[], row:ValueRow): ValueScalar?

---@param value ValueScalar?
---@return string
local function valueTypeLabel(value)
    local kind = type(value)
    if kind == "number" then
        if math.type(value) == "integer" then return "integer" end
        return "number"
    end
    return kind
end

---@class ValueInputSpec
---@field row ValueRow
---@field initial ValueScalar?
---@field id string
---@field changed fun(value:ValueScalar?)

---@param parent ExtuiTreeParent
---@param spec ValueInputSpec
---@param ctx ValueTreeRenderContext
local function input(parent, spec, ctx)
    local row, id, changed = spec.row, spec.id, spec.changed
    local value = row.value
    local initial = spec.initial
    if initial == nil then initial = value end
    ---@type string
    local label = tree.Label(row.key)
    local tooltipText = tostring(row.key) .. " (" .. valueTypeLabel(value) .. ")"
    local width = ctx.inputWidth
    if type(value) == "boolean" or value == "true" or value == "false" then
        local check = parent:AddCheckbox(label, initial == true or initial == "true")
        check.IDContext = id
        local tip = check:Tooltip()
        tip:AddText(tooltipText)
        if type(value) == "string" then tip:AddText(ctx.stringBoolWarning) end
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
        parent:AddText(label):Tooltip():AddText(tooltipText)
        ---@cast value integer
        local initialInt = math.tointeger(initial)
        if not initialInt then initialInt = value end
        local integerInput = parent:AddInputInt("", initialInt)
        integerInput.IDContext = id
        integerInput.ItemWidth = width
        ---@type ValueTreeIMGUIWidgetControl
        local control = integerInput --[[@as ValueTreeIMGUIWidgetControl]]
        control.OnChange = function()
            changed(integerInput.Value[1])
        end
    else
        parent:AddText(label):Tooltip():AddText(tooltipText)
        local text = tostring(initial)
        if type(value) == "number" and math.type(value) == "float" and type(initial) == "number" then
            text = string.format("%.17g", initial)
        end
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
---@param ctx ValueTreeRenderContext
local function scalarRow(parent, row, id, prefix, ctx)
    ---@type ValueScalar?
    local draft
    if ctx.getDraft then
        local queued = ctx.getDraft(prefix, row)
        if queued ~= nil then draft = queued end
    end
    ---@type ExtuiButton
    local button
    input(parent, {
        row = row,
        initial = draft,
        id = "Value" .. id,
        changed = function(value)
            draft = value
            button.Visible = draft ~= row.value
            if ctx.onDraft then ctx.onDraft(prefix, row, value) end
        end,
    }, ctx)
    button = parent:AddButton(ctx.applyText)
    button.IDContext = "Apply" .. id
    button.Visible = draft ~= nil and draft ~= row.value
    button.SameLine = true
    button.OnClick = function()
        local value = draft
        ctx.apply(prefix, row, value, function()
            row.value = value
            button.Visible = draft ~= value
        end)
    end
end

---@param group ExtuiTreeParent
---@param result ValuePage
---@param navigate fun(page:integer, key?:ValueKey)
---@param apply fun(prefix:ValueKey[], row:ValueRow, value:ValueScalar?, saved:fun())
---@param options? ValueTreeRenderOptions
function ValueTreeWidget.Render(group, result, navigate, apply, options)
    local iconSize = IMGUIWidget.GetIconSizes()
    ---@type ValueTreeRenderContext
    local ctx = {
        iconSize = iconSize,
        inputWidth = -iconSize[1] * APPLY_SPACE,
        applyText = Ext.Loca.GetTranslatedString("h1646a69dgc933g4f14g8f0bg5c22bf5e025c"),
        emptyText = Ext.Loca.GetTranslatedString("h609dd2b9g4d1fg48dag8494g3a4ada1dfce4"),
        stringBoolWarning = Ext.Loca.GetTranslatedString("h416eac47g204eg4a36ga721g1f8dfa9bb601"),
        apply = apply,
        onDraft = options and options.onDraft,
        getDraft = options and options.getDraft,
    }
    if result.skipped > 0 then
        group:AddText(Ext.Loca.GetTranslatedString("h25796af2g8e83g42f7g8981gf008d5cd8c64") .. " " .. result.skipped)
    end
    if #result.rows == 0 then group:AddText(ctx.emptyText) end
    if result.pages > 1 then
        local prev = group:AddImageButton("##PreviousPage", "input_slider_arrowL_d", iconSize)
        if result.page == 1 then disableImageButton(prev) end
        prev.OnClick = function()
            navigate(result.page - 1)
        end
        group:AddText(result.page .. " / " .. result.pages).SameLine = true
        local nextPage = group:AddImageButton("##NextPage", "input_slider_arrowR_d", iconSize)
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
                local arrow = field:AddImageButton("##Browse" .. i, "ico_browse", iconSize)
                disableImageButton(arrow)
                local button = field:AddButton(label)
                button.SameLine = true
                button.IDContext = "Child" .. i
                disableButton(button)
                local tooltip = button:Tooltip()
                tooltip:AddText(tostring(row.key))
                tooltip:AddText(ctx.emptyText)
            elseif row.children then
                local header = field:AddCollapsingHeader(label)
                header.IDContext = "Group" .. i
                header.DefaultOpen = false
                header:Tooltip():AddText(tostring(row.key))
                for j, child in ipairs(row.children) do
                    scalarRow(header, child, i .. "_" .. j, { row.key }, ctx)
                end
            else
                local arrow = field:AddImageButton("##Browse" .. i, "ico_browse", iconSize)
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
            scalarRow(field, row, tostring(i), {}, ctx)
        end
        group:AddSpacing()
    end
end

return ValueTreeWidget
