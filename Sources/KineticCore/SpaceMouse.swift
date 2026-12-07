import Foundation

// SpaceMouse (3D-Maus): Kappe schieben scrollt, ziehen/drücken zoomt, drehen dreht – dieselben
// Gesten wie mit zwei Fingern auf der Tafel. Tasten schalten Kinetic.

/// Aktueller Zustand: sechs Achsen (x, y, z, rx, ry, rz) als Rohwerte und die gedrückten Tasten.
public struct SpaceMouseState: Equatable, Sendable {
    public var axes: [Int] = Array(repeating: 0, count: 6)
    public var buttons: UInt32 = 0

    public init(axes: [Int] = Array(repeating: 0, count: 6), buttons: UInt32 = 0) {
        self.axes = axes
        self.buttons = buttons
    }

    /// Typischer Vollausschlag der Rohwerte
    public static let fullScale = 350.0

    /// Achse als -1 … 1
    public func normalized(_ i: Int) -> Double {
        max(-1, min(1, Double(axes[i]) / Self.fullScale))
    }
}

/// Was eine Taste der SpaceMouse tut.
public enum SpaceMouseAction: String, Codable, CaseIterable, Sendable {
    case none, cycleMode, toggleTouch, calibrate, openSettings
}

public struct SpaceMouseConfig: Codable, Equatable, Sendable {
    public var enabled = true
    public var scroll = true
    public var zoom = true
    public var rotate = true
    /// 0,25 … 3
    public var speed = 1.0
    /// Ausschläge darunter zählen nicht (Anteil des Vollausschlags)
    public var deadzone = 0.12
    public var invertScroll = false
    public var invertZoom = false
    public var invertRotate = false
    /// Belegung der Tasten 1, 2, 3 … (fehlende Einträge = keine Funktion)
    public var buttons: [SpaceMouseAction] = [.cycleMode, .toggleTouch]
    /// Programme, in denen Kinetic die SpaceMouse in Ruhe lässt (Anfänge von Bundle-IDs)
    public var apps: [String] = SpaceMouseApps.defaults

    public init() {}

    public func action(forButton index: Int) -> SpaceMouseAction {
        index < buttons.count ? buttons[index] : .none
    }
}

/// Wandelt den Zustand der Kappe in Gesten um. Wie auf der Tafel gilt immer nur eine Geste,
/// bis die Kappe wieder in Ruhe ist – so zoomt ein leichtes Drücken beim Scrollen nicht mit.
public struct SpaceMouseMapper: Sendable {
    public enum Kind: Equatable, Sendable { case scroll, zoom, rotate }

    public var config: SpaceMouseConfig
    public private(set) var kind: Kind?
    private var state = SpaceMouseState()
    private var began = false
    /// Nullpunkt: manche SpaceMouse meldet in Ruhe nicht 0, sondern einen gewanderten Wert
    public private(set) var zero: [Int] = Array(repeating: 0, count: 6)
    private var steadyRef: [Int]?
    private var steadySince = 0.0
    private var lastButtons: UInt32 = 0
    private var hadSample = false

    /// So lange müssen die Werte ruhig bleiben, bis sie als neue Ruhelage gelten (Sekunden)
    static let settleTime = 2.0
    /// Erlaubtes Zittern in Ruhe (Rohwerte)
    static let settleNoise = 6
    /// Größere Ausschläge sind nie eine Ruhelage, sondern eine an den Anschlag gedrückte Kappe
    static let maxDrift = 220

    /// Bei Vollausschlag: Bildschirme pro Sekunde, Vergrößerung pro Sekunde, Grad pro Sekunde
    static let scrollRate = 1.2, zoomRate = 1.5, rotateRate = 120.0

    public init(config: SpaceMouseConfig = SpaceMouseConfig()) {
        self.config = config
    }

    /// Neuer Zustand (`time` in Sekunden). Liefert die Nummern (0-basiert) der Tasten, die gerade gedrückt wurden.
    public mutating func update(_ new: SpaceMouseState, at time: Double = 0) -> [Int] {
        let pressed = new.buttons & ~lastButtons
        lastButtons = new.buttons
        settle(new.axes, at: time)
        state = new
        state.axes = zip(new.axes, zero).map { $0 - $1 }
        return (0..<32).filter { pressed & (UInt32(1) << UInt32($0)) != 0 }
    }

    /// Bleiben alle Achsen lange genug fast gleich, ist das die Ruhelage – auch wenn sie nicht 0 ist.
    private mutating func settle(_ raw: [Int], at time: Double) {
        // Allererster Wert: beim Start fasst normalerweise niemand die Kappe an
        if !hadSample {
            hadSample = true
            if raw.allSatisfy({ abs($0) <= Self.maxDrift }) { zero = raw }
        }
        if let ref = steadyRef, zip(raw, ref).allSatisfy({ abs($0 - $1) <= Self.settleNoise }) {
            if time - steadySince >= Self.settleTime, raw != zero, raw.allSatisfy({ abs($0) <= Self.maxDrift }) {
                zero = ref
            }
        } else {
            steadyRef = raw
            steadySince = time
        }
    }

    /// Ausschlag nach der Totzone, mit sanfter Kurve für feines Arbeiten.
    func curve(_ v: Double) -> Double {
        let dz = config.deadzone
        guard abs(v) > dz else { return 0 }
        let t = (abs(v) - dz) / (1 - dz)
        return (v < 0 ? -1 : 1) * pow(t, 1.6)
    }

    private func strength(_ k: Kind) -> Double {
        switch k {
        case .scroll: hypot(curve(state.normalized(0)), curve(state.normalized(1)))
        case .zoom: abs(curve(state.normalized(2)))
        case .rotate: abs(curve(state.normalized(5)))
        }
    }

    private var enabledKinds: [Kind] {
        [config.scroll ? Kind.scroll : nil, config.zoom ? .zoom : nil, config.rotate ? .rotate : nil].compactMap { $0 }
    }

    /// Einmal pro Takt aufrufen (`dt` in Sekunden).
    public mutating func tick(dt: Double) -> [GestureOutput] {
        if kind == nil {
            guard let k = enabledKinds.max(by: { strength($0) < strength($1) }), strength(k) > 0 else { return [] }
            kind = k
            began = false
        }
        guard let k = kind else { return [] }
        if strength(k) == 0 || !enabledKinds.contains(k) {
            kind = nil
            guard began else { return [] }
            began = false
            return [end(k)]
        }
        let phase: ScrollPhase = began ? .changed : .began
        began = true
        let s = config.speed * dt
        switch k {
        case .scroll:
            let sign = config.invertScroll ? -1.0 : 1.0
            return [.scroll(dx: sign * curve(state.normalized(0)) * Self.scrollRate * s,
                            dy: sign * curve(state.normalized(1)) * Self.scrollRate * s, phase: phase)]
        case .zoom:
            // Kappe hochziehen (z negativ) vergrößert
            let sign = config.invertZoom ? 1.0 : -1.0
            return [.magnify(sign * curve(state.normalized(2)) * Self.zoomRate * s, phase: phase)]
        case .rotate:
            let sign = config.invertRotate ? 1.0 : -1.0
            return [.rotate(degrees: sign * curve(state.normalized(5)) * Self.rotateRate * s, phase: phase)]
        }
    }

    /// Sofort beenden, z. B. wenn ein 3D-Programm nach vorne kommt.
    public mutating func reset() -> [GestureOutput] {
        state = SpaceMouseState()
        steadyRef = nil
        defer { kind = nil; began = false }
        guard let k = kind, began else { return [] }
        return [end(k)]
    }

    private func end(_ k: Kind) -> GestureOutput {
        switch k {
        case .scroll: .scroll(dx: 0, dy: 0, phase: .ended)
        case .zoom: .magnify(0, phase: .ended)
        case .rotate: .rotate(degrees: 0, phase: .ended)
        }
    }
}

/// Programme, die die SpaceMouse selbst nutzen – dort hält Kinetic sich heraus.
public enum SpaceMouseApps {
    /// Anfänge von Bundle-IDs
    public static let defaults = [
        "com.autodesk.", "org.blenderfoundation.", "com.mcneel.", "com.sketchup.", "com.trimble.",
        "org.freecad.", "com.maxon.", "com.shapr3d.", "net.nemetschek.", "com.graphisoft.",
        "com.unity3d.", "com.epicgames.", "com.google.GoogleEarthPro", "com.parallels.",
        "com.vmware.fusion", "com.bentley.", "com.ptc.", "com.3dconnexion.",
    ]

    public static func matches(bundleID: String, in list: [String]) -> Bool {
        let id = bundleID.lowercased()
        return list.contains { !$0.isEmpty && id.hasPrefix($0.lowercased()) }
    }
}
