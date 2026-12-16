--[[
    This code snippet is from Volition Cabinet. Note that Volition Cabinet is a fork from Focus' Focus Core, and most of this code in particular has been modified very little from the original, and I thank Focus for his work on this.

    MIT License

    Copyright (c) 2024 Volitio

    Permission is hereby granted, free of charge, to any person obtaining a copy
    of this software and associated documentation files (the "Software"), to deal
    in the Software without restriction, including without limitation the rights
    to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
    copies of the Software, and to permit persons to whom the Software is
    furnished to do so, subject to the following conditions:

    The above copyright notice and this permission notice shall be included in all
    copies or substantial portions of the Software.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
    IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
    FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
    AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
    LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
    OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
    SOFTWARE.
]]

local DEFAULT_LIMIT_ARRAY_ELEMENTS = 3
local DEFAULT_FONT_COLOR = { 192, 192, 192 }
local DEFAULT_BACKGROUND_COLOR = { 12, 12, 12 }
local MAX_DUMP_DEPTH = 64

---@type "S"|"C"
local MACHINE = "C"
if Ext.IsServer() then MACHINE = "S" end

---@class Printer: MetaClass
---@field Authorship string
---@field Prefix string
---@field Machine "S"|"C"
---@field Beautify boolean
---@field StringifyInternalTypes boolean
---@field IterateUserdata boolean
---@field AvoidRecursion boolean
---@field LimitArrayElements integer
---@field LimitDepth integer
---@field FontColor vec3
---@field BackgroundColor vec3
---@field ApplyColor boolean
---@field DebugLevel integer
Printer = _Class:Create("Printer", nil, {
    Authorship = "Volitio's",
    Prefix = "Printer",
    Machine = MACHINE,
    Beautify = true,
    StringifyInternalTypes = true,
    IterateUserdata = true,
    AvoidRecursion = true,
    LimitArrayElements = DEFAULT_LIMIT_ARRAY_ELEMENTS,
    LimitDepth = 1,
    FontColor = DEFAULT_FONT_COLOR,
    BackgroundColor = DEFAULT_BACKGROUND_COLOR,
    ApplyColor = false,
    DebugLevel = 0,
})

---@class PrinterChannel
---@field tag? string
---@field leveled? boolean
---@field ansi string
---@field sink fun(...: any)

-- Per-channel header tag, ANSI color (on the default background), and output sink.
-- `leveled` appends the call level to the tag.
---@type table<string, PrinterChannel>
Printer.Channels = {
    print = { ansi = "\27[38;2;0;255;255;48;2;12;12;12m", sink = Ext.Log.Print },
    info = { ansi = "\27[38;2;200;200;200;48;2;12;12;12m", sink = Ext.Log.Print },
    success = { ansi = "\27[38;2;50;255;100;48;2;12;12;12m", sink = Ext.Log.Print },
    test = { tag = "TEST-", leveled = true, ansi = "\27[38;2;100;200;150;48;2;12;12;12m", sink = Ext.Log.Print },
    debug = { tag = "DEBUG-", leveled = true, ansi = "\27[38;2;200;200;0;48;2;12;12;12m", sink = Ext.Log.Print },
    warn = { tag = "WARN", ansi = "\27[38;2;255;100;30;48;2;12;12;12m", sink = Ext.Log.PrintWarning },
    deprecation = { tag = "DEPRECATION", ansi = "\27[38;2;200;80;0;48;2;12;12;12m", sink = Ext.Log.PrintWarning },
    error = { tag = "ERROR", ansi = "\27[38;2;255;38;38;48;2;12;12;12m", sink = Ext.Log.PrintError },
    dump = { tag = "DUMP", ansi = "\27[38;2;190;150;225;48;2;12;12;12m", sink = Ext.Log.Print },
}
local CHANNELS = Printer.Channels

---@param r integer 0-255
---@param g integer 0-255
---@param b integer 0-255
function Printer:SetFontColor(r, g, b)
    self.FontColor = { r or 0, g or 0, b or 0 }
end

---@param r integer 0-255
---@param g integer 0-255
---@param b integer 0-255
function Printer:SetBackgroundColor(r, g, b)
    self.BackgroundColor = { r or 0, g or 0, b or 0 }
end

---@param text string
---@param fontColor? vec3 Override the current font color
---@param backgroundColor? vec3 Override the current background color
---@return string
function Printer:Colorize(text, fontColor, backgroundColor)
    local fr, fg, fb = table.unpack(fontColor or self.FontColor)
    local br, bg, bb = table.unpack(backgroundColor or self.BackgroundColor)
    return string.format("\27[38;2;%s;%s;%s;48;2;%s;%s;%sm%s", fr, fg, fb, br, bg, bb, text)
end

function Printer:ToggleApplyColor()
    self.ApplyColor = not self.ApplyColor
    self:Print(0, "Applying Color: %s", self.ApplyColor)
end

--- Use this to guard expensive log arguments or hoist the check out of a loop.
---@param level? integer
---@return boolean
function Printer:IsEnabled(level)
    return (level or 0) <= self.DebugLevel
end

---@param ... any
---@return string
local function render(...)
    local n = select("#", ...)
    if n == 0 then return "" end
    if n == 1 then
        local value = (...)
        if type(value) == "table" then return Ext.Json.Stringify(value) end
        return tostring(value)
    end
    local hasTable = false
    for i = 1, n do
        if type(select(i, ...)) == "table" then
            hasTable = true
            break
        end
    end
    if not hasTable then return string.format(...) end
    local args = { ... }
    for i = 1, n do
        if type(args[i]) == "table" then args[i] = Ext.Json.Stringify(args[i]) end
    end
    return string.format(table.unpack(args, 1, n))
end

---@param self Printer
---@param channel PrinterChannel
---@param level? integer
---@return string
local function header(self, channel, level)
    ---@type string
    local h = "[" .. self.Prefix .. "]"
    if channel.leveled then
        h = h .. "[" .. channel.tag .. tostring(level) .. "]"
    elseif channel.tag then
        h = h .. "[" .. channel.tag .. "]"
    elseif self.DebugLevel > 0 then
        h = h .. "[D" .. tostring(level) .. "]"
    end
    ---@type string
    local machine = self.Machine
    h = h .. "[" .. machine .. "]: "
    if not self.ApplyColor then return h end
    -- An instance that set its own colors keeps them.
    if rawget(self, "FontColor") ~= nil or rawget(self, "BackgroundColor") ~= nil then
        return Printer.Colorize(self, h)
    end
    return channel.ansi .. h
end

--- Writes one line on `channel` without checking the level. Callers gate first.
---@param channel PrinterChannel One of `Printer.Channels`
---@param level? integer
---@param ... any
function Printer:Emit(channel, level, ...)
    channel.sink(header(self, channel, level) .. render(...))
end

---@param debugLevel? integer
---@param ... any
function Printer:Print(debugLevel, ...)
    if (debugLevel or 0) > self.DebugLevel then return end
    self:Emit(CHANNELS.print, debugLevel, ...)
end

---@param debugLevel? integer
---@param ... any
function Printer:PrintTest(debugLevel, ...)
    if (debugLevel or 0) > self.DebugLevel then return end
    self:Emit(CHANNELS.test, debugLevel, ...)
end

---@param debugLevel? integer
---@param ... any
function Printer:PrintWarning(debugLevel, ...)
    if (debugLevel or 0) > self.DebugLevel then return end
    self:Emit(CHANNELS.warn, debugLevel, ...)
end

---@param debugLevel? integer
---@param ... any
function Printer:PrintError(debugLevel, ...)
    if (debugLevel or 0) > self.DebugLevel then return end
    self:Emit(CHANNELS.error, debugLevel, ...)
end

---@param debugLevel? integer
---@param ... any
function Printer:PrintDeprecation(debugLevel, ...)
    if (debugLevel or 0) > self.DebugLevel then return end
    self:Emit(CHANNELS.deprecation, debugLevel, ...)
end

---@param debugLevel? integer
---@param ... any
function Printer:PrintDebug(debugLevel, ...)
    if (debugLevel or 0) > self.DebugLevel then return end
    self:Emit(CHANNELS.debug, debugLevel, ...)
end

--- Accepts `Dump(info, useOptions?, includeTime?)` (level 1) or `Dump(level, info, useOptions?, includeTime?)`.
---@param ... any
function Printer:Dump(...)
    local level, info, useOptions, includeTime = 1, ...
    if type(info) == "number" and select("#", ...) > 1 then
        level, info, useOptions, includeTime = ...
    end
    if level > self.DebugLevel then return end

    local s = header(self, CHANNELS.dump, level)
    if includeTime == true then s = string.format("%s: ", s) end
    s = s .. " "

    ---@type string
    local infoString
    if useOptions == true then
        infoString = Ext.Json.Stringify(info, {
            Beautify = self.Beautify,
            StringifyInternalTypes = self.StringifyInternalTypes,
            IterateUserdata = self.IterateUserdata,
            AvoidRecursion = self.AvoidRecursion,
            LimitArrayElements = self.LimitArrayElements,
            LimitDepth = self.LimitDepth,
            MaxDepth = MAX_DUMP_DEPTH,
        })
    else
        infoString = Ext.DumpExport(info)
    end
    Ext.Log.Print(s, infoString)
end

--- Accepts `DumpArray(array, arrayName?)` (level 1) or `DumpArray(level, array, arrayName?)`.
---@param ... any
function Printer:DumpArray(...)
    local level, array, arrayName = 1, ...
    if type(array) == "number" then
        level, array, arrayName = ...
    end
    ---@cast array table<any, any>
    if level > self.DebugLevel then return end

    local name = arrayName or "array"
    for i = 1, #array do
        self:Emit(CHANNELS.print, 0, "%s[%s]: %s", name, i, array[i])
    end
end

--- VC printers

VCPrinter = Printer:New({ Prefix = "VolitionCabinet", ApplyColor = true, DebugLevel = 0 })

--- Prints on the shared VolitionCabinet printer.
---@param ... any
function VCPrint(...)
    VCPrinter:Print(...)
end

--- Prints a timestamped test line.
---@param ... any
function VCTest(...)
    VCPrinter:PrintTest(...)
end

--- Prints a timestamped debug line.
---@param ... any
function VCDebug(...)
    VCPrinter:PrintDebug(...)
end

--- Prints a warning.
---@param ... any
function VCWarn(...)
    VCPrinter:PrintWarning(...)
end

--- Prints an error.
---@param ... any
function VCError(...)
    VCPrinter:PrintError(...)
end

--- Dumps a value: `VCDump(info, ...)` at level 1 or `VCDump(level, info, ...)`.
---@param ... any
function VCDump(...)
    VCPrinter:Dump(...)
end

--- Prints each array element: `VCDumpArray(array, name?)` at level 1 or `VCDumpArray(level, array, name?)`.
---@param ... any
function VCDumpArray(...)
    VCPrinter:DumpArray(...)
end
