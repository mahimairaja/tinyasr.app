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
    static func tile(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.035)
    }
}

/// The app's mark: a few bars of a sound wave in a rounded square.
struct Mark: View {
    var size: CGFloat = 28
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .fill(LinearGradient(colors: [Look.accent, Color(red: 0.70, green: 0.08, blue: 0.18)], startPoint: .top, endPoint: .bottom))
            .frame(width: size, height: size)
            .overlay(
                HStack(spacing: size * 0.07) {
                    ForEach([0.30, 0.62, 0.95, 0.55, 0.36], id: \.self) { h in
                        Capsule().fill(.white).frame(width: size * 0.085, height: size * 0.62 * h)
                    }
                }
            )
            .accessibilityHidden(true)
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
    @Environment(\.colorScheme) var scheme

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<9, id: \.self) { i in
                let shape: [CGFloat] = [0.3, 0.5, 0.75, 0.95, 1.0, 0.9, 0.7, 0.5, 0.3]
                Capsule().fill(Look.accent)
                    .frame(width: 3.5, height: 5 + 20 * shape[i] * CGFloat(max(0.12, level)))
            }
        }
        .frame(height: 26)
        .padding(.horizontal, 20).padding(.vertical, 10)
        .surface(Capsule(), fallback: Look.panel(scheme))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 5)
        .fixedSize()
        .accessibilityLabel("Listening")
    }
}

