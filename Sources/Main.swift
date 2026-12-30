import AppKit

@main
enum Main {
    static func main() {
        let args = CommandLine.arguments
        let app = NSApplication.shared
        if let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count {
            app.setActivationPolicy(.prohibited)
            Snapshot.run(into: args[i + 1])
            return
        }
        if args.contains("--preview") {
            app.setActivationPolicy(.accessory)
            Snapshot.preview()
            return
        }
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}
