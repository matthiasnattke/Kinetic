import AppKit
import ApplicationServices
import IOKit.hid
import TouchBridgeCore

/// Verbindet Gerät, Gesten-Engine und Ereignis-Ausgabe; Zustand für die Menüleiste.
@MainActor
final class TouchController: ObservableObject {
    @Published var mode: InputMode {
        didSet {
            engine.mode = mode
            UserDefaults.standard.set(mode.rawValue, forKey: "mode")
        }
    }
    @Published var isEnabled = true
    @Published private(set) var statusText = "Startet …"
    @Published private(set) var isConnected = false
    @Published private(set) var hasInputMonitoring = false
    @Published private(set) var hasAccessibility = false
    @Published private(set) var displayName = "–"

    private let service = HIDTouchService()
    private let poster = EventPoster()
    private var engine: GestureEngine
    private var assembler = FrameAssembler()
    private var pen = PenTracker()
    private var mapping = ScreenMapping(rect: ScreenRect(x: 0, y: 0, width: 1920, height: 1080))
    private var timer: DispatchSourceTimer?
    private var screenObserver: NSObjectProtocol?

    init() {
        let saved = UserDefaults.standard.string(forKey: "mode").flatMap(InputMode.init(rawValue:)) ?? .standard
        mode = saved
        engine = GestureEngine(mode: saved)

        refreshPermissions()
        updateDisplay()
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateDisplay() }
        }

        service.onStatus = { [weak self] status in
            MainActor.assumeIsolated { self?.apply(status) }
        }
        service.onTouchReport = { [weak self] report in
            MainActor.assumeIsolated { self?.handle(report) }
        }
        service.onPenSample = { [weak self] sample in
            MainActor.assumeIsolated { self?.handle(sample) }
        }
        service.start()
        startTimer()
    }

    // MARK: - Berechtigungen

    func refreshPermissions() {
        hasInputMonitoring = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
        hasAccessibility = CGPreflightPostEventAccess()
    }

    func requestInputMonitoring() {
        _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
    }

    func requestAccessibility() {
        _ = CGRequestPostEventAccess()
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    private func open(_ url: String) {
        if let u = URL(string: url) { NSWorkspace.shared.open(u) }
    }

    // MARK: - Display

    /// Samsung-Display (Hersteller-Kennung „SAM“) bevorzugen, sonst Hauptbildschirm.
    func updateDisplay() {
        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &ids, &count)
        let samsung = ids.first { CGDisplayVendorNumber($0) == 0x4C2D }
        let target = samsung ?? CGMainDisplayID()
        let b = CGDisplayBounds(target)
        mapping.rect = ScreenRect(x: b.origin.x, y: b.origin.y, width: b.width, height: b.height)
        displayName = (samsung != nil ? "Samsung" : "Hauptbildschirm") + " \(Int(b.width)) × \(Int(b.height))"
    }

    // MARK: - Daten

    private func apply(_ status: HIDTouchService.Status) {
        switch status {
        case .searching:
            isConnected = false
            statusText = "Kein Display gefunden – UPDD aktiv?"
        case let .connected(name, exclusive):
            isConnected = true
            statusText = exclusive ? "Verbunden: \(name)" : "Verbunden (nicht exklusiv): \(name)"
        case let .failed(msg):
            isConnected = false
            statusText = msg
        }
        refreshPermissions()
    }

    private func now() -> Double { ProcessInfo.processInfo.systemUptime }

    private func handle(_ report: TouchReport) {
        guard let frame = assembler.ingest(report), isEnabled else { return }
        let out = engine.process(frame, at: now())
        poster.post(out, mapping: mapping, asTablet: mode == .draw)
    }

    private func handle(_ sample: PenSample) {
        guard isEnabled else { return }
        poster.post(pen.process(sample), mapping: mapping, asTablet: true)
    }

    private func startTimer() {
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now(), repeating: .milliseconds(8))
        t.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.isEnabled else { return }
                let out = self.engine.tick(at: self.now())
                if !out.isEmpty {
                    self.poster.post(out, mapping: self.mapping, asTablet: self.mode == .draw)
                }
            }
        }
        t.resume()
        timer = t
    }
}
