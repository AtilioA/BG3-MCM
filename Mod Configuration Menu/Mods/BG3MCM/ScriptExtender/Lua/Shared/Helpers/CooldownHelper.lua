---@class CooldownHelper
CooldownHelper = {}

local MS_PER_SECOND = 1000

---@class CooldownState
---@field element ExtuiStyledRenderable
---@field remaining integer
---@field onTick fun(element: any, remainingSec: integer): boolean
---@field onComplete? fun(element: any)

--- Advance the cooldown by one second.
---@param state CooldownState
---@return boolean stop Whether the cooldown should stop
local function tickCooldown(state)
    state.remaining = state.remaining - 1
    if state.onTick(state.element, state.remaining) then
        return true
    elseif state.remaining <= 0 then
        if state.onComplete then state.onComplete(state.element) end
        return true
    end
    return false
end

--- Create the per-second tick callback for a cooldown.
---@param state CooldownState
---@return fun(): boolean
local function makeTick(state)
    return function()
        return tickCooldown(state)
    end
end

---Start a countdown-based cooldown on an IMGUI element.
---@param element ExtuiStyledRenderable The IMGUI object (button, window, etc.)
---@param duration? number Duration in seconds
---@param onTick function(element:any, remainingSec:number):boolean Called every second; return true to stop early
---@param onComplete? function(element:any) Called when cooldown completes
function CooldownHelper.StartCooldown(element, duration, onTick, onComplete)
    if not duration or duration <= 0 then
        if onComplete then onComplete(element) end
        return
    end
    ---@type CooldownState
    local state = { element = element, remaining = math.floor(duration), onTick = onTick, onComplete = onComplete }
    -- initial tick
    onTick(element, state.remaining)
    VCTimer:CallWithInterval(makeTick(state), MS_PER_SECOND, duration * MS_PER_SECOND)
end

return CooldownHelper
