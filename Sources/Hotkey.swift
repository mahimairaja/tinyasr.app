import AppKit
import Carbon.HIToolbox

/// Calls `onDown` when the chosen keys go down and `onUp` when they are let go, in any app.
final class Hotkey {
    var onDown: () -> Void = {}
    var onUp: () -> Void = {}
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var monitors: [Any] = []
    private var held = false

    func use(_ choice: HotkeyChoice) {
        clear()
        switch choice {
        case .optionSpace: carbon(UInt32(kVK_Space), UInt32(optionKey))
        case .controlSpace: carbon(UInt32(kVK_Space), UInt32(controlKey))
        case .fn: modifier { $0.keyCode == UInt16(kVK_Function) ? $0.modifierFlags.contains(.function) : nil }
        case .rightCommand: modifier { $0.keyCode == UInt16(kVK_RightCommand) ? $0.modifierFlags.contains(.command) : nil }
        }
    }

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

    /// For keys that are modifiers on their own (fn, right Command). `pressed` returns nil for other keys.
    private func modifier(_ pressed: @escaping (NSEvent) -> Bool?) {
        let f: (NSEvent) -> Void = { [weak self] e in
            guard let self, let p = pressed(e) else { return }
            p ? self.down() : self.up()
        }
        if let g = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: f) { monitors.append(g) }
        if let l = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged, handler: { f($0); return $0 }) { monitors.append(l) }
    }

    private func down() { if !held { held = true; onDown() } }
    private func up() { if held { held = false; onUp() } }

    private func clear() {
        if let ref { UnregisterEventHotKey(ref) }
        if let handler { RemoveEventHandler(handler) }
        ref = nil; handler = nil
        monitors.forEach { NSEvent.removeMonitor($0) }
        monitors = []
        held = false
    }
}
