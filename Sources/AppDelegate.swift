import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    /// Refreshes the menu each time it opens.
    func menuNeedsUpdate(_ m: NSMenu) {
        captionsItem.state = state.captionsOn ? .on : .off
        captionsItem.isEnabled = state.model == .ready
        for i in styleMenu.items { i.state = i.tag == state.captionStyle.rawValue ? .on : .off }
        switch state.model {
        case .downloading(let p): hintItem.title = "Getting ready… \(Int(p * 100))%"
        case .failed: hintItem.title = "Couldn't download the speech model"
        default: hintItem.title = "Hold ⌥ Space to dictate"
        }
    }

    let state = AppState()
    let store = ModelStore()
    let hotkey = Hotkey.dictation()
    let captionKey = Hotkey.captions()

    private var item: NSStatusItem!
    private let menu = NSMenu()
    private var captionsItem: NSMenuItem!
    private var hintItem: NSMenuItem!
    private let styleMenu = NSMenu()
    private var captionPanel: NSPanel!
    private var pillPanel: NSPanel!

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

    /// The menu bar mark: the t with a full stop, drawn by macOS in the menu bar's own colour.
    static func mark(_ name: String) -> NSImage? {
        guard let img = Bundle.main.image(forResource: name) else {
            return NSImage(systemSymbolName: name == "menubar-idle" ? "textformat" : "captions.bubble.fill", accessibilityDescription: "TinyASR")
        }
        img.size = NSSize(width: 18, height: 18)
        img.isTemplate = true
        img.accessibilityDescription = name == "menubar-idle" ? "TinyASR" : "TinyASR, captions on"
        return img
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        state.model = store.ready ? .ready : .missing

        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = Self.mark("menubar-idle")
        // A plain macOS menu: Captions (checked when on), how to dictate, Quit.
        captionsItem = NSMenuItem(title: "Captions", action: #selector(toggleCaptions), keyEquivalent: "c")
        captionsItem.keyEquivalentModifierMask = [.control, .option]
        captionsItem.target = self
        for style in CaptionStyle.allCases {
            let i = NSMenuItem(title: style.title, action: #selector(pickStyle(_:)), keyEquivalent: "")
            i.tag = style.rawValue; i.target = self
            styleMenu.addItem(i)
        }
        let styleItem = NSMenuItem(title: "Caption Style", action: nil, keyEquivalent: "")
        styleItem.submenu = styleMenu
        hintItem = NSMenuItem(title: "Hold ⌥ Space to dictate", action: nil, keyEquivalent: "")
        hintItem.isEnabled = false
        menu.addItem(captionsItem)
        menu.addItem(styleItem)
        menu.addItem(hintItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit TinyASR", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        menu.autoenablesItems = false
        menu.delegate = self
        item.menu = menu

        captionPanel = overlay(CaptionOverlay(state: state), size: NSSize(width: 980, height: 110), movable: true)
        NotificationCenter.default.addObserver(self, selector: #selector(captionMoved), name: NSWindow.didMoveNotification, object: captionPanel)
        pillPanel = overlay(PillOverlay(state: state), size: Self.pillSize)

        hotkey.onDown = { [weak self] in self?.dictationDown() }
        hotkey.onUp = { [weak self] in self?.dictationUp() }
        hotkey.start()
        captionKey.onDown = { [weak self] in self?.toggleCaptions() }
        captionKey.start()

        // The model downloads by itself the first time; the menu bar icon shows how far along it is.
        if !store.ready { download() }

        let env = ProcessInfo.processInfo.environment
        if env["TINYASR_CAPTIONS"] != nil { startCaptions() }
        if let wav = env["TINYASR_DICTATE_WAV"] { testDictation(wav) }
    }

    func applicationWillTerminate(_ n: Notification) {
        stopCaptions()
        dictEngine?.kill()
    }

    @objc private func pickStyle(_ sender: NSMenuItem) {
        state.captionStyle = CaptionStyle(rawValue: sender.tag) ?? .dark
    }

    @objc private func toggleCaptions() {
        guard state.model == .ready else { return }
        state.captionsOn ? stopCaptions() : startCaptions()
    }

    private func overlay<V: View>(_ v: V, size: NSSize, movable: Bool = false) -> NSPanel {
        let p = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.isMovableByWindowBackground = movable
        let host: NSView
        if movable {
            let d = DragHost(rootView: v)
            d.onDoubleClick = { [weak self] in self?.resetCaptionPlace() }
            host = d
        } else {
            host = NSHostingView(rootView: v)
        }
        host.frame = NSRect(origin: .zero, size: size)
        p.contentView = host
        p.alphaValue = 0
        return p
    }

    func download() {
        state.model = .downloading(0)
        store.onProgress = { [weak self] p in
            self?.state.model = .downloading(p)
            self?.item.button?.title = " \(Int(p * 100))%"
        }
        store.onDone = { [weak self] why in
            guard let self else { return }
            self.state.model = why == nil ? .ready : .failed(why!)
            self.item.button?.title = ""
            self.item.button?.image = why == nil ? Self.mark("menubar-idle") : NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "TinyASR")
        }
        item.button?.image = NSImage(systemSymbolName: "arrow.down.circle", accessibilityDescription: "TinyASR is getting ready")
        store.download()
    }

    // MARK: Captions

    func startCaptions() {
        guard captionEngine == nil else { return }
        guard store.ready else { return }
        let e = Engine()
        e.onEvent = { [weak self] ev in
            guard let self else { return }
            switch ev {
            case .partial(let p):
                self.note("cap P \(p)")
                if !p.isEmpty { self.state.captionOpen = p; self.showCaption() }
            case .commit(let c):
                self.note("cap C \(c)")
                self.state.captionDone = c; self.state.captionOpen = ""; self.state.captionSeq += 1; self.showCaption()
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
                alert("TinyASR can't hear what your Mac plays.", "Turn it on in System Settings > Privacy & Security > Screen & System Audio Recording.")
                return
            }
            systemAudio = a
        }
        state.captionsOn = true
        item.button?.image = Self.mark("menubar-captions-on")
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
        item?.button?.image = Self.mark("menubar-idle")
    }

    /// Where the caption box sits. Drag it to move it, on any display; double-click it to put it
    /// back. The place is kept as the point you left it at plus where that was on its display, so
    /// if that display is gone it lands in the same spot on the main one.
    private static let placeKey = "captionPlace"

    private func captionFrame() -> NSRect {
        var screen = NSScreen.main?.visibleFrame ?? .zero
        var fx = 0.5, fy = 0.25
        let p = (UserDefaults.standard.array(forKey: Self.placeKey) ?? []).compactMap { ($0 as? NSNumber)?.doubleValue ?? Double($0 as? String ?? "") }
        if p.count == 4 {
            let pt = NSPoint(x: p[0], y: p[1])
            if let s = NSScreen.screens.first(where: { $0.visibleFrame.insetBy(dx: -1, dy: -1).contains(pt) }) {
                screen = s.visibleFrame
                fx = Double((pt.x - screen.minX) / screen.width); fy = Double((pt.y - screen.minY) / screen.height)
            } else { fx = p[2]; fy = p[3] }
        }
        let w = (screen.width * 0.6).rounded(), h: CGFloat = 110
        state.captionWidth = w
        var r = NSRect(x: screen.minX + screen.width * fx - w / 2, y: screen.minY + screen.height * fy, width: w, height: h)
        r.origin.x = min(max(r.minX, screen.minX - w * 0.3), screen.maxX - w * 0.7)
        r.origin.y = min(max(r.minY, screen.minY), screen.maxY - h)
        return r
    }

    @objc private func captionMoved() {
        // Only a drag by hand counts; the app's own moves are not a choice of place.
        guard captionPanel.alphaValue > 0, NSEvent.pressedMouseButtons & 1 != 0 else { return }
        let f = captionPanel.frame
        let pt = NSPoint(x: f.midX, y: f.minY)
        guard let screen = (NSScreen.screens.first { $0.frame.contains(pt) } ?? captionPanel.screen)?.visibleFrame else { return }
        UserDefaults.standard.set([Double(pt.x), Double(pt.y),
                                   Double((pt.x - screen.minX) / screen.width), Double((pt.y - screen.minY) / screen.height)], forKey: Self.placeKey)
    }

    private func resetCaptionPlace() {
        UserDefaults.standard.removeObject(forKey: Self.placeKey)
        NSAnimationContext.runAnimationGroup { $0.duration = 0.25; captionPanel.animator().setFrame(captionFrame(), display: true) }
    }

    private func showCaption() {
        if captionPanel.alphaValue < 1 {
            captionPanel.setFrame(captionFrame(), display: true)
            note("caption frame \(captionPanel.frame)")
            captionPanel.ignoresMouseEvents = false
            captionPanel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { $0.duration = 0.15; captionPanel.animator().alphaValue = 1 }
        }
        scheduleFade(after: 4)
    }

    private func scheduleFade(after seconds: Double) {
        fade?.cancel()
        let f = DispatchWorkItem { [weak self] in
            guard let self else { return }
            // Never fade from under the pointer, so the box can be grabbed and moved.
            if self.captionPanel.frame.contains(NSEvent.mouseLocation) { self.scheduleFade(after: 1); return }
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.6; self.captionPanel.animator().alphaValue = 0 }) {
                if self.captionPanel.alphaValue == 0 {
                    self.captionPanel.ignoresMouseEvents = true
                    self.state.captionDone = ""; self.state.captionOpen = ""
                }
            }
        }
        fade = f
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: f)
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
        guard store.ready else { return }
        switch Mic.permission {
        case .unknown: Mic.ask { _ in }; return // macOS asks; the next hold records
        case .denied:
            alert("TinyASR can't hear your microphone.", "Turn it on in System Settings > Privacy & Security > Microphone.")
            return
        case .granted: break
        }
        let e = Engine()
        dictCommits = []; dictPartial = ""
        e.onEvent = { [weak self] ev in
            guard let self else { return }
            switch ev {
            case .partial(let p): self.dictPartial = p
            case .commit(let c): self.dictCommits.append(c); self.dictPartial = ""; self.typeNow(c)
            }
            self.note("dict \((self.dictCommits + [self.dictPartial]).joined(separator: " "))")
        }
        e.onExit = { [weak self] why in self?.dictationDone(e, why) }
        do { try e.start(model: store.model, vad: store.vad) } catch { alert("Cannot start dictation", "\(error)"); return }
        let m = Mic()
        m.onAudio = { [weak e] d in e?.write(d) }
        m.onLevel = { [weak self] l in DispatchQueue.main.async { self?.state.level = l } }
        do { try m.start() } catch { e.kill(); alert("Cannot use the microphone", "\(error)"); return }
        dictEngine = e; mic = m
        dictStart = Date(); dictReleased = nil
        state.dictating = true
        showPill()
        note("dictation down")
    }

    func dictationUp() {
        guard let e = dictEngine, state.dictating else { return }
        mic?.stop(); mic = nil
        state.level = 0
        dictReleased = Date()
        note("dictation up")
        if Date().timeIntervalSince(dictStart) < 0.25 { // a tap, not a hold
            dictEngine = nil; e.kill(); hidePill(); state.dictating = false; return
        }
        hidePill()
        e.finish()
    }

    /// Each finished sentence is typed the moment it is ready, while you are still talking.
    private func typeNow(_ sentence: String) {
        let text = (dictCommits.count > 1 ? " " : "") + sentence
        if Typer.permission == .granted {
            Typer.type(text)
        } else {
            // First time: macOS asks to allow typing. Until then the words wait on the clipboard.
            let pb = NSPasteboard.general
            let all = dictCommits.joined(separator: " ")
            pb.clearContents()
            pb.setString(all, forType: .string)
            if dictCommits.count == 1 { Typer.ask() }
        }
    }

    private func dictationDone(_ e: Engine, _ why: String) {
        guard dictEngine === e else { return }
        dictEngine = nil
        if let r = dictReleased {
            note(String(format: "dictation done %.3f s after release: %@", Date().timeIntervalSince(r), dictCommits.joined(separator: " ")))
        }
        state.dictating = false
        hidePill()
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
            case .commit(let c): self.dictCommits.append(c); self.dictPartial = ""; self.typeNow(c)
            }
            self.note("dict \((self.dictCommits + [self.dictPartial]).joined(separator: " "))")
        }
        e.onExit = { [weak self] why in self?.dictationDone(e, why) }
        try? e.start(model: store.model, vad: store.vad)
        dictEngine = e; dictStart = Date(); state.dictating = true; showPill()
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
        guard let screen = NSScreen.main else { return }
        let f = Self.pillFrame(on: screen)
        // Slides in a little from the right edge as it fades in.
        pillPanel.setFrame(f.offsetBy(dx: 16, dy: 0), display: true)
        pillPanel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup {
            $0.duration = 0.18; $0.timingFunction = CAMediaTimingFunction(name: .easeOut)
            pillPanel.animator().alphaValue = 1
            pillPanel.animator().setFrame(f, display: true)
        }
    }

    /// On the right edge of the screen you are working on, 70% of the way down, where it is easy
    /// to see from the corner of your eye that it is listening.
    static let pillSize = NSSize(width: 190, height: 84)
    static func pillFrame(on screen: NSScreen) -> NSRect {
        let v = screen.visibleFrame
        return NSRect(x: v.maxX - 24 - pillSize.width, y: v.minY + v.height * 0.3 - pillSize.height / 2,
                      width: pillSize.width, height: pillSize.height)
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

struct CaptionOverlay: View {
    let state: AppState
    var body: some View {
        CaptionBar(done: state.captionDone, open: state.captionOpen, seq: state.captionSeq, maxWidth: state.captionWidth, style: state.captionStyle)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }
}

struct PillOverlay: View {
    let state: AppState
    var body: some View {
        DictationPill(level: state.level)
            .animation(.easeOut(duration: 0.08), value: state.level)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// A hosting view that lets a drag anywhere on it move its window, shows an open hand over it,
/// and reports a double-click.
final class DragHost<V: View>: NSHostingView<V> {
    var onDoubleClick: (() -> Void)?
    override var mouseDownCanMoveWindow: Bool { true }
    override func mouseDown(with e: NSEvent) {
        if e.clickCount == 2 { onDoubleClick?() } else { super.mouseDown(with: e) }
    }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
}
