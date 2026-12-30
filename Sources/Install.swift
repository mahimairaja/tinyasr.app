import AppKit

/// When the app is opened straight from Downloads, macOS runs it from a hidden read-only copy
/// (App Translocation), and the permissions it is given may not stick. So the first thing it does
/// there is offer to move itself into Applications and open that copy instead.
enum Install {
    static let target = URL(fileURLWithPath: "/Applications/TinyASR.app")

    static var needsMove: Bool {
        let path = Bundle.main.bundlePath
        if path.hasPrefix("/Applications/") { return false }
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0].path
        return path.contains("/AppTranslocation/") || path.hasPrefix(downloads + "/")
    }

    /// Asks once per launch. Returns true when the app is moving and about to quit.
    static func offerMove() -> Bool {
        guard needsMove else { return false }
        let a = NSAlert()
        a.messageText = "Move TinyASR to Applications?"
        a.informativeText = "It is running from your Downloads folder. In Applications it is easy to find, and macOS keeps the permissions you give it."
        a.addButton(withTitle: "Move to Applications")
        a.addButton(withTitle: "Not Now")
        NSApp.activate(ignoringOtherApps: true)
        guard a.runModal() == .alertFirstButtonReturn else { return false }
        do {
            let fm = FileManager.default
            if fm.fileExists(atPath: target.path) { try fm.trashItem(at: target, resultingItemURL: nil) }
            try fm.copyItem(at: Bundle.main.bundleURL, to: target)
            // The copy is the one the person just chose to open, so it no longer needs the warning.
            let x = Process()
            x.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
            x.arguments = ["-dr", "com.apple.quarantine", target.path]
            try x.run(); x.waitUntilExit()
            let open = Process()
            open.executableURL = URL(fileURLWithPath: "/bin/sh")
            open.arguments = ["-c", "sleep 1; /usr/bin/open -n \"$0\"", target.path]
            try open.run()
            NSApp.terminate(nil)
            return true
        } catch {
            let e = NSAlert()
            e.messageText = "Could not move TinyASR"
            e.informativeText = "Drag TinyASR from Downloads into Applications yourself, then open it there.\n\n\(error.localizedDescription)"
            e.runModal()
            return false
        }
    }
}
