import Foundation
import Testing
@testable import TouchBridgeCore

@Suite("Kalibrierung")
struct CalibrationTests {
    /// Gerät meldet 16:10-Raster auf einem 16:9-Bild: y nutzt nur 0…0,9 und ist leicht verschoben.
    func deviceRaw(_ target: Point) -> Point {
        Point(target.x * 0.99 + 0.004, target.y * 0.9 + 0.01)
    }

    @Test func fitRecoversLinearDistortion() throws {
        let samples = Calibration.targets.map { Calibration.Sample(target: $0, raw: deviceRaw($0)) }
        let cal = try #require(Calibration.fit(samples))
        #expect(cal.maxError(samples) < 1e-9)
        let p = cal.apply(deviceRaw(Point(0.3, 0.7)))
        #expect(abs(p.x - 0.3) < 1e-9 && abs(p.y - 0.7) < 1e-9)
    }

    @Test func noisyTapsStayAccurate() throws {
        let noise = [(0.002, -0.001), (-0.001, 0.002), (0.001, 0.001), (-0.002, -0.002), (0.0, 0.001)]
        let samples = zip(Calibration.targets, noise).map { t, n in
            let r = deviceRaw(t)
            return Calibration.Sample(target: t, raw: Point(r.x + n.0, r.y + n.1))
        }
        let cal = try #require(Calibration.fit(samples))
        #expect(cal.maxError(samples) < 0.005) // < 10 pt auf 1920 pt
    }

    @Test func implausibleFitIsRejected() {
        // Alle Tipps an derselben Stelle
        let same = Calibration.targets.map { Calibration.Sample(target: $0, raw: Point(0.5, 0.5)) }
        #expect(Calibration.fit(same) == nil)
        // Gespiegelt (falsche Reihenfolge getippt)
        let mirrored = Calibration.targets.map { Calibration.Sample(target: $0, raw: Point(1 - $0.x, $0.y)) }
        #expect(Calibration.fit(mirrored) == nil)
    }

    @Test func identityChangesNothing() {
        #expect(Calibration.identity.apply(Point(0.25, 0.75)) == Point(0.25, 0.75))
    }

    @Test func codableRoundTrip() throws {
        let cal = Calibration(ax: 1.01, bx: -0.004, ay: 1.11, by: -0.011)
        let data = try JSONEncoder().encode(cal)
        #expect(try JSONDecoder().decode(Calibration.self, from: data) == cal)
    }

    @Test func tapAverageSkipsLandingPackets() {
        var avg = TapAverager()
        // Aufsetzen rutscht etwas, dann ruhig
        for p in [Point(0.20, 0.20), Point(0.21, 0.21), Point(0.22, 0.22)] { avg.add(p) }
        for _ in 0..<10 { avg.add(Point(0.3, 0.4)) }
        let m = avg.finish()
        #expect(abs((m?.x ?? 0) - 0.3) < 1e-9 && abs((m?.y ?? 0) - 0.4) < 1e-9)
        #expect(avg.finish() == nil)
    }
}

@Suite("Druck")
struct PressureFilterTests {
    @Test func constantPressureIsDropped() {
        var f = PressureFilter()
        for _ in 0..<50 {
            #expect(f.filter(TouchContact(id: 1, tip: true, x: 0, y: 0, pressure: 0.5)).pressure == nil)
        }
        #expect(!f.isReal)
    }

    @Test func varyingPressureIsKept() {
        var f = PressureFilter()
        _ = f.filter(TouchContact(id: 1, tip: true, x: 0, y: 0, pressure: 0.5))
        let c = f.filter(TouchContact(id: 1, tip: true, x: 0, y: 0, pressure: 0.7))
        #expect(f.isReal)
        #expect(c.pressure == 0.7)
    }
}
