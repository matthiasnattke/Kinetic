import Foundation
import Testing
@testable import KineticCore

/// Die Modellprofile aus dem Repo: als Swift-Paket direkt aus Profiles/, im Xcode-Projekt (Xcode Cloud testet
/// auf einer Maschine ohne Quellcode) als Kopie im Test-Bundle.
#if SWIFT_PACKAGE
private let profilesDir = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Profiles")
#else
private final class ProfilesMarker {}
private let profilesDir = Bundle(for: ProfilesMarker.self).resourceURL!.appendingPathComponent("Profiles")
#endif

private func board(location: Int = 0x0210_0000, serial: UInt32 = 0) -> BoardIdentity {
    BoardIdentity(modelID: "04E8-20A6", locationID: location, displayVendor: 0x4C2D, displayModel: 0x7288, displaySerial: serial)
}

@Suite("Modellprofile")
struct DeviceProfileTests {
    @Test func allRepoProfilesAreValidAndNamedByID() throws {
        let files = try FileManager.default.contentsOfDirectory(at: profilesDir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
        #expect(!files.isEmpty)
        for f in files {
            let p = try DeviceProfile.decode(Data(contentsOf: f))
            #expect(p.problems == [], "\(f.lastPathComponent)")
            #expect(f.deletingPathExtension().lastPathComponent == p.id)
        }
    }

    @Test func samsungProfileIsFoundAndMatchesEngineDefaults() throws {
        let catalog = ProfileCatalog.load(directory: profilesDir)
        let p = try #require(catalog.profile(vendorID: 0x04E8, productID: 0x20A6))
        var config = GestureConfig()
        let before = config
        p.apply(to: &config)
        #expect(config.penMaxWidth == before.penMaxWidth)
        #expect(config.thinPenMaxWidth == before.thinPenMaxWidth)
        #expect(config.palmSize == before.palmSize)
        #expect(config.scrollDropoutGrace == before.scrollDropoutGrace)
        #expect(p.calibration != nil)
    }

    @Test func roundTripFromConfig() throws {
        let cal = Calibration(ax: 1.01, bx: -0.002, ay: 0.99, by: 0.003)
        let p = DeviceProfile.from(config: GestureConfig(), vendorID: 0x1234, productID: 0xABCD, name: "Test", calibration: cal)
        #expect(p.id == "1234-ABCD")
        #expect(p.calibrationSamples == 1)
        #expect(try DeviceProfile.decode(p.encoded()) == p)
        #expect(p.isValid)
    }

    @Test func rejectsImplausibleProfiles() {
        var p = DeviceProfile.from(config: GestureConfig(), vendorID: 1, productID: 2, name: "X", calibration: nil)
        p.contacts.palmMinWidth = 0.001          // kleiner als ein Stift
        #expect(!p.isValid)
        var q = DeviceProfile.from(config: GestureConfig(), vendorID: 1, productID: 2, name: "X", calibration: nil)
        q.id = "0001-0003"
        #expect(!q.isValid)
        let r = DeviceProfile.from(config: GestureConfig(), vendorID: 1, productID: 2, name: "X", calibration: Calibration(ax: 2))
        #expect(!r.isValid)
        var catalog = ProfileCatalog()
        let added = catalog.add(p)
        #expect(!added)
        #expect(catalog.profiles.isEmpty)
    }

    @Test func newerSchemaIsIgnored() {
        var p = DeviceProfile.from(config: GestureConfig(), vendorID: 1, productID: 2, name: "X", calibration: nil)
        p.schema = DeviceProfile.currentSchema + 1
        #expect(!p.isValid)
    }

    @Test func averageWeightsCalibrations() throws {
        let a = Calibration(ax: 1.0, bx: 0.0, ay: 1.0, by: 0.0)
        let b = Calibration(ax: 1.04, bx: 0.004, ay: 1.0, by: 0.0)
        let m = try #require(Calibration.average([(a, weight: 3), (b, weight: 1)]))
        #expect(abs(m.ax - 1.01) < 1e-9)
        #expect(abs(m.bx - 0.001) < 1e-9)
        #expect(Calibration.average([]) == nil)
    }
}

@Suite("Kalibrierung pro Tafel")
struct CalibrationBookTests {
    let model = DeviceProfile.from(config: GestureConfig(), vendorID: 0x04E8, productID: 0x20A6, name: "Samsung",
                                   calibration: Calibration(ax: 1.005, bx: 0, ay: 1.01, by: 0))

    @Test func unknownBoardUsesModelCalibration() {
        let book = CalibrationBook()
        let (cal, source) = book.calibration(for: board(), model: model)
        #expect(cal == model.calibration)
        #expect(source == .model(samples: 1))
    }

    @Test func noModelMeansUncalibrated() {
        let (cal, source) = CalibrationBook().calibration(for: board(), model: nil)
        #expect(cal == .identity)
        #expect(source == .none)
    }

    @Test func ownCalibrationWins() {
        var book = CalibrationBook()
        let own = Calibration(ax: 1.02, bx: 0.01, ay: 0.98, by: -0.01)
        book.store(own, for: board())
        #expect(book.calibration(for: board(), model: model) == (own, .board))
    }

    @Test func sameScreenOnOtherPortKeepsCalibration() {
        var book = CalibrationBook()
        let own = Calibration(ax: 1.02, bx: 0.01, ay: 0.98, by: -0.01)
        book.store(own, for: board(location: 0x0210_0000))
        #expect(book.calibration(for: board(location: 0x0110_0000), model: model) == (own, .board))
    }

    @Test func otherScreenDoesNotInherit() {
        var book = CalibrationBook()
        book.store(Calibration(ax: 1.02), for: board(serial: 1))
        let (cal, source) = book.calibration(for: board(serial: 2), model: model)
        #expect(source == .model(samples: 1))
        #expect(cal == model.calibration)
    }

    @Test func storingReplacesAndRemoveForgets() throws {
        var book = CalibrationBook()
        book.store(Calibration(ax: 1.02), for: board())
        book.store(Calibration(ax: 1.03), for: board())
        #expect(book.entries.count == 1)
        let decoded = try JSONDecoder().decode(CalibrationBook.self, from: JSONEncoder().encode(book))
        #expect(decoded == book)
        book.remove(board())
        #expect(book.calibration(for: board(), model: nil).1 == .none)
    }
}
