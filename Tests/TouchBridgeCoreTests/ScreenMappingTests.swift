import Testing
@testable import TouchBridgeCore

@Suite("Bildschirm-Zuordnung")
struct ScreenMappingTests {
    let mapping = ScreenMapping(rect: ScreenRect(x: 1728, y: 0, width: 1920, height: 1080))

    @Test func cornersMapToFirstAndLastPixel() {
        #expect(mapping.point(Point(0, 0)) == (1728, 0))
        #expect(mapping.point(Point(1, 1)) == (1728 + 1919, 1079))
    }

    @Test func outOfRangeIsClamped() {
        #expect(mapping.point(Point(-0.1, 1.2)) == (1728, 1079))
    }

    @Test func flippedAxes() {
        var m = mapping
        m.flipX = true
        m.flipY = true
        #expect(m.point(Point(0, 0)) == (1728 + 1919, 1079))
        #expect(m.scrollDelta(dx: 0.1, dy: 0.1) == (-192, -108))
    }

    @Test func scrollDeltaInPoints() {
        #expect(mapping.scrollDelta(dx: 0.5, dy: -0.25) == (960, -270))
    }

    @Test func accumulatorKeepsFractions() {
        var acc = ScrollAccumulator()
        var totalY: Int32 = 0
        for _ in 0..<10 { totalY += acc.take(0, 0.3).y }
        #expect(totalY == 3)
        #expect(acc.take(0, -0.5).y == 0)
    }
}
