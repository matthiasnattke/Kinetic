import Accessibility
import AppKit
import ApplicationServices
import Combine
import IOKit.hid
import KineticCore
import ServiceManagement

/// Verbindet Gerät, Gesten-Engine und Ereignis-Ausgabe; Zustand für die Menüleiste.
@MainActor
final class TouchController: ObservableObject {
    @Published var mode: InputMode {
        didSet {
            engine.mode = effectiveMode
            UserDefaults.standard.set(mode.rawValue, forKey: "inputMode")
            if mode != oldValue { announceMode() }
        }
    }
    @Published var isEnabled = true {
        didSet {
            if isEnabled != oldValue {
                Access.announce(isEnabled ? String(localized: "Touch ist eingeschaltet.") : String(localized: "Touch ist ausgeschaltet."))
            }
        }
    }

    // Barrierefreiheit
    /// Großes Fenster mit wenigen Knöpfen, dazu nur Tippen und Blättern mit einem Finger
    @Published var easyMode: Bool { didSet { accessChanged(easyMode, "easyMode") } }
    /// Finger bewegt nur den Zeiger, Doppeltippen klickt – zusammen mit VoiceOver
    @Published var exploreByTouch: Bool { didSet { accessChanged(exploreByTouch, "exploreByTouch") } }
    @Published var steadyHand: Bool { didSet { accessChanged(steadyHand, "steadyHand") } }
    @Published var holdTime: HoldTime { didSet { accessChanged(holdTime.rawValue, "holdTime") } }
    @Published var textScale = TextScale.current { didSet { UserDefaults.standard.set(textScale.rawValue, forKey: "textScale") } }

    /// Kinetic beim Anmelden am Mac starten (Anmeldeobjekt, auch in der Sandbox erlaubt)
    @Published var launchAtLogin = TouchController.loginItemOn {
        didSet {
            guard launchAtLogin != oldValue, !syncingLoginItem else { return }
            setLaunchAtLogin(launchAtLogin)
        }
    }
    private var syncingLoginItem = false
    /// SpaceMouse: was die Kappe und die Tasten tun
    @Published var spaceMouse: SpaceMouseConfig {
        didSet {
            spaceMouseMapper.config = spaceMouse
            if let data = try? JSONEncoder().encode(spaceMouse) { UserDefaults.standard.set(data, forKey: "spaceMouse") }
            updateSpaceMouseActive()
        }
    }
    @Published private(set) var spaceMouseSource = SpaceMouseService.Source.none
    /// Name der angeschlossenen SpaceMouse (nil = keine gefunden)
    @Published private(set) var spaceMouseDevice: String?
    /// 3D-Programm vorne, in dem Kinetic die SpaceMouse in Ruhe lässt
    @Published private(set) var spaceMousePausedFor: String?
    /// Zuletzt gedrückte Taste (0-basiert) – zum Zuordnen in den Einstellungen
    @Published private(set) var spaceMouseLastButton: Int?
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
    @Published private(set) var statusText = String(localized: "Startet …")
    @Published private(set) var isConnected = false
    /// Anderer Touch-Treiber aktiv – nur dann zeigt Kinetic Hilfe zum Ausschalten.
    @Published private(set) var foreignDriver = ForeignDriverFinding()
    @Published private(set) var hasInputMonitoring = false
    @Published private(set) var hasAccessibility = false
    @Published private(set) var displayName = "–"
    @Published private(set) var calibrationText = String(localized: "Nicht kalibriert")
    @Published private(set) var isCalibrating = false
    /// Modellprofil der angeschlossenen Tafel (nil = unbekanntes Modell)
    @Published private(set) var profile: DeviceProfile?
    /// Woher die aktive Kalibrierung stammt
    @Published private(set) var calibrationSource = CalibrationSource.none
    /// Eigene Kalibrierung für genau diese Tafel
    var isCalibrated: Bool { calibrationSource == .board }
    /// Kalibrierung aus Modellprofil aktiv, eigene fehlt
    var usesModelCalibration: Bool { if case .model = calibrationSource { true } else { false } }

    private let service = HIDTouchService()
    private let spaceMouseService = SpaceMouseService()
    /// Übungsfeld offen: Kappe und Tasten gehen dorthin statt an macOS
    let spaceMouseFeed = PassthroughSubject<SpaceMouseFeed, Never>()
    private var spaceMousePracticeViews = 0
    private var practicingSpaceMouse: Bool { spaceMousePracticeViews > 0 && NSApp.isActive }
    private var spaceMouseMapper = SpaceMouseMapper()
    private var appObserver: NSObjectProtocol?
    private let poster = EventPoster()
    private let tools = ToolSwitcher()
    private var engine: GestureEngine
    private var assembler = FrameAssembler()
    private var pen = PenTracker()
    private var mapping = ScreenMapping(rect: ScreenRect(x: 0, y: 0, width: 1920, height: 1080))
    private var calibration: Calibration
    private var book: CalibrationBook
    private var board: BoardIdentity?
    private var device: HIDTouchService.DeviceInfo?
    private let catalog: ProfileCatalog = {
        guard let dir = Bundle.main.resourceURL?.appendingPathComponent("Profiles") else { return ProfileCatalog() }
        return ProfileCatalog.load(directory: dir)
    }()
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
        SupportLog.shared.add(.appStarted(version: SupportReport.appVersion))
        Self.migrateLegacySettings()
        let saved = UserDefaults.standard.string(forKey: "inputMode").flatMap(InputMode.init(rawValue:)) ?? .auto
        mode = saved
        engine = GestureEngine(mode: saved)
        let d = UserDefaults.standard
        // Unterstützter Zugriff des Systems schaltet den einfachen Modus ein, solange man nichts anderes gewählt hat
        var assistive = false
        if #available(macOS 15.0, *) { assistive = AccessibilitySettings.isAssistiveAccessEnabled }
        easyMode = d.object(forKey: "easyMode") == nil ? assistive : d.bool(forKey: "easyMode")
        exploreByTouch = d.bool(forKey: "exploreByTouch")
        steadyHand = d.bool(forKey: "steadyHand")
        holdTime = d.string(forKey: "holdTime").flatMap(HoldTime.init(rawValue:)) ?? .short
        let thin = d.string(forKey: "thinPenFunction").flatMap(PenFunction.init(rawValue:)) ?? .write
        let thick = d.string(forKey: "thickPenFunction").flatMap(PenFunction.init(rawValue:)) ?? .erase
        let palm = d.object(forKey: "palmErases") as? Bool ?? true
        thinPenFunction = thin
        thickPenFunction = thick
        palmErases = palm
        engine.config.thinPenFunction = thin
        engine.config.thickPenFunction = thick
        engine.config.palmErases = palm
        book = d.data(forKey: "calibrationBook").flatMap { try? JSONDecoder().decode(CalibrationBook.self, from: $0) }
            ?? CalibrationBook()
        // Bis die Tafel erkannt ist, gilt die frühere einzelne Kalibrierung
        calibration = d.data(forKey: "calibration").flatMap { try? JSONDecoder().decode(Calibration.self, from: $0) }
            ?? .identity
        calibrationText = String(localized: "Tafel wird gesucht …")
        spaceMouse = d.data(forKey: "spaceMouse").flatMap { try? JSONDecoder().decode(SpaceMouseConfig.self, from: $0) }
            ?? SpaceMouseConfig()
        calibrationWindow.onCancel = { [weak self] in self?.cancelCalibration() }

        applyAccess()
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
        startForeignDriverWatch()
        startSpaceMouse()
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

    // MARK: - Barrierefreiheit

    private func accessChanged(_ value: Any, _ key: String) {
        UserDefaults.standard.set(value, forKey: key)
        applyAccess()
    }

    /// Im einfachen Modus und beim Erkunden zeichnen Finger nie; der Stift schreibt weiterhin.
    private var effectiveMode: InputMode { (easyMode || exploreByTouch) && mode == .draw ? .auto : mode }

    /// Werte des Modells und die Stiftbelegung, ohne Bedienungshilfen
    private var baseConfig: GestureConfig {
        var c = GestureConfig()
        c.aspectRatio = engine.config.aspectRatio
        profile?.apply(to: &c)
        c.thinPenFunction = thinPenFunction
        c.thickPenFunction = thickPenFunction
        c.palmErases = palmErases
        return c
    }

    private func applyAccess() {
        var c = baseConfig
        if steadyHand || easyMode { c.applySteadyHand() }
        c.holdDuration = holdTime.seconds
        c.touchStyle = exploreByTouch ? .explore : easyMode ? .simple : .trackpad
        engine.config = c
        engine.mode = effectiveMode
    }

    private func announceMode() {
        let text = switch mode {
        case .auto: String(localized: "Automatisch – Stift zeichnet, Finger bedienen")
        case .standard: String(localized: "Nur bedienen – alles wie ein Trackpad")
        case .draw: String(localized: "Nur zeichnen – auch Finger zeichnen")
        }
        Access.announce(text)
    }

    // MARK: - Berechtigungen

    private static var loginItemOn: Bool {
        let s = SMAppService.mainApp.status
        return s == .enabled || s == .requiresApproval
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            Diag.log.error("Anmeldeobjekt: \(error.localizedDescription, privacy: .public)")
            SupportLog.shared.add(.loginItemFailed(code: (error as NSError).code))
        }
        // Hat der Nutzer Kinetic unter Anmeldeobjekte abgeschaltet, muss er es dort selbst erlauben
        if on, SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        syncingLoginItem = true
        launchAtLogin = Self.loginItemOn
        syncingLoginItem = false
    }

    func refreshPermissions() {
        let input = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
        if input, permissionsChecked, !hasInputMonitoring, !isConnected {
            // Während die App läuft erlaubt: Gerät neu öffnen, damit es ohne Neustart funktioniert
            service.restart()
        }
        let firstCheck = !permissionsChecked
        permissionsChecked = true
        // CGPreflightPostEventAccess bleibt bis zum Neustart beim alten Stand; AXIsProcessTrusted ist aktuell
        let access = CGPreflightPostEventAccess() || AXIsProcessTrusted()
        if input != hasInputMonitoring || access != hasAccessibility {
            Diag.log.notice("Erlaubnisse: Eingabeüberwachung \(input ? "ja" : "nein", privacy: .public) · Bedienungshilfen \(access ? "ja" : "nein", privacy: .public)")
        }
        if firstCheck || input != hasInputMonitoring || access != hasAccessibility {
            SupportLog.shared.add(.permissions(inputMonitoring: input, accessibility: access))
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
        displayName = (samsung != nil ? "Samsung" : String(localized: "Hauptbildschirm")) + String(localized: " \(Int(b.width)) × \(Int(b.height))")
        identifyBoard()
    }

    // MARK: - Modell und Tafel

    /// Modellprofil anwenden und die passende Kalibrierung für genau diese Tafel wählen.
    private func identifyBoard() {
        guard let device else { return }
        let modelID = DeviceProfile.modelID(vendorID: device.vendorID, productID: device.productID)
        let newProfile = catalog.profile(vendorID: device.vendorID, productID: device.productID)
        if newProfile != profile { profile = newProfile }
        if let p = newProfile {
            applyAccess()
            // Vorschläge des Modells nur, solange der Nutzer nichts festgelegt hat
            let d = UserDefaults.standard
            if d.object(forKey: "thinPenFunction") == nil { thinPenFunction = p.defaults.thinPen }
            if d.object(forKey: "thickPenFunction") == nil { thickPenFunction = p.defaults.thickPen }
            if d.object(forKey: "palmErases") == nil { palmErases = p.defaults.palmErases }
        }
        let id = BoardIdentity(modelID: modelID, locationID: device.locationID,
                               displayVendor: CGDisplayVendorNumber(displayID),
                               displayModel: CGDisplayModelNumber(displayID),
                               displaySerial: CGDisplaySerialNumber(displayID))
        board = id
        migrateSingleCalibration(to: id)
        let (cal, source) = book.calibration(for: id, model: newProfile)
        calibration = cal
        calibrationSource = source
        Diag.log.notice("Tafel \(id.key, privacy: .public) · Profil: \(newProfile?.name ?? "keins", privacy: .public) · Kalibrierung: \(String(describing: source), privacy: .public)")
        updateCalibrationText()
    }

    /// Frühere einzelne Kalibrierung (vor den Tafelprofilen) der ersten erkannten Tafel zuordnen.
    private func migrateSingleCalibration(to id: BoardIdentity) {
        let d = UserDefaults.standard
        guard let data = d.data(forKey: "calibration"),
              let cal = try? JSONDecoder().decode(Calibration.self, from: data) else { return }
        d.removeObject(forKey: "calibration")
        if cal != .identity, book.entries.isEmpty {
            book.store(cal, for: id)
            saveBook()
        }
    }

    private func saveBook() {
        if let data = try? JSONEncoder().encode(book) {
            UserDefaults.standard.set(data, forKey: "calibrationBook")
        }
    }

    private func updateCalibrationText(residual: Int? = nil) {
        switch calibrationSource {
        case .board:
            calibrationText = residual.map { String(localized: "Für diese Tafel kalibriert · Restabweichung ca. \($0) pt") }
                ?? String(localized: "Für diese Tafel kalibriert")
        case let .model(samples):
            calibrationText = samples > 1 ? String(localized: "Grundkalibrierung des Modells (aus \(samples) Tafeln)")
                : String(localized: "Grundkalibrierung des Modells")
        case .none:
            calibrationText = String(localized: "Nicht kalibriert")
        }
    }

    /// Kennung des verbundenen Displays für „Kontakt & Feedback“
    var connectedDisplay: (vendorID: Int, productID: Int)? { isConnected ? device.map { ($0.vendorID, $0.productID) } : nil }

    /// Adresse für Rückmeldungen und geteilte Modellprofile; Profile kommen von dort ins Kinetic-Repo (Profiles/).
    static let profileMail = "mail@couch-blog.de"

    /// Modellprofil dieser Tafel per Mail teilen: Kinetic legt einen fertigen Entwurf in der Mail-App an
    /// (Empfänger, Betreff, Text, Profil als Anhang), gesendet wird erst, wenn man selbst auf Senden klickt.
    /// Kinetic selbst baut dafür keine Verbindung ins Internet auf. Das Profil enthält keine persönlichen Daten.
    func shareProfileByMail() {
        guard let device else { return }
        let own = board.flatMap { b in book.entries.first { $0.board == b }?.calibration }
        var p = DeviceProfile.from(config: baseConfig, vendorID: device.vendorID, productID: device.productID,
                                   name: profile?.name ?? statusName, calibration: own)
        p.notes = profile?.notes
        guard let data = try? p.encoded() else { return }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let subject = String(localized: "Kinetic-Modellprofil: \(p.name) (\(p.id))")
        let body = String(localized: "Hallo Matthias,\n\nanbei das Modellprofil meiner Tafel für Kinetic. Es enthält nur Kontaktbreiten, Zeiten und die Kalibrierung – keine persönlichen Daten. Das Profil darf gemeinfrei (CC0) ins Kinetic-Repo.\n\nDisplay: \(p.name)\nKinetic: \(version)\n")

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Kinetic-Profil", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("\(p.id).json")
        NSApp.activate(ignoringOtherApps: true)
        if (try? data.write(to: file)) != nil, let mail = NSSharingService(named: .composeEmail),
           mail.canPerform(withItems: [body, file]) {
            mail.recipients = [Self.profileMail]
            mail.subject = subject
            mail.perform(withItems: [body, file])
            return
        }
        // Ohne eingerichtete Mail-App: mailto mit dem Profil im Text, das kann jedes Mail-Programm.
        var c = URLComponents()
        c.scheme = "mailto"
        c.path = Self.profileMail
        c.queryItems = [URLQueryItem(name: "subject", value: subject),
                        URLQueryItem(name: "body", value: body + "\n" + (String(data: data, encoding: .utf8) ?? ""))]
        if let url = c.url { NSWorkspace.shared.open(url) }
    }

    private var statusName = String(localized: "Touch-Display")

    // MARK: - Daten

    private func apply(_ status: HIDTouchService.Status) {
        let before = statusText
        defer { if statusText != before { Access.announce(statusText) } }
        switch status {
        case .searching:
            if isConnected { SupportLog.shared.add(.displayDisconnected) }
            isConnected = false
            statusText = String(localized: "Kein Display gefunden")
        case let .connected(name, exclusive, info):
            isConnected = true
            SupportLog.shared.add(.displayConnected(vendorID: info.vendorID, productID: info.productID, exclusive: exclusive))
            statusName = name
            device = info
            identifyBoard()
            statusText = exclusive ? String(localized: "Verbunden: \(name)") : String(localized: "Verbunden (nicht exklusiv): \(name)")
        case let .failed(msg, reason):
            SupportLog.shared.add(.displayFailed(reason))
            isConnected = false
            statusText = msg
        }
        refreshPermissions()
        checkForeignDriver()
    }

    // MARK: - SpaceMouse

    private func startSpaceMouse() {
        spaceMouseMapper.config = spaceMouse
        spaceMouseService.onConnection = { [weak self] source, name in
            self?.spaceMouseSource = source
            self?.spaceMouseDevice = name
        }
        spaceMouseService.onState = { [weak self] state in
            guard let self else { return }
            for b in self.spaceMouseMapper.update(state, at: self.now()) {
                self.spaceMouseLastButton = b
                if self.practicingSpaceMouse {
                    self.spaceMouseFeed.send(.button(b))
                } else {
                    self.perform(self.spaceMouse.action(forButton: b))
                }
            }
        }
        spaceMouseService.start()
        appObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateSpaceMouseActive() }
        }
        updateSpaceMouseActive()
    }

    /// In 3D-Programmen gehört die SpaceMouse dem Programm (bzw. dem 3Dconnexion-Treiber).
    private func updateSpaceMouseActive() {
        let front = NSWorkspace.shared.frontmostApplication
        let is3D = front?.bundleIdentifier.map { SpaceMouseApps.matches(bundleID: $0, in: spaceMouse.apps) } ?? false
        spaceMousePausedFor = is3D ? front?.localizedName : nil
        let active = spaceMouse.enabled && !is3D
        if !active {
            let end = spaceMouseMapper.reset()
            if !end.isEmpty { poster.post(end, mapping: mapping, asTablet: false) }
        }
        spaceMouseService.setActive(active)
    }

    private func perform(_ action: SpaceMouseAction) {
        switch action {
        case .none: break
        case .cycleMode:
            mode = switch mode {
            case .auto: .standard
            case .standard: .draw
            case .draw: .auto
            }
        case .toggleTouch: isEnabled.toggle()
        case .calibrate: startCalibration()
        case .openSettings: WindowManager.shared.showSettings(self, tab: .spaceMouse)
        }
    }

    func spaceMousePractice(_ open: Bool) {
        spaceMousePracticeViews = max(0, spaceMousePracticeViews + (open ? 1 : -1))
    }

    /// Frontmost-App zur Liste der 3D-Programme hinzufügen bzw. entfernen
    func addSpaceMouseApp(bundleID: String) {
        guard !SpaceMouseApps.matches(bundleID: bundleID, in: spaceMouse.apps) else { return }
        spaceMouse.apps.append(bundleID)
    }

    // MARK: - Andere Treiber

    private var foreignDriverTimer: Timer?
    private var checkingForeignDriver = false

    func checkForeignDriver() {
        guard !checkingForeignDriver else { return }
        checkingForeignDriver = true
        Task {
            var found = await ForeignDriverCheck.run()
            // Zum Ausprobieren der Hilfe: --args -simulateForeignDriver YES
            if UserDefaults.standard.bool(forKey: "simulateForeignDriver") { found.driverExtensionActive = true }
            checkingForeignDriver = false
            if found != foreignDriver {
                Diag.log.notice("Fremdtreiber: Erweiterung \(found.driverExtensionActive, privacy: .public) · Hilfsprogramme \(found.helpersRunning, privacy: .public)")
                SupportLog.shared.add(.foreignDriver(found))
                foreignDriver = found
            }
        }
    }

    /// Alle 10 s nachsehen, solange etwas stört oder die Tafel fehlt – die Hilfe verschwindet so von selbst.
    private func startForeignDriverWatch() {
        checkForeignDriver()
        foreignDriverTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.foreignDriver.isEmpty || !self.isConnected else { return }
                self.checkForeignDriver()
            }
        }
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

    /// Eigene Kalibrierung dieser Tafel verwerfen – danach gilt wieder die Grundkalibrierung des Modells.
    func resetCalibration() {
        if let board { book.remove(board); saveBook() }
        let (cal, source) = board.map { book.calibration(for: $0, model: profile) } ?? (.identity, .none)
        calibration = cal
        calibrationSource = source
        updateCalibrationText()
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
                                     hint: String(localized: "Das passte nicht zusammen – bitte noch einmal von vorn."))
            return
        }
        let errPt = cal.maxError(calibrationSamples) * max(mapping.rect.width, mapping.rect.height)
        Diag.log.notice("Kalibrierung: ax \(cal.ax, privacy: .public) bx \(cal.bx, privacy: .public) ay \(cal.ay, privacy: .public) by \(cal.by, privacy: .public) · Restfehler \(Int(errPt), privacy: .public) pt")
        calibration = cal
        if let board {
            book.store(cal, for: board)
            saveBook()
            calibrationSource = .board
        } else if let data = try? JSONEncoder().encode(cal) {
            UserDefaults.standard.set(data, forKey: "calibration")
        }
        updateCalibrationText(residual: Int(errPt.rounded()))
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
                guard let self else { return }
                let moves = self.spaceMouseMapper.tick(dt: 0.008)
                if !moves.isEmpty {
                    if self.practicingSpaceMouse {
                        moves.forEach { self.spaceMouseFeed.send(.gesture($0)) }
                    } else {
                        self.poster.post(moves, mapping: self.mapping, asTablet: false)
                    }
                }
                guard self.isEnabled else { return }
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

/// Was die SpaceMouse während der Übung meldet
enum SpaceMouseFeed {
    case gesture(GestureOutput)
    case button(Int)
}
