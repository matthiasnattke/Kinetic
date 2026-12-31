import Foundation
import IOKit
import IOKit.hid
import KineticCore

/// Findet das Touch-Display über IOHIDManager, übernimmt es exklusiv und liefert dekodierte Daten.
final class HIDTouchService {
    enum Status: Equatable {
        case searching
        case connected(name: String, exclusive: Bool, device: DeviceInfo)
        /// Text für die Anzeige; dazu der Grund ohne Gerätenamen fürs Protokoll
        case failed(String, SupportEvent.DisplayFailure)
    }

    /// Kennung des geöffneten Geräts – für Modellprofil und Tafel-Fingerabdruck.
    struct DeviceInfo: Equatable {
        var vendorID: Int
        var productID: Int
        var locationID: Int
    }

    struct Match {
        var vendorID: Int
        var productID: Int
    }

    var onStatus: ((Status) -> Void)?
    var onTouchReport: ((TouchReport) -> Void)?
    var onPenSample: ((PenSample) -> Void)?
    /// Reports anderer IDs (z. B. Maus-Ersatz 4), nur für die Diagnose
    var onOtherReport: ((UInt8) -> Void)?

    private let manager: IOHIDManager
    private let match: Match
    private var device: IOHIDDevice?
    private var buffer: UnsafeMutablePointer<UInt8>?
    private var bufferSize = 0
    private var touchLayout: TouchReportLayout?
    private var penLayout: PenReportLayout?

    init(match: Match = Match(vendorID: 0x04E8, productID: 0x20A6)) {
        self.match = match
        manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    deinit { stop() }

    private var running = false

    /// Gerät neu öffnen, z. B. nachdem die Eingabeüberwachung erlaubt wurde.
    func restart() {
        stop()
        start()
    }

    func start() {
        guard !running else { return }
        running = true
        let dict: [String: Any] = [
            kIOHIDVendorIDKey as String: match.vendorID,
            kIOHIDProductIDKey as String: match.productID,
        ]
        IOHIDManagerSetDeviceMatching(manager, dict as CFDictionary)
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { ctx, _, _, device in
            guard let ctx else { return }
            Unmanaged<HIDTouchService>.fromOpaque(ctx).takeUnretainedValue().attach(device)
        }, ctx)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { ctx, _, _, device in
            guard let ctx else { return }
            Unmanaged<HIDTouchService>.fromOpaque(ctx).takeUnretainedValue().detach(device)
        }, ctx)
        // Gemeinsame Modi: auch während macOS eine Maustaste verfolgt (Auswahlfelder, Schalter, Menüs
        // in Kinetics eigenen Fenstern) müssen Berührungen ankommen – sonst fehlt das Loslassen
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let r = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        Diag.log.notice("HID-Manager öffnen: \(r == kIOReturnSuccess ? "ok" : String(format: "Fehler 0x%08X", r), privacy: .public) · Eingabeüberwachung: \(IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted ? "erlaubt" : "fehlt", privacy: .public)")
        if r != kIOReturnSuccess {
            let code = String(format: "0x%08X", r)
            onStatus?(.failed(String(localized: "HID-Zugriff verweigert (\(code)) – Eingabeüberwachung erlauben"), .access(code: code)))
        } else {
            onStatus?(.searching)
        }
    }

    func stop() {
        guard running else { return }
        running = false
        if let device { close(device) }
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    // MARK: - Gerät

    private func attach(_ dev: IOHIDDevice) {
        Diag.log.notice("Gerät gefunden (bereits verbunden: \(self.device != nil, privacy: .public))")
        guard device == nil else { return }
        let name = IOHIDDeviceGetProperty(dev, kIOHIDProductKey as CFString) as? String ?? "Touch-Display"
        guard let raw = IOHIDDeviceGetProperty(dev, kIOHIDReportDescriptorKey as CFString) as? Data,
              let descriptor = try? HIDDescriptor(bytes: [UInt8](raw)),
              let layout = TouchReportLayout(descriptor: descriptor) else {
            Diag.log.error("Touch-Format nicht erkannt")
            onStatus?(.failed(String(localized: "\(name): Touch-Format nicht erkannt"), .unknownFormat))
            return
        }

        // Exklusiv öffnen, damit macOS das Display nicht zusätzlich als Maus benutzt
        var exclusive = true
        var r = IOHIDDeviceOpen(dev, IOOptionBits(kIOHIDOptionsTypeSeizeDevice))
        if r != kIOReturnSuccess {
            exclusive = false
            r = IOHIDDeviceOpen(dev, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        Diag.log.notice("Gerät öffnen: \(r == kIOReturnSuccess ? "ok" : String(format: "Fehler 0x%08X", r), privacy: .public) · exklusiv: \(exclusive, privacy: .public)")
        guard r == kIOReturnSuccess else {
            let code = String(format: "0x%08X", r)
            onStatus?(.failed(String(localized: "\(name) lässt sich nicht öffnen (\(code))"), .open(code: code)))
            return
        }

        // Multitouch-Modus einschalten (manche Displays starten im Maus-Modus)
        if let mode = DeviceModeReport(descriptor: descriptor) {
            var bytes = mode.bytes()
            let res = IOHIDDeviceSetReport(dev, kIOHIDReportTypeFeature, CFIndex(mode.reportID), &bytes, bytes.count)
            Diag.log.notice("Gerätemodus Multi-Input setzen: \(res == kIOReturnSuccess ? "ok" : String(format: "Fehler 0x%08X", res), privacy: .public)")
        }

        let maxSize = (IOHIDDeviceGetProperty(dev, kIOHIDMaxInputReportSizeKey as CFString) as? Int) ?? 1024
        bufferSize = max(maxSize, layout.reportLength + 1)
        buffer = .allocate(capacity: bufferSize)
        touchLayout = layout
        penLayout = PenReportLayout(descriptor: descriptor)
        device = dev

        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(dev, buffer!, bufferSize, { ctx, result, _, _, reportID, report, length in
            guard let ctx, result == kIOReturnSuccess else { return }
            let bytes = [UInt8](UnsafeBufferPointer(start: report, count: length))
            Unmanaged<HIDTouchService>.fromOpaque(ctx).takeUnretainedValue().handle(reportID: UInt8(truncatingIfNeeded: reportID), bytes: bytes)
        }, ctx)
        Diag.log.notice("Verbunden: \(name, privacy: .public) · exklusiv: \(exclusive, privacy: .public) · Finger-Slots: \(layout.slots.count, privacy: .public) · Report \(layout.reportLength + 1, privacy: .public) Byte · Stift: \(self.penLayout != nil, privacy: .public)")
        func intProp(_ key: String) -> Int { (IOHIDDeviceGetProperty(dev, key as CFString) as? Int) ?? 0 }
        let info = DeviceInfo(vendorID: intProp(kIOHIDVendorIDKey), productID: intProp(kIOHIDProductIDKey),
                              locationID: intProp(kIOHIDLocationIDKey))
        onStatus?(.connected(name: name, exclusive: exclusive, device: info))
    }

    private func detach(_ dev: IOHIDDevice) {
        guard dev == device else { return }
        close(dev)
        onStatus?(.searching)
    }

    private func close(_ dev: IOHIDDevice) {
        IOHIDDeviceRegisterInputReportCallback(dev, buffer ?? .allocate(capacity: 1), 0, nil, nil)
        IOHIDDeviceClose(dev, IOOptionBits(kIOHIDOptionsTypeNone))
        buffer?.deallocate()
        buffer = nil
        device = nil
    }

    // MARK: - Reports

    private var loggedFirstReport = false

    private func handle(reportID: UInt8, bytes: [UInt8]) {
        if !loggedFirstReport {
            loggedFirstReport = true
            Diag.log.notice("Erster Report: ID \(reportID, privacy: .public), \(bytes.count, privacy: .public) Byte, beginnt mit \(bytes.prefix(12).map { String(format: "%02X", $0) }.joined(separator: " "), privacy: .public)")
        }
        if let pen = penLayout, reportID == pen.reportID {
            Diag.log.debug("Stift-Report \(bytes.map { String(format: "%02X", $0) }.joined(separator: " "), privacy: .public)")
        }
        // Je nach macOS-Version steht die Report-ID im Puffer oder nicht – vereinheitlichen
        func withID(_ len: Int) -> [UInt8] {
            bytes.count == len ? [reportID] + bytes : bytes
        }
        if let touch = touchLayout, reportID == touch.reportID {
            if let r = touch.decode(withID(touch.reportLength)) { onTouchReport?(r) }
        } else if let pen = penLayout, reportID == pen.reportID {
            if let s = pen.decode(withID(pen.reportLength)) { onPenSample?(s) }
            onOtherReport?(reportID)
        } else {
            onOtherReport?(reportID)
        }
    }
}
