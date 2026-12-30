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

/// Two lines, like film subtitles: the sentence being spoken on the bottom line, the one before it
/// above. A long sentence wraps onto a new line instead of sliding sideways.
struct CaptionBar: View {
    let done: String
    let open: String
    var width: CGFloat = 900

    static let font = NSFont.systemFont(ofSize: 22, weight: .medium)
    private var inner: CGFloat { width - 48 }

    /// The two lines to show.
    var lines: (top: String, bottom: String) {
        let o = Self.wrap(open, inner)
        if o.count >= 2 { return (o[o.count - 2], o[o.count - 1]) }
        return (Self.wrap(done, inner).last ?? "", o.first ?? "")
    }

    var body: some View {
        let l = lines
        VStack(alignment: .leading, spacing: 4) {
            Text(l.top.isEmpty ? " " : l.top).foregroundStyle(.white.opacity(0.7))
            Text(l.bottom.isEmpty ? " " : l.bottom).foregroundStyle(.white)
        }
        .font(Font(Self.font))
        .lineLimit(1)
        .frame(width: inner, alignment: .leading)
        .padding(.horizontal, 24).padding(.vertical, 14)
        .surface(RoundedRectangle(cornerRadius: 18, style: .continuous), tint: .black.opacity(0.55), fallback: .black.opacity(0.72))
        .environment(\.colorScheme, .dark)
    }

    /// Breaks text into lines that fit `width`, at spaces.
    static func wrap(_ text: String, _ width: CGFloat) -> [String] {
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

