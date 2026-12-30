import Foundation

/// End-to-end checks, run by check.sh. With these set, the app feeds a 16 kHz mono WAV through the
/// real speech engine in place of the speakers or microphone, and logs what it hears:
///   TINYASR_LOG=file          where to log
///   TINYASR_CAPTIONS=1        turn captions on at launch
///   TINYASR_WAV=file          captions hear this file instead of system audio
///   TINYASR_DICTATE_WAV=file  hold the dictation shortcut for as long as this file lasts
/// During a check nothing is typed and the clipboard is left alone.
extension AppDelegate {
    func runChecks() {
        let env = ProcessInfo.processInfo.environment
        if env["TINYASR_CAPTIONS"] != nil { typing = false; startCaptions() }
        if let wav = env["TINYASR_DICTATE_WAV"] { typing = false; checkDictation(wav) }
    }

    /// The samples of a 16 kHz mono 16-bit WAV file.
    static func samples(_ path: String) -> Data? {
        guard let d = FileManager.default.contents(atPath: path), d.count > 12 else { return nil }
        var i = 12
        while i + 8 <= d.count {
            let id = String(decoding: d[i..<i + 4], as: UTF8.self)
            let n = Int(d[i + 4]) | Int(d[i + 5]) << 8 | Int(d[i + 6]) << 16 | Int(d[i + 7]) << 24
            if id == "data" { return d.subdata(in: i + 8..<min(d.count, i + 8 + n)) }
            i += 8 + n + (n & 1)
        }
        return nil
    }

    /// Plays the file into the engine in real time, 100 ms at a time, then calls `done`.
    func feed(_ path: String, into e: Engine, tick: @escaping () -> Void = {}, done: @escaping () -> Void = {}) {
        guard let pcm = Self.samples(path) else { note("check: cannot read \(path)"); return }
        var off = 0
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now(), repeating: .milliseconds(100))
        t.setEventHandler { [weak self, weak e] in
            if off >= pcm.count { self?.checkTimer?.cancel(); self?.checkTimer = nil; done(); return }
            let n = min(3200, pcm.count - off)
            e?.write(pcm.subdata(in: off..<off + n)); off += n
            tick()
        }
        t.resume()
        checkTimer = t
    }

    private func checkDictation(_ path: String) {
        guard store.ready, let e = dictationEngine() else { return }
        dictEngine = e; dictStart = Date(); state.dictating = true; showPill()
        note("dictation down")
        feed(path, into: e, tick: { [weak self] in self?.state.level = 0.5 }, done: { [weak self] in self?.dictationUp() })
    }
}
