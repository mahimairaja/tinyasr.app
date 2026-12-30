import AppKit
import ApplicationServices

/// Puts text where the cursor is.
enum Typer {
    static var permission: Permission { AXIsProcessTrusted() ? .granted : .unknown }

    /// Shows the macOS prompt that sends people to Accessibility settings.
    static func ask() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }


    /// Types the text into the focused app as keystrokes, so the clipboard is never touched.
    static func type(_ text: String) {
        let src = CGEventSource(stateID: .combinedSessionState)
        let units = Array(text.utf16)
        var i = 0
        while i < units.count {
            var n = min(20, units.count - i) // apps accept up to 20 characters per key event
            if n < units.count - i, UTF16.isLeadSurrogate(units[i + n - 1]) { n -= 1 }
            var chunk = Array(units[i..<i + n])
            for down in [true, false] {
                let e = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: down)
                e?.flags = []
                e?.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: &chunk)
                e?.post(tap: .cghidEventTap)
            }
            i += n
        }
    }
}
