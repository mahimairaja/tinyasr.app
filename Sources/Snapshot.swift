import AppKit
import SwiftUI

/// `TinyASR --snapshot DIR` draws every screen in light and dark to PNG files, for reviewing the design.
enum Snapshot {
    static func run(into dir: String) {
        GlassSwitch.on = false
        func backdrop(_ scheme: ColorScheme) -> some View {
            LinearGradient(colors: scheme == .dark
                           ? [Color(red: 0.10, green: 0.11, blue: 0.16), Color(red: 0.19, green: 0.12, blue: 0.20)]
                           : [Color(red: 0.86, green: 0.89, blue: 0.96), Color(red: 0.96, green: 0.88, blue: 0.90)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        for scheme in [ColorScheme.light, .dark] {
            let tag = scheme == .dark ? "dark" : "light"
            // A drawing of the native menu (the real one can't be drawn offscreen).
            let menu = ZStack(alignment: .topTrailing) {
                backdrop(scheme)
                VStack(spacing: 0) {
                    HStack(spacing: 18) {
                        Image(systemName: "wifi"); Image(systemName: "waveform").fontWeight(.semibold)
                        Image(systemName: "battery.75percent"); Text("Wed 1:08 PM").font(.system(size: 13))
                    }
                    .font(.system(size: 14)).padding(.horizontal, 16).frame(height: 24)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .background(scheme == .dark ? Color.black.opacity(0.35) : Color.white.opacity(0.55))
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 6) { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).opacity(0); Text("Captions") }
                            .padding(.horizontal, 6).frame(height: 22)
                        HStack(spacing: 6) { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).opacity(0); Text("Hold ⌥ Space to dictate").foregroundStyle(.secondary) }
                            .padding(.horizontal, 6).frame(height: 22)
                        Divider().padding(.vertical, 5).padding(.horizontal, 10)
                        HStack(spacing: 6) { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).opacity(0); Text("Quit TinyASR"); Spacer(); Text("⌘Q").foregroundStyle(.secondary) }
                            .padding(.horizontal, 6).frame(height: 22)
                    }
                    .font(.system(size: 13))
                    .padding(.vertical, 5).padding(.horizontal, 5)
                    .frame(width: 230)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Look.panel(scheme)))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Look.hairline(scheme)))
                    .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 150).padding(.top, 4)
                    Spacer()
                }
            }.frame(width: 1000, height: 260)
            save(menu, scheme, "\(dir)/tinyasr-app-ui-menu-\(tag).png")

            let cap = ZStack(alignment: .bottom) {
                LinearGradient(colors: [Color(red: 0.16, green: 0.22, blue: 0.30), Color(red: 0.32, green: 0.28, blue: 0.24)], startPoint: .top, endPoint: .bottom)
                CaptionBar(done: "I understand that your order arrived late and that one of the items was damaged.", open: "I have issued a full refund for the damaged item", width: 600)
                    .padding(.bottom, 36)
            }.frame(width: 1000, height: 260)
            save(cap, scheme, "\(dir)/tinyasr-app-ui-captions-\(tag).png")

            let pill = ZStack(alignment: .top) {
                backdrop(scheme)
                DictationPill(level: 0.6).padding(.top, 10)
            }.frame(width: 1000, height: 260)
            save(pill, scheme, "\(dir)/tinyasr-app-ui-dictation-\(tag).png")
        }
    }

    /// `TinyASR --preview` puts the caption bar, the dictation indicator and the setup window on screen
    /// with sample text for a minute, so the Liquid Glass look can be seen for real.
    static func preview() {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        func panel<V: View>(_ v: V, _ rect: NSRect) -> NSPanel {
            let p = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.level = .statusBar; p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
            p.contentView = NSHostingView(rootView: v)
            p.orderFrontRegardless()
            return p
        }
        let keep: [NSWindow] = [
            panel(PreviewCaptions(width: (screen.width * 0.6).rounded()).frame(width: (screen.width * 0.6).rounded(), height: 100, alignment: .bottom),
                  NSRect(x: screen.midX - (screen.width * 0.3).rounded(), y: screen.minY + screen.height * 0.25, width: (screen.width * 0.6).rounded(), height: 100)),
            panel(DictationPill(level: 0.6).frame(width: 140, height: 60), AppDelegate.pillFrame(on: NSScreen.main!)),
        ]
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { _ = keep; NSApp.terminate(nil) }
        NSApp.run()
    }

    static func save<V: View>(_ view: V, _ scheme: ColorScheme, _ path: String) {
        let host = NSHostingView(rootView: view.environment(\.colorScheme, scheme))
        host.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        let size = host.fittingSize
        host.frame = NSRect(origin: .zero, size: size)
        let win = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        win.appearance = host.appearance
        win.contentView = host
        host.layoutSubtreeIfNeeded()
        host.display()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}

/// Plays a few sample sentences word by word, the way live captions arrive.
struct PreviewCaptions: View {
    let width: CGFloat
    static let script = ["Thank you for calling customer support.",
                         "I understand that your order arrived late and that one of the items was damaged.",
                         "I am sorry about that.",
                         "I have issued a full refund for the damaged item, and I have also added a credit to your account for the delay."]
    @State private var done = ""
    @State private var open = ""
    var body: some View {
        CaptionBar(done: done, open: open, width: width)
            .task {
                while !Task.isCancelled {
                    for s in Self.script {
                        let words = s.split(separator: " ")
                        for i in 1...words.count {
                            open = words[0..<i].joined(separator: " ")
                            try? await Task.sleep(for: .milliseconds(280))
                        }
                        done = s; open = ""
                        try? await Task.sleep(for: .milliseconds(700))
                    }
                }
            }
    }
}
