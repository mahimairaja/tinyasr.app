import AppKit
import SwiftUI

/// `TinyASR --snapshot DIR` draws every screen in light and dark to PNG files, for reviewing the design.
enum Snapshot {
    static func run(into dir: String) {
        let s = AppState()
        s.model = .ready
        s.mic = .granted
        s.accessibility = .granted
        s.lastDictation = "Can we move the review to Thursday at three? I'll send the notes before then."

        func backdrop(_ scheme: ColorScheme) -> some View {
            LinearGradient(colors: scheme == .dark
                           ? [Color(red: 0.10, green: 0.11, blue: 0.16), Color(red: 0.19, green: 0.12, blue: 0.20)]
                           : [Color(red: 0.86, green: 0.89, blue: 0.96), Color(red: 0.96, green: 0.88, blue: 0.90)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        func card<V: View>(_ v: V, _ scheme: ColorScheme) -> some View {
            v.background(Look.panel(scheme))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Look.hairline(scheme)))
                .shadow(color: .black.opacity(0.22), radius: 24, y: 10)
        }

        for scheme in [ColorScheme.light, .dark] {
            let tag = scheme == .dark ? "dark" : "light"
            save(ZStack { backdrop(scheme); card(MenuPanel(state: s), scheme) }.padding(0).frame(width: 420, height: 380),
                 scheme, "\(dir)/tinyasr-app-ui-menu-\(tag).png")

            let cap = ZStack(alignment: .bottom) {
                LinearGradient(colors: [Color(red: 0.16, green: 0.22, blue: 0.30), Color(red: 0.32, green: 0.28, blue: 0.24)], startPoint: .top, endPoint: .bottom)
                CaptionBar(done: "I understand that your order arrived late and that one of the items was damaged.",
                           open: "I have issued a full refund for the damaged", size: 22)
                    .frame(width: 900).padding(.bottom, 40)
            }.frame(width: 1000, height: 300)
            save(cap, scheme, "\(dir)/tinyasr-app-ui-captions-\(tag).png")

            let pill = ZStack {
                backdrop(scheme)
                VStack(spacing: 22) {
                    DictationPill(state: .listening, level: 0.5, text: "")
                    DictationPill(state: .listening, level: 0.7, text: "Can we move the review to Thursday at three")
                    DictationPill(state: .finishing, level: 0, text: "")
                }
            }.frame(width: 620, height: 260)
            save(pill, scheme, "\(dir)/tinyasr-app-ui-dictation-\(tag).png")

            for step in SetupStep.allCases {
                let st = AppState()
                st.model = step == .model ? .downloading(0.42) : .missing
                let v = ZStack { backdrop(scheme); card(Onboarding(state: st, step: step), scheme) }.frame(width: 660, height: 540)
                save(v, scheme, "\(dir)/tinyasr-app-ui-setup-\(step.rawValue)-\(tag).png")
            }

            save(ZStack { backdrop(scheme); card(SettingsPane(state: s), scheme) }.frame(width: 540, height: 430),
                 scheme, "\(dir)/tinyasr-app-ui-settings-\(tag).png")
        }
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
