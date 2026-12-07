import AppKit
import Darwin
import IOKit.hid
import KineticCore

/// Liest die SpaceMouse – über den 3Dconnexion-Treiber, wenn er installiert ist, sonst direkt per HID.
/// Mit Treiber meldet Kinetic sich nur an, solange es die SpaceMouse auch nutzen soll; so bleibt sie
/// in 3D-Programmen beim Treiber.
@MainActor
final class SpaceMouseService {
    enum Source: Equatable {
        case none
        case driver
        case direct
    }

    var onState: ((SpaceMouseState) -> Void)?
    var onConnection: ((_ source: Source, _ deviceName: String?) -> Void)?

    private(set) var source = Source.none
    private var state = SpaceMouseState()
    private var active = false

    /// In der Sandbox (App-Store-Version) darf Kinetic das Treiber-Framework nicht nutzen
    static var sandboxed: Bool { ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil }

    func start() {
        if !Self.sandboxed, ConnexionDriver.shared.load() {
            source = .driver
            ConnexionDriver.shared.onState = { [weak self] axes, buttons in
                self?.receive(axes: axes, buttons: buttons)
            }
            ConnexionDriver.shared.onDevice = { connected in
                // Nur fürs Protokoll: Der Treiber meldet „Gerät da“ auch ohne angeschlossene SpaceMouse.
                Diag.log.notice("3Dconnexion: Gerät \(connected ? "da" : "weg", privacy: .public)")
            }
            // Ob wirklich eine SpaceMouse steckt, zeigt das HID-Gerät – Eingaben liest hier der Treiber.
            startDirect(readInput: false)
            Diag.log.notice("SpaceMouse: über den 3Dconnexion-Treiber")
        } else {
            source = .direct
            startDirect(readInput: true)
            Diag.log.notice("SpaceMouse: direkt per HID")
        }
        onConnection?(source, nil)
    }

    /// Soll Kinetic die SpaceMouse gerade nutzen? (nein in 3D-Programmen oder wenn ausgeschaltet)
    func setActive(_ on: Bool) {
        guard on != active else { return }
        active = on
        if source == .driver {
            if on { ConnexionDriver.shared.register() } else { ConnexionDriver.shared.unregister() }
        }
        if !on {
            state = SpaceMouseState()
            onState?(state)
        }
    }

    private func receive(axes: [Int], buttons: UInt32) {
        Diag.log.debug("SpaceMouse-Daten: \(axes, privacy: .public) Tasten \(buttons, privacy: .public) aktiv \(self.active, privacy: .public)")
        guard active else { return }
        state.axes = axes
        state.buttons = buttons
        onState?(state)
    }

    // MARK: - Direkt per HID

    private var manager: IOHIDManager?
    private var devices = 0

    /// Beobachtet angeschlossene SpaceMäuse (HID „Multi-Axis Controller“); mit readInput auch ihre Eingaben.
    private func startDirect(readInput: Bool) {
        let m = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let match: [String: Any] = [
            kIOHIDDeviceUsagePageKey as String: kHIDPage_GenericDesktop,
            kIOHIDDeviceUsageKey as String: kHIDUsage_GD_MultiAxisController,
        ]
        IOHIDManagerSetDeviceMatching(m, match as CFDictionary)
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(m, { ctx, _, _, device in
            guard let ctx else { return }
            let name = IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String ?? "SpaceMouse"
            MainActor.assumeIsolated {
                let s = Unmanaged<SpaceMouseService>.fromOpaque(ctx).takeUnretainedValue()
                s.devices += 1
                Diag.log.notice("SpaceMouse gefunden: \(name, privacy: .public)")
                s.onConnection?(s.source, name)
            }
        }, ctx)
        IOHIDManagerRegisterDeviceRemovalCallback(m, { ctx, _, _, _ in
            guard let ctx else { return }
            MainActor.assumeIsolated {
                let s = Unmanaged<SpaceMouseService>.fromOpaque(ctx).takeUnretainedValue()
                s.devices = max(0, s.devices - 1)
                if s.devices == 0 { s.onConnection?(s.source, nil) }
            }
        }, ctx)
        if readInput { IOHIDManagerRegisterInputValueCallback(m, { ctx, _, _, value in
            guard let ctx else { return }
            let element = IOHIDValueGetElement(value)
            let page = IOHIDElementGetUsagePage(element)
            let usage = IOHIDElementGetUsage(element)
            let v = IOHIDValueGetIntegerValue(value)
            MainActor.assumeIsolated {
                Unmanaged<SpaceMouseService>.fromOpaque(ctx).takeUnretainedValue().direct(page: page, usage: usage, value: v)
            }
        }, ctx) }
        IOHIDManagerScheduleWithRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let r = IOHIDManagerOpen(m, IOOptionBits(kIOHIDOptionsTypeNone))
        if r != kIOReturnSuccess {
            Diag.log.error("SpaceMouse: HID öffnen fehlgeschlagen \(String(format: "0x%08X", r), privacy: .public)")
        }
        manager = m
    }

    private func direct(page: UInt32, usage: UInt32, value: Int) {
        guard active else { return }
        if page == UInt32(kHIDPage_GenericDesktop), (UInt32(kHIDUsage_GD_X)...UInt32(kHIDUsage_GD_Rz)).contains(usage) {
            state.axes[Int(usage - UInt32(kHIDUsage_GD_X))] = value
        } else if page == UInt32(kHIDPage_Button), usage >= 1, usage <= 32 {
            let bit = UInt32(1) << (usage - 1)
            if value != 0 { state.buttons |= bit } else { state.buttons &= ~bit }
        } else {
            return
        }
        onState?(state)
    }
}

// MARK: - 3Dconnexion-Treiber

/// Bindet das Client-Framework des 3Dconnexion-Treibers zur Laufzeit ein – Kinetic hängt nicht davon ab.
@MainActor
final class ConnexionDriver {
    static let shared = ConnexionDriver()

    var onState: (([Int], UInt32) -> Void)?
    var onDevice: ((Bool) -> Void)?

    private typealias MessageHandler = @convention(c) (UInt32, UInt32, UnsafeMutableRawPointer?) -> Void
    private typealias DeviceHandler = @convention(c) (UInt32) -> Void
    private typealias SetHandlers = @convention(c) (MessageHandler?, DeviceHandler?, DeviceHandler?, Bool) -> Int16
    private typealias Register = @convention(c) (UInt32, UnsafeMutablePointer<UInt8>?, UInt16, UInt32) -> UInt16
    private typealias Unregister = @convention(c) (UInt16) -> Void
    private typealias SetButtonMask = @convention(c) (UInt16, UInt32) -> Void

    private var register_: Register?
    private var unregister_: Unregister?
    private var setButtonMask: SetButtonMask?
    private var clientID: UInt16 = 0

    // Aus ConnexionClient.h
    private nonisolated static let wildcard: UInt32 = 0x2A2A_2A2A          // '****' – in allen Programmen
    private nonisolated static let modeTakeOver: UInt16 = 1
    private nonisolated static let maskAll: UInt32 = 0x3FFF
    private nonisolated static let maskAllButtons: UInt32 = 0xFFFF_FFFF
    private nonisolated static let msgDeviceState: UInt32 = 0x3364_5352    // '3dSR'
    private nonisolated static let cmdHandleButtons: UInt16 = 2
    private nonisolated static let cmdHandleAxis: UInt16 = 3

    /// Lädt das Framework und meldet die Handler an. false, wenn der Treiber nicht installiert ist.
    func load() -> Bool {
        let path = "/Library/Frameworks/3DconnexionClient.framework/3DconnexionClient"
        guard FileManager.default.fileExists(atPath: path) else { return false }
        guard let h = dlopen(path, RTLD_LAZY | RTLD_LOCAL) else {
            Diag.log.error("3Dconnexion-Framework nicht ladbar: \(String(cString: dlerror()), privacy: .public)")
            return false
        }
        func sym<T>(_ name: String, _: T.Type) -> T? {
            dlsym(h, name).map { unsafeBitCast($0, to: T.self) }
        }
        guard let set = sym("SetConnexionHandlers", SetHandlers.self),
              let reg = sym("RegisterConnexionClient", Register.self),
              let unreg = sym("UnregisterConnexionClient", Unregister.self) else { return false }
        register_ = reg
        unregister_ = unreg
        setButtonMask = sym("SetConnexionClientButtonMask", SetButtonMask.self)
        let r = set({ _, type, arg in
            ConnexionDriver.message(type: type, arg: arg)
        }, { _ in
            MainActor.assumeIsolated { ConnexionDriver.shared.onDevice?(true) }
        }, { _ in
            MainActor.assumeIsolated { ConnexionDriver.shared.onDevice?(false) }
        }, false)
        Diag.log.notice("3Dconnexion-Handler: \(r, privacy: .public)")
        return r == 0
    }

    func register() {
        guard clientID == 0, let reg = register_ else { return }
        // Name als Pascal-String: Länge, dann die Zeichen
        var name = [UInt8]("Kinetic".utf8)
        name.insert(UInt8(name.count), at: 0)
        clientID = name.withUnsafeMutableBufferPointer { reg(Self.wildcard, $0.baseAddress, Self.modeTakeOver, Self.maskAll) }
        if clientID != 0 { setButtonMask?(clientID, Self.maskAllButtons) }
        Diag.log.notice("3Dconnexion: angemeldet (Client \(self.clientID, privacy: .public))")
    }

    func unregister() {
        guard clientID != 0 else { return }
        unregister_?(clientID)
        Diag.log.notice("3Dconnexion: abgemeldet")
        clientID = 0
    }

    /// Aufbau von ConnexionDeviceState (gepackt auf 2 Byte): command @4, axis[6] @30, buttons @44
    private nonisolated static func message(type: UInt32, arg: UnsafeMutableRawPointer?) {
        guard type == msgDeviceState, let arg else { return }
        let command = arg.loadUnaligned(fromByteOffset: 4, as: UInt16.self)
        guard command == cmdHandleAxis || command == cmdHandleButtons else { return }
        let axes = (0..<6).map { Int(arg.loadUnaligned(fromByteOffset: 30 + 2 * $0, as: Int16.self)) }
        let buttons = arg.loadUnaligned(fromByteOffset: 44, as: UInt32.self)
        MainActor.assumeIsolated { ConnexionDriver.shared.onState?(axes, buttons) }
    }
}
