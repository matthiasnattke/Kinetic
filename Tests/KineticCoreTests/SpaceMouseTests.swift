import Testing
import Foundation
@testable import KineticCore

@Suite("SpaceMouse")
struct SpaceMouseTests {
    @Test func buttonPressIsReportedOnce() {
        var m = SpaceMouseMapper()
        #expect(m.update(SpaceMouseState(buttons: 0b01)) == [0])
        #expect(m.update(SpaceMouseState(buttons: 0b11)) == [1])
        #expect(m.update(SpaceMouseState(buttons: 0b11)) == [])
        #expect(m.update(SpaceMouseState(buttons: 0)) == [])
    }

    @Test func restingCapDoesNothing() {
        var m = SpaceMouseMapper()
        _ = m.update(SpaceMouseState(axes: [20, -20, 10, 0, 0, 15]))   // innerhalb der Totzone
        #expect(m.tick(dt: 0.01).isEmpty)
    }

    @Test func pushingScrollsThenEnds() {
        var m = SpaceMouseMapper()
        _ = m.update(SpaceMouseState(axes: [0, 350, 40, 0, 0, 0]))
        guard case let .scroll(_, dy, phase) = m.tick(dt: 0.01).first else { Issue.record("kein Scrollen"); return }
        #expect(dy > 0)
        #expect(phase == .began)
        // Leichtes Drücken nebenbei wechselt nicht zum Zoomen
        _ = m.update(SpaceMouseState(axes: [0, 300, 200, 0, 0, 0]))
        guard case let .scroll(_, _, p2) = m.tick(dt: 0.01).first else { Issue.record("Geste gewechselt"); return }
        #expect(p2 == .changed)
        _ = m.update(SpaceMouseState())
        #expect(m.tick(dt: 0.01) == [.scroll(dx: 0, dy: 0, phase: .ended)])
        #expect(m.kind == nil)
    }

    @Test func pullingUpZoomsIn() {
        var m = SpaceMouseMapper()
        _ = m.update(SpaceMouseState(axes: [0, 0, -350, 0, 0, 0]))
        guard case let .magnify(v, _) = m.tick(dt: 0.1).first else { Issue.record("kein Zoom"); return }
        #expect(v > 0)
    }

    @Test func disabledGestureIsSkipped() {
        var c = SpaceMouseConfig()
        c.rotate = false
        var m = SpaceMouseMapper(config: c)
        _ = m.update(SpaceMouseState(axes: [0, 0, 0, 0, 0, 350]))
        #expect(m.tick(dt: 0.01).isEmpty)
    }

    @Test func resetEndsRunningGesture() {
        var m = SpaceMouseMapper()
        _ = m.update(SpaceMouseState(axes: [0, 0, 0, 0, 0, 350]))
        _ = m.tick(dt: 0.01)
        #expect(m.reset() == [.rotate(degrees: 0, phase: .ended)])
        #expect(m.tick(dt: 0.01).isEmpty)
    }

    @Test func driftedRestPositionIsZeroedOut() {
        var m = SpaceMouseMapper()
        let drifted = [118, 136, -95, -36, 3, -6]
        var t = 0.0
        // Ruhelage beim Start ist 0, danach wandert sie – das wirkt erst wie eine geschobene Kappe …
        _ = m.update(SpaceMouseState(), at: t)
        _ = m.update(SpaceMouseState(axes: drifted), at: t)
        #expect(!m.tick(dt: 0.016).isEmpty)
        // … nach gut 2 Sekunden Ruhe (mit leichtem Zittern) gilt sie als Nullpunkt
        while t < 2.2 {
            t += 0.016
            let jitter = Int(t * 100) % 3 - 1
            _ = m.update(SpaceMouseState(axes: drifted.map { $0 + jitter }), at: t)
            _ = m.tick(dt: 0.016)
        }
        #expect(m.zero == drifted)
        _ = m.update(SpaceMouseState(axes: drifted), at: t + 0.016)
        #expect(m.tick(dt: 0.016).isEmpty)
        #expect(m.kind == nil)
        // Echte Bewegung von dort aus wirkt wieder
        _ = m.update(SpaceMouseState(axes: [118, 136 + 300, -95, -36, 3, -6]), at: t + 0.05)
        guard case .scroll = m.tick(dt: 0.016).first else { Issue.record("kein Scrollen nach dem Nullabgleich"); return }
    }

    @Test func firstSampleIsTheRestPosition() {
        var m = SpaceMouseMapper()
        _ = m.update(SpaceMouseState(axes: [118, 136, -95, -36, 3, -6]), at: 0)
        #expect(m.tick(dt: 0.016).isEmpty)
    }

    @Test func movingHandIsNotTakenForRest() {
        var m = SpaceMouseMapper()
        _ = m.update(SpaceMouseState(), at: 0)
        var t = 0.0
        while t < 3 {
            t += 0.016
            let wobble = Int(20 * sin(t * 9))
            _ = m.update(SpaceMouseState(axes: [0, 200 + wobble, 0, 0, 0, 0]), at: t)
        }
        #expect(m.zero == [0, 0, 0, 0, 0, 0])
    }

    @Test func capPressedToTheStopStaysAGesture() {
        var m = SpaceMouseMapper()
        _ = m.update(SpaceMouseState(), at: 0)
        var t = 0.0
        while t < 3 {
            t += 0.016
            _ = m.update(SpaceMouseState(axes: [0, 340, 0, 0, 0, 0]), at: t)
        }
        #expect(m.zero == [0, 0, 0, 0, 0, 0])
    }

    @Test func threeDAppsAreRecognized() {
        #expect(SpaceMouseApps.matches(bundleID: "com.autodesk.fusion360", in: SpaceMouseApps.defaults))
        #expect(SpaceMouseApps.matches(bundleID: "org.blenderfoundation.blender", in: SpaceMouseApps.defaults))
        #expect(!SpaceMouseApps.matches(bundleID: "com.apple.Safari", in: SpaceMouseApps.defaults))
    }

    @Test func configRoundTrips() throws {
        var c = SpaceMouseConfig()
        c.buttons = [.calibrate, .none, .openSettings]
        let d = try JSONEncoder().encode(c)
        #expect(try JSONDecoder().decode(SpaceMouseConfig.self, from: d) == c)
    }
}
