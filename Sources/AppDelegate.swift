import AppKit
import Combine
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    let state = AppState()
    let store = ModelStore()
    let hotkey = Hotkey()

    private var item: NSStatusItem!
    private let popover = NSPopover()
    private var captionPanel: NSPanel!
    private var pillPanel: NSPanel!
    private var setupWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var bag: Set<AnyCancellable> = []

    // Captions
    private var captionEngine: Engine?
    private var systemAudio: SystemAudio?
    private var fade: DispatchWorkItem?

    // Dictation
    private var dictEngine: Engine?
    private var mic: Mic?
    private var dictCommits: [String] = []
    private var dictPartial = ""
    private var dictStart = Date()
    private var dictReleased: Date?

    private let log: FileHandle? = {
        guard let path = ProcessInfo.processInfo.environment["TINYASR_LOG"] else { return nil }
        FileManager.default.createFile(atPath: path, contents: nil)
        return FileHandle(forWritingAtPath: path)
    }()
    private let t0 = Date()
    func note(_ s: String) {
        log?.write(Data(String(format: "%.3f %@\n", Date().timeIntervalSince(t0), s).utf8))
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        state.model = store.ready ? .ready : .missing
        refreshPermissions()

        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "waveform", accessibilityDescription: "TinyASR")
        item.button?.target = self
        item.button?.action = #selector(togglePopover)

        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: MenuPanel(
            state: state,
            onCaptions: { [weak self] on in on ? self?.startCaptions() : self?.stopCaptions() },
            onSettings: { [weak self] in self?.popover.performClose(nil); self?.showSettings() },
            onSetup: { [weak self] in self?.popover.performClose(nil); self?.showSetup() },
            onQuit: { NSApp.terminate(nil) }))

        captionPanel = overlay(CaptionOverlay(state: state), size: NSSize(width: 980, height: 110))
        pillPanel = overlay(PillOverlay(state: state), size: NSSize(width: 460, height: 60))

        hotkey.onDown = { [weak self] in self?.dictationDown() }
        hotkey.onUp = { [weak self] in self?.dictationUp() }
        hotkey.use(state.hotkey)
        state.$model.sink { _ in }.store(in: &bag)
        UserDefaults.standard.publisher(for: \.hotkeyRaw).dropFirst().receive(on: DispatchQueue.main).sink { [weak self] _ in
            guard let self else { return }
            self.hotkey.use(self.state.hotkey)
        }.store(in: &bag)
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.refreshPermissions()
        }
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.refreshPermissions() }

        if !state.onboarded || state.model != .ready { showSetup() }
        let env = ProcessInfo.processInfo.environment
        if env["TINYASR_DOWNLOAD"] != nil, !store.ready { download() }
        if env["TINYASR_CAPTIONS"] != nil { startCaptions() }
        if let wav = env["TINYASR_DICTATE_WAV"] { testDictation(wav) }
    }

    func applicationWillTerminate(_ n: Notification) {
        stopCaptions()
        dictEngine?.kill()
    }

    func refreshPermissions() {
        if state.mic != Mic.permission { state.mic = Mic.permission }
        if state.accessibility != Typer.permission { state.accessibility = Typer.permission }
    }

    @objc private func togglePopover() {
        if popover.isShown { popover.performClose(nil); return }
        guard let b = item.button else { return }
        popover.show(relativeTo: b.bounds, of: b, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func overlay<V: View>(_ v: V, size: NSSize) -> NSPanel {
        let p = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let host = NSHostingView(rootView: v)
        host.frame = NSRect(origin: .zero, size: size)
        p.contentView = host
        p.alphaValue = 0
        return p
    }

    // MARK: Setup and settings

    func showSetup() {
        if setupWindow == nil {
            let view = Onboarding(state: state,
                onDownload: { [weak self] in self?.download() },
                onMic: { [weak self] in Mic.ask { _ in self?.refreshPermissions() } },
                onAccessibility: { Typer.ask(); Typer.openSettings() },
                onSystemAudio: { [weak self] in self?.askSystemAudio() },
                onFinish: { [weak self] in
                    self?.state.onboarded = true
                    self?.setupWindow?.close()
                })
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 440), styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.isMovableByWindowBackground = true
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: view)
            w.center()
            setupWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        setupWindow?.makeKeyAndOrderFront(nil)
    }

    func showSettings() {
        if settingsWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 330), styleMask: [.titled, .closable], backing: .buffered, defer: false)
            w.title = "TinyASR Settings"
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: SettingsPane(state: state))
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    func download() {
        state.model = .downloading(0)
        store.onProgress = { [weak self] p in self?.state.model = .downloading(p) }
        store.onDone = { [weak self] why in self?.state.model = why == nil ? .ready : .failed(why!) }
        store.download()
    }

    /// Starting a system audio tap is what makes macOS ask; stop it again right after.
    func askSystemAudio() {
        let a = SystemAudio()
        do {
            try a.start()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { a.stop() }
            state.systemAudio = .granted
        } catch {
            state.systemAudio = .denied
        }
    }

    // MARK: Captions

    func startCaptions() {
        guard captionEngine == nil else { return }
        guard store.ready else { showSetup(); return }
        let e = Engine()
        e.onEvent = { [weak self] ev in
            guard let self else { return }
            switch ev {
            case .partial(let p):
                self.note("cap P \(p)")
                if !p.isEmpty { self.state.captionOpen = p; self.showCaption() }
            case .commit(let c):
                self.note("cap C \(c)")
                self.state.captionDone = c; self.state.captionOpen = ""; self.showCaption()
            }
        }
        e.onExit = { [weak self] why in
            guard let self, self.captionEngine === e else { return }
            self.stopCaptions()
            if !why.isEmpty { self.alert("Captions stopped", why) }
        }
        do { try e.start(model: store.model, vad: store.vad) } catch { alert("Cannot start captions", "\(error)"); return }
        captionEngine = e

        if let wav = ProcessInfo.processInfo.environment["TINYASR_WAV"] {
            feedWav(wav, into: e) // testing without system audio
        } else {
            let a = SystemAudio()
            a.onAudio = { [weak e] d in e?.write(d) }
            do { try a.start() } catch {
                stopCaptions()
                alert("Cannot hear what your Mac plays", "\(error)\n\nAllow TinyASR in System Settings > Privacy & Security > Screen & System Audio Recording, under System Audio Recording Only.")
                return
            }
            systemAudio = a
            state.systemAudio = .granted
        }
        state.captionsOn = true
        item.button?.image = NSImage(systemSymbolName: "captions.bubble.fill", accessibilityDescription: "Captions on")
        note("captions started")
    }

    func stopCaptions() {
        systemAudio?.stop(); systemAudio = nil
        let e = captionEngine; captionEngine = nil; e?.kill()
        state.captionsOn = false
        state.captionDone = ""; state.captionOpen = ""
        fade?.cancel()
        captionPanel?.alphaValue = 0
        captionPanel?.orderOut(nil)
        item?.button?.image = NSImage(systemSymbolName: "waveform", accessibilityDescription: "TinyASR")
    }

    private func showCaption() {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        let w = min(980, screen.width - 80)
        captionPanel.setFrame(NSRect(x: screen.midX - w / 2, y: screen.minY + 40, width: w, height: 110), display: true)
        if captionPanel.alphaValue < 1 {
            captionPanel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { $0.duration = 0.15; captionPanel.animator().alphaValue = 1 }
        }
        fade?.cancel()
        let f = DispatchWorkItem { [weak self] in
            guard let self else { return }
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.6; self.captionPanel.animator().alphaValue = 0 }) {
                if self.captionPanel.alphaValue == 0 { self.state.captionDone = ""; self.state.captionOpen = "" }
            }
        }
        fade = f
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: f)
    }

    private var wavTimer: DispatchSourceTimer?
    private func feedWav(_ path: String, into e: Engine) {
        guard let d = FileManager.default.contents(atPath: path), d.count > 44 else { return }
        let pcm = d.subdata(in: 44..<d.count)
        var off = 0
        let t = DispatchSource.makeTimerSource(queue: .global())
        t.schedule(deadline: .now(), repeating: .milliseconds(100))
        t.setEventHandler { [weak e] in
            guard off < pcm.count else { return }
            let n = min(3200, pcm.count - off)
            e?.write(pcm.subdata(in: off..<off + n))
            off += n
        }
        t.resume()
        wavTimer = t
    }

    // MARK: Dictation

    func dictationDown() {
        guard dictEngine == nil else { return }
        guard store.ready else { showSetup(); return }
        guard Mic.permission == .granted else { showSetup(); return }
        let e = Engine()
        dictCommits = []; dictPartial = ""
        e.onEvent = { [weak self] ev in
            guard let self else { return }
            switch ev {
            case .partial(let p): self.dictPartial = p
            case .commit(let c): self.dictCommits.append(c); self.dictPartial = ""
            }
            self.state.dictationText = (self.dictCommits + [self.dictPartial]).filter { !$0.isEmpty }.joined(separator: " ")
            self.note("dict \(self.state.dictationText)")
        }
        e.onExit = { [weak self] why in self?.dictationDone(e, why) }
        do { try e.start(model: store.model, vad: store.vad) } catch { alert("Cannot start dictation", "\(error)"); return }
        let m = Mic()
        m.onAudio = { [weak e] d in e?.write(d) }
        m.onLevel = { [weak self] l in DispatchQueue.main.async { self?.state.level = l } }
        do { try m.start() } catch { e.kill(); alert("Cannot use the microphone", "\(error)"); return }
        dictEngine = e; mic = m
        dictStart = Date(); dictReleased = nil
        state.dictationText = ""
        state.dictation = .listening
        showPill()
        note("dictation down")
    }

    func dictationUp() {
        guard let e = dictEngine, state.dictation == .listening else { return }
        mic?.stop(); mic = nil
        state.level = 0
        dictReleased = Date()
        note("dictation up")
        if Date().timeIntervalSince(dictStart) < 0.25 { // a tap, not a hold
            dictEngine = nil; e.kill(); hidePill(); state.dictation = .idle; return
        }
        state.dictation = .finishing
        e.finish()
    }

    private func dictationDone(_ e: Engine, _ why: String) {
        guard dictEngine === e else { return }
        dictEngine = nil
        let text = dictCommits.joined(separator: " ").trimmingCharacters(in: .whitespaces)
        if let r = dictReleased { note(String(format: "dictation text ready %.3f s after release: %@", Date().timeIntervalSince(r), text)) }
        state.dictation = .idle
        hidePill()
        if !text.isEmpty {
            state.lastDictation = text
            if Typer.permission == .granted { Typer.type(text) } else { showSetup() }
        }
        if !why.isEmpty { note("dictation engine: \(why)") }
    }

    /// Holds the shortcut for as long as a 16 kHz WAV lasts, feeding it in place of the microphone.
    private func testDictation(_ path: String) {
        guard let d = FileManager.default.contents(atPath: path), d.count > 44, store.ready else { return }
        let pcm = d.subdata(in: 44..<d.count)
        let e = Engine()
        dictCommits = []; dictPartial = ""
        e.onEvent = { [weak self] ev in
            guard let self else { return }
            switch ev {
            case .partial(let p): self.dictPartial = p
            case .commit(let c): self.dictCommits.append(c); self.dictPartial = ""
            }
            self.state.dictationText = (self.dictCommits + [self.dictPartial]).filter { !$0.isEmpty }.joined(separator: " ")
            self.note("dict \(self.state.dictationText)")
        }
        e.onExit = { [weak self] why in self?.dictationDone(e, why) }
        try? e.start(model: store.model, vad: store.vad)
        dictEngine = e; dictStart = Date(); state.dictation = .listening; showPill()
        note("dictation down")
        var off = 0
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now(), repeating: .milliseconds(100))
        t.setEventHandler { [weak self] in
            guard let self else { return }
            if off >= pcm.count { t.cancel(); self.wavTimer = nil; self.dictationUp(); return }
            let n = min(3200, pcm.count - off)
            e.write(pcm.subdata(in: off..<off + n)); off += n
            self.state.level = 0.5
        }
        t.resume()
        wavTimer = t
    }

    private func showPill() {
        let m = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(m) }?.visibleFrame ?? NSScreen.main!.visibleFrame
        var x = m.x + 14, y = m.y - 74
        x = min(max(screen.minX + 8, x), screen.maxX - 468)
        y = min(max(screen.minY + 8, y), screen.maxY - 68)
        pillPanel.setFrameOrigin(NSPoint(x: x, y: y))
        pillPanel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.12; pillPanel.animator().alphaValue = 1 }
    }

    private func hidePill() {
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.15; pillPanel.animator().alphaValue = 0 }) { [weak self] in
            if self?.pillPanel.alphaValue == 0 { self?.pillPanel.orderOut(nil) }
        }
    }

    private func alert(_ title: String, _ text: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
    }
}

extension UserDefaults {
    @objc dynamic var hotkeyRaw: String? { string(forKey: "hotkey") }
}

struct CaptionOverlay: View {
    @ObservedObject var state: AppState
    var body: some View {
        CaptionBar(done: state.captionDone, open: state.captionOpen, size: state.captionSize.points)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }
}

struct PillOverlay: View {
    @ObservedObject var state: AppState
    var body: some View {
        DictationPill(state: state.dictation, level: state.level, text: state.dictationText)
            .animation(.easeOut(duration: 0.08), value: state.level)
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
