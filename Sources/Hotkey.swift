import AppKit
import Carbon.HIToolbox

/// Calls `onDown` when Option-Space goes down and `onUp` when they are let go, in any app.
final class Hotkey {
    var onDown: () -> Void = {}
    var onUp: () -> Void = {}
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var held = false

    /// Option-Space, held.
    func start() { carbon(UInt32(kVK_Space), UInt32(optionKey)) }

    private func carbon(_ key: UInt32, _ mods: UInt32) {
        var types = [EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
                     EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))]
        let me = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, data in
            guard let event, let data else { return noErr }
            let h = Unmanaged<Hotkey>.fromOpaque(data).takeUnretainedValue()
            if GetEventKind(event) == UInt32(kEventHotKeyPressed) { h.down() } else { h.up() }
            return noErr
        }, 2, &types, me, &handler)
        let id = EventHotKeyID(signature: OSType(0x54415352), id: 1) // "TASR"
        RegisterEventHotKey(key, mods, id, GetApplicationEventTarget(), 0, &ref)
    }

    private func down() { if !held { held = true; onDown() } }
    private func up() { if held { held = false; onUp() } }
}
