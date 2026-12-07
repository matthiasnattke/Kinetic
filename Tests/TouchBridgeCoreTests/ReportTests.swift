import Testing
@testable import TouchBridgeCore

@Suite("Touch-Reports dekodieren und zusammensetzen")
struct ReportTests {
    let layout: TouchReportLayout

    init() throws {
        layout = try #require(TouchReportLayout(descriptor: try samsungDescriptor()))
    }

    @Test func roundTripTwoContacts() throws {
        let a = TouchContact(id: 7, tip: true, x: 0.25, y: 0.5, width: 0.1, height: 0.2, pressure: 0.5)
        let b = TouchContact(id: 9, tip: true, x: 1.0, y: 0.0, width: 0.0, height: 0.0, pressure: 1.0)
        let report = layout.encode([a, b], contactCount: 2)
        #expect(report.first == 1)
        #expect(report.count == layout.reportLength + 1)
        let decoded = try #require(layout.decode(report))
        #expect(decoded.contactCount == 2)
        let c0 = decoded.contacts[0]
        #expect(c0.id == 7 && c0.tip)
        #expect(abs(c0.x - 0.25) < 0.001 && abs(c0.y - 0.5) < 0.001)
        #expect(abs((c0.pressure ?? 0) - 0.5) < 0.002)
        #expect(decoded.contacts[1].id == 9)
        #expect(decoded.contacts[1].x == 1.0)
    }

    @Test func rawCoordinatesFromDevice() throws {
        // Ein Finger von Hand gebaut: Tip=1, InRange=1, ID=3, X=2400, Y=1500, Breite=10, Höhe=12, Druck=512
        var payload = [UInt8](repeating: 0, count: layout.reportLength)
        payload[0] = 0b0000_0011
        payload[1] = 3
        payload[2] = 0x60; payload[3] = 0x09 // 2400
        payload[4] = 0xDC; payload[5] = 0x05 // 1500
        payload[6] = 10; payload[7] = 12
        payload[8] = 0x00; payload[9] = 0x02 // 512
        let countField = try #require(layout.contactCount)
        BitReader.write(1, into: &payload, bitOffset: countField.bitOffset, bitSize: countField.bitSize)
        let r = try #require(layout.decode([1] + payload))
        let c = r.contacts[0]
        #expect(c.id == 3 && c.tip)
        #expect(c.x == 0.5 && c.y == 0.5)
        #expect(c.pressure == 0.5)
        #expect(r.contactCount == 1)
    }

    @Test func wrongReportIDIsIgnored() {
        #expect(layout.decode([4, 0, 0, 0]) == nil)
        #expect(layout.decode([1, 0]) == nil) // zu kurz
    }

    @Test func hybridFrameSpanningTwoReports() {
        let n = layout.slots.count
        let contacts = (0..<(n + 2)).map { TouchContact(id: $0, tip: true, x: Double($0) / 20, y: 0.5) }
        var asm = FrameAssembler()
        let first = layout.decode(layout.encode(Array(contacts.prefix(n)), contactCount: n + 2))!
        #expect(asm.ingest(first) == nil)
        let second = layout.decode(layout.encode(Array(contacts.suffix(2)), contactCount: 0))!
        let frame = asm.ingest(second)
        #expect(frame?.map(\.id) == Array(0..<(n + 2)))
    }

    @Test func liftedContactsAreDropped() {
        var asm = FrameAssembler()
        let r = TouchReport(contacts: [
            TouchContact(id: 1, tip: true, x: 0.1, y: 0.1),
            TouchContact(id: 2, tip: false, x: 0.2, y: 0.2),
            TouchContact(id: 0, tip: false, x: 0, y: 0), // leerer Slot
        ], contactCount: 2)
        #expect(asm.ingest(r)?.map(\.id) == [1])
    }

    @Test func duplicateIDsCountOnce() {
        var asm = FrameAssembler()
        let r = TouchReport(contacts: [
            TouchContact(id: 1, tip: true, x: 0.1, y: 0.1),
            TouchContact(id: 1, tip: true, x: 0.2, y: 0.2),
        ], contactCount: nil)
        #expect(asm.ingest(r)?.count == 1)
    }

    @Test func penSample() throws {
        let pen = try #require(PenReportLayout(descriptor: try samsungDescriptor()))
        // Report 5: Tip + InRange, 14 Füllbits, X=4800, Y=0
        let sample = try #require(pen.decode([5, 0b11, 0, 0xC0, 0x12, 0, 0]))
        #expect(sample.tip && sample.inRange)
        #expect(sample.x == 1.0 && sample.y == 0.0)
        #expect(pen.decode([1, 0, 0, 0, 0, 0, 0]) == nil)
    }
}

@Suite("Stift")
struct PenTrackerTests {
    @Test func strokeWithHover() {
        var pen = PenTracker()
        func s(_ tip: Bool, _ x: Double, inRange: Bool = true) -> PenSample {
            PenSample(tip: tip, inRange: inRange, x: x, y: 0.5, pressure: nil, barrel: false, eraser: false)
        }
        #expect(pen.process(s(false, 0.1)) == [.move(Point(0.1, 0.5))])
        #expect(pen.process(s(true, 0.1)) == [.move(Point(0.1, 0.5)), .down(Point(0.1, 0.5), clickCount: 1, pressure: 1)])
        #expect(pen.process(s(true, 0.1)) == [])
        #expect(pen.process(s(true, 0.2)) == [.drag(Point(0.2, 0.5), pressure: 1)])
        #expect(pen.process(s(false, 0.2)) == [.up(Point(0.2, 0.5), clickCount: 1)])
        #expect(pen.process(s(false, 0.3, inRange: false)) == [])
    }
}
