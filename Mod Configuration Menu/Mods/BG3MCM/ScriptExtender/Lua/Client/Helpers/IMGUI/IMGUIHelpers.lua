IMGUIHelpers = {}

---@class MCMTextSpan
---@field text string
---@field style? MCMFontStyle Omit for regular text.

--- For short runs in auto-sized containers. IMGUI cannot reflow separate widgets as one paragraph.
--- Keep whitespace in the text, e.g. { { text = "Press " }, { text = "Enter", style = "bold" } }.
---@param parent ExtuiTreeParent
---@param spans MCMTextSpan[]
---@return ExtuiText[]
function IMGUIHelpers.AddInlineText(parent, spans)
    local widgets = {}
    for _, span in ipairs(spans) do
        if span.text ~= "" then
            local widget = parent:AddText(span.text)
            if #widgets > 0 then
                widget.SameLine = true
                widget:SetStyle("ItemSpacing", 0, UIStyle.Styles.ItemSpacing)
            end
            if span.style then Font.StyleText(widget, span.style) end
            widgets[#widgets + 1] = widget
        end
    end
    return widgets
end

local TOOLTIP_WINDOW_PADDING = 15
local TOOLTIP_BORDER_SHADOW = { 0, 0, 0, 0.4 }
-- Frame shared by sidebar and content popup menus.
local POPUP_STYLE = {
    windowPaddingX = 12,
    windowPaddingY = 10,
    itemSpacingX = 8,
    itemSpacingY = 6,
    minWidth = 200,
}

--- Render localized placeholders as separate spans, even when a translation reorders them.
---@param template string
---@param values MCMTextSpan[]
---@return MCMTextSpan[]
function IMGUIHelpers.LocalizedSpans(template, values)
    local spans = {}
    local start = 1
    local cursor = 1
    while true do
        local first, last, index = template:find("%[(%d+)%]", cursor)
        if not first or not last then break end
        cursor = last + 1
        local value = values[tonumber(index)]
        if value then
            if first > start then spans[#spans + 1] = { text = template:sub(start, first - 1) } end
            spans[#spans + 1] = value
            start = cursor
        end
    end
    if start <= #template then spans[#spans + 1] = { text = template:sub(start) } end
    return spans
end

--- Add a tooltip to a button
---@param imguiObject ExtuiStyledRenderable
---@param tooltipText string|nil Text to display; may be empty to create an unpopulated tooltip for callers that add children themselves
---@param uuid string
---@return ExtuiTooltip | nil
function IMGUIHelpers.AddTooltip(imguiObject, tooltipText, uuid)
    if not imguiObject then
        MCMWarn(1, "Tried to add a tooltip to a nil object")
        return nil
    end
    if not uuid then
        MCMWarn(1, "Mod UUID not provided for tooltip")
        return nil
    end
    if not imguiObject.Tooltip then
        MCMWarn(1, "Tried to add a tooltip to an object with no tooltip support")
        return nil
    end

    local tt = imguiObject:Tooltip()
    IMGUIHelpers.DestroyChildren(tt)
    tt.Visible = true
    tt.IDContext = uuid .. "_TOOLTIP"
    if tooltipText and tooltipText ~= "" then
        -- Cursor offset, empty for now; raise to indent
        local preprocessedTooltip = VCString:ReplaceBrWithNewlines(VCString:AddNewlinesAfterPeriods("" .. tooltipText))
        tt:AddText(preprocessedTooltip)
    end
    tt:SetColor("Border", UIStyle.UnofficialColors["TooltipBorder"])
    tt:SetStyle("WindowPadding", TOOLTIP_WINDOW_PADDING, TOOLTIP_WINDOW_PADDING)
    tt:SetStyle("PopupBorderSize", 2)
    tt:SetColor("BorderShadow", TOOLTIP_BORDER_SHADOW)
    return tt
end

--- Mod-scoped identity for a setting, used to namespace per-setting UI resources (tooltip windows), so mods with equal setting IDs do not collide.
---@param setting BlueprintSetting
---@return string
function IMGUIHelpers.GetModScopedSettingId(setting)
    local modUUID = setting:GetModUUID()
    return modUUID .. "_" .. setting:GetId()
end

--- Resolve the setting's tooltip text (localized when a handle is present) and attach it to the widget.
---@param widget ExtuiStyledRenderable
---@param setting BlueprintSetting
---@return ExtuiStyledRenderable|nil tooltip Nil when the setting has no tooltip
function IMGUIHelpers.AddSettingTooltip(widget, setting)
    local tooltipText = setting:GetTooltip()
    if tooltipText == nil or tooltipText == "" then
        MCMDebug(2, "No tooltip found for setting: %s", setting:GetId())
        return
    end

    return IMGUIHelpers.AddTooltip(widget, tooltipText, IMGUIHelpers.GetModScopedSettingId(setting) .. "_TOOLTIP")
end

--- Attach a tooltip to a slider/drag widget: the setting tooltip when present, otherwise an unpopulated tooltip that always receives the value range and the manual-input hint below.
---@param widget ExtuiStyledRenderable
---@param setting BlueprintSetting
---@param numberFormat string Lua format for Options.Min/Max, e.g. "%s" for integers or "%.2f" for floats
---@return ExtuiStyledRenderable|nil tooltip
function IMGUIHelpers.AddTooltipWithRange(widget, setting, numberFormat)
    local tt = IMGUIHelpers.AddSettingTooltip(widget, setting)

    if not tt then tt = IMGUIHelpers.AddTooltip(widget, "", IMGUIHelpers.GetModScopedSettingId(setting)) end

    if not tt then return end
    ---@cast tt ExtuiTooltip

    if not table.isEmpty(tt.Children) then
        local tooltipSeparator = tt:AddSeparator()
        tooltipSeparator:SetColor("Separator", UIStyle.UnofficialColors["TooltipSeparator"])
    end

    local template = Ext.Loca.GetTranslatedString("h3914d63b7ccb425f950cea47eca955ad9788")
    local options = setting:GetOptions()
    ---@type MCMTextSpan[]
    local bounds = {
        { text = string.format(numberFormat, options.Min), style = "bold" },
        { text = string.format(numberFormat, options.Max), style = "bold" },
    }
    for line in VCString:ReplaceBrWithNewlines(template):gmatch("[^\r\n]+") do
        IMGUIHelpers.AddInlineText(tt, IMGUIHelpers.LocalizedSpans(line, bounds))
    end

    if not table.isEmpty(tt.Children) then
        local tooltipSeparator = tt:AddSeparator()
        tooltipSeparator:SetColor("Separator", UIStyle.UnofficialColors["TooltipSeparator"])
    end

    local hint = tt:AddText(Ext.Loca.GetTranslatedString("h0dfee4b6ba51423da77eaa53e1961ade059f"))
    IMGUIHelpers.StyleLabel(hint, "Hint")

    return tt
end

--- Apply a named input style without changing the global style.
---@param element ExtuiStyledRenderable
---@param styleName string
---@param onlyIfUnset? boolean
function IMGUIHelpers:ApplyInputStyle(element, styleName, onlyIfUnset)
    self.ApplyStyleVars(element, UIStyle.InputStyles[styleName], onlyIfUnset)
end

--- Apply style variables to an IMGUI element.
---@param element ExtuiStyledRenderable
---@param styles table<string, number|[number, number]>|nil
---@param onlyIfUnset? boolean
function IMGUIHelpers.ApplyStyleVars(element, styles, onlyIfUnset)
    if not styles then return end

    for k, v in pairs(styles) do
        if not onlyIfUnset or element:GetStyle(k) == nil then
            if type(v) == "table" then
                element:SetStyle(k, v[1], v[2])
            else
                element:SetStyle(k, v)
            end
        end
    end
end

--- Apply a named text style.
---@param element ExtuiStyledRenderable
---@param styleName string
---@param onlyIfUnset? boolean
function IMGUIHelpers.ApplyTextStyle(element, styleName, onlyIfUnset)
    local color = UIStyle.TextStyles[styleName]
    if color and (not onlyIfUnset or element:GetColor("Text") == nil) then element:SetColor("Text", color) end
end

---@type table<string, MCMFontStyle>
local LABEL_STYLES = { PageTitle = "page", SectionTitle = "section", SettingTitle = "semibold", Hint = "italic" }

--- Apply hierarchy only to MCM-owned labels. A font on a tree or tab also affects its children.
---@param element ExtuiStyledRenderable
---@param role "PageTitle"|"SectionTitle"|"Hint"|"SettingTitle"
function IMGUIHelpers.StyleLabel(element, role)
    local color = role
    if role == "Hint" then color = "Lead" end
    IMGUIHelpers.ApplyTextStyle(element, color)
    Font.StyleText(element, LABEL_STYLES[role])
end

---@param parent ExtuiTreeParent
---@param text string
---@return ExtuiSeparatorText
function IMGUIHelpers.AddSectionHeading(parent, text)
    local heading = parent:AddSeparatorText(text)
    IMGUIHelpers.StyleLabel(heading, "SectionTitle")
    heading:SetColor("Separator", UIStyle.UnofficialColors.GroupBoxBorder)
    return heading
end

--- Apply MCM styles to controls created by a custom MCM tab.
---@param element ExtuiStyledRenderable|nil
function IMGUIHelpers:ApplyCustomTabStyles(element)
    if not element then return end

    local objectType = Ext.Types.GetObjectType(element) or ""
    local customTabStyles = UIStyle.CustomTabStyles
    local inputStyleName = customTabStyles.InputStyles[objectType]
    if inputStyleName then self:ApplyInputStyle(element, inputStyleName, true) end

    local textStyleName = customTabStyles.TextStyles[objectType] or (inputStyleName and "SettingTitle")
    if textStyleName then self.ApplyTextStyle(element, textStyleName, true) end

    if customTabStyles.ParentTypes[objectType] then
        ---@cast element ExtuiTreeParent
        for _, child in ipairs(element.Children) do
            self:ApplyCustomTabStyles(child)
        end
    end
end

--- Apply default styles to an IMGUI element
---@param element ExtuiStyledRenderable
function IMGUIHelpers:ApplyDefaultStylesToIMGUIElement(element)
    for k, v in pairs(UIStyle.Colors) do
        element:SetColor(k, v)
    end
    self.ApplyStyleVars(element, UIStyle.Styles)
end

--- Create a popup with the MCM tooltip frame and configured window opacity.
---@param parent ExtuiTreeParent
---@param id string
---@param minWidth? number
---@return ExtuiPopup
function IMGUIHelpers.AddStyledPopup(parent, id, minWidth)
    local popup = parent:AddPopup(id)
    popup:SetColor("Border", UIStyle.UnofficialColors["TooltipBorder"])
    ---@type number
    local alpha = 1
    ---@type DualPaneController|nil
    local dualPane = DualPane
    if dualPane and dualPane.windowOpacity then alpha = dualPane.windowOpacity end
    popup:SetStyle("Alpha", alpha)
    popup:SetStyle("PopupBorderSize", 2)
    popup:SetStyle("WindowPadding", POPUP_STYLE.windowPaddingX, POPUP_STYLE.windowPaddingY)
    popup:SetStyle("ItemSpacing", POPUP_STYLE.itemSpacingX, POPUP_STYLE.itemSpacingY)
    popup:SetSizeConstraints({ minWidth or POPUP_STYLE.minWidth, 0 })
    return popup
end

--- Destroy every child of a container; a missing or already destroyed container is skipped
---@param container ExtuiTreeParent|nil
function IMGUIHelpers.DestroyChildren(container)
    if not container then return end
    -- Expects RemoveAllChildren to throw on a widget that is already gone; the handler logs it.
    xpcall(function()
        container:RemoveAllChildren()
    end, function(err)
        MCMDebug(1, "Error destroying children: %s", err)
    end)
end
