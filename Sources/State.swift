import Foundation
import Observation

enum ModelState: Equatable {
    case missing
    case downloading(Double) // 0...1
    case ready
    case failed(String)
}

/// Everything the views show. One instance, owned by the app delegate and passed to each view.
@Observable
final class AppState {
    var model: ModelState = .missing
    var captionsOn = false
    var captionDone = ""
    var captionOpen = ""
    var captionWidth: CGFloat = 900
    var captionSeq = 0
    var dictating = false
    var level: Float = 0 // 0...1, microphone loudness for the waveform
}

enum Permission: Equatable { case unknown, granted, denied }
