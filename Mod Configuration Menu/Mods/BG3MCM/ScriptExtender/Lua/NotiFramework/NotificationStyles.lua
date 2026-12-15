-- Title background colors per severity, in raw RGB with alpha
local TITLE_BG_ACTIVE_COLORS = {
    ERROR = { 255, 38, 38, 1 },
    WARNING = { 221, 153, 34, 1 },
    INFO = { 0, 100, 255, 1 },
    SUCCESS = { 0, 155, 0, 1 },
}

local TITLE_BG_COLORS = {
    ERROR = { 255, 10, 10, 0.67 },
    WARNING = { 255, 140, 0, 0.67 },
    INFO = { 0, 125, 255, 0.67 },
    SUCCESS = { 30, 155, 30, 0.67 },
}

---@class NotificationStyle
---@field icon string The icon name to display in the notification
---@field borderColor RGBAColor The RGBA color of the border
---@field titleBgActive RGBAColor The RGBA color of the active title background
---@field titleBg RGBAColor The RGBA color of the title background
---@class NotificationStyles
---@field [string] NotificationStyle
---@field error NotificationStyle
---@field warning NotificationStyle
---@field info NotificationStyle
---@field success NotificationStyle
---@field GetStyleBorderColor fun(self: NotificationStyles, severity: NotificationSeverity): RGBAColor
---@field GetStyleIcon fun(self: NotificationStyles, severity: NotificationSeverity): string
---@field GetStyleTitleBg fun(self: NotificationStyles, severity: NotificationSeverity): RGBAColor
---@field GetStyleTitleBgActive fun(self: NotificationStyles, severity: NotificationSeverity): RGBAColor
NotificationStyles = {
    error = {
        icon = "ico_exclamation_01",
        borderColor = Color.HEXToRGBA("#FF2222"),
        titleBgActive = Color.NormalizedRGBA(table.unpack(TITLE_BG_ACTIVE_COLORS.ERROR)),
        titleBg = Color.NormalizedRGBA(table.unpack(TITLE_BG_COLORS.ERROR)),
    },
    warning = {
        icon = "tutorial_warning_yellow",
        borderColor = Color.HEXToRGBA("#DD9922"),
        titleBgActive = Color.NormalizedRGBA(table.unpack(TITLE_BG_ACTIVE_COLORS.WARNING)),
        titleBg = Color.NormalizedRGBA(table.unpack(TITLE_BG_COLORS.WARNING)),
    },
    info = {
        icon = "talkNotice_h",
        borderColor = Color.HEXToRGBA("#22CCFF"),
        titleBgActive = Color.NormalizedRGBA(table.unpack(TITLE_BG_ACTIVE_COLORS.INFO)),
        titleBg = Color.NormalizedRGBA(table.unpack(TITLE_BG_COLORS.INFO)),
    },
    success = {
        icon = "ico_classRes_luck",
        borderColor = Color.HEXToRGBA("#22FF22"),
        titleBgActive = Color.NormalizedRGBA(table.unpack(TITLE_BG_ACTIVE_COLORS.SUCCESS)),
        titleBg = Color.NormalizedRGBA(table.unpack(TITLE_BG_COLORS.SUCCESS)),
    },
}

--- Gets the border color style for the notification severity
---@param severity NotificationSeverity The severity of the notification
---@return RGBAColor
function NotificationStyles:GetStyleBorderColor(severity)
    ---@type NotificationStyle
    local style = self[severity]
    return style.borderColor
end

--- Gets the icon style for the notification severity
---@param severity NotificationSeverity The severity of the notification
---@return string
function NotificationStyles:GetStyleIcon(severity)
    ---@type NotificationStyle
    local style = self[severity]
    return style.icon
end

--- Gets the title background style for the notification severity
---@param severity NotificationSeverity The severity of the notification
---@return RGBAColor
function NotificationStyles:GetStyleTitleBg(severity)
    ---@type NotificationStyle
    local style = self[severity]
    return style.titleBg
end

--- Gets the active title background style for the notification severity
---@param severity NotificationSeverity The severity of the notification
---@return RGBAColor
function NotificationStyles:GetStyleTitleBgActive(severity)
    ---@type NotificationStyle
    local style = self[severity]
    return style.titleBgActive
end

return NotificationStyles
