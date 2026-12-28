import Foundation
import Testing
@testable import KineticCore

private func touch(_ id: Int, _ x: Double, _ y: Double, pressure: Double? = nil, width: Double? = nil) -> TouchContact {
    TouchContact(id: id, tip: true, x: x, y: y, width: width, height: width, pressure: pressure)
}

@Suite("Gesten im Standardmodus")
struct StandardGestureTests {
    var engine = GestureEngine(mode: .standard)

    @Test mutating func tapIsClickWithoutDelayOnDown() {
        #expect(engine.process([touch(1, 0.5, 0.5)], at: 0) == [.move(Point(0.5, 0.5))])
        #expect(engine.process([], at: 0.1) == [
            .down(Point(0.5, 0.5), clickCount: 1, pressure: 1),
            .up(Point(0.5, 0.5), clickCount: 1),
        ])
    }

    @Test mutating func doubleTapGivesClickCountTwo() {
        _ = engine.process([touch(1, 0.5, 0.5)], at: 0)
        _ = engine.process([], at: 0.08)
        _ = engine.process([touch(2, 0.505, 0.5)], at: 0.2)
        let out = engine.process([], at: 0.26)
        #expect(out.contains(.up(Point(0.505, 0.5), clickCount: 2)))
    }

    @Test mutating func slowSecondTapIsNewSingleClick() {
        _ = engine.process([touch(1, 0.5, 0.5)], at: 0)
        _ = engine.process([], at: 0.08)
        _ = engine.process([touch(2, 0.5, 0.5)], at: 1.0)
        #expect(engine.process([], at: 1.05).contains(.up(Point(0.5, 0.5), clickCount: 1)))
    }

    @Test mutating func dragStartsAtTouchdownPoint() {
        _ = engine.process([touch(1, 0.2, 0.2)], at: 0)
        #expect(engine.process([touch(1, 0.202, 0.2)], at: 0.02) == []) // innerhalb der Toleranz
        // Bewegung, aber noch im Fenster für einen zweiten Finger: noch kein Ziehen
        #expect(engine.process([touch(1, 0.25, 0.2)], at: 0.05) == [])
        #expect(engine.process([touch(1, 0.3, 0.2)], at: 0.11) == [
            .down(Point(0.2, 0.2), clickCount: 1, pressure: 1),
            .drag(Point(0.3, 0.2), pressure: 1),
        ])
        #expect(engine.process([touch(1, 0.4, 0.2)], at: 0.13) == [.drag(Point(0.4, 0.2), pressure: 1)])
        #expect(engine.process([], at: 0.15) == [.up(Point(0.4, 0.2), clickCount: 1)])
    }

    @Test mutating func holdIsRightClick() {
        _ = engine.process([touch(1, 0.3, 0.3)], at: 0)
        #expect(engine.tick(at: 0.3) == [])
        #expect(engine.tick(at: 0.6) == [.rightClick(Point(0.3, 0.3))])
        // Loslassen danach erzeugt keinen zusätzlichen Klick
        #expect(engine.process([], at: 0.8) == [])
    }

    @Test mutating func twoFingerTapIsRightClick() {
        _ = engine.process([touch(1, 0.4, 0.5)], at: 0)
        #expect(engine.process([touch(1, 0.4, 0.5), touch(2, 0.6, 0.5)], at: 0.03) == [.move(Point(0.5, 0.5))])
        #expect(engine.process([], at: 0.15) == [.rightClick(Point(0.5, 0.5))])
    }

    @Test mutating func twoFingerScrollWithMomentum() {
        _ = engine.process([touch(1, 0.4, 0.5), touch(2, 0.6, 0.5)], at: 0)
        let began = engine.process([touch(1, 0.4, 0.52), touch(2, 0.6, 0.52)], at: 0.016)
        guard case let .scroll(_, dy, .began)? = began.first else {
            Issue.record("kein Scroll-Beginn: \(began)")
            return
        }
        #expect(abs(dy - 0.02) < 1e-9)
        var y = 0.52
        for i in 1...5 {
            y += 0.02
            let out = engine.process([touch(1, 0.4, y), touch(2, 0.6, y)], at: 0.016 * Double(i + 1))
            #expect(out.count == 1)
        }
        let end = engine.process([], at: 0.11)
        #expect(end == [.scroll(dx: 0, dy: 0, phase: .ended), .momentum(dx: 0, dy: 0, phase: .began)])
        #expect(engine.isMomentumActive)

        // Schwung läuft in Fingerrichtung weiter und wird langsamer
        guard case let .momentum(_, d1, .changed)? = engine.tick(at: 0.126).first,
              case let .momentum(_, d2, .changed)? = engine.tick(at: 0.142).first else {
            Issue.record("kein Schwung")
            return
        }
        #expect(d1 > 0 && d2 > 0 && d2 < d1)

        // Bis zum Stillstand
        var t = 0.142
        var ended = false
        while t < 5, !ended {
            t += 0.016
            ended = engine.tick(at: t).contains(.momentum(dx: 0, dy: 0, phase: .ended))
        }
        #expect(ended)
        #expect(!engine.isMomentumActive)
    }

    @Test mutating func touchStopsMomentum() {
        _ = engine.process([touch(1, 0.4, 0.5), touch(2, 0.6, 0.5)], at: 0)
        _ = engine.process([touch(1, 0.4, 0.6), touch(2, 0.6, 0.6)], at: 0.016)
        _ = engine.process([touch(1, 0.4, 0.7), touch(2, 0.6, 0.7)], at: 0.032)
        _ = engine.process([], at: 0.04)
        #expect(engine.isMomentumActive)
        let out = engine.process([touch(3, 0.5, 0.5)], at: 0.1)
        #expect(out.first == .momentum(dx: 0, dy: 0, phase: .ended))
        #expect(!engine.isMomentumActive)
    }

    /// Scroll-Ausgaben (nur dy) eines Frames
    private func dys(_ out: [GestureOutput]) -> [Double] {
        out.compactMap { if case let .scroll(_, dy, _) = $0 { return dy } else { return nil } }
    }

    @Test mutating func upwardScrollKeepsGoing() {
        _ = engine.process([touch(1, 0.4, 0.8), touch(2, 0.6, 0.8)], at: 0)
        var y = 0.8
        var total = 0.0
        for i in 1...20 {
            y -= 0.015
            let out = engine.process([touch(1, 0.4, y), touch(2, 0.6, y)], at: 0.016 * Double(i))
            #expect(!out.contains(.scroll(dx: 0, dy: 0, phase: .ended)))
            total += dys(out).reduce(0, +)
        }
        #expect(abs(total - -0.3) < 1e-9)
    }

    @Test mutating func briefFingerDropoutDoesNotEndOrJump() {
        _ = engine.process([touch(1, 0.4, 0.8), touch(2, 0.6, 0.8)], at: 0)
        _ = engine.process([touch(1, 0.4, 0.78), touch(2, 0.6, 0.78)], at: 0.016)
        _ = engine.process([touch(1, 0.4, 0.76), touch(2, 0.6, 0.76)], at: 0.032)
        // Finger 2 fehlt kurz, Finger 1 läuft weiter
        #expect(engine.process([touch(1, 0.4, 0.74)], at: 0.048) == [])
        #expect(engine.tick(at: 0.06) == [])
        // Finger 2 ist zurück (mit neuer ID, wie manche Displays es melden)
        #expect(engine.process([touch(1, 0.4, 0.72), touch(5, 0.6, 0.73)], at: 0.064) == [])
        let out = engine.process([touch(1, 0.4, 0.70), touch(5, 0.6, 0.71)], at: 0.08)
        #expect(dys(out).count == 1)
        #expect(abs(dys(out)[0] - -0.02) < 1e-9)
    }

    @Test mutating func thirdContactDoesNotMoveScroll() {
        _ = engine.process([touch(1, 0.4, 0.8), touch(2, 0.6, 0.8)], at: 0)
        _ = engine.process([touch(1, 0.4, 0.78), touch(2, 0.6, 0.78)], at: 0.016)
        // Handkante kommt dazu – weit weg; nur die beiden Scroll-Finger zählen
        let out = engine.process([touch(1, 0.4, 0.76), touch(2, 0.6, 0.76), touch(3, 0.9, 0.2)], at: 0.032)
        #expect(dys(out).count == 1)
        #expect(abs(dys(out)[0] - -0.02) < 1e-9)
    }

    @Test mutating func lostFingerEndsScrollAfterGrace() {
        _ = engine.process([touch(1, 0.4, 0.8), touch(2, 0.6, 0.8)], at: 0)
        _ = engine.process([touch(1, 0.4, 0.7), touch(2, 0.6, 0.7)], at: 0.016)
        #expect(engine.process([touch(1, 0.4, 0.7)], at: 0.032) == [])
        #expect(engine.tick(at: 0.2) == [.scroll(dx: 0, dy: 0, phase: .ended)])
        #expect(!engine.isMomentumActive)
        // Der verbliebene Finger löst nichts mehr aus
        #expect(engine.process([touch(1, 0.45, 0.7)], at: 0.25) == [])
        #expect(engine.process([], at: 0.3) == [])
    }

    @Test mutating func bothFingersLiftingWithinGraceGivesMomentum() {
        _ = engine.process([touch(1, 0.4, 0.8), touch(2, 0.6, 0.8)], at: 0)
        _ = engine.process([touch(1, 0.4, 0.7), touch(2, 0.6, 0.7)], at: 0.016)
        _ = engine.process([touch(1, 0.4, 0.6), touch(2, 0.6, 0.6)], at: 0.032)
        _ = engine.process([touch(1, 0.4, 0.55)], at: 0.04)
        #expect(engine.process([], at: 0.05) == [.scroll(dx: 0, dy: 0, phase: .ended), .momentum(dx: 0, dy: 0, phase: .began)])
    }

    @Test mutating func lateSecondFingerScrollsInsteadOfSelecting() {
        _ = engine.process([touch(1, 0.5, 0.6)], at: 0)
        // Erster Finger rutscht schon los, bevor der zweite gemeldet wird
        #expect(engine.process([touch(1, 0.5, 0.59)], at: 0.006) == [])
        #expect(engine.process([touch(1, 0.5, 0.58)], at: 0.03) == [])
        let out = engine.process([touch(1, 0.5, 0.57), touch(2, 0.52, 0.57)], at: 0.05)
        #expect(!out.contains { if case .down = $0 { return true } else { return false } })
        let next = engine.process([touch(1, 0.5, 0.55), touch(2, 0.52, 0.55)], at: 0.06)
        guard case .scroll(_, _, .began)? = next.first else {
            Issue.record("kein Scroll-Beginn: \(next)")
            return
        }
    }

    @Test mutating func singlePacketDropoutAtStartIsNoRightClick() {
        _ = engine.process([touch(1, 0.74, 0.58), touch(2, 0.75, 0.58)], at: 0)
        #expect(engine.process([touch(2, 0.75, 0.58)], at: 0.01) == [])
        #expect(engine.process([touch(1, 0.74, 0.58), touch(2, 0.75, 0.58)], at: 0.02) == [])
        // Danach normal scrollen
        let out = engine.process([touch(1, 0.74, 0.56), touch(2, 0.75, 0.56)], at: 0.03)
        guard case .scroll(_, _, .began)? = out.first else {
            Issue.record("kein Scroll-Beginn: \(out)")
            return
        }
    }

    @Test mutating func twoFingerTapWithStaggeredLiftIsRightClick() {
        _ = engine.process([touch(1, 0.4, 0.5), touch(2, 0.6, 0.5)], at: 0)
        #expect(engine.process([touch(2, 0.6, 0.5)], at: 0.1) == [])
        #expect(engine.process([], at: 0.14) == [.rightClick(Point(0.5, 0.5))])
    }

    @Test mutating func oneFingerStayingAfterTwoFingerTouchIsNoRightClick() {
        _ = engine.process([touch(1, 0.4, 0.5), touch(2, 0.6, 0.5)], at: 0)
        _ = engine.process([touch(2, 0.6, 0.5)], at: 0.05)
        #expect(engine.tick(at: 0.2) == [])
        #expect(engine.process([], at: 0.3) == [])
    }

    @Test mutating func pinchOutZooms() {
        // Finger symmetrisch auseinander (waagerecht, Abstand 0,1 → 0,2 Display-Breite)
        _ = engine.process([touch(1, 0.45, 0.5), touch(2, 0.55, 0.5)], at: 0)
        var out: [GestureOutput] = []
        for i in 1...10 {
            let h = 0.05 + 0.005 * Double(i)
            out += engine.process([touch(1, 0.5 - h, 0.5), touch(2, 0.5 + h, 0.5)], at: 0.016 * Double(i))
        }
        #expect(!out.contains { if case .scroll = $0 { return true } else { return false } })
        guard case .magnify(_, .began)? = out.first else {
            Issue.record("kein Zoom-Beginn: \(out)")
            return
        }
        // Gesamtvergrößerung: Produkt der Schritte = 0,2 / 0,1
        let scale = out.reduce(1.0) { acc, o in
            if case let .magnify(m, _) = o { return acc * (1 + m) } else { return acc }
        }
        #expect(abs(scale - 2) < 1e-9)
        #expect(engine.process([], at: 0.2) == [.magnify(0, phase: .ended)])
    }

    @Test mutating func pinchInWithOneFingerStillZoomsOut() {
        // Nur ein Finger bewegt sich – Schwerpunkt wandert mit, trotzdem Zoom statt Scrollen
        _ = engine.process([touch(1, 0.3, 0.5), touch(2, 0.6, 0.5)], at: 0)
        var out: [GestureOutput] = []
        for i in 1...10 {
            out += engine.process([touch(1, 0.3, 0.5), touch(2, 0.6 - 0.01 * Double(i), 0.5)], at: 0.016 * Double(i))
        }
        #expect(!out.contains { if case .scroll = $0 { return true } else { return false } })
        let total = out.reduce(1.0) { acc, o in
            if case let .magnify(m, _) = o { return acc * (1 + m) } else { return acc }
        }
        #expect(total < 1)
    }

    @Test mutating func twistRotates() {
        // Finger drehen sich um die Mitte, auf dem Bildschirm im Uhrzeigersinn (y zeigt nach unten)
        let r = 0.1
        func at(_ a: Double) -> [TouchContact] {
            [touch(1, 0.5 - r * cos(a), 0.5 - r * sin(a) * 16 / 9), touch(2, 0.5 + r * cos(a), 0.5 + r * sin(a) * 16 / 9)]
        }
        _ = engine.process(at(0), at: 0)
        var out: [GestureOutput] = []
        for i in 1...12 {
            out += engine.process(at(Double(i) * 0.05), at: 0.016 * Double(i))
        }
        guard case .rotate(_, .began)? = out.first else {
            Issue.record("kein Dreh-Beginn: \(out)")
            return
        }
        let degrees = out.reduce(0.0) { acc, o in
            if case let .rotate(d, _) = o { return acc + d } else { return acc }
        }
        // 0,6 rad im Uhrzeigersinn ≈ −34,4°
        #expect(abs(degrees - -0.6 * 180 / .pi) < 1e-6)
        #expect(engine.process([], at: 0.3) == [.rotate(degrees: 0, phase: .ended)])
    }

    @Test mutating func parallelMoveStillScrolls() {
        _ = engine.process([touch(1, 0.4, 0.5), touch(2, 0.6, 0.5)], at: 0)
        let out = engine.process([touch(1, 0.4, 0.49), touch(2, 0.6, 0.49)], at: 0.016)
        guard case .scroll(_, _, .began)? = out.first else {
            Issue.record("kein Scroll-Beginn: \(out)")
            return
        }
    }

    @Test mutating func slowTwoFingerLiftWithoutMovementDoesNothing() {
        _ = engine.process([touch(1, 0.4, 0.5), touch(2, 0.6, 0.5)], at: 0)
        #expect(engine.process([], at: 1.0) == [])
    }
}

@Suite("Zeichenmodus")
struct DrawGestureTests {
    var engine = GestureEngine(mode: .draw)

    @Test mutating func strokeStartsImmediatelyWithPressure() {
        #expect(engine.process([touch(1, 0.1, 0.1, pressure: 0.3)], at: 0) == [
            .move(Point(0.1, 0.1)),
            .down(Point(0.1, 0.1), clickCount: 1, pressure: 0.3),
        ])
        // Auch kleinste Bewegung wird sofort übertragen
        #expect(engine.process([touch(1, 0.1001, 0.1, pressure: 0.4)], at: 0.008) == [.drag(Point(0.1001, 0.1), pressure: 0.4)])
        #expect(engine.process([], at: 0.016) == [.up(Point(0.1001, 0.1), clickCount: 1)])
    }

    @Test mutating func holdDoesNotRightClickWhileDrawing() {
        _ = engine.process([touch(1, 0.1, 0.1)], at: 0)
        #expect(engine.tick(at: 2) == [])
    }

    @Test mutating func palmIsIgnored() {
        #expect(engine.process([touch(1, 0.5, 0.5, width: 0.2)], at: 0) == [])
        // Stift/Finger neben dem Handballen zeichnet trotzdem
        let out = engine.process([touch(1, 0.5, 0.5, width: 0.2), touch(2, 0.3, 0.3, width: 0.01)], at: 0.01)
        #expect(out.contains(.down(Point(0.3, 0.3), clickCount: 1, pressure: 1)))
    }

    @Test mutating func secondFingerDoesNotInterruptStroke() {
        _ = engine.process([touch(1, 0.1, 0.1)], at: 0)
        let out = engine.process([touch(1, 0.12, 0.1), touch(2, 0.8, 0.8)], at: 0.01)
        #expect(out == [.drag(Point(0.12, 0.1), pressure: 1)])
    }

    @Test mutating func switchingModeMidStrokeReleasesButton() {
        _ = engine.process([touch(1, 0.1, 0.1)], at: 0)
        engine.mode = .standard
        let out = engine.process([touch(1, 0.2, 0.1)], at: 0.01)
        #expect(out == [.up(Point(0.1, 0.1), clickCount: 1)])
        // Erst nach dem Loslassen geht es normal weiter
        #expect(engine.process([], at: 0.02) == [])
        #expect(engine.process([touch(2, 0.5, 0.5)], at: 0.1) == [.move(Point(0.5, 0.5))])
    }
}

private func pen(_ id: Int, _ x: Double, _ y: Double) -> TouchContact {
    TouchContact(id: id, tip: true, x: x, y: y, width: 2.0 / 255, height: 2.0 / 255, pressure: nil)
}

private func finger(_ id: Int, _ x: Double, _ y: Double) -> TouchContact {
    TouchContact(id: id, tip: true, x: x, y: y, width: 8.0 / 255, height: 8.0 / 255, pressure: nil)
}

@Suite("Automatisch: Stift zeichnet, Finger bedienen")
struct AutoGestureTests {
    var engine = GestureEngine(mode: .auto)

    @Test mutating func penDrawsImmediately() {
        #expect(engine.process([pen(1, 0.2, 0.2)], at: 0) == [.move(Point(0.2, 0.2)), .down(Point(0.2, 0.2), clickCount: 1, pressure: 1)])
        #expect(engine.lastOutputIsPen)
        #expect(engine.process([pen(1, 0.2005, 0.2)], at: 0.007) == [.drag(Point(0.2005, 0.2), pressure: 1)])
        #expect(engine.process([], at: 0.014) == [.up(Point(0.2005, 0.2), clickCount: 1)])
        #expect(engine.lastOutputIsPen) // das Loslassen gehört noch zum Strich
    }

    @Test mutating func thickPenTipCountsAsPen() {
        let thick = TouchContact(id: 1, tip: true, x: 0.5, y: 0.5, width: 4.0 / 255, height: 4.0 / 255)
        #expect(engine.process([thick], at: 0).contains(.down(Point(0.5, 0.5), clickCount: 1, pressure: 1)))
    }

    @Test mutating func fingerBehavesLikeTrackpad() {
        #expect(engine.process([finger(1, 0.5, 0.5)], at: 0) == [.move(Point(0.5, 0.5))])
        #expect(!engine.lastOutputIsPen)
        #expect(engine.process([], at: 0.1).contains(.up(Point(0.5, 0.5), clickCount: 1)))
        #expect(!engine.lastOutputIsPen)
    }

    @Test mutating func restingHandDoesNotBlockPen() {
        // Hand liegt auf (wird zu Halten/Rechtsklick), dann kommt der Stift
        _ = engine.process([finger(1, 0.8, 0.8)], at: 0)
        _ = engine.tick(at: 0.6)
        let out = engine.process([finger(1, 0.8, 0.8), pen(2, 0.3, 0.3)], at: 0.7)
        #expect(out == [.move(Point(0.3, 0.3)), .down(Point(0.3, 0.3), clickCount: 1, pressure: 1)])
    }

    @Test mutating func fingersIgnoredWhileWriting() {
        _ = engine.process([pen(1, 0.3, 0.3)], at: 0)
        let out = engine.process([pen(1, 0.31, 0.3), finger(2, 0.7, 0.7), finger(3, 0.75, 0.7)], at: 0.01)
        #expect(out == [.drag(Point(0.31, 0.3), pressure: 1)])
        // Stift weg, Hand liegt noch: kein Klick, keine Geste
        #expect(engine.process([finger(2, 0.7, 0.7)], at: 0.02) == [.up(Point(0.31, 0.3), clickCount: 1)])
        #expect(engine.process([finger(2, 0.7, 0.7)], at: 0.5) == [])
        #expect(engine.tick(at: 1.5) == [])
        #expect(engine.process([], at: 1.6) == [])
    }

    @Test mutating func penDuringUndecidedFingerTakesOver() {
        _ = engine.process([finger(1, 0.8, 0.8)], at: 0)
        let out = engine.process([finger(1, 0.8, 0.8), pen(2, 0.2, 0.2)], at: 0.05)
        #expect(out.contains(.down(Point(0.2, 0.2), clickCount: 1, pressure: 1)))
        #expect(!out.contains(.rightClick(Point(0.8, 0.8))))
    }

    @Test mutating func twoFingerScrollStillWorks() {
        _ = engine.process([finger(1, 0.4, 0.5), finger(2, 0.6, 0.5)], at: 0)
        let out = engine.process([finger(1, 0.4, 0.55), finger(2, 0.6, 0.55)], at: 0.016)
        guard case .scroll(_, _, .began)? = out.first else {
            Issue.record("kein Scrollen: \(out)")
            return
        }
    }

    @Test mutating func contactWithoutWidthIsFinger() {
        #expect(!engine.isPen(TouchContact(id: 1, tip: true, x: 0, y: 0)))
    }
}

private func palm(_ id: Int, _ x: Double, _ y: Double) -> TouchContact {
    TouchContact(id: id, tip: true, x: x, y: y, width: 82.0 / 255, height: 82.0 / 255, pressure: 0.5)
}

@Suite("Radieren mit der Handfläche")
struct EraserTests {
    var engine = GestureEngine(mode: .auto)

    @Test mutating func wipingPalmErases() {
        #expect(engine.process([palm(1, 0.5, 0.5)], at: 0) == [])
        #expect(engine.process([palm(1, 0.505, 0.5)], at: 0.01) == []) // noch nur aufgelegt
        #expect(engine.process([palm(1, 0.53, 0.5)], at: 0.02) == [
            .move(Point(0.5, 0.5)), .eraser(entering: true, at: Point(0.5, 0.5)),
            .down(Point(0.5, 0.5), clickCount: 1, pressure: 1), .drag(Point(0.53, 0.5), pressure: 1),
        ])
        #expect(engine.process([palm(1, 0.56, 0.52)], at: 0.03) == [.drag(Point(0.56, 0.52), pressure: 1)])
        #expect(engine.process([], at: 0.04) == [
            .up(Point(0.56, 0.52), clickCount: 1), .eraser(entering: false, at: Point(0.56, 0.52)),
        ])
    }

    @Test mutating func restingPalmDoesNothing() {
        _ = engine.process([palm(1, 0.5, 0.5)], at: 0)
        #expect(engine.tick(at: 1) == [])
        #expect(engine.process([palm(1, 0.502, 0.5)], at: 1.1) == [])
        #expect(engine.process([], at: 1.2) == [])
    }

    @Test mutating func penWinsOverRestingPalm() {
        _ = engine.process([palm(1, 0.7, 0.7)], at: 0)
        let out = engine.process([palm(1, 0.7, 0.7), pen(2, 0.3, 0.3)], at: 0.1)
        #expect(out == [.move(Point(0.3, 0.3)), .down(Point(0.3, 0.3), clickCount: 1, pressure: 1)])
    }

    @Test mutating func palmDoesNotScrollWithFinger() {
        _ = engine.process([finger(1, 0.3, 0.5)], at: 0)
        let out = engine.process([finger(1, 0.3, 0.5), palm(2, 0.7, 0.5)], at: 0.02)
        #expect(!out.contains { if case .scroll = $0 { return true } else { return false } })
    }

    @Test mutating func palmWipeInDrawMode() {
        engine.mode = .draw
        _ = engine.process([palm(1, 0.5, 0.5)], at: 0)
        let out = engine.process([palm(1, 0.6, 0.5)], at: 0.02)
        #expect(out.contains(.eraser(entering: true, at: Point(0.5, 0.5))))
    }

    @Test mutating func thickPenEndErases() {
        let thick = TouchContact(id: 1, tip: true, x: 0.4, y: 0.4, width: 4.0 / 255, height: 4.0 / 255)
        #expect(engine.process([thick], at: 0) == [
            .move(Point(0.4, 0.4)), .eraser(entering: true, at: Point(0.4, 0.4)),
            .down(Point(0.4, 0.4), clickCount: 1, pressure: 1),
        ])
        var moved = thick
        moved.x = 0.42
        #expect(engine.process([moved], at: 0.01) == [.drag(Point(0.42, 0.4), pressure: 1)])
        #expect(engine.process([], at: 0.02) == [
            .up(Point(0.42, 0.4), clickCount: 1), .eraser(entering: false, at: Point(0.42, 0.4)),
        ])
    }

    @Test mutating func thinPenEndWrites() {
        let thin = TouchContact(id: 1, tip: true, x: 0.4, y: 0.4, width: 2.0 / 255, height: 2.0 / 255)
        #expect(engine.process([thin], at: 0) == [.move(Point(0.4, 0.4)), .down(Point(0.4, 0.4), clickCount: 1, pressure: 1)])
    }

    @Test mutating func thickPenWritesWhenSwitchedOff() {
        engine.config.thickPenFunction = .write
        let thick = TouchContact(id: 1, tip: true, x: 0.4, y: 0.4, width: 4.0 / 255, height: 4.0 / 255)
        #expect(engine.process([thick], at: 0) == [.move(Point(0.4, 0.4)), .down(Point(0.4, 0.4), clickCount: 1, pressure: 1)])
    }

    @Test mutating func penEndSetToOperateActsLikeFinger() {
        engine.config.thickPenFunction = .operate
        let thick = TouchContact(id: 1, tip: true, x: 0.4, y: 0.4, width: 4.0 / 255, height: 4.0 / 255)
        #expect(engine.process([thick], at: 0) == [.move(Point(0.4, 0.4))])
        #expect(engine.process([], at: 0.1) == [
            .down(Point(0.4, 0.4), clickCount: 1, pressure: 1), .up(Point(0.4, 0.4), clickCount: 1),
        ])
    }

    @Test mutating func thinPenEndCanErase() {
        engine.config.thinPenFunction = .erase
        let thin = TouchContact(id: 1, tip: true, x: 0.4, y: 0.4, width: 2.0 / 255, height: 2.0 / 255)
        #expect(engine.process([thin], at: 0).contains(.eraser(entering: true, at: Point(0.4, 0.4))))
    }

    @Test mutating func palmIgnoredWhenSwitchedOff() {
        engine.config.palmErases = false
        #expect(engine.process([palm(1, 0.5, 0.5)], at: 0) == [])
        #expect(engine.process([palm(1, 0.6, 0.5)], at: 0.02) == [])
        #expect(engine.process([], at: 0.04) == [])
    }

    @Test func contactKinds() {
        let e = GestureEngine(mode: .auto)
        #expect(e.kind(of: TouchContact(id: 1, tip: true, x: 0, y: 0, width: 2.0 / 255)) == .thinPen)
        #expect(e.kind(of: TouchContact(id: 1, tip: true, x: 0, y: 0, width: 4.0 / 255)) == .thickPen)
        #expect(e.kind(of: TouchContact(id: 1, tip: true, x: 0, y: 0, width: 8.0 / 255)) == .finger)
        #expect(e.kind(of: TouchContact(id: 1, tip: true, x: 0, y: 0, width: 82.0 / 255)) == .palm)
    }

    @Test mutating func thickPenErasesInDrawMode() {
        engine.mode = .draw
        _ = engine.process([], at: 0)
        let thick = TouchContact(id: 1, tip: true, x: 0.4, y: 0.4, width: 4.0 / 255, height: 4.0 / 255)
        #expect(engine.process([thick], at: 0.01).contains(.eraser(entering: true, at: Point(0.4, 0.4))))
    }

    @Test mutating func modeSwitchWhileIdleKeepsNextTouch() {
        engine.mode = .standard
        #expect(engine.process([touch(1, 0.5, 0.5)], at: 0) == [.move(Point(0.5, 0.5))])
    }

    @Test mutating func modeSwitchWhileErasingReleases() {
        _ = engine.process([palm(1, 0.5, 0.5)], at: 0)
        _ = engine.process([palm(1, 0.6, 0.5)], at: 0.02)
        engine.mode = .standard
        let out = engine.process([palm(1, 0.62, 0.5)], at: 0.03)
        #expect(out == [.up(Point(0.6, 0.5), clickCount: 1), .eraser(entering: false, at: Point(0.6, 0.5))])
    }
}

@Suite("Einfacher Modus")
struct SimpleTouchTests {
    var engine: GestureEngine = {
        var c = GestureConfig()
        c.touchStyle = .simple
        return GestureEngine(mode: .auto, config: c)
    }()

    @Test mutating func slowTapStillClicks() {
        #expect(engine.process([touch(1, 0.5, 0.5)], at: 0) == [.move(Point(0.5, 0.5))])
        #expect(engine.tick(at: 2) == []) // kein Rechtsklick durch Halten
        #expect(engine.process([], at: 3) == [
            .down(Point(0.5, 0.5), clickCount: 1, pressure: 1), .up(Point(0.5, 0.5), clickCount: 1),
        ])
    }

    @Test mutating func oneFingerScrollsWithoutMomentum() {
        _ = engine.process([touch(1, 0.5, 0.5)], at: 0)
        let began = engine.process([touch(1, 0.5, 0.4)], at: 0.05)
        guard case let .scroll(_, dy, .began) = began.first else { Issue.record("kein Scrollen"); return }
        #expect(abs(dy + 0.1) < 1e-9)
        #expect(engine.process([], at: 0.1) == [.scroll(dx: 0, dy: 0, phase: .ended)])
        #expect(!engine.isMomentumActive)
    }

    @Test mutating func extraFingersAreIgnored() {
        _ = engine.process([touch(1, 0.5, 0.5)], at: 0)
        #expect(engine.process([touch(1, 0.5, 0.5), touch(2, 0.7, 0.5)], at: 0.05) == [])
        #expect(engine.process([touch(1, 0.5, 0.5), touch(2, 0.9, 0.5)], at: 0.1) == [])
        let out = engine.process([touch(2, 0.9, 0.5)], at: 0.2)
        #expect(out.last == .up(Point(0.5, 0.5), clickCount: 1))
        #expect(engine.process([], at: 0.3) == []) // kein zweiter Klick
    }

    @Test mutating func penStillWrites() {
        let out = engine.process([touch(1, 0.5, 0.5, width: 0.008)], at: 0)
        #expect(out.contains(.down(Point(0.5, 0.5), clickCount: 1, pressure: 1)))
    }

    @Test mutating func switchingStyleEndsScroll() {
        _ = engine.process([touch(1, 0.5, 0.5)], at: 0)
        _ = engine.process([touch(1, 0.5, 0.4)], at: 0.05)
        engine.config.touchStyle = .trackpad
        #expect(engine.process([touch(1, 0.5, 0.3)], at: 0.1) == [.scroll(dx: 0, dy: 0, phase: .ended)])
    }
}

@Suite("Erkunden mit dem Finger")
struct ExploreTouchTests {
    var engine: GestureEngine = {
        var c = GestureConfig()
        c.touchStyle = .explore
        return GestureEngine(mode: .auto, config: c)
    }()

    private func clicks(_ out: [GestureOutput]) -> Bool {
        out.contains { if case .down = $0 { true } else { false } }
    }

    @Test mutating func fingerOnlyMovesPointer() {
        #expect(engine.process([touch(1, 0.3, 0.3)], at: 0) == [])
        #expect(engine.tick(at: 0.25) == [.move(Point(0.3, 0.3))])
        #expect(engine.process([touch(1, 0.4, 0.3)], at: 0.3) == [.move(Point(0.4, 0.3))])
        #expect(engine.tick(at: 2) == []) // Halten löst nichts aus
        #expect(engine.process([], at: 2.1) == [])
    }

    @Test mutating func doubleTapAnywhereClicksExploredPoint() {
        _ = engine.process([touch(1, 0.3, 0.3)], at: 0)
        _ = engine.tick(at: 0.25)
        _ = engine.process([], at: 0.5)
        _ = engine.process([touch(1, 0.8, 0.8)], at: 1)
        #expect(!clicks(engine.process([], at: 1.05)))
        _ = engine.process([touch(1, 0.8, 0.8)], at: 1.2)
        let p = Point(0.3, 0.3)
        #expect(engine.process([], at: 1.25) == [.move(p), .down(p, clickCount: 1, pressure: 1), .up(p, clickCount: 1)])
        // Dritter Tipp: Doppelklick
        _ = engine.process([touch(1, 0.8, 0.8)], at: 1.35)
        #expect(engine.process([], at: 1.4).last == .up(p, clickCount: 2))
    }

    @Test mutating func singleTapMovesPointerThere() {
        _ = engine.process([touch(1, 0.6, 0.6)], at: 0)
        #expect(engine.process([], at: 0.05) == [])
        #expect(engine.tick(at: 0.3) == [])
        #expect(engine.tick(at: 0.6) == [.move(Point(0.6, 0.6))])
        #expect(engine.tick(at: 0.7) == [])
    }

    @Test mutating func twoFingersStillScroll() {
        _ = engine.process([touch(1, 0.4, 0.5)], at: 0)
        _ = engine.process([touch(1, 0.4, 0.5), touch(2, 0.5, 0.5)], at: 0.03)
        let out = engine.process([touch(1, 0.4, 0.4), touch(2, 0.5, 0.4)], at: 0.1)
        #expect(out.contains { if case .scroll(_, _, .began) = $0 { true } else { false } })
    }
}

@Suite("Ruhige Hand und Haltezeit")
struct SteadyHandTests {
    @Test func shakyTapStaysAClick() {
        var c = GestureConfig()
        c.applySteadyHand()
        var engine = GestureEngine(mode: .standard, config: c)
        _ = engine.process([touch(1, 0.5, 0.5)], at: 0)
        #expect(engine.process([touch(1, 0.512, 0.5)], at: 0.3) == [])
        #expect(engine.process([], at: 0.4).last == .up(Point(0.5, 0.5), clickCount: 1))
    }

    @Test func holdCanBeSwitchedOff() {
        var c = GestureConfig()
        c.holdDuration = .infinity
        var engine = GestureEngine(mode: .standard, config: c)
        _ = engine.process([touch(1, 0.5, 0.5)], at: 0)
        #expect(engine.tick(at: 60) == [])
    }
}
