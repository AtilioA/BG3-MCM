---@meta

-- Verified BG3SE runtime API gaps still missing from upstream ExtIdeHelpers.lua.

---@alias GUIDSTRING string

---@class Ext_Utils
---@field MonotonicTime fun(): int64

---@class NoesisCustomEvent
---@field SetHandler fun(self: NoesisCustomEvent, handler: fun(...))

---@class NoesisBaseComponent
---@field Name string
---@field DataContext NoesisBaseComponent?
---@field CustomEvent NoesisCustomEvent

---@class Ext
---@field RegisterModEvent fun(modDirectory: string, channel: string)
---@field _Internal { EventManager: { NetListeners: table<string, function[]> } }

---@class Ext_ClientNet
---@field CreateChannel fun(moduleUUID: string, name: string): NetChannel

---@class Ext_ServerNet
---@field CreateChannel fun(moduleUUID: string, name: string): NetChannel

-- ExtIdeHelpers types AddSlider and AddDrag as returning ExtuiSlider and ExtuiDrag, which it never defines; the runtime types are SliderScalar and DragScalar.
---@alias ExtuiSlider ExtuiSliderScalar
---@alias ExtuiDrag ExtuiDragScalar

-- RegisterType only requires Type per property; ExtIdeHelpers marks every UiCustomPropertyDefn field required.
---@class Ext_ClientUI
---@field RegisterType fun(name: string, properties: table<string, { Type: string, Name?: string, Notify?: boolean, WriteCallback?: function }>, baseType?: string): boolean

---@type table<string, table>
Mods = {}

---@class Ext_Enums
---@field ClientInputControllerFlags { ControllerMode: string[] }

---@class RXSubscription
---@field Unsubscribe fun(self: RXSubscription)

---@class RXObserver
---@field OnNext fun(self: RXObserver, ...: unknown)
---@field OnError fun(self: RXObserver, message: unknown)
---@field OnCompleted fun(self: RXObserver)

---@class RXTimerScheduler
---@field Schedule fun(self: RXTimerScheduler, action: function, delay?: number): RXSubscription
---@field Update fun(self: RXTimerScheduler, delta?: number)

---@class RXLib
---@field Subject { Create: fun(): Subject }
---@field BehaviorSubject { Create: fun(value?: unknown): BehaviorSubject }
---@field ReplaySubject { Create: fun(bufferSize?: integer): ReplaySubject }
---@field Observer { Create: fun(onNext?: function, onError?: function, onCompleted?: function): RXObserver }
---@field TimerScheduler { Create: fun(): RXTimerScheduler }
RX = {}
