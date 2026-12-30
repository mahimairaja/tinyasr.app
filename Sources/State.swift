import SwiftUI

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
}

enum CaptionSize: String, CaseIterable, Identifiable {
    case small, medium, large
    var id: String { rawValue }
    var points: CGFloat { self == .small ? 18 : self == .medium ? 22 : 28 }
}

final class AppState: ObservableObject {
    @Published var model: ModelState = .missing
    @Published var captionsOn = false
    @Published var captionDone = ""
    @Published var captionOpen = ""
    @Published var dictation: DictationState = .idle
    @Published var dictationText = ""
    @Published var level: Float = 0 // 0...1, microphone loudness for the indicator
    @Published var mic: Permission = .unknown
    @Published var accessibility: Permission = .unknown
    @Published var systemAudio: Permission = .unknown
    @Published var lastError = ""
    @Published var lastDictation = ""
    @AppStorage("hotkey") var hotkey: HotkeyChoice = .optionSpace
    @AppStorage("captionSize") var captionSize: CaptionSize = .medium
    @AppStorage("onboarded") var onboarded = false
}
