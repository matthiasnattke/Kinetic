import AppKit
import ApplicationServices
import IOKit.hid
import KineticCore

/// Verbindet Gerät, Gesten-Engine und Ereignis-Ausgabe; Zustand für die Menüleiste.
@MainActor
final class TouchController: ObservableObject {
    @Published var mode: InputMode {
        didSet {
            engine.mode = mode
            UserDefaults.standard.set(mode.rawValue, forKey: "inputMode")
        }
    }
    @Published var isEnabled = true
    @Published var thinPenFunction: PenFunction {
        didSet {
            engine.config.thinPenFunction = thinPenFunction
            UserDefaults.standard.set(thinPenFunction.rawValue, forKey: "thinPenFunction")
        }
    }
    @Published var thickPenFunction: PenFunction {
        didSet {
            engine.config.thickPenFunction = thickPenFunction
            UserDefaults.standard.set(thickPenFunction.rawValue, forKey: "thickPenFunction")
        }
    }
    @Published var palmErases: Bool {
        didSet {
            engine.config.palmErases = palmErases
            UserDefaults.standard.set(palmErases, forKey: "palmErases")
        }
    }
    /// Zuletzt aufgesetzter Kontakt – für die Anzeige im Einstellungsfenster.
    @Published private(set) var lastContact: ContactKind?
    @Published private(set) var lastContactTime = Date.distantPast
    /// Werkzeug des laufenden Strichs – für die Übungstafel in den Einstellungen.
    @Published private(set) var strokeTool = StrokeTool.write

    enum StrokeTool { case write, erasePen, erasePalm }
    @Published private(set) var statusText = "Startet …"
    @Published private(set) var isConnected = false
    @Published private(set) var hasInputMonitoring = false
    @Published private(set) var hasAccessibility = false
    @Published private(set) var displayName = "–"
    @Published private(set) var calibrationText = "Nicht kalibriert"
    @Published private(set) var isCalibrating = false
    var isCalibrated: Bool { calibration != .identity }

    private let service = HIDTouchService()
    private let poster = EventPoster()
    private let tools = ToolSwitcher()
    private var engine: GestureEngine
    private var assembler = FrameAssembler()
    private var pen = PenTracker()
    private var mapping = ScreenMapping(rect: ScreenRect(x: 0, y: 0, width: 1920, height: 1080))
    private var calibration: Calibration
    private var pressure = PressureFilter()
    private(set) var displayID: CGDirectDisplayID = CGMainDisplayID()
    // Kalibrierung läuft
    private let calibrationWindow = CalibrationWindow()
    private var calibrationSamples: [Calibration.Sample] = []
    private var tapAverager = TapAverager()
    private var calibrationTouchActive = false
    private var timer: DispatchSourceTimer?
    private var screenObserver: NSObjectProtocol?

    init() {
        Self.migrateLegacySettings()
        let saved = UserDefaults.standard.string(forKey: "inputMode").flatMap(InputMode.init(rawValue:)) ?? .auto
        mode = saved
        engine = GestureEngine(mode: saved)
        let d = UserDefaults.standard
        let thin = d.string(forKey: "thinPenFunction").flatMap(PenFunction.init(rawValue:)) ?? .write
        let thick = d.string(forKey: "thickPenFunction").flatMap(PenFunction.init(rawValue:)) ?? .erase
        let palm = d.object(forKey: "palmErases") as? Bool ?? true
        thinPenFunction = thin
        thickPenFunction = thick
        palmErases = palm
        engine.config.thinPenFunction = thin
        engine.config.thickPenFunction = thick
        engine.config.palmErases = palm
        if let data = UserDefaults.standard.data(forKey: "calibration"),
           let cal = try? JSONDecoder().decode(Calibration.self, from: data) {
            calibration = cal
        } else {
            calibration = .identity
        }
        calibrationText = calibration == .identity ? "Nicht kalibriert" : "Kalibriert"
        calibrationWindow.onCancel = { [weak self] in self?.cancelCalibration() }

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
        service.onOtherReport = { [weak self] id in
            MainActor.assumeIsolated { self?.session.other(reportID: id) }
        }
        service.onPenSample = { [weak self] sample in
            MainActor.assumeIsolated { self?.handle(sample) }
        }
        service.start()
        startTimer()
        startPermissionWatch()
    }

    /// Einstellungen der Vorgängerversionen (Kinetik, Gestenwerk, TouchBridge) übernehmen (einmalig).
    /// Die Einführung läuft trotzdem, weil macOS die Erlaubnisse für den neuen Namen neu abfragt.
    private static func migrateLegacySettings() {
        let d = UserDefaults.standard
        guard !d.bool(forKey: "migratedLegacySettings") else { return }
        d.set(true, forKey: "migratedLegacySettings")
        for suite in ["de.nattke.Kinetik", "de.nattke.Gestenwerk", "de.nattke.TouchBridge"] {
            guard let old = UserDefaults(suiteName: suite) else { continue }
            for key in ["inputMode", "calibration", "thinPenFunction", "thickPenFunction", "palmErases"]
            where d.object(forKey: key) == nil {
                if let value = old.object(forKey: key) { d.set(value, forKey: key) }
            }
        }
    }

    // MARK: - Berechtigungen

    func refreshPermissions() {
        let input = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
        if input, permissionsChecked, !hasInputMonitoring, !isConnected {
            // Während die App läuft erlaubt: Gerät neu öffnen, damit es ohne Neustart funktioniert
            service.restart()
        }
        permissionsChecked = true
        // CGPreflightPostEventAccess bleibt bis zum Neustart beim alten Stand; AXIsProcessTrusted ist aktuell
        let access = CGPreflightPostEventAccess() || AXIsProcessTrusted()
        if input != hasInputMonitoring || access != hasAccessibility {
            Diag.log.notice("Erlaubnisse: Eingabeüberwachung \(input ? "ja" : "nein", privacy: .public) · Bedienungshilfen \(access ? "ja" : "nein", privacy: .public)")
        }
        hasInputMonitoring = input
        hasAccessibility = access
    }

    // Erst die Abfrage von macOS zeigen (sie trägt Kinetic in die Liste ein); die Systemeinstellungen
    // öffnen sich verzögert, sonst verdecken sie die Abfrage und es entsteht kein Eintrag.
    func requestInputMonitoring() {
        _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        openLater("x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") { [weak self] in
            self?.hasInputMonitoring == false
        }
    }

    func requestAccessibility() {
        _ = CGRequestPostEventAccess()
        openLater("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") { [weak self] in
            self?.hasAccessibility == false
        }
    }

    /// Zeigt Kinetic im Finder – zum Hineinziehen in die Liste, falls es dort nicht von selbst erscheint.
    func revealAppInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    private func openLater(_ url: String, if condition: @escaping () -> Bool) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            MainActor.assumeIsolated {
                self?.refreshPermissions()
                if condition() { self?.open(url) }
            }
        }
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
        displayID = target
        let b = CGDisplayBounds(target)
        mapping.rect = ScreenRect(x: b.origin.x, y: b.origin.y, width: b.width, height: b.height)
        if b.height > 0 { engine.config.aspectRatio = b.width / b.height }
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

    private let session = Diag.TouchSession()
    private var touching = false
    private var permissionsChecked = false

    private func handle(_ report: TouchReport) {
        session.report(report, at: now())
        guard let raw = assembler.ingest(report) else { return }
        if raw.isEmpty { session.lifted(); touching = false }
        if !touching, let first = raw.first {
            // Nur beim Aufsetzen melden, nicht bei jedem Paket
            touching = true
            lastContact = engine.kind(of: first)
            lastContactTime = Date()
        }
        if isCalibrating {
            calibrationInput(down: raw.first.map { Point($0.x, $0.y) })
            return
        }
        guard isEnabled else { return }
        let frame = raw.map { pressure.filter(calibration.apply($0)) }
        if frame.count >= 2 {
            let desc = frame.map { String(format: "#%d %.3f/%.3f w%.3f", $0.id, $0.x, $0.y, $0.width ?? -1) }.joined(separator: " · ")
            Diag.log.notice("Mehrfinger: \(desc, privacy: .public)")
        }
        let out = engine.process(frame, at: now())
        if !out.isEmpty { Diag.log.notice("Gesten: \(String(describing: out), privacy: .public)") }
        let erasing = out.contains { if case .eraser(true, _) = $0 { return true } else { return false } }
        let erased = out.contains { if case .eraser(false, _) = $0 { return true } else { return false } }
        if erasing {
            strokeTool = lastContact == .palm ? .erasePalm : .erasePen
            tools.beginErase()
        }
        poster.post(out, mapping: mapping, asTablet: engine.lastOutputIsPen)
        if erased {
            tools.endErase()
            strokeTool = .write
        }
    }

    private func handle(_ sample: PenSample) {
        if isCalibrating {
            calibrationInput(down: sample.tip ? Point(sample.x, sample.y) : nil)
            return
        }
        guard isEnabled else { return }
        var s = sample
        let p = calibration.apply(Point(s.x, s.y))
        s.x = p.x
        s.y = p.y
        poster.post(pen.process(s), mapping: mapping, asTablet: true)
    }

    // MARK: - Kalibrierung

    func startCalibration() {
        guard !isCalibrating else { return }
        isCalibrating = true
        calibrationSamples = []
        calibrationTouchActive = false
        updateDisplay()
        calibrationWindow.show(on: displayID)
        calibrationWindow.update(step: 0, total: Calibration.targets.count, target: Calibration.targets[0])
    }

    func cancelCalibration() {
        isCalibrating = false
        calibrationWindow.close()
    }

    func resetCalibration() {
        calibration = .identity
        UserDefaults.standard.removeObject(forKey: "calibration")
        calibrationText = "Nicht kalibriert"
    }

    /// `down`: Rohposition, solange Finger/Stift aufliegt; nil beim Loslassen.
    private func calibrationInput(down: Point?) {
        if let p = down {
            calibrationTouchActive = true
            tapAverager.add(p)
            return
        }
        guard calibrationTouchActive else { return }
        calibrationTouchActive = false
        guard let raw = tapAverager.finish() else { return }
        let target = Calibration.targets[calibrationSamples.count]
        calibrationSamples.append(Calibration.Sample(target: target, raw: raw))
        Diag.log.notice("Kalibrierpunkt \(self.calibrationSamples.count, privacy: .public): Ziel \(String(format: "%.3f/%.3f", target.x, target.y), privacy: .public) · getippt roh \(String(format: "%.4f/%.4f", raw.x, raw.y), privacy: .public)")

        if calibrationSamples.count < Calibration.targets.count {
            let next = calibrationSamples.count
            calibrationWindow.update(step: next, total: Calibration.targets.count, target: Calibration.targets[next])
            return
        }
        guard let cal = Calibration.fit(calibrationSamples) else {
            calibrationSamples = []
            calibrationWindow.update(step: 0, total: Calibration.targets.count, target: Calibration.targets[0],
                                     hint: "Das passte nicht zusammen – bitte noch einmal von vorn.")
            return
        }
        let errPt = cal.maxError(calibrationSamples) * max(mapping.rect.width, mapping.rect.height)
        Diag.log.notice("Kalibrierung: ax \(cal.ax, privacy: .public) bx \(cal.bx, privacy: .public) ay \(cal.ay, privacy: .public) by \(cal.by, privacy: .public) · Restfehler \(Int(errPt), privacy: .public) pt")
        calibration = cal
        if let data = try? JSONEncoder().encode(cal) {
            UserDefaults.standard.set(data, forKey: "calibration")
        }
        calibrationText = "Kalibriert · Restabweichung ca. \(Int(errPt.rounded())) pt"
        isCalibrating = false
        calibrationWindow.close()
    }

    private var permissionTimer: Timer?

    /// Erlaubnisse alle 2 s prüfen, solange eine fehlt – Menü und Fenster zeigen so den aktuellen Stand.
    private func startPermissionWatch() {
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !(self.hasInputMonitoring && self.hasAccessibility) else { return }
                self.refreshPermissions()
            }
        }
    }

    private func startTimer() {
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now(), repeating: .milliseconds(8))
        t.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.isEnabled else { return }
                let out = self.engine.tick(at: self.now())
                if !out.isEmpty {
                    self.poster.post(out, mapping: self.mapping, asTablet: false)
                }
            }
        }
        t.resume()
        timer = t
    }
}
