// Übersetzt Touch-Frames in Mac-typische Eingaben.
// Rein zeitgesteuert (Zeitstempel in Sekunden), damit alles ohne Gerät testbar ist.

import Foundation

public struct Point: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    func distance(to o: Point) -> Double { ((x - o.x) * (x - o.x) + (y - o.y) * (y - o.y)).squareRoot() }
}

public enum InputMode: String, CaseIterable, Sendable {
    /// Stift zeichnet sofort, Finger bedienen wie ein Trackpad (Erkennung über die Kontaktbreite).
    case auto
    /// Wie ein Trackpad: Tippen = Klick, Halten = Rechtsklick, 2 Finger = Scrollen.
    case standard
    /// Zum Schreiben/Zeichnen (z. B. Miro): jeder Strich startet sofort, als Stift mit Druck.
    case draw
}

/// Wie Finger bedienen (Modi Automatisch und Bedienen). Der Stift bleibt davon unberührt.
public enum TouchStyle: String, CaseIterable, Sendable {
    /// Wie ein Trackpad, mit allen Gesten.
    case trackpad
    /// Einfacher Modus: ein Finger tippt oder scrollt, weitere Finger und langes Halten bewirken nichts.
    case simple
    /// Erkunden: der Finger bewegt nur den Zeiger (VoiceOver liest vor), Doppeltippen klickt an der
    /// zuletzt erkundeten Stelle – egal, wo man tippt. Dreimal tippen ist ein Doppelklick.
    case explore
}

/// Was ein Stiftende tut (Modus Automatisch; im Modus Zeichnen schreibt „Bedienen“ ebenfalls).
public enum PenFunction: String, CaseIterable, Codable, Sendable {
    case write, erase, operate
}

/// Art eines Kontakts, erkannt an der gemeldeten Breite.
public enum ContactKind: String, Sendable {
    case thinPen, thickPen, finger, palm
}

public enum ScrollPhase: Equatable, Sendable { case began, changed, ended }
public enum MomentumPhase: Equatable, Sendable { case began, changed, ended }

public enum GestureOutput: Equatable, Sendable {
    /// Positionen in 0…1 bezogen auf das Display, Scroll-Weg ebenfalls in Display-Anteilen.
    case move(Point)
    case down(Point, clickCount: Int, pressure: Double)
    case drag(Point, pressure: Double)
    case up(Point, clickCount: Int)
    case rightClick(Point)
    case scroll(dx: Double, dy: Double, phase: ScrollPhase)
    /// Zoomen: relative Änderung seit dem letzten Ereignis (0,1 = 10 % größer), wie NSEvent.magnification.
    case magnify(Double, phase: ScrollPhase)
    /// Drehen in Grad seit dem letzten Ereignis, positiv = gegen den Uhrzeigersinn (wie NSEvent.rotation).
    case rotate(degrees: Double, phase: ScrollPhase)
    /// Radierer-Spitze kommt in die Nähe bzw. geht weg (Grafiktablett-Proximity). Dazwischen sind
    /// down/drag/up Radier-Striche.
    case eraser(entering: Bool, at: Point)
    case momentum(dx: Double, dy: Double, phase: MomentumPhase)
}

public struct GestureConfig: Sendable {
    public var touchStyle = TouchStyle.trackpad
    /// Erkunden: so lange muss der Finger liegen, bis der Zeiger ihm folgt (kürzer = Tippen).
    public var exploreDelay = 0.2
    /// Bewegung (Display-Anteil), ab der aus Tippen Ziehen wird. 0,006 ≈ 12 pt auf 1920 pt Breite.
    public var slop = 0.006
    public var holdDuration = 0.55
    public var twoFingerTapMaxDuration = 0.30
    public var doubleClickInterval = 0.40
    public var doubleClickDistance = 0.02
    /// Schwung: Abnahme der Geschwindigkeit pro Sekunde (0,05 = auf 5 % nach 1 s).
    public var momentumDecayPerSecond = 0.05
    /// Unterhalb dieser Geschwindigkeit (Display-Anteile/s) endet der Schwung.
    public var momentumMinSpeed = 0.02
    /// Kontakte breiter/höher als dies gelten im Zeichenmodus als Handballen.
    public var palmSize = 0.06
    /// Kontakte bis zu dieser Breite gelten als Stift. Samsung-Display: Stift 2 bzw. 4, Finger 8 von 255.
    public var penMaxWidth = 0.024
    /// Kontakte ab dieser Breite sind eine flache Hand zum Wegwischen. Samsung-Display: Handfläche 82 von 255.
    public var eraserMinWidth = 0.15
    /// Stift-Kontakte breiter als dies sind das dicke Ende (Samsung: dünn 2, dick 4 von 255).
    public var thinPenMaxWidth = 0.012
    public var thinPenFunction = PenFunction.write
    public var thickPenFunction = PenFunction.erase
    /// Flache Hand wischt weg (Radieren); sonst wird sie ignoriert.
    public var palmErases = true
    /// So weit muss die Hand wischen, bevor radiert wird – eine nur aufgelegte Hand löscht nichts.
    public var eraseStartDistance = 0.01
    /// So lange darf beim Scrollen ein Finger kurz verschwinden, ohne dass das Scrollen endet.
    public var scrollDropoutGrace = 0.08
    /// Zeitfenster nach dem Aufsetzen, in dem ein zweiter Finger noch zum Scrollen dazukommen kann.
    /// Erst danach wird aus Bewegung Ziehen (Markieren); der Weg geht nicht verloren.
    public var twoFingerJoinWindow = 0.1
    /// Seitenverhältnis des Displays (Breite/Höhe), damit Abstände und Winkel unverzerrt sind.
    public var aspectRatio = 16.0 / 9.0
    /// Abstandsänderung der zwei Finger (Display-Breite), ab der Zoomen beginnt. 0,015 ≈ 29 pt.
    public var zoomThreshold = 0.015
    /// Bogenweg der Finger (Display-Breite) und Mindestwinkel (Bogenmaß), ab denen Drehen beginnt.
    public var rotateThreshold = 0.015
    public var rotateMinAngle = 0.15
    public init() {}

    /// Für unruhige Hände: mehr Spielraum beim Tippen, langsamere Doppeltipps, mehr Zeit für den zweiten Finger.
    public mutating func applySteadyHand() {
        slop = 0.018
        doubleClickInterval = 0.9
        doubleClickDistance = 0.05
        twoFingerTapMaxDuration = 0.7
        twoFingerJoinWindow = max(twoFingerJoinWindow, 0.25)
        zoomThreshold = 0.03
        rotateThreshold = 0.03
        rotateMinAngle = 0.25
    }
}

public struct GestureEngine: Sendable {
    public var mode: InputMode {
        didSet { if mode != oldValue { pendingReset = true } }
    }
    public var config: GestureConfig {
        didSet { if config.touchStyle != oldValue.touchStyle { pendingReset = true } }
    }

    private enum State: Equatable {
        case idle
        case pending(id: Int, start: Point, startTime: Double, last: Point)
        case dragging(id: Int, last: Point)
        case holdFired(id: Int)
        case twoFinger(TwoFinger)
        case drawing(id: Int, last: Point)
        case palmPending(id: Int, start: Point)
        case erasing(id: Int, last: Point)
        case simple(id: Int, start: Point, last: Point, scrolling: Bool)
        case exploring(id: Int, start: Point, startTime: Double, last: Point, following: Bool)
        case waitAllUp
    }

    /// Zwei-Finger-Geste: merkt sich, welche Finger sie führen, damit ein dritter Kontakt
    /// oder ein kurz verschwindender Finger den Schwerpunkt nicht springen lässt.
    private struct TwoFinger: Equatable {
        var ids: [Int]
        var start: Point
        var startTime: Double
        var last: Point
        var lastTime: Double
        var kind: Kind = .undecided
        var startSpan: Double
        var startAngle: Double
        var lastSpan: Double
        var lastAngle: Double
        var lostSince: Double?

        enum Kind: Equatable { case undecided, scroll, zoom, rotate }
    }

    private var state: State = .idle
    private var pendingReset = false
    private var velocity = (x: 0.0, y: 0.0)
    private var momentum: (vx: Double, vy: Double, lastTime: Double)?
    private var lastTap: (time: Double, point: Point, count: Int)?
    /// Erkunden: Stelle, an der ein Doppeltipp klickt
    private var explorePoint: Point?
    private var exploreTaps: (time: Double, point: Point, count: Int)?

    /// True, wenn die zuletzt gelieferten Ausgaben zu einem Stift-Strich gehören
    /// (die App sendet sie dann als Grafiktablett-Ereignisse).
    public private(set) var lastOutputIsPen = false

    public init(mode: InputMode = .standard, config: GestureConfig = GestureConfig()) {
        self.mode = mode
        self.config = config
    }

    /// Verarbeitet einen vollständigen Frame (nur aufliegende Kontakte).
    public mutating func process(_ contacts: [TouchContact], at time: Double) -> [GestureOutput] {
        var out: [GestureOutput] = []
        if pendingReset {
            out += releaseCurrent()
            pendingReset = false
            explorePoint = nil
            exploreTaps = nil
        }
        var active = contacts.filter(\.tip).sorted { $0.id < $1.id }
        if mode != .standard, let e = wipe(active) {
            lastOutputIsPen = false
            return out + e
        }
        if mode == .draw {
            active = active.filter { !isPalm($0) }
        }
        if !active.isEmpty, momentum != nil {
            out.append(.momentum(dx: 0, dy: 0, phase: .ended))
            momentum = nil
        }
        let wasDrawing = isDrawing
        switch mode {
        case .auto: out += auto(active, time)
        case .standard: out += standard(active, time)
        case .draw: out += draw(active, time)
        }
        lastOutputIsPen = mode == .draw || wasDrawing || isDrawing
        return out
    }

    private var isDrawing: Bool {
        if case .drawing = state { return true }
        return false
    }

    public func isEraser(_ c: TouchContact) -> Bool {
        guard let w = c.width else { return false }
        return w >= config.eraserMinWidth
    }

    // MARK: - Wischen mit der Handfläche

    /// Radieren mit der flachen Hand (Modi Automatisch und Zeichnen). Nil, wenn keine Hand im Spiel ist.
    private mutating func wipe(_ active: [TouchContact]) -> [GestureOutput]? {
        switch state {
        case .idle:
            guard config.palmErases, let c = active.first(where: isEraser) else { return nil }
            state = .palmPending(id: c.id, start: Point(c.x, c.y))
            return []

        case let .palmPending(id, start):
            // Stift (bzw. im Zeichenmodus ein Finger) hat Vorrang vor der aufliegenden Hand
            if active.contains(where: { !isEraser($0) && (mode == .draw || isActivePen($0)) }) {
                state = .idle
                return nil
            }
            guard let c = active.first(where: { $0.id == id }) else {
                state = active.isEmpty ? .idle : .waitAllUp
                return []
            }
            let p = Point(c.x, c.y)
            guard p.distance(to: start) > config.eraseStartDistance else { return [] }
            state = .erasing(id: id, last: p)
            momentum = nil
            return [.move(start), .eraser(entering: true, at: start),
                    .down(start, clickCount: 1, pressure: 1), .drag(p, pressure: 1)]

        case let .erasing(id, last):
            guard let c = active.first(where: { $0.id == id }) else {
                state = active.isEmpty ? .idle : .waitAllUp
                return [.up(last, clickCount: 1), .eraser(entering: false, at: last)]
            }
            let p = Point(c.x, c.y)
            state = .erasing(id: id, last: p)
            return p == last ? [] : [.drag(p, pressure: 1)]

        default:
            return nil
        }
    }

    public func isPen(_ c: TouchContact) -> Bool {
        guard let w = c.width else { return false }
        return w <= config.penMaxWidth
    }

    // MARK: - Automatisch

    private mutating func auto(_ active: [TouchContact], _ time: Double) -> [GestureOutput] {
        if case let .drawing(id, last) = state {
            // Stift-Strich läuft: Finger und Hand werden ignoriert
            guard let c = active.first(where: { $0.id == id }) else {
                state = active.isEmpty ? .idle : .waitAllUp
                return [.up(last, clickCount: 1)]
            }
            let p = Point(c.x, c.y)
            state = .drawing(id: id, last: p)
            return p == last ? [] : [.drag(p, pressure: c.pressure ?? 1)]
        }
        let pens = active.filter(isActivePen)
        if let pen = pens.first {
            switch state {
            case .idle, .pending, .holdFired, .waitAllUp:
                // Stift setzt auf – auch wenn noch eine Hand aufliegt oder ein Finger noch unentschieden war
                return erasesWithPen(pen) ? startErase(pen) : startStroke(pen)
            default:
                break // laufendes Ziehen/Scrollen mit Fingern nicht unterbrechen
            }
        }
        return standard(active.filter { !isActivePen($0) && !isEraser($0) }, time)
    }

    public func kind(of c: TouchContact) -> ContactKind {
        if isEraser(c) { return .palm }
        guard isPen(c), let w = c.width else { return .finger }
        return w > config.thinPenMaxWidth ? .thickPen : .thinPen
    }

    /// Eingestellte Funktion eines Stiftendes; nil für Finger und Hand.
    public func penFunction(_ c: TouchContact) -> PenFunction? {
        switch kind(of: c) {
        case .thinPen: config.thinPenFunction
        case .thickPen: config.thickPenFunction
        case .finger, .palm: nil
        }
    }

    public func erasesWithPen(_ c: TouchContact) -> Bool { penFunction(c) == .erase }

    /// Stiftende, das schreibt oder radiert (nicht „Bedienen“).
    private func isActivePen(_ c: TouchContact) -> Bool {
        guard let f = penFunction(c) else { return false }
        return f != .operate
    }

    private mutating func startErase(_ c: TouchContact) -> [GestureOutput] {
        let p = Point(c.x, c.y)
        state = .erasing(id: c.id, last: p)
        lastTap = nil
        return [.move(p), .eraser(entering: true, at: p), .down(p, clickCount: 1, pressure: 1)]
    }

    private mutating func startStroke(_ c: TouchContact) -> [GestureOutput] {
        let p = Point(c.x, c.y)
        state = .drawing(id: c.id, last: p)
        lastTap = nil
        return [.move(p), .down(p, clickCount: 1, pressure: c.pressure ?? 1)]
    }

    /// Regelmäßig aufrufen (z. B. 120 ×/s): Halten → Rechtsklick und Scroll-Schwung.
    public mutating func tick(at time: Double) -> [GestureOutput] {
        var out: [GestureOutput] = []
        if case let .pending(id, start, startTime, _) = state, time - startTime >= config.holdDuration {
            out.append(.rightClick(start))
            state = .holdFired(id: id)
        }
        out += exploreTick(time)
        if case let .twoFinger(g) = state, let since = g.lostSince, time - since >= config.scrollDropoutGrace {
            // Finger kam nicht zurück: Scrollen beenden (der verbliebene Finger liegt noch auf)
            out += endTwoFinger(g, fingersRemain: true, time)
        }
        if let m = momentum {
            let dt = max(0, time - m.lastTime)
            guard dt > 0 else { return out }
            let factor = pow(config.momentumDecayPerSecond, dt)
            let vx = m.vx * factor
            let vy = m.vy * factor
            if (vx * vx + vy * vy).squareRoot() < config.momentumMinSpeed {
                out.append(.momentum(dx: 0, dy: 0, phase: .ended))
                momentum = nil
            } else {
                out.append(.momentum(dx: vx * dt, dy: vy * dt, phase: .changed))
                momentum = (vx, vy, time)
            }
        }
        return out
    }

    public var isMomentumActive: Bool { momentum != nil }

    // MARK: - Standard (Trackpad-artig)

    private mutating func standard(_ active: [TouchContact], _ time: Double) -> [GestureOutput] {
        switch config.touchStyle {
        case .trackpad: break
        case .simple: return simple(active)
        case .explore: if let out = explore(active, time) { return out }
        }
        let first = active.first.map { Point($0.x, $0.y) }
        switch state {
        case .idle:
            if active.count >= 2 {
                return beginTwoFinger(active, time)
            }
            if let p = first, let c = active.first {
                state = .pending(id: c.id, start: p, startTime: time, last: p)
                return [.move(p)]
            }
            return []

        case let .pending(id, start, startTime, _):
            if active.count >= 2 {
                return beginTwoFinger(active, startTime)
            }
            guard let c = active.first(where: { $0.id == id }) else {
                // Losgelassen vor Ablauf der Haltezeit → Klick
                let count = nextClickCount(at: start, time: time)
                state = active.isEmpty ? .idle : .waitAllUp
                return [.down(start, clickCount: count, pressure: 1), .up(start, clickCount: count)]
            }
            let p = Point(c.x, c.y)
            if p.distance(to: start) > config.slop, time - startTime >= config.twoFingerJoinWindow {
                state = .dragging(id: id, last: p)
                lastTap = nil
                return [.down(start, clickCount: 1, pressure: 1), .drag(p, pressure: 1)]
            }
            state = .pending(id: id, start: start, startTime: startTime, last: p)
            return []

        case let .dragging(id, last):
            guard let c = active.first(where: { $0.id == id }) else {
                state = active.isEmpty ? .idle : .waitAllUp
                return [.up(last, clickCount: 1)]
            }
            let p = Point(c.x, c.y)
            state = .dragging(id: id, last: p)
            return p == last ? [] : [.drag(p, pressure: 1)]

        case .holdFired:
            if active.isEmpty { state = .idle }
            return []

        case var .twoFinger(g):
            let tracked = active.filter { g.ids.contains($0.id) }
            if tracked.count == 2 {
                g.lostSince = nil
                return continueTwoFinger(g, tracked, time)
            }
            if active.count >= 2 {
                // Andere Finger als zuvor: neu ansetzen, ohne Sprung
                let two = Array(active.prefix(2))
                g.ids = two.map(\.id)
                g.last = centroid(two)
                g.lastTime = time
                g.lastSpan = span(two)
                g.lastAngle = angle(two)
                g.lostSince = nil
                if g.kind == .undecided {
                    g.start = g.last
                    g.startSpan = g.lastSpan
                    g.startAngle = g.lastAngle
                }
                state = .twoFinger(g)
                return []
            }
            if !active.isEmpty {
                // Ein Finger fehlt: kurz abwarten, ob er wieder gemeldet wird
                // (das Display lässt einzelne Pakete aus – sonst Rechtsklick/Abbruch mitten in der Geste)
                let since = g.lostSince ?? time
                if time - since < config.scrollDropoutGrace {
                    g.lostSince = since
                    state = .twoFinger(g)
                    return []
                }
            }
            return endTwoFinger(g, fingersRemain: !active.isEmpty, time)

        case .drawing, .palmPending, .erasing, .simple, .exploring:
            // Moduswechsel mitten im Strich wird über releaseCurrent abgefangen
            state = .waitAllUp
            return []

        case .waitAllUp:
            if active.isEmpty { state = .idle }
            return []
        }
    }

    // MARK: - Einfacher Modus

    /// Ein Finger: tippen klickt (auch langsam), schieben scrollt ohne Schwung. Alles andere wird ignoriert.
    private mutating func simple(_ active: [TouchContact]) -> [GestureOutput] {
        switch state {
        case .idle:
            guard let c = active.first else { return [] }
            let p = Point(c.x, c.y)
            state = .simple(id: c.id, start: p, last: p, scrolling: false)
            return [.move(p)]

        case let .simple(id, start, last, scrolling):
            guard let c = active.first(where: { $0.id == id }) else {
                state = active.isEmpty ? .idle : .waitAllUp
                if scrolling { return [.scroll(dx: 0, dy: 0, phase: .ended)] }
                return [.down(start, clickCount: 1, pressure: 1), .up(start, clickCount: 1)]
            }
            let p = Point(c.x, c.y)
            if scrolling {
                state = .simple(id: id, start: start, last: p, scrolling: true)
                return p == last ? [] : [.scroll(dx: p.x - last.x, dy: p.y - last.y, phase: .changed)]
            }
            guard p.distance(to: start) > config.slop else { return [] }
            state = .simple(id: id, start: start, last: p, scrolling: true)
            return [.scroll(dx: p.x - start.x, dy: p.y - start.y, phase: .began)]

        default:
            state = active.isEmpty ? .idle : .waitAllUp
            return []
        }
    }

    // MARK: - Erkunden

    /// Nil: zwei Finger – dann gelten die gewohnten Zwei-Finger-Gesten.
    private mutating func explore(_ active: [TouchContact], _ time: Double) -> [GestureOutput]? {
        switch state {
        case .idle:
            if active.count >= 2 { return nil }
            guard let c = active.first else { return [] }
            let p = Point(c.x, c.y)
            state = .exploring(id: c.id, start: p, startTime: time, last: p, following: false)
            return []

        case let .exploring(id, start, startTime, last, following):
            if !following, active.count >= 2 { return beginTwoFinger(active, startTime) }
            guard let c = active.first(where: { $0.id == id }) else {
                state = active.isEmpty ? .idle : .waitAllUp
                return following ? [] : exploreTap(at: start, time)
            }
            let p = Point(c.x, c.y)
            // Wie beim Ziehen kurz warten, ob ein zweiter Finger zum Scrollen dazukommt
            let moved = p.distance(to: start) > config.slop && time - startTime >= config.twoFingerJoinWindow
            guard following || moved else {
                state = .exploring(id: id, start: start, startTime: startTime, last: p, following: false)
                return []
            }
            state = .exploring(id: id, start: start, startTime: startTime, last: p, following: true)
            explorePoint = p
            exploreTaps = nil
            return following && p == last ? [] : [.move(p)]

        case .twoFinger, .waitAllUp:
            return nil

        default:
            state = active.isEmpty ? .idle : .waitAllUp
            return []
        }
    }

    /// Zweiter Tipp klickt an der erkundeten Stelle, der dritte macht daraus einen Doppelklick.
    private mutating func exploreTap(at p: Point, _ time: Double) -> [GestureOutput] {
        var count = 1
        if let t = exploreTaps, time - t.time <= config.doubleClickInterval { count = t.count + 1 }
        exploreTaps = (time, p, count)
        guard count == 2 || count == 3 else { return [] }
        let target = explorePoint ?? p
        explorePoint = target
        return [.move(target), .down(target, clickCount: count - 1, pressure: 1), .up(target, clickCount: count - 1)]
    }

    private mutating func exploreTick(_ time: Double) -> [GestureOutput] {
        guard config.touchStyle == .explore else { return [] }
        if case let .exploring(id, start, startTime, last, false) = state, time - startTime >= config.exploreDelay {
            state = .exploring(id: id, start: start, startTime: startTime, last: last, following: true)
            explorePoint = last
            exploreTaps = nil
            return [.move(last)]
        }
        // Es blieb bei einem Tipp: Zeiger dorthin, damit das Element vorgelesen wird
        if state == .idle, let t = exploreTaps, time - t.time > config.doubleClickInterval {
            exploreTaps = nil
            guard t.count == 1 else { return [] }
            explorePoint = t.point
            return [.move(t.point)]
        }
        return []
    }

    private mutating func beginTwoFinger(_ active: [TouchContact], _ startTime: Double) -> [GestureOutput] {
        let two = Array(active.prefix(2))
        let c = centroid(two)
        let sp = span(two)
        let an = angle(two)
        state = .twoFinger(TwoFinger(ids: two.map(\.id), start: c, startTime: startTime, last: c, lastTime: startTime,
                                     startSpan: sp, startAngle: an, lastSpan: sp, lastAngle: an))
        // Zeiger unter die Finger, damit das richtige Fenster scrollt bzw. zoomt
        return [.move(c)]
    }

    private mutating func continueTwoFinger(_ g: TwoFinger, _ two: [TouchContact], _ time: Double) -> [GestureOutput] {
        var g = g
        let c = centroid(two)
        let sp = span(two)
        let an = angle(two)
        defer { state = .twoFinger(g) }

        switch g.kind {
        case .undecided:
            // Was dominiert: Verschieben (Scrollen), Abstand (Zoomen) oder Drehung?
            let shift = c.distance(to: g.start)
            let spread = abs(sp - g.startSpan)
            let turn = angleDelta(an, g.startAngle)
            let arc = abs(turn) * sp / 2
            if spread > config.zoomThreshold, spread > shift, spread > arc, g.startSpan > 0 {
                g.kind = .zoom
                g.lastSpan = sp
                return [.magnify(sp / g.startSpan - 1, phase: .began)]
            }
            if arc > config.rotateThreshold, abs(turn) > config.rotateMinAngle, arc > shift, arc > spread {
                g.kind = .rotate
                g.lastAngle = an
                return [.rotate(degrees: -turn * 180 / .pi, phase: .began)]
            }
            guard shift > config.slop, shift > spread, shift > arc else { return [] }
            velocity = (0, 0)
            g.kind = .scroll
            g.last = c
            g.lastTime = time
            return [.scroll(dx: c.x - g.start.x, dy: c.y - g.start.y, phase: .began)]

        case .scroll:
            let dx = c.x - g.last.x
            let dy = c.y - g.last.y
            let dt = time - g.lastTime
            if dt > 0 {
                // Geglättete Geschwindigkeit für den Schwung nach dem Loslassen
                let a = 0.4
                velocity = (velocity.x * (1 - a) + dx / dt * a, velocity.y * (1 - a) + dy / dt * a)
            }
            g.last = c
            g.lastTime = time
            return dx == 0 && dy == 0 ? [] : [.scroll(dx: dx, dy: dy, phase: .changed)]

        case .zoom:
            guard g.lastSpan > 0, sp != g.lastSpan else { return [] }
            let m = sp / g.lastSpan - 1
            g.lastSpan = sp
            return [.magnify(m, phase: .changed)]

        case .rotate:
            let turn = angleDelta(an, g.lastAngle)
            guard turn != 0 else { return [] }
            g.lastAngle = an
            return [.rotate(degrees: -turn * 180 / .pi, phase: .changed)]
        }
    }

    /// Beendet die Zwei-Finger-Geste. Schwung nur, wenn alle Finger weg sind.
    private mutating func endTwoFinger(_ g: TwoFinger, fingersRemain: Bool, _ time: Double) -> [GestureOutput] {
        state = fingersRemain ? .waitAllUp : .idle
        switch g.kind {
        case .zoom: return [.magnify(0, phase: .ended)]
        case .rotate: return [.rotate(degrees: 0, phase: .ended)]
        case .scroll, .undecided: break
        }
        if g.kind == .scroll {
            var out: [GestureOutput] = [.scroll(dx: 0, dy: 0, phase: .ended)]
            let speed = (velocity.x * velocity.x + velocity.y * velocity.y).squareRoot()
            if !fingersRemain, speed >= config.momentumMinSpeed {
                momentum = (velocity.x, velocity.y, time)
                out.append(.momentum(dx: 0, dy: 0, phase: .began))
            }
            return out
        }
        // Zwei-Finger-Tippen nur, wenn wirklich beide Finger losgelassen wurden
        if !fingersRemain, time - g.startTime <= config.twoFingerTapMaxDuration {
            return [.rightClick(g.start)]
        }
        return []
    }

    // MARK: - Zeichnen

    private mutating func draw(_ active: [TouchContact], _ time: Double) -> [GestureOutput] {
        switch state {
        case .idle:
            guard let c = active.first else { return [] }
            if erasesWithPen(c) { return startErase(c) }
            let p = Point(c.x, c.y)
            state = .drawing(id: c.id, last: p)
            return [.move(p), .down(p, clickCount: 1, pressure: c.pressure ?? 1)]
        case let .drawing(id, last):
            guard let c = active.first(where: { $0.id == id }) else {
                state = active.isEmpty ? .idle : .waitAllUp
                return [.up(last, clickCount: 1)]
            }
            let p = Point(c.x, c.y)
            state = .drawing(id: id, last: p)
            return [.drag(p, pressure: c.pressure ?? 1)]
        case .waitAllUp, .holdFired:
            if active.isEmpty { state = .idle }
            return []
        default:
            state = active.isEmpty ? .idle : .waitAllUp
            return []
        }
    }

    // MARK: - Hilfen

    /// Beendet eine laufende Aktion sauber (z. B. beim Umschalten des Modus).
    private mutating func releaseCurrent() -> [GestureOutput] {
        let previous = state
        state = previous == .idle ? .idle : .waitAllUp
        switch previous {
        case let .dragging(_, last), let .drawing(_, last):
            return [.up(last, clickCount: 1)]
        case let .erasing(_, last):
            return [.up(last, clickCount: 1), .eraser(entering: false, at: last)]
        case .simple(_, _, _, scrolling: true):
            return [.scroll(dx: 0, dy: 0, phase: .ended)]
        case let .twoFinger(g) where g.kind == .scroll:
            return [.scroll(dx: 0, dy: 0, phase: .ended)]
        case let .twoFinger(g) where g.kind == .zoom:
            return [.magnify(0, phase: .ended)]
        case let .twoFinger(g) where g.kind == .rotate:
            return [.rotate(degrees: 0, phase: .ended)]
        default:
            return []
        }
    }

    private func isPalm(_ c: TouchContact) -> Bool {
        (c.width ?? 0) > config.palmSize || (c.height ?? 0) > config.palmSize
    }

    /// Abstand der zwei Finger, in Display-Breiten (y mit dem Seitenverhältnis entzerrt).
    private func span(_ two: [TouchContact]) -> Double {
        guard two.count == 2 else { return 0 }
        let dx = two[1].x - two[0].x
        let dy = (two[1].y - two[0].y) / config.aspectRatio
        return (dx * dx + dy * dy).squareRoot()
    }

    /// Winkel der Verbindungslinie (Bogenmaß, Bildschirmkoordinaten: y nach unten).
    private func angle(_ two: [TouchContact]) -> Double {
        guard two.count == 2 else { return 0 }
        let a = two.sorted { $0.id < $1.id }
        return atan2((a[1].y - a[0].y) / config.aspectRatio, a[1].x - a[0].x)
    }

    private func angleDelta(_ a: Double, _ b: Double) -> Double {
        var d = a - b
        while d > .pi { d -= 2 * .pi }
        while d < -.pi { d += 2 * .pi }
        return d
    }

    private func centroid(_ contacts: [TouchContact]) -> Point {
        let two = contacts
        let n = Double(two.count)
        return Point(two.reduce(0) { $0 + $1.x } / n, two.reduce(0) { $0 + $1.y } / n)
    }

    private mutating func nextClickCount(at p: Point, time: Double) -> Int {
        var count = 1
        if let last = lastTap,
           time - last.time <= config.doubleClickInterval,
           p.distance(to: last.point) <= config.doubleClickDistance {
            count = min(last.count + 1, 3)
        }
        lastTap = (time, p, count)
        return count
    }
}
