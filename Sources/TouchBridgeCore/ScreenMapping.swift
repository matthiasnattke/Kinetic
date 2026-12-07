// Umrechnung von Display-Anteilen (0…1) in globale Bildschirmkoordinaten (Punkte, Ursprung oben links).

public struct ScreenRect: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

public struct ScreenMapping: Sendable {
    public var rect: ScreenRect
    /// Optional: Touch-Achsen tauschen/spiegeln, falls das Display gedreht montiert ist.
    public var flipX = false
    public var flipY = false

    public init(rect: ScreenRect) {
        self.rect = rect
    }

    public func point(_ p: Point) -> (x: Double, y: Double) {
        let nx = min(max(flipX ? 1 - p.x : p.x, 0), 1)
        let ny = min(max(flipY ? 1 - p.y : p.y, 0), 1)
        // Rechter/unterer Rand: letzter Bildpunkt liegt bei width − 1 bzw. height − 1
        return (rect.x + nx * (rect.width - 1), rect.y + ny * (rect.height - 1))
    }

    /// Scroll-Weg in Punkten (Finger nach unten → positiv = Inhalt folgt dem Finger).
    public func scrollDelta(dx: Double, dy: Double) -> (x: Double, y: Double) {
        ((flipX ? -dx : dx) * rect.width, (flipY ? -dy : dy) * rect.height)
    }
}

/// Sammelt Bruchteile von Scroll-Pixeln, damit langsames Scrollen nicht verloren geht.
public struct ScrollAccumulator: Sendable {
    private var restX = 0.0
    private var restY = 0.0
    public init() {}

    public mutating func take(_ x: Double, _ y: Double) -> (x: Int32, y: Int32) {
        restX += x
        restY += y
        // Kleiner Zuschlag gegen Gleitkomma-Reste (10 × 0,3 = 2,9999…)
        let ix = (restX + (restX >= 0 ? 1e-9 : -1e-9)).rounded(.towardZero)
        let iy = (restY + (restY >= 0 ? 1e-9 : -1e-9)).rounded(.towardZero)
        restX -= ix
        restY -= iy
        return (Int32(ix), Int32(iy))
    }

    public mutating func reset() {
        restX = 0
        restY = 0
    }
}
