import Foundation
import Testing
@testable import KineticCore

/// Testdaten: als Swift-Paket im Ordner Fixtures, im Xcode-Projekt (Xcode Cloud) direkt im Test-Bundle.
#if SWIFT_PACKAGE
private func fixture(_ name: String, _ ext: String) -> URL? {
    Bundle.module.url(forResource: name, withExtension: ext, subdirectory: "Fixtures")
}
#else
private final class FixtureMarker {}
private func fixture(_ name: String, _ ext: String) -> URL? {
    let b = Bundle(for: FixtureMarker.self)
    return b.url(forResource: name, withExtension: ext, subdirectory: "Fixtures") ?? b.url(forResource: name, withExtension: ext)
}
#endif

/// Echter Descriptor des Samsung-Displays (USB 04E8:20A6), ausgelesen am 07.12.2026.
func samsungDescriptor() throws -> HIDDescriptor {
    let url = try #require(fixture("samsung-04e8-20a6.hidrd", "txt"))
    let text = try String(contentsOf: url, encoding: .utf8)
    let bytes = HIDDescriptor.trimmingPadding(HIDDescriptor.bytes(fromHexDump: text))
    return try HIDDescriptor(bytes: bytes)
}

@Suite("HID-Descriptor des Samsung-Displays")
struct DescriptorTests {
    @Test func reportIDs() throws {
        let d = try samsungDescriptor()
        #expect(d.usesReportIDs)
        // 1 = Touch, 4 = Maus (Ersatzmodus), 5 = Stift
        #expect(d.reportIDs(kind: .input) == [1, 4, 5])
        // 2 = maximale Kontaktzahl, 3 = Gerätemodus
        #expect(d.reportIDs(kind: .feature) == [2, 3])
    }

    @Test func touchLayout() throws {
        let layout = try #require(TouchReportLayout(descriptor: try samsungDescriptor()))
        #expect(layout.reportID == 1)
        #expect(layout.contactCount != nil)
        #expect(layout.slots.count == 5)
        let slot = layout.slots[0]
        #expect(slot.x.logicalMax == 4800)
        #expect(slot.y.logicalMax == 3000)
        #expect(slot.pressure?.logicalMax == 1024)
        #expect(slot.width?.logicalMax == 255)
        #expect(slot.contactID != nil)
        // 1 Byte Tip/InRange/Füllbits, 1 Byte ID, 2+2 Byte X/Y, 1+1 Byte Breite/Höhe, 2 Byte Druck = 10 Byte je Finger
        #expect(layout.slots[1].tip.bitOffset - slot.tip.bitOffset == 80)
        #expect(layout.reportLength == layout.slots.count * 10 + 1)
    }

    @Test func penLayout() throws {
        let pen = try #require(PenReportLayout(descriptor: try samsungDescriptor()))
        #expect(pen.reportID == 5)
    }

    @Test func deviceModeFeature() throws {
        let mode = try #require(DeviceModeReport(descriptor: try samsungDescriptor()))
        // Report 3: Gerätemodus = 2 (Multi-Input), Kennung = 0
        #expect(mode.bytes() == [0x03, 0x02, 0x00])
    }

    @Test func maxContactsFeatureIsLogicalTwenty() throws {
        let d = try samsungDescriptor()
        let count = try #require(d.fields.first { $0.usage == .contactCount && $0.kind == .input })
        #expect(count.logicalMax == 20)
    }
}

@Suite("Descriptor-Parser allgemein")
struct ParserTests {
    @Test func signedLogicalRangeIsSignExtended() throws {
        // Maus: X/Y relativ, −127…127, je 8 Bit
        let bytes: [UInt8] = [
            0x05, 0x01, 0x09, 0x02, 0xA1, 0x01,
            0x09, 0x30, 0x09, 0x31, 0x15, 0x81, 0x25, 0x7F, 0x75, 0x08, 0x95, 0x02, 0x81, 0x06,
            0xC0,
        ]
        let d = try HIDDescriptor(bytes: bytes)
        #expect(!d.usesReportIDs)
        let x = try #require(d.fields.first { $0.usage == .genericX })
        #expect(x.logicalMin == -127)
        #expect(x.isRelative)
        #expect(x.value(in: [0xFE, 0x05][...]) == -2)
        let y = try #require(d.fields.first { $0.usage == .genericY })
        #expect(y.value(in: [0xFE, 0x05][...]) == 5)
    }

    @Test func unsignedMaximumInOneByte() throws {
        // 0x25 0xFF muss 255 bedeuten, nicht −1
        let bytes: [UInt8] = [0x05, 0x0D, 0x09, 0x04, 0xA1, 0x01, 0x09, 0x48, 0x15, 0x00, 0x25, 0xFF, 0x75, 0x08, 0x95, 0x01, 0x81, 0x02, 0xC0]
        let d = try HIDDescriptor(bytes: bytes)
        #expect(d.fields[0].logicalMax == 255)
    }

    @Test func unbalancedCollectionThrows() {
        #expect(throws: HIDDescriptor.ParseError.self) {
            try HIDDescriptor(bytes: [0x05, 0x01, 0x09, 0x02, 0xA1, 0x01])
        }
    }

    @Test func truncatedItemThrows() {
        #expect(throws: HIDDescriptor.ParseError.self) {
            try HIDDescriptor(bytes: [0x05, 0x01, 0x26, 0xC0])
        }
    }

    @Test func bitReaderRoundTrip() {
        var data = [UInt8](repeating: 0, count: 4)
        BitReader.write(0x12C0, into: &data, bitOffset: 3, bitSize: 16)
        #expect(BitReader.read(data[...], bitOffset: 3, bitSize: 16) == 0x12C0)
        #expect(BitReader.read(data[...], bitOffset: 30, bitSize: 8) == nil)
    }
}
