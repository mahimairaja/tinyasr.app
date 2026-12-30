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
                        Image(systemName: "wifi"); Image(nsImage: NSImage(contentsOfFile: "Resources/menubar/menubar-idle@2x.png").map { $0.size = NSSize(width: 18, height: 18); $0.isTemplate = true; return $0 } ?? NSImage()).renderingMode(.template)
                        Image(systemName: "battery.75percent"); Text("Wed 1:08 PM").font(.system(size: 13))
                    }
                    .font(.system(size: 14)).padding(.horizontal, 16).frame(height: 24)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .background(scheme == .dark ? Color.black.opacity(0.35) : Color.white.opacity(0.55))
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 6) { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).opacity(0); Text("Captions"); Spacer(); Text("⌃⌥C").foregroundStyle(.secondary) }
                            .padding(.horizontal, 6).frame(height: 22)
                        HStack(spacing: 6) { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).opacity(0); Text("Caption Style").foregroundStyle(.white); Spacer(); Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.white) }
                            .padding(.horizontal, 6).frame(height: 22)
                            .background(RoundedRectangle(cornerRadius: 5).fill(Color.accentColor))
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
                    .overlay(alignment: .topTrailing) {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 6) { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)); Text("Dark") }.padding(.horizontal, 6).frame(height: 22)
                            HStack(spacing: 6) { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).opacity(0); Text("Light") }.padding(.horizontal, 6).frame(height: 22)
                        }
                        .font(.system(size: 13))
                        .padding(5).frame(width: 110, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Look.panel(scheme)))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Look.hairline(scheme)))
                        .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
                        .offset(x: 112, y: 22)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 260).padding(.top, 4)
                    Spacer()
                }
            }.frame(width: 1000, height: 260)
            save(menu, scheme, "\(dir)/tinyasr-app-ui-menu-\(tag).png")

            for style in CaptionStyle.allCases {
                let cap = ZStack(alignment: .bottom) {
                    Busy(dark: scheme == .dark)
                    CaptionBar(done: "I understand that your order arrived late and that one of the items was damaged.", open: "I have issued a full refund for the damaged item", seq: 2, maxWidth: 600, style: style)
                        .padding(.bottom, 36)
                }.frame(width: 1000, height: 260)
                let name = style == .dark ? "captions" : "captions-lightstyle"
                save(cap, scheme, "\(dir)/tinyasr-app-ui-\(name)-\(tag).png")
            }

            let pill = ZStack(alignment: .top) {
                backdrop(scheme)
                DictationPill(level: 0.6).padding(.trailing, 24).padding(.top, 160)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }.frame(width: 1000, height: 260)
            save(pill, scheme, "\(dir)/tinyasr-app-ui-dictation-\(tag).png")
            let welcome = ZStack(alignment: .topTrailing) {
                backdrop(scheme)
                WelcomeCard(ready: true).padding(.trailing, 16).padding(.top, 12)
            }.frame(width: 700, height: 220)
            save(welcome, scheme, "\(dir)/tinyasr-app-ui-welcome-\(tag).png")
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
            panel(PreviewCaptions(width: (screen.width * 0.6).rounded()).frame(width: (screen.width * 0.6).rounded(), height: 110, alignment: .bottom),
                  NSRect(x: screen.midX - (screen.width * 0.3).rounded(), y: screen.minY + screen.height * 0.25, width: (screen.width * 0.6).rounded(), height: 110)),
            panel(DictationPill(level: 0.6).frame(width: AppDelegate.pillSize.width, height: AppDelegate.pillSize.height), AppDelegate.pillFrame(on: NSScreen.main!)),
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
    @State private var seq = 0
    var body: some View {
        CaptionBar(done: done, open: open, seq: seq, maxWidth: width)
            .task {
                while !Task.isCancelled {
                    for s in Self.script {
                        let words = s.split(separator: " ")
                        for i in 1...words.count {
                            open = words[0..<i].joined(separator: " ")
                            try? await Task.sleep(for: .milliseconds(280))
                        }
                        done = s; open = ""; seq += 1
                        try? await Task.sleep(for: .milliseconds(700))
                    }
                }
            }
    }
}

/// A cluttered stand-in for a video or a web page, to check that captions read over anything.
struct Busy: View {
    let dark: Bool
    var body: some View {
        ZStack {
            LinearGradient(colors: dark ? [Color(red: 0.12, green: 0.15, blue: 0.22), Color(red: 0.30, green: 0.18, blue: 0.22)]
                                        : [Color(red: 0.98, green: 0.86, blue: 0.62), Color(red: 0.62, green: 0.82, blue: 0.96)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            ForEach(0..<14, id: \.self) { i in
                let x = CGFloat((i * 137) % 1000), y = CGFloat((i * 89) % 260)
                RoundedRectangle(cornerRadius: 12).fill([Color.orange, .pink, .white, .teal, .yellow, .purple][i % 6].opacity(dark ? 0.35 : 0.7))
                    .frame(width: 90 + CGFloat(i % 4) * 40, height: 50 + CGFloat(i % 3) * 30)
                    .rotationEffect(.degrees(Double(i * 23)))
                    .position(x: x, y: y)
            }
            VStack(alignment: .leading, spacing: 6) {
                ForEach(0..<9, id: \.self) { _ in
                    Text("Quarterly results • product roadmap • customer questions • next steps for the team")
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(dark ? .white.opacity(0.55) : .black.opacity(0.55))
                }
            }
        }
        .clipped()
    }
}
