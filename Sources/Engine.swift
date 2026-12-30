import Foundation

/// Runs `tinyasr-blood live --events` as a child process. 16 kHz mono 16-bit audio goes in on stdin;
/// "P text" lines (the sentence in progress) and "C text" lines (a finished sentence) come back on the
/// main queue. Closing the input makes it finish the last sentence and exit.
final class Engine {
    enum Event { case partial(String), commit(String) }

    private var proc: Process?
    private var input: FileHandle?
    private var buffer = Data()
    private let writes = DispatchQueue(label: "tinyasr.engine.writes")
    var onEvent: ((Event) -> Void)?
    /// Called once the process has exited, with its error output if it failed.
    var onExit: ((String) -> Void)?

    struct Failure: Error, CustomStringConvertible { let description: String }

    func start(model: URL, vad: URL) throws {
        guard let tool = Bundle.main.url(forResource: "tinyasr-blood", withExtension: nil) else {
            throw Failure(description: "the app is missing its tinyasr-blood tool")
        }
        let p = Process()
        p.executableURL = tool
        p.arguments = ["live", model.path, "--vad", vad.path, "--events"]
        let inPipe = Pipe(), outPipe = Pipe(), errPipe = Pipe()
        p.standardInput = inPipe
        p.standardOutput = outPipe
        p.standardError = errPipe
        outPipe.fileHandleForReading.readabilityHandler = { [weak self] h in
            let d = h.availableData
            if d.isEmpty { h.readabilityHandler = nil; return }
            DispatchQueue.main.async { self?.feed(d) }
        }
        let errLock = NSLock()
        var errText = ""
        errPipe.fileHandleForReading.readabilityHandler = { h in
            let d = h.availableData
            if d.isEmpty { h.readabilityHandler = nil; return }
            errLock.lock(); errText += String(decoding: d, as: UTF8.self); errLock.unlock()
        }
        p.terminationHandler = { [weak self] t in
            // Let the last stdout bytes arrive before reporting the exit.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                errLock.lock(); let why = errText.trimmingCharacters(in: .whitespacesAndNewlines); errLock.unlock()
                self?.onExit?(t.terminationStatus == 0 ? "" : (why.isEmpty ? "the speech engine stopped" : why))
            }
        }
        try p.run()
        proc = p
        input = inPipe.fileHandleForWriting
    }

    func write(_ d: Data) {
        writes.async { [weak self] in
            guard let h = self?.input else { return }
            do { try h.write(contentsOf: d) } catch { self?.input = nil }
        }
    }

    /// Ends the audio: the engine commits what it heard, then exits.
    func finish() {
        writes.async { [weak self] in try? self?.input?.close(); self?.input = nil }
    }

    func kill() {
        finish()
        proc?.terminate()
        proc = nil
    }

    private func feed(_ d: Data) {
        buffer.append(d)
        while let nl = buffer.firstIndex(of: 0x0a) {
            let line = String(decoding: buffer[buffer.startIndex..<nl], as: UTF8.self)
            buffer.removeSubrange(buffer.startIndex...nl)
            if line.hasPrefix("P ") { onEvent?(.partial(String(line.dropFirst(2)))) }
            else if line == "P" { onEvent?(.partial("")) }
            else if line.hasPrefix("C ") { onEvent?(.commit(String(line.dropFirst(2)))) }
        }
    }
}
