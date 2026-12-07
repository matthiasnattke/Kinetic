// Kalibrierung: bildet Touch-Rohpositionen (0…1) auf Bildschirm-Anteile (0…1) ab.
// Je Achse linear: bildschirm = a · roh + b, bestimmt per Ausgleichsgerade über die angetippten Ziele.

public struct Calibration: Codable, Equatable, Sendable {
    public var ax: Double
    public var bx: Double
    public var ay: Double
    public var by: Double

    public init(ax: Double = 1, bx: Double = 0, ay: Double = 1, by: Double = 0) {
        self.ax = ax
        self.bx = bx
        self.ay = ay
        self.by = by
    }

    public static let identity = Calibration()

    public func apply(_ p: Point) -> Point {
        Point(ax * p.x + bx, ay * p.y + by)
    }

    public func apply(_ c: TouchContact) -> TouchContact {
        var c = c
        let p = apply(Point(c.x, c.y))
        c.x = p.x
        c.y = p.y
        return c
    }

    public struct Sample: Equatable, Sendable {
        public var target: Point
        public var raw: Point
        public init(target: Point, raw: Point) {
            self.target = target
            self.raw = raw
        }
    }

    /// Ausgleichsgerade je Achse. Nil, wenn die Ziele auf einer Achse nicht auseinanderliegen
    /// oder das Ergebnis unplausibel ist (Spiegelung, mehr als 30 % Streckung/Stauchung).
    public static func fit(_ samples: [Sample]) -> Calibration? {
        guard samples.count >= 2,
              let (ax, bx) = line(samples.map { ($0.raw.x, $0.target.x) }),
              let (ay, by) = line(samples.map { ($0.raw.y, $0.target.y) }) else { return nil }
        guard (0.7...1.3).contains(ax), (0.7...1.3).contains(ay),
              abs(bx) < 0.3, abs(by) < 0.3 else { return nil }
        return Calibration(ax: ax, bx: bx, ay: ay, by: by)
    }

    /// Größte Abweichung nach der Kalibrierung (Display-Anteile) – Maß für die Güte.
    public func maxError(_ samples: [Sample]) -> Double {
        samples.map { apply($0.raw).distance(to: $0.target) }.max() ?? 0
    }

    private static func line(_ pts: [(x: Double, y: Double)]) -> (Double, Double)? {
        let n = Double(pts.count)
        let mx = pts.reduce(0) { $0 + $1.x } / n
        let my = pts.reduce(0) { $0 + $1.y } / n
        let sxx = pts.reduce(0) { $0 + ($1.x - mx) * ($1.x - mx) }
        let sxy = pts.reduce(0) { $0 + ($1.x - mx) * ($1.y - my) }
        guard sxx > 1e-6 else { return nil }
        let a = sxy / sxx
        return (a, my - a * mx)
    }

    /// Ziele für die Kalibrierung: vier Ecken mit 10 % Rand und die Mitte.
    public static let targets: [Point] = [
        Point(0.1, 0.1), Point(0.9, 0.1), Point(0.9, 0.9), Point(0.1, 0.9), Point(0.5, 0.5),
    ]
}

/// Sammelt die Rohpositionen einer Berührung und liefert beim Loslassen den Mittelwert
/// (ohne die ersten Pakete, in denen der Finger noch aufsetzt).
public struct TapAverager: Sendable {
    private var points: [Point] = []
    public init() {}

    public mutating func add(_ p: Point) { points.append(p) }

    public mutating func finish() -> Point? {
        defer { points.removeAll() }
        guard !points.isEmpty else { return nil }
        let used = points.count > 6 ? Array(points.dropFirst(3)) : points
        let n = Double(used.count)
        return Point(used.reduce(0) { $0 + $1.x } / n, used.reduce(0) { $0 + $1.y } / n)
    }
}

/// Manche Displays melden einen festen Druckwert. Erst wenn sich der Wert ändert, gilt er als echt;
/// bis dahin wird kein Druck weitergegeben (Programme nehmen dann vollen Druck an).
public struct PressureFilter: Sendable {
    private var first: Double?
    public private(set) var isReal = false
    public init() {}

    public mutating func filter(_ c: TouchContact) -> TouchContact {
        var c = c
        guard let p = c.pressure else { return c }
        if !isReal {
            if let f = first, abs(f - p) > 0.01 { isReal = true } else { first = first ?? p }
        }
        if !isReal { c.pressure = nil }
        return c
    }
}
