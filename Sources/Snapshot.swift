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
            let s = AppState(); s.model = .ready
            let menu = ZStack {
                backdrop(scheme)
                MenuPanel(state: s).background(Look.panel(scheme))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Look.hairline(scheme)))
                    .shadow(color: .black.opacity(0.22), radius: 24, y: 10)
            }.frame(width: 1000, height: 260)
            save(menu, scheme, "\(dir)/tinyasr-app-ui-menu-\(tag).png")

            let cap = ZStack(alignment: .bottom) {
                LinearGradient(colors: [Color(red: 0.16, green: 0.22, blue: 0.30), Color(red: 0.32, green: 0.28, blue: 0.24)], startPoint: .top, endPoint: .bottom)
                CaptionBar(done: "and that one of the items was damaged.", open: "I have issued a full refund")
                    .padding(.bottom, 36)
            }.frame(width: 1000, height: 260)
            save(cap, scheme, "\(dir)/tinyasr-app-ui-captions-\(tag).png")

            let pill = ZStack(alignment: .bottom) {
                backdrop(scheme)
                DictationPill(level: 0.6).padding(.bottom, 30)
            }.frame(width: 1000, height: 260)
            save(pill, scheme, "\(dir)/tinyasr-app-ui-dictation-\(tag).png")
        }
    }

    /// `TinyASR --preview` puts the caption bar, the dictation indicator and the setup window on screen
    /// with sample text for a minute, so the Liquid Glass look can be seen for real.
    static func preview() {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        let s = AppState(); s.model = .ready
        func panel<V: View>(_ v: V, _ rect: NSRect) -> NSPanel {
            let p = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.level = .statusBar; p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
            p.contentView = NSHostingView(rootView: v)
            p.orderFrontRegardless()
            return p
        }
        let keep: [NSWindow] = [
            panel(CaptionBar(done: "and that one of the items was damaged.", open: "I have issued a full refund").frame(width: 900, height: 80, alignment: .bottom),
                  NSRect(x: screen.midX - 450, y: screen.minY + 110, width: 900, height: 80)),
            panel(DictationPill(level: 0.6).frame(width: 200, height: 70), NSRect(x: screen.midX - 100, y: screen.minY + 24, width: 200, height: 70)),
            panel(MenuPanel(state: s).surface(RoundedRectangle(cornerRadius: 12, style: .continuous), fallback: Look.panel(.dark)),
                  NSRect(x: screen.maxX - 260, y: screen.maxY - 190, width: 230, height: 160)),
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
