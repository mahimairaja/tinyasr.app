import CryptoKit
import Foundation

/// The TinyASR model and Silero VAD, downloaded once from Hugging Face into Application Support.
/// This download, with a small config.json Hugging Face uses to count downloads, is the only time
/// the app uses the network.
final class ModelStore: NSObject, URLSessionDownloadDelegate {
    static let base = "https://huggingface.co/mahimairaja/tinyasr.blood/resolve/main/"
    struct Item { let name: String; let size: Int64; let sha256: String; let gz: Bool }
    static let items = [
        Item(name: "en-es-it-pt.tzf.gz", size: 32_201_841, sha256: "7f2dcfcf16abd076769291aff538afa48ae08697c1ec69b90c7b9896f28b2e20", gz: true),
        Item(name: "silero_vad.onnx", size: 2_204_103, sha256: "f6f4407b41e05e277e7f5cfd9b9ae957b1dfe763c6076a934734c0b448e09b31", gz: false),
    ]

    let dir: URL = {
        let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("TinyASR")
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()
    var model: URL { dir.appendingPathComponent("en-es-it-pt.tzf") }
    var vad: URL { dir.appendingPathComponent("silero_vad.onnx") }
    var ready: Bool { FileManager.default.fileExists(atPath: model.path) && FileManager.default.fileExists(atPath: vad.path) }

    var onProgress: (Double) -> Void = { _ in }
    var onDone: (String?) -> Void = { _ in } // nil when it worked, else why not

    private var session: URLSession?
    private var queue: [Item] = []
    private var doneBytes: Int64 = 0
    private let total = ModelStore.items.reduce(0) { $0 + $1.size }

    func download() {
        queue = Self.items.filter { !FileManager.default.fileExists(atPath: dir.appendingPathComponent($0.gz ? String($0.name.dropLast(3)) : $0.name).path) }
        doneBytes = Self.items.filter { i in !queue.contains { $0.name == i.name } }.reduce(0) { $0 + $1.size }
        session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: .main)
        // Hugging Face counts a download when config.json is fetched, not the model files.
        if !queue.isEmpty { URLSession(configuration: .ephemeral).dataTask(with: URL(string: Self.base + "config.json")!).resume() }
        next()
    }

    private func next() {
        guard let item = queue.first else { session?.finishTasksAndInvalidate(); onProgress(1); onDone(nil); return }
        session?.downloadTask(with: URL(string: Self.base + item.name)!).resume()
    }

    func urlSession(_ s: URLSession, downloadTask: URLSessionDownloadTask, didWriteData _: Int64, totalBytesWritten w: Int64, totalBytesExpectedToWrite _: Int64) {
        onProgress(Double(doneBytes + w) / Double(total))
    }

    func urlSession(_ s: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo tmp: URL) {
        guard let item = queue.first else { return }
        do {
            let data = try Data(contentsOf: tmp, options: .mappedIfSafe)
            let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            guard hash == item.sha256 else { throw Engine.Failure(description: "\(item.name) did not match its checksum") }
            let dest = dir.appendingPathComponent(item.name)
            try? FileManager.default.removeItem(at: dest)
            try data.write(to: dest)
            if item.gz {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: "/usr/bin/gunzip")
                p.arguments = ["-f", dest.path]
                try p.run(); p.waitUntilExit()
                guard p.terminationStatus == 0 else { throw Engine.Failure(description: "could not unpack \(item.name)") }
            }
            doneBytes += item.size
            queue.removeFirst()
            next()
        } catch {
            fail("\(error)")
        }
    }

    func urlSession(_ s: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error { fail("Download failed: \(error.localizedDescription)") }
    }

    private func fail(_ why: String) {
        queue = []
        session?.invalidateAndCancel()
        session = nil
        onDone(why)
    }
}
