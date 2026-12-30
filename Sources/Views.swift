import SwiftUI

// MARK: - Look

enum Look {
    static let accent = Color(red: 0.89, green: 0.20, blue: 0.27)
    static let captions = Color.blue
    static let model = Color.blue
    static let typing = Color.indigo
    static let systemAudio = Color.teal
    static let done = Color.green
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
    }
}

struct Shortcut: View {
    let choice: HotkeyChoice
    var scale: CGFloat = 1
    var body: some View {
        HStack(spacing: 3 * scale) { ForEach(choice.keys, id: \.self) { KeyCap(text: $0).scaleEffect(scale).padding(.horizontal, (scale - 1) * 10) } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(choice.spoken)
    }
}

struct KeyCap: View {
    let text: String
    @Environment(\.colorScheme) var scheme
    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .padding(.horizontal, 6).frame(minWidth: 20, minHeight: 20)
            .surface(RoundedRectangle(cornerRadius: 6, style: .continuous), fallback: Look.tile(scheme))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Look.hairline(scheme)))
    }
}

// MARK: - Menu bar panel

struct MenuPanel: View {
    let state: AppState
    var onCaptions: (Bool) -> Void = { _ in }
    var onSettings: () -> Void = {}
    var onSetup: () -> Void = {}
    var onQuit: () -> Void = {}
    @Environment(\.colorScheme) var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Mark(size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("TinyASR").font(.system(size: 14, weight: .semibold))
                    Text("Offline speech to text").font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                status
            }

            VStack(spacing: 8) {
                row(icon: "captions.bubble.fill", tint: Look.captions, title: "Live captions",
                    detail: state.captionsOn ? "Listening to your Mac" : "Anything your Mac plays") {
                    Toggle("Live captions", isOn: Binding(get: { state.captionsOn }, set: { onCaptions($0) }))
                        .toggleStyle(.switch).controlSize(.small).labelsHidden()
                        .disabled(state.model != .ready)
                }
                row(icon: "mic.fill", tint: Look.accent, title: "Dictation",
                    detail: state.dictation == .idle ? "Types into any app" : "Listening…") {
                    Shortcut(choice: state.hotkey)
                }
            }
            .glassGroup(spacing: 8)

            if !state.lastDictation.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("LAST DICTATION").font(.system(size: 9.5, weight: .semibold)).foregroundStyle(.tertiary)
                    Text(state.lastDictation).font(.system(size: 12)).lineLimit(2).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 2)
            }

            Divider().opacity(0.6)

            HStack(spacing: 14) {
                footerButton("Settings…", action: onSettings)
                if state.needsSetup {
                    footerButton("Finish setup", action: onSetup)
                }
                Spacer()
                footerButton("Quit", action: onQuit)
            }
        }
        .padding(16)
        .frame(width: 320)
    }

    @ViewBuilder var status: some View {
        switch state.model {
        case .ready:
            Label("Ready", systemImage: "checkmark.circle.fill").labelStyle(Chip(color: .green))
        case .downloading(let p):
            Label("\(Int(p * 100))%", systemImage: "arrow.down.circle.fill").labelStyle(Chip(color: .blue))
        case .missing:
            Label("Setup", systemImage: "circle.dashed").labelStyle(Chip(color: .orange))
        case .failed:
            Label("Error", systemImage: "exclamationmark.triangle.fill").labelStyle(Chip(color: .red))
        }
    }

    func row<T: View>(icon: String, tint: Color, title: String, detail: String, @ViewBuilder trailing: () -> T) -> some View {
        HStack(spacing: 11) {
            RoundedRectangle(cornerRadius: 7, style: .continuous).fill(tint.gradient)
                .frame(width: 28, height: 28)
                .overlay(Image(systemName: icon).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .medium))
                Text(detail).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            trailing()
        }
        .padding(10)
        .surface(RoundedRectangle(cornerRadius: 12, style: .continuous), interactive: true, fallback: Look.tile(scheme))
    }

    func footerButton(_ t: String, action: @escaping () -> Void) -> some View {
        Button(t, action: action).buttonStyle(.plain).font(.system(size: 12)).foregroundStyle(.secondary)
    }
}

struct Chip: LabelStyle {
    let color: Color
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.font(.system(size: 10, weight: .bold)).foregroundStyle(color)
            configuration.title.font(.system(size: 11, weight: .medium))
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(Capsule().fill(color.opacity(0.13)))
    }
}

// MARK: - Caption bar

struct CaptionBar: View {
    let done: String
    let open: String
    var size: CGFloat = 22
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(done.isEmpty ? " " : done)
                .foregroundStyle(.white)
            Text(open.isEmpty ? " " : open)
                .foregroundStyle(.white.opacity(0.55))
        }
        .font(.system(size: size, weight: .medium))
        .lineLimit(1)
        .truncationMode(.head)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 26).padding(.vertical, 16)
        .surface(RoundedRectangle(cornerRadius: 22, style: .continuous), tint: .black.opacity(0.55), fallback: .black.opacity(0.72))
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Dictation indicator

struct DictationPill: View {
    let state: DictationState
    let level: Float
    let text: String
    @Environment(\.colorScheme) var scheme

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(Look.accent.opacity(0.18)).frame(width: 26, height: 26)
                    .scaleEffect(1 + CGFloat(level) * 0.5)
                Circle().fill(Look.accent).frame(width: 10, height: 10)
            }
            if state == .finishing {
                ProgressView().controlSize(.small)
                Text("Typing…").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
            } else if text.isEmpty {
                Bars(level: level)
                Text("Listening").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
            } else {
                Text(text).font(.system(size: 13, weight: .medium)).lineLimit(1).truncationMode(.head)
                    .frame(maxWidth: 340, alignment: .leading)
            }
        }
        .padding(.leading, 8).padding(.trailing, 16).padding(.vertical, 7)
        .surface(Capsule(), fallback: Look.panel(scheme))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 5)
        .fixedSize()
    }
}

struct Bars: View {
    let level: Float
    var body: some View {
        HStack(spacing: 2.5) {
            ForEach(0..<7, id: \.self) { i in
                let shape: [CGFloat] = [0.35, 0.6, 0.9, 1.0, 0.8, 0.55, 0.3]
                Capsule().fill(Look.accent.opacity(0.85))
                    .frame(width: 3, height: 4 + 14 * shape[i] * CGFloat(max(0.15, level)))
            }
        }
        .frame(height: 18)
    }
}

// MARK: - Onboarding

enum SetupStep: Int, CaseIterable { case welcome, model, microphone, accessibility, systemAudio, done }

struct Onboarding: View {
    let state: AppState
    @State var step: SetupStep = .welcome
    var onDownload: () -> Void = {}
    var onMic: () -> Void = {}
    var onAccessibility: () -> Void = {}
    var onSystemAudio: () -> Void = {}
    var onFinish: () -> Void = {}
    @Environment(\.colorScheme) var scheme

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 34)
            hero.frame(height: 96)
            Spacer().frame(height: 22)
            Text(title).font(.system(size: 22, weight: .semibold)).multilineTextAlignment(.center)
            Spacer().frame(height: 10)
            Text(detail).font(.system(size: 13)).foregroundStyle(.secondary)
                .multilineTextAlignment(.center).lineSpacing(2).frame(maxWidth: 380)
                .fixedSize(horizontal: false, vertical: true)
            Spacer().frame(height: 22)
            extra
            Spacer(minLength: 16)
            HStack {
                dots
                Spacer()
                if step != .welcome && step != .done {
                    Button("Not now") { advance() }.buttonStyle(.plain).foregroundStyle(.secondary).font(.system(size: 13))
                        .padding(.trailing, 12)
                }
                PrimaryButton(title: primaryTitle, action: primary)
                    .disabled(primaryDisabled)
            }
            .padding(.horizontal, 28).padding(.bottom, 24)
        }
        .frame(width: 560, height: 440)
        .background(Look.panel(scheme))
    }

    @ViewBuilder var hero: some View {
        switch step {
        case .welcome: Mark(size: 88).shadow(color: Look.accent.opacity(0.35), radius: 18, y: 8)
        case .model: symbol("arrow.down.circle.fill", Look.model)
        case .microphone: symbol("mic.fill", Look.accent)
        case .accessibility: symbol("keyboard.fill", Look.typing)
        case .systemAudio: symbol("speaker.wave.2.fill", Look.systemAudio)
        case .done: symbol("checkmark", Look.done)
        }
    }

    func symbol(_ name: String, _ c: Color) -> some View {
        RoundedRectangle(cornerRadius: 24, style: .continuous).fill(c.gradient).frame(width: 88, height: 88)
            .overlay(Image(systemName: name).font(.system(size: 38, weight: .semibold)).foregroundStyle(.white))
            .shadow(color: c.opacity(0.3), radius: 16, y: 8)
    }

    var title: String {
        switch step {
        case .welcome: return "Welcome to TinyASR"
        case .model: return "Get the speech model"
        case .microphone: return "Let TinyASR hear you"
        case .accessibility: return "Let TinyASR type for you"
        case .systemAudio: return "Captions for anything you play"
        case .done: return "You're all set"
        }
    }

    var detail: String {
        switch step {
        case .welcome:
            return "Live captions for anything your Mac plays, and dictation into any app. Everything runs on your Mac's GPU. Nothing you say or hear leaves this Mac."
        case .model:
            return "TinyASR understands English, Spanish, Italian and Portuguese. The model is a one-time 32 MB download from Hugging Face. After that, TinyASR works with no internet."
        case .microphone:
            return "Dictation listens only while you hold \(state.hotkey.keys.joined(separator: " ")). Nothing is recorded or kept."
        case .accessibility:
            return "To put your words where your cursor is, TinyASR pastes them into the app you're using. macOS asks you to allow this under Accessibility."
        case .systemAudio:
            return "Captions read the sound your Mac plays, from a call, a video or a podcast. macOS asks once. You'll keep hearing everything as usual."
        case .done:
            return "Hold \(state.hotkey.keys.joined(separator: " ")) anywhere and talk. Turn on captions from the menu bar."
        }
    }

    @ViewBuilder var extra: some View {
        switch step {
        case .model:
            switch state.model {
            case .downloading(let p):
                VStack(spacing: 6) {
                    Meter(value: p).frame(width: 300)
                    Text("\(Int(p * 32)) of 32 MB").font(.system(size: 11)).foregroundStyle(.secondary).monospacedDigit()
                }
            case .ready: Label("Downloaded", systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.system(size: 13, weight: .medium))
            case .failed(let why): Text(why).font(.system(size: 12)).foregroundStyle(.red)
            case .missing: EmptyView()
            }
        case .microphone: grantedBadge(state.mic)
        case .accessibility: grantedBadge(state.accessibility)
        case .systemAudio: grantedBadge(state.systemAudio)
        case .done:
            Shortcut(choice: state.hotkey, scale: 1.3)
        default: EmptyView()
        }
    }

    @ViewBuilder func grantedBadge(_ p: Permission) -> some View {
        if p == .granted {
            Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.system(size: 13, weight: .medium))
        } else if p == .denied {
            Text("Turned off in System Settings > Privacy & Security").font(.system(size: 12)).foregroundStyle(.orange)
        }
    }

    var dots: some View {
        HStack(spacing: 6) {
            ForEach(SetupStep.allCases, id: \.self) { s in
                Capsule().fill(s == step ? Look.accent : Color.secondary.opacity(0.3))
                    .frame(width: s == step ? 16 : 6, height: 6)
            }
        }
    }

    var granted: Bool {
        switch step {
        case .model: return state.model == .ready
        case .microphone: return state.mic == .granted
        case .accessibility: return state.accessibility == .granted
        case .systemAudio: return state.systemAudio == .granted
        default: return false
        }
    }

    var primaryTitle: String {
        if granted { return "Continue" }
        switch step {
        case .welcome: return "Get started"
        case .model: if case .downloading = state.model { return "Downloading…" }; return "Download"
        case .microphone, .systemAudio: return "Allow"
        case .accessibility: return "Open Settings"
        case .done: return "Start using TinyASR"
        }
    }

    var primaryDisabled: Bool { if case .downloading = state.model, step == .model { return true }; return false }

    func primary() {
        if granted { advance(); return }
        switch step {
        case .welcome: advance()
        case .model: onDownload()
        case .microphone: onMic()
        case .accessibility: onAccessibility()
        case .systemAudio: onSystemAudio()
        case .done: onFinish()
        }
    }

    func advance() {
        if let next = SetupStep(rawValue: step.rawValue + 1) { withAnimation(.easeInOut(duration: 0.2)) { step = next } }
    }
}

// MARK: - Settings

struct SettingsPane: View {
    @Bindable var state: AppState
    var onOpenPrivacy: (String) -> Void = { _ in }

    var body: some View {
        Form {
            Section("Dictation") {
                Picker("Shortcut", selection: $state.hotkey) {
                    ForEach(HotkeyChoice.allCases) { Text($0.title).tag($0) }
                }
            }
            Section("Captions") {
                Picker("Text size", selection: $state.captionSize) {
                    ForEach(CaptionSize.allCases) { Text($0.rawValue.capitalized).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            Section("Permissions") {
                PermissionRow(title: "Microphone", icon: "mic.fill", value: state.mic) { onOpenPrivacy("Privacy_Microphone") }
                PermissionRow(title: "Accessibility", icon: "keyboard.fill", value: state.accessibility) { onOpenPrivacy("Privacy_Accessibility") }
                PermissionRow(title: "System audio", icon: "speaker.wave.2.fill", value: state.systemAudio) { onOpenPrivacy("Privacy_AudioCapture") }
            }
            Section("Model") {
                LabeledContent("Languages", value: "English, Spanish, Italian, Portuguese")
                LabeledContent("Runs on", value: "This Mac's GPU, offline")
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 520)
    }
}

struct PermissionRow: View {
    let title: String
    let icon: String
    let value: Permission
    var open: () -> Void
    var body: some View {
        LabeledContent {
            if value == .granted {
                Label("Allowed", systemImage: "checkmark.circle.fill").labelStyle(Chip(color: Look.done))
            } else {
                Button("Open Settings", action: open).controlSize(.small)
            }
        } label: {
            Label(title, systemImage: icon)
        }
    }
}

struct Primary: ButtonStyle {
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .frame(minWidth: 132).padding(.vertical, 9).padding(.horizontal, 14)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Look.accent.gradient.opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)))
            .contentShape(Rectangle())
    }
}

struct Meter: View {
    let value: Double
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.2))
                Capsule().fill(Look.accent.gradient).frame(width: max(6, g.size.width * value))
            }
        }
        .frame(height: 6)
        .accessibilityElement()
        .accessibilityLabel("Download progress")
        .accessibilityValue("\(Int(value * 100)) percent")
    }
}
