import Foundation
import IOKit
import IOKit.hid
import TouchBridgeCore

/// Findet das Touch-Display über IOHIDManager, übernimmt es exklusiv und liefert dekodierte Daten.
final class HIDTouchService {
    enum Status: Equatable {
        case searching
        case connected(name: String, exclusive: Bool)
        case failed(String)
    }

    struct Match {
        var vendorID: Int
        var productID: Int
    }

    var onStatus: ((Status) -> Void)?
    var onTouchReport: ((TouchReport) -> Void)?
    var onPenSample: ((PenSample) -> Void)?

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

    func start() {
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
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        let r = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        if r != kIOReturnSuccess {
            onStatus?(.failed("HID-Zugriff verweigert (\(String(format: "0x%08X", r))) – Eingabeüberwachung erlauben"))
        } else {
            onStatus?(.searching)
        }
    }

    func stop() {
        if let device { close(device) }
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    // MARK: - Gerät

    private func attach(_ dev: IOHIDDevice) {
        guard device == nil else { return }
        let name = IOHIDDeviceGetProperty(dev, kIOHIDProductKey as CFString) as? String ?? "Touch-Display"
        guard let raw = IOHIDDeviceGetProperty(dev, kIOHIDReportDescriptorKey as CFString) as? Data,
              let descriptor = try? HIDDescriptor(bytes: [UInt8](raw)),
              let layout = TouchReportLayout(descriptor: descriptor) else {
            onStatus?(.failed("\(name): Touch-Format nicht erkannt"))
            return
        }

        // Exklusiv öffnen, damit macOS das Display nicht zusätzlich als Maus benutzt
        var exclusive = true
        var r = IOHIDDeviceOpen(dev, IOOptionBits(kIOHIDOptionsTypeSeizeDevice))
        if r != kIOReturnSuccess {
            exclusive = false
            r = IOHIDDeviceOpen(dev, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        guard r == kIOReturnSuccess else {
            onStatus?(.failed("\(name) lässt sich nicht öffnen (\(String(format: "0x%08X", r)))"))
            return
        }

        // Multitouch-Modus einschalten (manche Displays starten im Maus-Modus)
        if let mode = DeviceModeReport(descriptor: descriptor) {
            var bytes = mode.bytes()
            _ = IOHIDDeviceSetReport(dev, kIOHIDReportTypeFeature, CFIndex(mode.reportID), &bytes, bytes.count)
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
        onStatus?(.connected(name: name, exclusive: exclusive))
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

    private func handle(reportID: UInt8, bytes: [UInt8]) {
        // Je nach macOS-Version steht die Report-ID im Puffer oder nicht – vereinheitlichen
        func withID(_ len: Int) -> [UInt8] {
            bytes.count == len ? [reportID] + bytes : bytes
        }
        if let touch = touchLayout, reportID == touch.reportID {
            if let r = touch.decode(withID(touch.reportLength)) { onTouchReport?(r) }
        } else if let pen = penLayout, reportID == pen.reportID {
            if let s = pen.decode(withID(pen.reportLength)) { onPenSample?(s) }
        }
    }
}
