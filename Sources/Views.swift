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

// MARK: - Menu bar panel

/// Captions on or off, how to dictate, and Quit. Nothing else.
struct MenuPanel: View {
    let state: AppState
    var onCaptions: (Bool) -> Void = { _ in }
    var onQuit: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Captions").font(.system(size: 13, weight: .medium))
                Spacer()
                Toggle("Captions", isOn: Binding(get: { state.captionsOn }, set: { onCaptions($0) }))
                    .toggleStyle(.switch).controlSize(.small).labelsHidden()
            }
            .disabled(state.model != .ready)

            Group {
                if case .downloading(let p) = state.model {
                    Text("Getting ready… \(Int(p * 100))%").monospacedDigit()
                } else if case .failed = state.model {
                    Text("Couldn't download the speech model. Check your connection.")
                } else {
                    Text("Hold ⌥ Space to dictate")
                }
            }
            .font(.system(size: 12)).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            Divider().opacity(0.6)

            Button("Quit", action: onQuit).buttonStyle(.plain).font(.system(size: 13))
        }
        .padding(14)
        .frame(width: 230)
    }
}

// MARK: - Caption bar

struct CaptionBar: View {
    let done: String
    let open: String
    var body: some View {
        (Text(done).foregroundStyle(.white) + Text(done.isEmpty || open.isEmpty ? open : " " + open).foregroundStyle(.white.opacity(0.6)))
            .font(.system(size: 22, weight: .medium))
            .lineLimit(1)
            .truncationMode(.head)
            .padding(.horizontal, 24).padding(.vertical, 12)
            .surface(RoundedRectangle(cornerRadius: 18, style: .continuous), tint: .black.opacity(0.55), fallback: .black.opacity(0.72))
            .environment(\.colorScheme, .dark)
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

