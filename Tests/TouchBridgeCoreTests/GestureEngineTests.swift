import Testing
@testable import TouchBridgeCore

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
        #expect(engine.process([touch(1, 0.3, 0.2)], at: 0.04) == [
            .down(Point(0.2, 0.2), clickCount: 1, pressure: 1),
            .drag(Point(0.3, 0.2), pressure: 1),
        ])
        #expect(engine.process([touch(1, 0.4, 0.2)], at: 0.06) == [.drag(Point(0.4, 0.2), pressure: 1)])
        #expect(engine.process([], at: 0.08) == [.up(Point(0.4, 0.2), clickCount: 1)])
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
