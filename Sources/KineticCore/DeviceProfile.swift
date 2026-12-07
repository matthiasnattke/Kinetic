import Foundation

// Modellprofile: alles, was für alle Tafeln eines Typs gleich ist – Kontaktbreiten, Eigenheiten,
// Standards für die Stiftenden und eine Grundkalibrierung. Liegen als JSON im Ordner Profiles/
// des Repos, damit sie geteilt und gesammelt werden können.

public struct DeviceProfile: Codable, Equatable, Sendable {
    /// Formatversion – ältere Apps ignorieren neuere Profile.
    public static let currentSchema = 1

    public var schema: Int
    /// "VVVV-PPPP" in Hex, z. B. "04E8-20A6"
    public var id: String
    public var name: String
    public var vendorID: Int
    public var productID: Int
    public var contacts: Contacts
    public var timing: Timing
    public var defaults: Defaults
    /// Grundkalibrierung für dieses Modell (nil = keine bekannt)
    public var calibration: Calibration?
    /// Aus wie vielen Tafeln die Grundkalibrierung gemittelt ist
    public var calibrationSamples: Int
    public var notes: String?

    /// Kontaktbreiten (Anteil der Displaybreite), ab denen ein Kontakt als Finger, Hand usw. gilt.
    public struct Contacts: Codable, Equatable, Sendable {
        public var thinPenMaxWidth: Double
        public var penMaxWidth: Double
        public var palmMinWidth: Double
        public var eraserMinWidth: Double
    }

    /// Eigenheiten des Controllers beim Mehrfinger-Tracking (Sekunden).
    public struct Timing: Codable, Equatable, Sendable {
        public var dropoutGrace: Double
        public var twoFingerJoinWindow: Double
    }

    public struct Defaults: Codable, Equatable, Sendable {
        public var thinPen: PenFunction
        public var thickPen: PenFunction
        public var palmErases: Bool
    }

    public init(id: String, name: String, vendorID: Int, productID: Int,
                contacts: Contacts, timing: Timing, defaults: Defaults,
                calibration: Calibration? = nil, calibrationSamples: Int = 0, notes: String? = nil) {
        schema = Self.currentSchema
        self.id = id
        self.name = name
        self.vendorID = vendorID
        self.productID = productID
        self.contacts = contacts
        self.timing = timing
        self.defaults = defaults
        self.calibration = calibration
        self.calibrationSamples = calibrationSamples
        self.notes = notes
    }

    public static func modelID(vendorID: Int, productID: Int) -> String {
        String(format: "%04X-%04X", vendorID, productID)
    }

    /// Profil aus der aktuellen Konfiguration – Ausgangspunkt für ein neues Modell.
    public static func from(config: GestureConfig, vendorID: Int, productID: Int, name: String,
                            calibration: Calibration?) -> DeviceProfile {
        DeviceProfile(
            id: modelID(vendorID: vendorID, productID: productID), name: name,
            vendorID: vendorID, productID: productID,
            contacts: Contacts(thinPenMaxWidth: config.thinPenMaxWidth, penMaxWidth: config.penMaxWidth,
                               palmMinWidth: config.palmSize, eraserMinWidth: config.eraserMinWidth),
            timing: Timing(dropoutGrace: config.scrollDropoutGrace, twoFingerJoinWindow: config.twoFingerJoinWindow),
            defaults: Defaults(thinPen: config.thinPenFunction, thickPen: config.thickPenFunction, palmErases: config.palmErases),
            calibration: calibration == .identity ? nil : calibration,
            calibrationSamples: calibration == nil || calibration == .identity ? 0 : 1)
    }

    /// Prüft, ob die Werte plausibel sind. Profile kommen auch von anderen – nichts Unsinniges übernehmen.
    public var problems: [String] {
        var p: [String] = []
        if schema > Self.currentSchema { p.append("Neueres Profilformat (\(schema))") }
        if id != Self.modelID(vendorID: vendorID, productID: productID) { p.append("ID passt nicht zu Hersteller/Produkt") }
        if !(0...0xFFFF).contains(vendorID) || !(0...0xFFFF).contains(productID) { p.append("Kennung außerhalb des Bereichs") }
        let c = contacts
        if !(0.001...0.05).contains(c.thinPenMaxWidth) { p.append("Stiftspitze unplausibel") }
        if !(c.thinPenMaxWidth...0.1).contains(c.penMaxWidth) { p.append("Stiftbreite unplausibel") }
        if !(c.penMaxWidth...0.5).contains(c.palmMinWidth) { p.append("Handbreite unplausibel") }
        if !(0.01...1).contains(c.eraserMinWidth) { p.append("Radierbreite unplausibel") }
        if !(0...0.5).contains(timing.dropoutGrace) || !(0...0.5).contains(timing.twoFingerJoinWindow) {
            p.append("Zeiten unplausibel")
        }
        if let cal = calibration, cal.fitProblem != nil { p.append("Grundkalibrierung unplausibel") }
        if name.isEmpty || name.count > 80 { p.append("Name fehlt oder ist zu lang") }
        return p
    }

    public var isValid: Bool { problems.isEmpty }

    /// Modellwerte in die Gestenerkennung übernehmen (die Stiftbelegung bleibt Sache des Nutzers).
    public func apply(to config: inout GestureConfig) {
        config.thinPenMaxWidth = contacts.thinPenMaxWidth
        config.penMaxWidth = contacts.penMaxWidth
        config.palmSize = contacts.palmMinWidth
        config.eraserMinWidth = contacts.eraserMinWidth
        config.scrollDropoutGrace = timing.dropoutGrace
        config.twoFingerJoinWindow = timing.twoFingerJoinWindow
    }

    public func encoded() throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try e.encode(self)
    }

    public static func decode(_ data: Data) throws -> DeviceProfile {
        try JSONDecoder().decode(DeviceProfile.self, from: data)
    }
}

extension Calibration {
    /// Grund, warum eine Kalibrierung unplausibel ist – nil, wenn sie passt.
    public var fitProblem: String? {
        guard (0.7...1.3).contains(ax), (0.7...1.3).contains(ay) else { return "Streckung" }
        guard abs(bx) < 0.3, abs(by) < 0.3 else { return "Verschiebung" }
        return nil
    }

    /// Mittel mehrerer Kalibrierungen, gewichtet – für die Grundkalibrierung eines Modells.
    public static func average(_ items: [(Calibration, weight: Int)]) -> Calibration? {
        let total = Double(items.reduce(0) { $0 + max($1.weight, 0) })
        guard total > 0 else { return nil }
        func mean(_ f: (Calibration) -> Double) -> Double {
            items.reduce(0) { $0 + f($1.0) * Double(max($1.weight, 0)) } / total
        }
        return Calibration(ax: mean(\.ax), bx: mean(\.bx), ay: mean(\.ay), by: mean(\.by))
    }
}

/// Alle bekannten Modellprofile.
public struct ProfileCatalog: Sendable {
    public private(set) var profiles: [String: DeviceProfile] = [:]

    public init(_ profiles: [DeviceProfile] = []) {
        for p in profiles { add(p) }
    }

    /// Ungültige Profile werden übergangen.
    @discardableResult
    public mutating func add(_ p: DeviceProfile) -> Bool {
        guard p.isValid else { return false }
        profiles[p.id] = p
        return true
    }

    public func profile(vendorID: Int, productID: Int) -> DeviceProfile? {
        profiles[DeviceProfile.modelID(vendorID: vendorID, productID: productID)]
    }

    /// Lädt alle *.json eines Ordners.
    public static func load(directory: URL) -> ProfileCatalog {
        var c = ProfileCatalog()
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for f in files where f.pathExtension == "json" || f.pathExtension == "kineticprofile" {
            if let data = try? Data(contentsOf: f), let p = try? DeviceProfile.decode(data) { c.add(p) }
        }
        return c
    }
}

// MARK: - Einzelne Tafel

/// Fingerabdruck einer Tafel. Der Controller meldet keine Seriennummer, deshalb:
/// Modell + USB-Anschluss + Bildschirmkennung (Hersteller, Modell, Seriennummer aus dem EDID).
public struct BoardIdentity: Codable, Hashable, Sendable {
    public var modelID: String
    public var locationID: Int
    public var displayVendor: UInt32
    public var displayModel: UInt32
    public var displaySerial: UInt32

    public init(modelID: String, locationID: Int, displayVendor: UInt32, displayModel: UInt32, displaySerial: UInt32) {
        self.modelID = modelID
        self.locationID = locationID
        self.displayVendor = displayVendor
        self.displayModel = displayModel
        self.displaySerial = displaySerial
    }

    public var key: String {
        String(format: "%@|%08X|%X-%X-%X", modelID, locationID, displayVendor, displayModel, displaySerial)
    }
}

/// Woher die aktive Kalibrierung stammt.
public enum CalibrationSource: Equatable, Sendable {
    case board
    case model(samples: Int)
    case none
}

/// Kalibrierungen pro Tafel. Findet für eine Tafel die beste Kalibrierung:
/// genau diese Tafel → gleicher Bildschirm an anderem Anschluss → Grundkalibrierung des Modells.
public struct CalibrationBook: Codable, Equatable, Sendable {
    public struct Entry: Codable, Equatable, Sendable {
        public var board: BoardIdentity
        public var calibration: Calibration
        public var date: Date
    }

    public private(set) var entries: [Entry] = []

    public init() {}

    public mutating func store(_ cal: Calibration, for board: BoardIdentity, at date: Date = Date()) {
        entries.removeAll { $0.board == board }
        entries.append(Entry(board: board, calibration: cal, date: date))
    }

    public mutating func remove(_ board: BoardIdentity) {
        entries.removeAll { $0.board == board }
    }

    public func calibration(for board: BoardIdentity, model: DeviceProfile?) -> (Calibration, CalibrationSource) {
        if let e = entries.first(where: { $0.board == board }) {
            return (e.calibration, .board)
        }
        // Gleiche Tafel an einem anderen USB-Anschluss: Bildschirm und Modell stimmen
        let sameScreen = entries.filter {
            $0.board.modelID == board.modelID && $0.board.displayVendor == board.displayVendor
                && $0.board.displayModel == board.displayModel && $0.board.displaySerial == board.displaySerial
        }
        if let e = sameScreen.max(by: { $0.date < $1.date }) {
            return (e.calibration, .board)
        }
        if let m = model?.calibration {
            return (m, .model(samples: model?.calibrationSamples ?? 0))
        }
        return (.identity, .none)
    }
}
