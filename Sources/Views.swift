import AppKit
import SwiftUI

// MARK: - Look

enum Look {
    static let accent = Color(red: 0.89, green: 0.20, blue: 0.27)
    static func panel(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(white: 0.13).opacity(0.96) : Color(white: 0.985).opacity(0.97)
    }
    static func hairline(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.08)
    }
}

// MARK: - Caption bar

/// Two lines, like film subtitles, each centred. The sentence being spoken is on the bottom line at
/// full white; the one before it sits above, smaller and dimmer. When a sentence ends it slides up
/// and the older line fades away. A long sentence wraps onto a new line instead of sliding sideways.
/// The box hugs the text, up to `maxWidth`.
struct CaptionBar: View {
    let done: String
    let open: String
    var seq = 0 // which sentence `open` is; `done` is the one before
    var maxWidth: CGFloat = 900
    var style: CaptionStyle = .dark

    static let now = NSFont.systemFont(ofSize: 23, weight: .medium)
    static let before = NSFont.systemFont(ofSize: 19, weight: .regular)
    static let padH: CGFloat = 22, padV: CGFloat = 14

    private var ink: Color { style == .dark ? .white : .black }

    struct Line: Identifiable, Equatable { let id: String; let text: String; let current: Bool }

    var lines: [Line] {
        let inner = maxWidth - Self.padH * 2
        let o = Self.wrap(open, inner, Self.now)
        var out: [Line] = []
        if o.count >= 2 {
            out.append(Line(id: "\(seq).\(o.count - 2)", text: o[o.count - 2], current: false))
            out.append(Line(id: "\(seq).\(o.count - 1)", text: o[o.count - 1], current: true))
        } else {
            let d = Self.wrap(done, inner, Self.now)
            if let last = d.last { out.append(Line(id: "\(seq - 1).\(d.count - 1)", text: d.count > 1 ? "…" + last : last, current: false)) }
            if let first = o.first { out.append(Line(id: "\(seq).0", text: first, current: true)) }
        }
        return out
    }

    var body: some View {
        let ls = lines
        VStack(spacing: 4) {
            ForEach(ls) { l in
                Text(l.text)
                    .font(Font(l.current ? Self.now : Self.before))
                    .foregroundStyle(ink.opacity(l.current ? 1 : 0.6))
                    .lineLimit(1)
                    .frame(height: l.current ? 30 : 25)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .bottom)), removal: .opacity))
            }
        }
        .fixedSize()
        .padding(.horizontal, Self.padH).padding(.vertical, Self.padV)
        .surface(RoundedRectangle(cornerRadius: 14, style: .continuous),
                 tint: style == .dark ? .black.opacity(0.75) : .white.opacity(0.8),
                 fallback: style == .dark ? .black.opacity(0.88) : Color(white: 0.97).opacity(0.96))
        .environment(\.colorScheme, style == .dark ? .dark : .light)
        .animation(.easeOut(duration: 0.22), value: ls)
    }

    /// Breaks text into lines that fit `width`, at spaces.
    static func wrap(_ text: String, _ width: CGFloat, _ font: NSFont) -> [String] {
        let attrs: [NSAttributedString.Key: Any] = [.font: font]
        var lines: [String] = [], line = ""
        for word in text.split(separator: " ") {
            let next = line.isEmpty ? String(word) : line + " " + word
            if !line.isEmpty, (next as NSString).size(withAttributes: attrs).width > width {
                lines.append(line); line = String(word)
            } else {
                line = next
            }
        }
        if !line.isEmpty { lines.append(line) }
        return lines
    }
}

// MARK: - Dictation indicator

/// A small waveform that moves with your voice while you hold the keys.
struct DictationPill: View {
    let level: Float

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<9, id: \.self) { i in
                let shape: [CGFloat] = [0.3, 0.5, 0.75, 0.95, 1.0, 0.9, 0.7, 0.5, 0.3]
                Capsule().fill(Look.accent)
                    .frame(width: 5, height: 7 + 28 * shape[i] * CGFloat(max(0.12, level)))
            }
        }
        .frame(height: 36)
        .padding(.horizontal, 26).padding(.vertical, 14)
        .surface(Capsule(), tint: .black.opacity(0.7), fallback: Color(white: 0.08).opacity(0.92))
        .shadow(color: .black.opacity(0.25), radius: 14, y: 6)
        .fixedSize()
        .accessibilityLabel("Listening")
    }
}

// MARK: - Welcome

/// Shown at launch, and again when the app is opened while it is already running, because a menu
/// bar app has no window and would otherwise look as if nothing happened.
struct WelcomeCard: View {
    let ready: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("TinyASR is running in the menu bar")
                .font(.system(size: 14, weight: .semibold))
            Text(ready ? "Hold ⌥ Space to dictate. Press ⌃⌥C for captions."
                       : "It is downloading its speech model (34 MB). The menu bar shows how far along it is.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("No t. in the menu bar? It may be hidden by a full menu bar or the notch. Hold ⌘ and drag other icons out to make room.")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: 300, alignment: .leading)
        .padding(16)
        .surface(RoundedRectangle(cornerRadius: 16, style: .continuous), fallback: Look.panel(.dark))
        .environment(\.colorScheme, .dark)
        .shadow(color: .black.opacity(0.25), radius: 14, y: 6)
        .accessibilityElement(children: .combine)
    }
}
