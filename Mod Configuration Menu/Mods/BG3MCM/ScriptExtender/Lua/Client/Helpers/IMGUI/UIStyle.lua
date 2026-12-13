UIStyle = {}
-- Thanks Aahz for the original code

-- ImGui takes color channels as separate arguments, so the palette lives in tables.
local UNOFFICIAL_COLOR = {
    PINNED_HEADER_SEPARATOR = { 66, 48, 32, 1 },
    BOX = { 46, 38, 38, 1 },
    GROUP_BOX_BG = { 37, 31, 30, 1 },
    GROUP_BOX_BORDER = { 125, 93, 62, 1 },
    BOX_HOVER = { 97, 66, 54, 0.78 },
    BOX_ACTIVE = { 30.60, 204, 237.15, 0.33 },
}

local COLOR = {
    BORDER = { 82, 60, 40, 0.1 },
    BORDER_SHADOW = { 18, 18, 18, 0.78 },
    BUTTON = { 117, 102, 74, 0.5 },
    BUTTON_ACTIVE = { 183, 122, 81, 0.7 },
    BUTTON_HOVERED = { 163, 102, 71, 0.5 },
    CHECK_MARK = { 219, 201, 173, 0.78 },
    CHILD_BG = { 29, 27, 27, 0.4 },
    DRAG_DROP_TARGET = { 18, 18, 18, 0.78 },
    FRAME_BG = { 24, 19, 17, 1 },
    FRAME_BG_ACTIVE = { 34, 27, 22, 1 },
    FRAME_BG_HOVERED = { 34, 27, 22, 1 },
    HEADER = { 92, 76, 69, 0.76 },
    HEADER_HOVERED = { 105, 71, 56, 0.86 },
    MENU_BAR_BG = { 18, 18, 18, 0.47 },
    MODAL_WINDOW_DIM_BG = { 46, 38, 38, 0.73 },
    NAV_HIGHLIGHT = { 140, 0, 0, 0.78 },
    NAV_WINDOWING_DIM_BG = { 18, 18, 18, 0.78 },
    NAV_WINDOWING_HIGHLIGHT = { 140, 0, 0, 0.78 },
    PLOT_HISTOGRAM = { 219, 201, 173, 0.63 },
    PLOT_HISTOGRAM_HOVERED = { 105, 71, 56, 1.0 },
    PLOT_LINES = { 219, 201, 173, 0.63 },
    PLOT_LINES_HOVERED = { 105, 71, 56, 1.0 },
    RESIZE_GRIP = { 242, 209, 153, 0.15 },
    SCROLLBAR_GRAB = { 92, 76, 69, 0.76 },
    SCROLLBAR_GRAB_HOVERED = { 120, 89, 71, 0.86 },
    SEPARATOR = { 82, 60, 40, 1 },
    SEPARATOR_ACTIVE = { 175, 135, 104, 1 },
    SEPARATOR_HOVERED = { 125, 96, 74, 1 },
    SLIDER_GRAB = { 242, 209, 153, 0.14 },
    SLIDER_GRAB_ACTIVE = { 133, 133, 64, 0.3 },
    TABLE_BORDER_LIGHT = { 143, 117, 66, 0.78 },
    TABLE_BORDER_STRONG = { 168, 94, 23, 0.78 },
    TABLE_HEADER_BG = { 184, 158, 110, 0.47 },
    TABLE_ROW_BG = { 161, 176, 87, 0.25 },
    TABLE_ROW_BG_ALT = { 133, 74, 38, 0.25 },
    TAB_ACTIVE = { 110, 73, 45, 1 },
    TAB_UNFOCUSED = { 13, 13, 13, 0.78 },
    TAB_UNFOCUSED_ACTIVE = { 13, 13, 13, 0.78 },
    TEXT = { 229, 215, 191, 1 },
    TEXT_DISABLED = { 219, 201, 173, 0.18 },
    TEXT_SELECTED_BG = { 145, 54, 54, 0.43 },
    TITLE_BG = { 18, 18, 18, 1.0 },
    TITLE_BG_COLLAPSED = { 13, 13, 13, 0.75 },
    WINDOW_BG = { 18, 18, 18, 0.9 },
}

local TEXT_COLOR = {
    PAGE_TITLE = { 255, 222, 158, 1 },
    SECTION_TITLE = { 232, 193, 134, 1 },
    LEAD = { 225, 213, 194, 1 },
    METADATA = { 182, 168, 147, 1 },
    SETTING_TITLE = { 233, 219, 191, 1 },
    SETTING_TITLE_HOVERED = { 255, 246, 221, 1.0 },
    SETTING_DESCRIPTION = { 163, 154, 140, 1 },
    SETTING_DESCRIPTION_HOVERED = { 210, 192, 172, 1.0 },
    ERROR = { 255, 55, 55, 1 },
}

-- Shape of the rounded input styles.
local INPUT_FRAME_ROUNDING = 10
local INPUT_GRAB_ROUNDING = 10
local COMBO_FRAME_PADDING = { 8.0, 4.0 }

-- Values for the global style table.
local BUTTON_TEXT_ALIGN = 0.5
local CELL_PADDING = 4.0
local CHILD_ROUNDING = 4.0
local DISABLED_ALPHA = 0.5
local FRAME_PADDING = 4.0
local FRAME_ROUNDING = 3.0
local GRAB_MIN_SIZE = 20.0
local GRAB_ROUNDING = 4.0
local INDENT_SPACING = 21.0
local ITEM_INNER_SPACING = 4.0
local ITEM_SPACING = 8.0
local SCROLLBAR_ROUNDING = 9.0
local SCROLLBAR_SIZE = 10.0
local SEPARATOR_TEXT_ALIGN = { 0.0, 0.5 }
local SEPARATOR_TEXT_BORDER_SIZE = 3
local SEPARATOR_TEXT_PADDING = { 28.0, 6.0 }
local TAB_ROUNDING = 6.0
local WINDOW_MIN_SIZE = 32.0
local WINDOW_PADDING = 3.0
local WINDOW_ROUNDING = 4.0
local WINDOW_TITLE_ALIGN = 0.5

UIStyle.UnofficialColors = {
    ["TooltipBorder"] = Color.HEXToRGBA("#99724c"),
    ["TooltipSeparator"] = Color.HEXToRGBA("#524444"),
    ["PinnedHeaderSeparator"] = Color.NormalizedRGBA(table.unpack(UNOFFICIAL_COLOR.PINNED_HEADER_SEPARATOR)),
    ["BoxColor"] = Color.NormalizedRGBA(table.unpack(UNOFFICIAL_COLOR.BOX)),
    ["GroupBoxBg"] = Color.NormalizedRGBA(table.unpack(UNOFFICIAL_COLOR.GROUP_BOX_BG)),
    ["GroupBoxBorder"] = Color.NormalizedRGBA(table.unpack(UNOFFICIAL_COLOR.GROUP_BOX_BORDER)),
    ["BoxHoverColor"] = Color.NormalizedRGBA(table.unpack(UNOFFICIAL_COLOR.BOX_HOVER)),
    ["BoxActiveColor"] = Color.NormalizedRGBA(table.unpack(UNOFFICIAL_COLOR.BOX_ACTIVE)),
}

UIStyle.Colors = {
    ["Border"] = Color.NormalizedRGBA(table.unpack(COLOR.BORDER)),
    ["BorderShadow"] = Color.NormalizedRGBA(table.unpack(COLOR.BORDER_SHADOW)),
    ["Button"] = Color.NormalizedRGBA(table.unpack(COLOR.BUTTON)),
    ["ButtonActive"] = Color.NormalizedRGBA(table.unpack(COLOR.BUTTON_ACTIVE)),
    ["ButtonHovered"] = Color.NormalizedRGBA(table.unpack(COLOR.BUTTON_HOVERED)),
    ["CheckMark"] = Color.NormalizedRGBA(table.unpack(COLOR.CHECK_MARK)),
    ["ChildBg"] = Color.NormalizedRGBA(table.unpack(COLOR.CHILD_BG)),
    ["DragDropTarget"] = Color.NormalizedRGBA(table.unpack(COLOR.DRAG_DROP_TARGET)),
    ["FrameBg"] = Color.NormalizedRGBA(table.unpack(COLOR.FRAME_BG)),
    ["FrameBgActive"] = Color.NormalizedRGBA(table.unpack(COLOR.FRAME_BG_ACTIVE)),
    ["FrameBgHovered"] = Color.NormalizedRGBA(table.unpack(COLOR.FRAME_BG_HOVERED)),
    ["Header"] = Color.NormalizedRGBA(table.unpack(COLOR.HEADER)),
    ["HeaderActive"] = UIStyle.UnofficialColors.BoxActiveColor,
    ["HeaderHovered"] = Color.NormalizedRGBA(table.unpack(COLOR.HEADER_HOVERED)),
    ["MenuBarBg"] = Color.NormalizedRGBA(table.unpack(COLOR.MENU_BAR_BG)),
    ["ModalWindowDimBg"] = Color.NormalizedRGBA(table.unpack(COLOR.MODAL_WINDOW_DIM_BG)),
    ["NavHighlight"] = Color.NormalizedRGBA(table.unpack(COLOR.NAV_HIGHLIGHT)),
    ["NavWindowingDimBg"] = Color.NormalizedRGBA(table.unpack(COLOR.NAV_WINDOWING_DIM_BG)),
    ["NavWindowingHighlight"] = Color.NormalizedRGBA(table.unpack(COLOR.NAV_WINDOWING_HIGHLIGHT)),
    ["PlotHistogram"] = Color.NormalizedRGBA(table.unpack(COLOR.PLOT_HISTOGRAM)),
    ["PlotHistogramHovered"] = Color.NormalizedRGBA(table.unpack(COLOR.PLOT_HISTOGRAM_HOVERED)),
    ["PlotLines"] = Color.NormalizedRGBA(table.unpack(COLOR.PLOT_LINES)),
    ["PlotLinesHovered"] = Color.NormalizedRGBA(table.unpack(COLOR.PLOT_LINES_HOVERED)),
    ["PopupBg"] = Color.HEXToRGBA("#1A1A1A"),
    ["ResizeGrip"] = Color.NormalizedRGBA(table.unpack(COLOR.RESIZE_GRIP)),
    ["ResizeGripActive"] = UIStyle.UnofficialColors.BoxActiveColor,
    ["ResizeGripHovered"] = UIStyle.UnofficialColors.BoxHoverColor,
    ["ScrollbarBg"] = UIStyle.UnofficialColors.BoxColor,
    ["ScrollbarGrab"] = Color.NormalizedRGBA(table.unpack(COLOR.SCROLLBAR_GRAB)),
    ["ScrollbarGrabActive"] = UIStyle.UnofficialColors.BoxActiveColor,
    ["ScrollbarGrabHovered"] = Color.NormalizedRGBA(table.unpack(COLOR.SCROLLBAR_GRAB_HOVERED)),
    ["Separator"] = Color.NormalizedRGBA(table.unpack(COLOR.SEPARATOR)),
    ["SeparatorActive"] = Color.NormalizedRGBA(table.unpack(COLOR.SEPARATOR_ACTIVE)),
    ["SeparatorHovered"] = Color.NormalizedRGBA(table.unpack(COLOR.SEPARATOR_HOVERED)),
    ["SliderGrab"] = Color.NormalizedRGBA(table.unpack(COLOR.SLIDER_GRAB)),
    ["SliderGrabActive"] = Color.NormalizedRGBA(table.unpack(COLOR.SLIDER_GRAB_ACTIVE)),
    ["Tab"] = UIStyle.UnofficialColors.BoxColor,
    ["TabActive"] = Color.NormalizedRGBA(table.unpack(COLOR.TAB_ACTIVE)),
    ["TabHovered"] = UIStyle.UnofficialColors.BoxHoverColor,
    ["TableBorderLight"] = Color.NormalizedRGBA(table.unpack(COLOR.TABLE_BORDER_LIGHT)),
    ["TableBorderStrong"] = Color.NormalizedRGBA(table.unpack(COLOR.TABLE_BORDER_STRONG)),
    ["TableHeaderBg"] = Color.NormalizedRGBA(table.unpack(COLOR.TABLE_HEADER_BG)),
    ["TableRowBg"] = Color.NormalizedRGBA(table.unpack(COLOR.TABLE_ROW_BG)),
    ["TableRowBgAlt"] = Color.NormalizedRGBA(table.unpack(COLOR.TABLE_ROW_BG_ALT)),
    ["TabUnfocused"] = Color.NormalizedRGBA(table.unpack(COLOR.TAB_UNFOCUSED)),
    ["TabUnfocusedActive"] = Color.NormalizedRGBA(table.unpack(COLOR.TAB_UNFOCUSED_ACTIVE)),
    ["Text"] = Color.NormalizedRGBA(table.unpack(COLOR.TEXT)),
    ["TextDisabled"] = Color.NormalizedRGBA(table.unpack(COLOR.TEXT_DISABLED)),
    ["TextSelectedBg"] = Color.NormalizedRGBA(table.unpack(COLOR.TEXT_SELECTED_BG)),
    ["TitleBg"] = Color.NormalizedRGBA(table.unpack(COLOR.TITLE_BG)),
    ["TitleBgActive"] = UIStyle.UnofficialColors.BoxColor,
    ["TitleBgCollapsed"] = Color.NormalizedRGBA(table.unpack(COLOR.TITLE_BG_COLLAPSED)),
    ["WindowBg"] = Color.NormalizedRGBA(table.unpack(COLOR.WINDOW_BG)),
}

UIStyle.Colors["Border"] = UIStyle.Colors["ScrollbarGrab"]

UIStyle.TextStyles = {
    PageTitle = Color.NormalizedRGBA(table.unpack(TEXT_COLOR.PAGE_TITLE)),
    SectionTitle = Color.NormalizedRGBA(table.unpack(TEXT_COLOR.SECTION_TITLE)),
    Lead = Color.NormalizedRGBA(table.unpack(TEXT_COLOR.LEAD)),
    Metadata = Color.NormalizedRGBA(table.unpack(TEXT_COLOR.METADATA)),
    ["SettingTitle"] = Color.NormalizedRGBA(table.unpack(TEXT_COLOR.SETTING_TITLE)),
    ["SettingTitleHovered"] = Color.NormalizedRGBA(table.unpack(TEXT_COLOR.SETTING_TITLE_HOVERED)),
    ["SettingDescription"] = Color.NormalizedRGBA(table.unpack(TEXT_COLOR.SETTING_DESCRIPTION)),
    ["SettingDescriptionHovered"] = Color.NormalizedRGBA(table.unpack(TEXT_COLOR.SETTING_DESCRIPTION_HOVERED)),
    ["Error"] = Color.NormalizedRGBA(table.unpack(TEXT_COLOR.ERROR)),
}

UIStyle.CustomTabStyles = {
    InputStyles = {
        Checkbox = "checkbox",
        RadioButton = "radio",
        Combo = "combo",
        InputText = "default",
        InputInt = "default",
        InputScalar = "default",
        DragInt = "default",
        DragScalar = "default",
        SliderInt = "slider_int",
        SliderScalar = "default",
        ColorEdit = "default",
        ColorPicker = "default",
    },
    TextStyles = {
        Text = "SettingDescription",
        TextLink = "SettingDescription",
        BulletText = "SettingDescription",
        Button = "SettingTitle",
        RadioButton = "SettingTitle",
        Selectable = "SettingTitle",
        CollapsingHeader = "SettingTitle",
        SeparatorText = "SettingTitle",
        TabItem = "SettingTitle",
    },
    ParentTypes = {
        Window = true,
        ChildWindow = true,
        Group = true,
        CollapsingHeader = true,
        TabBar = true,
        TabItem = true,
        Tree = true,
        Table = true,
        TableRow = true,
        TableCell = true,
        Popup = true,
        MenuBar = true,
        Menu = true,
        Tooltip = true,
    },
}

-- Applied locally so the global frame style remains unchanged.
UIStyle.InputStyles = {
    ["default"] = {
        ["FrameBorderSize"] = 1.0,
    },
    ["checkbox"] = {
        ["FrameBorderSize"] = 1.0,
        ["FrameRounding"] = 0.0,
    },
    ["radio"] = {
        ["FrameBorderSize"] = 1.0,
    },
    ["combo"] = {
        ["FrameBorderSize"] = 1.0,
        ["FrameRounding"] = INPUT_FRAME_ROUNDING,
        ["FramePadding"] = COMBO_FRAME_PADDING,
    },
    ["slider_int"] = {
        ["FrameBorderSize"] = 1.0,
        ["FrameRounding"] = INPUT_FRAME_ROUNDING,
        ["GrabRounding"] = INPUT_GRAB_ROUNDING,
    },
}

UIStyle.InputStyleByType = {
    int = "default",
    float = "default",
    checkbox = "checkbox",
    radio = "radio",
    text = "default",
    enum = "combo",
    slider_int = "slider_int",
    slider_float = "default",
    drag_int = "default",
    drag_float = "default",
    color_picker = "default",
    color_edit = "default",
}

UIStyle.Styles = {
    ["Alpha"] = 1.0,
    ["ButtonTextAlign"] = BUTTON_TEXT_ALIGN, -- vec2?
    ["CellPadding"] = CELL_PADDING, -- vec2?
    ["ChildBorderSize"] = 1.0,
    ["ChildRounding"] = CHILD_ROUNDING,
    ["DisabledAlpha"] = DISABLED_ALPHA,
    ["FrameBorderSize"] = 0.0,
    ["FramePadding"] = FRAME_PADDING, -- vec2?
    ["FrameRounding"] = FRAME_ROUNDING,
    ["GrabMinSize"] = GRAB_MIN_SIZE,
    ["GrabRounding"] = GRAB_ROUNDING,
    ["IndentSpacing"] = INDENT_SPACING,
    ["ItemInnerSpacing"] = ITEM_INNER_SPACING, -- vec2?
    ["ItemSpacing"] = ITEM_SPACING, -- vec2?
    ["PopupBorderSize"] = 1.0,
    ["PopupRounding"] = 2.0,
    ["ScrollbarRounding"] = SCROLLBAR_ROUNDING,
    ["ScrollbarSize"] = SCROLLBAR_SIZE,
    ["SelectableTextAlign"] = 0.0, -- vec2?
    ["SeparatorTextAlign"] = SEPARATOR_TEXT_ALIGN,
    ["SeparatorTextBorderSize"] = SEPARATOR_TEXT_BORDER_SIZE,
    ["SeparatorTextPadding"] = SEPARATOR_TEXT_PADDING,
    ["TabBarBorderSize"] = 1.0,
    ["TabRounding"] = TAB_ROUNDING,
    ["WindowBorderSize"] = 1,
    ["WindowMinSize"] = WINDOW_MIN_SIZE, -- vec2?
    ["WindowPadding"] = WINDOW_PADDING,
    ["WindowRounding"] = WINDOW_ROUNDING,
    ["WindowTitleAlign"] = WINDOW_TITLE_ALIGN, -- vec2?
}

return UIStyle
