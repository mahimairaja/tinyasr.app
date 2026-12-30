import Foundation
import Observation

enum ModelState: Equatable {
    case missing
    case downloading(Double) // 0...1
    case ready
    case failed(String)
}

enum DictationState: Equatable { case idle, listening, finishing }

enum Permission: Equatable { case unknown, granted, denied }

/// The keys that start dictation while held.
enum HotkeyChoice: String, CaseIterable, Identifiable {
    case optionSpace, controlSpace, fn, rightCommand
    var id: String { rawValue }
    var keys: [String] {
        switch self {
        case .optionSpace: return ["⌥", "Space"]
        case .controlSpace: return ["⌃", "Space"]
        case .fn: return ["fn"]
        case .rightCommand: return ["Right ⌘"]
        }
    }
    var title: String { "Hold " + keys.joined(separator: " ") }
    /// How VoiceOver reads it.
    var spoken: String {
        switch self {
        case .optionSpace: return "Hold Option Space"
        case .controlSpace: return "Hold Control Space"
        case .fn: return "Hold Function"
        case .rightCommand: return "Hold right Command"
        }
    }
}

enum CaptionSize: String, CaseIterable, Identifiable {
    case small, medium, large
    var id: String { rawValue }
    var points: CGFloat { self == .small ? 18 : self == .medium ? 22 : 28 }
}

/// Everything the views show. One instance, owned by the app delegate and passed to each view.
@Observable
final class AppState {
    var model: ModelState = .missing
    var captionsOn = false
    var captionDone = ""
    var captionOpen = ""
    var dictation: DictationState = .idle
    var dictationText = ""
    var level: Float = 0 // 0...1, microphone loudness for the indicator
    var mic: Permission = .unknown
    var accessibility: Permission = .unknown
    var systemAudio: Permission = .unknown
    var lastDictation = ""

    // Preferences, kept in UserDefaults.
    var hotkey: HotkeyChoice {
        didSet { UserDefaults.standard.set(hotkey.rawValue, forKey: "hotkey"); onHotkeyChange(hotkey) }
    }
    var captionSize: CaptionSize {
        didSet { UserDefaults.standard.set(captionSize.rawValue, forKey: "captionSize") }
    }
    var onboarded: Bool {
        didSet { UserDefaults.standard.set(onboarded, forKey: "onboarded") }
    }
    @ObservationIgnored var onHotkeyChange: (HotkeyChoice) -> Void = { _ in }

    init() {
        let d = UserDefaults.standard
        hotkey = HotkeyChoice(rawValue: d.string(forKey: "hotkey") ?? "") ?? .optionSpace
        captionSize = CaptionSize(rawValue: d.string(forKey: "captionSize") ?? "") ?? .medium
        onboarded = d.bool(forKey: "onboarded")
    }

    var needsSetup: Bool { mic != .granted || accessibility != .granted || model != .ready }
}
