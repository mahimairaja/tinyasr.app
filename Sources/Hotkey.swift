import AppKit
import Carbon.HIToolbox

/// A system-wide shortcut. Calls `onDown` when it goes down and `onUp` when it is let go, in any
/// app, with no permission needed.
final class Hotkey {
    var onDown: () -> Void = {}
    var onUp: () -> Void = {}
    private let key: UInt32, mods: UInt32, id: UInt32
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var held = false

    /// Option-Space, held to dictate.
    static func dictation() -> Hotkey { Hotkey(UInt32(kVK_Space), UInt32(optionKey), id: 1) }
    /// Control-Option-C, pressed to turn captions on or off.
    static func captions() -> Hotkey { Hotkey(UInt32(kVK_ANSI_C), UInt32(controlKey | optionKey), id: 2) }

    init(_ key: UInt32, _ mods: UInt32, id: UInt32) { self.key = key; self.mods = mods; self.id = id }

    func start() {
        var types = [EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
                     EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))]
        let me = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, data in
            guard let event, let data else { return OSStatus(eventNotHandledErr) }
            let h = Unmanaged<Hotkey>.fromOpaque(data).takeUnretainedValue()
            var hk = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &hk)
            // Every shortcut's handler sees every shortcut; leave the others' events alone.
            guard hk.id == h.id else { return OSStatus(eventNotHandledErr) }
            if GetEventKind(event) == UInt32(kEventHotKeyPressed) { h.down() } else { h.up() }
            return noErr
        }, 2, &types, me, &handler)
        RegisterEventHotKey(key, mods, EventHotKeyID(signature: OSType(0x54415352), id: id), GetApplicationEventTarget(), 0, &ref) // "TASR"
    }

    private func down() { if !held { held = true; onDown() } }
    private func up() { if held { held = false; onUp() } }
}
