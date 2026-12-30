import AVFoundation

/// The default microphone as 16 kHz mono 16-bit samples, with its loudness for the indicator.
final class Mic {
    private let engine = AVAudioEngine()
    private let out = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16000, channels: 1, interleaved: true)!
    var onAudio: ((Data) -> Void)?
    var onLevel: ((Float) -> Void)?

    static var permission: Permission {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: return .granted
        case .denied, .restricted: return .denied
        default: return .unknown
        }
    }

    static func ask(_ done: @escaping (Bool) -> Void) {
        AVCaptureDevice.requestAccess(for: .audio) { ok in DispatchQueue.main.async { done(ok) } }
    }

    func start() throws {
        let input = engine.inputNode
        let fmt = input.outputFormat(forBus: 0)
        guard fmt.sampleRate > 0, let conv = AVAudioConverter(from: fmt, to: out) else {
            throw Engine.Failure(description: "no microphone is available")
        }
        conv.downmix = true
        input.installTap(onBus: 0, bufferSize: 1600, format: fmt) { [weak self] buf, _ in
            guard let self else { return }
            let cap = AVAudioFrameCount(Double(buf.frameLength) * 16000 / fmt.sampleRate) + 64
            guard let o = AVAudioPCMBuffer(pcmFormat: self.out, frameCapacity: cap) else { return }
            var given = false
            conv.convert(to: o, error: nil) { _, st in
                if given { st.pointee = .noDataNow; return nil }
                given = true; st.pointee = .haveData; return buf
            }
            guard o.frameLength > 0, let p = o.int16ChannelData else { return }
            let n = Int(o.frameLength)
            var sum: Float = 0
            for i in 0..<n { let v = Float(p[0][i]) / 32768; sum += v * v }
            let rms = (sum / Float(n)).squareRoot()
            self.onLevel?(min(1, rms * 8))
            self.onAudio?(Data(bytes: p[0], count: n * 2))
        }
        engine.prepare()
        try engine.start()
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }
}
