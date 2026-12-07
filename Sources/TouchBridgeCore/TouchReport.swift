// Dekodiert Multitouch-Reports eines HID-Digitizers (Windows-Precision-Touch-kompatibel).

public struct TouchContact: Equatable, Sendable {
    public var id: Int
    public var tip: Bool
    /// 0…1, links → rechts
    public var x: Double
    /// 0…1, oben → unten
    public var y: Double
    /// 0…1 relativ zur Bildschirmbreite bzw. -höhe, falls das Gerät es liefert
    public var width: Double?
    public var height: Double?
    /// 0…1, falls das Gerät Druck liefert
    public var pressure: Double?
    public var confidence: Bool?

    public init(id: Int, tip: Bool, x: Double, y: Double, width: Double? = nil, height: Double? = nil, pressure: Double? = nil, confidence: Bool? = nil) {
        self.id = id
        self.tip = tip
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.pressure = pressure
        self.confidence = confidence
    }
}

/// Ein dekodierter Report – bei Geräten im „Hybrid“-Modus nur ein Teil eines Frames.
public struct TouchReport: Equatable, Sendable {
    public var contacts: [TouchContact]
    /// Anzahl Kontakte im ganzen Frame; 0 in Folge-Reports eines Hybrid-Frames; nil, wenn das Gerät sie nicht meldet.
    public var contactCount: Int?
}

/// Lage eines Finger-Slots innerhalb des Reports.
public struct ContactSlotLayout: Sendable {
    public let tip: HIDField
    public let x: HIDField
    public let y: HIDField
    public let contactID: HIDField?
    public let width: HIDField?
    public let height: HIDField?
    public let pressure: HIDField?
    public let confidence: HIDField?
}

public struct TouchReportLayout: Sendable {
    public let reportID: UInt8
    public let usesReportIDs: Bool
    public let reportLength: Int
    public let slots: [ContactSlotLayout]
    public let contactCount: HIDField?

    /// Sucht im Descriptor die Touchscreen-Application-Collection mit ihren Finger-Slots.
    public init?(descriptor: HIDDescriptor) {
        let candidates = descriptor.fields.filter {
            $0.kind == .input && $0.applicationCollection?.usage == .digitizerTouchScreen
        }
        guard let reportID = candidates.first?.reportID else { return nil }
        let inReport = candidates.filter { $0.reportID == reportID }

        // Finger-Collections in Reihenfolge ihres Auftretens
        var order: [Int] = []
        var byFinger: [Int: [HIDField]] = [:]
        for f in inReport {
            guard let finger = f.collections.last(where: { $0.usage == .digitizerFinger }) else { continue }
            if byFinger[finger.index] == nil { order.append(finger.index) }
            byFinger[finger.index, default: []].append(f)
        }

        var slots: [ContactSlotLayout] = []
        for idx in order {
            let fs = byFinger[idx] ?? []
            func find(_ u: HIDUsage) -> HIDField? { fs.first { $0.usage == u && !$0.isConstant } }
            guard let tip = find(.tipSwitch), let x = find(.genericX), let y = find(.genericY) else { continue }
            slots.append(ContactSlotLayout(
                tip: tip, x: x, y: y,
                contactID: find(.contactID),
                width: find(.width), height: find(.height),
                pressure: find(.tipPressure),
                confidence: find(.confidence)
            ))
        }
        guard !slots.isEmpty else { return nil }

        self.reportID = reportID
        self.usesReportIDs = descriptor.usesReportIDs
        self.reportLength = descriptor.reportLength(kind: .input, reportID: reportID)
        self.slots = slots
        self.contactCount = inReport.first { $0.usage == .contactCount && !$0.isConstant }
    }

    /// Prüft die Report-ID und gibt die Nutzdaten ohne ID-Byte zurück.
    public func payload(of report: [UInt8]) -> ArraySlice<UInt8>? {
        if usesReportIDs {
            guard report.first == reportID else { return nil }
            return report.dropFirst()
        }
        return report[...]
    }

    public func decode(_ report: [UInt8]) -> TouchReport? {
        guard let data = payload(of: report), data.count >= reportLength else { return nil }
        var contacts: [TouchContact] = []
        for (n, slot) in slots.enumerated() {
            guard let tip = slot.tip.value(in: data),
                  let x = slot.x.normalized(in: data),
                  let y = slot.y.normalized(in: data) else { continue }
            contacts.append(TouchContact(
                id: slot.contactID?.value(in: data).map(Int.init) ?? n,
                tip: tip != 0,
                x: x, y: y,
                width: slot.width?.normalized(in: data),
                height: slot.height?.normalized(in: data),
                pressure: slot.pressure?.normalized(in: data),
                confidence: slot.confidence?.value(in: data).map { $0 != 0 }
            ))
        }
        return TouchReport(contacts: contacts, contactCount: contactCount?.value(in: data).map(Int.init))
    }

    /// Baut einen Report aus Kontakten – für Tests und zum Abspielen von Aufzeichnungen.
    public func encode(_ contacts: [TouchContact], contactCount count: Int?) -> [UInt8] {
        var data = [UInt8](repeating: 0, count: reportLength)
        func put(_ field: HIDField?, _ value: Int32) {
            guard let field else { return }
            BitReader.write(UInt32(bitPattern: value), into: &data, bitOffset: field.bitOffset, bitSize: field.bitSize)
        }
        func put(_ field: HIDField?, normalized v: Double?) {
            guard let field, let v else { return }
            let raw = Double(field.logicalMin) + v * Double(field.logicalMax - field.logicalMin)
            put(field, Int32(raw.rounded()))
        }
        for (slot, c) in zip(slots, contacts) {
            put(slot.tip, c.tip ? 1 : 0)
            put(slot.contactID, Int32(c.id))
            put(slot.x, normalized: c.x)
            put(slot.y, normalized: c.y)
            put(slot.width, normalized: c.width)
            put(slot.height, normalized: c.height)
            put(slot.pressure, normalized: c.pressure)
            if let conf = c.confidence { put(slot.confidence, conf ? 1 : 0) }
        }
        if let count { put(contactCount, Int32(count)) }
        return usesReportIDs ? [reportID] + data : data
    }
}

/// Setzt Hybrid-Reports zu vollständigen Frames zusammen und erkennt verschwundene Kontakte.
public struct FrameAssembler: Sendable {
    private var expected = 0
    private var collected: [TouchContact] = []
    private var lastActiveIDs: Set<Int> = []

    public init() {}

    /// Liefert die Kontakte, die im Frame aufliegen (tip == true), sobald ein Frame vollständig ist.
    public mutating func ingest(_ report: TouchReport) -> [TouchContact]? {
        if let count = report.contactCount {
            if count > 0 {
                expected = count
                collected = []
            } else if expected == 0 {
                // Folge-Report ohne begonnenen Frame. Bei count 0 ohne Rest heißt das:
                // alle Finger weg.
                if collected.isEmpty, !lastActiveIDs.isEmpty, report.contacts.allSatisfy({ !$0.tip }) {
                    lastActiveIDs = []
                    return []
                }
                return nil
            }
            let take = min(expected - collected.count, report.contacts.count)
            collected.append(contentsOf: report.contacts.prefix(take))
            guard collected.count >= expected else { return nil }
            let frame = collected
            expected = 0
            collected = []
            return finish(frame)
        }
        // Gerät ohne Contact Count: jeder Report ist ein vollständiger Frame
        return finish(report.contacts)
    }

    private mutating func finish(_ contacts: [TouchContact]) -> [TouchContact] {
        var seen = Set<Int>()
        let active = contacts.filter { c in
            guard c.tip, !seen.contains(c.id) else { return false }
            seen.insert(c.id)
            return true
        }
        lastActiveIDs = Set(active.map(\.id))
        return active
    }
}

/// Einzelner Stift (Report „Pen“), falls das Gerät ihn meldet.
public struct PenSample: Equatable, Sendable {
    public var tip: Bool
    public var inRange: Bool
    public var x: Double
    public var y: Double
    public var pressure: Double?
    public var barrel: Bool
    public var eraser: Bool
}

public struct PenReportLayout: Sendable {
    public let reportID: UInt8
    public let usesReportIDs: Bool
    public let reportLength: Int
    let tip: HIDField
    let inRange: HIDField?
    let x: HIDField
    let y: HIDField
    let pressure: HIDField?
    let barrel: HIDField?
    let eraser: HIDField?

    public init?(descriptor: HIDDescriptor) {
        let fs = descriptor.fields.filter {
            $0.kind == .input && $0.applicationCollection?.usage == .digitizerPen && !$0.isConstant
        }
        guard let id = fs.first?.reportID else { return nil }
        let inReport = fs.filter { $0.reportID == id }
        func find(_ u: HIDUsage) -> HIDField? { inReport.first { $0.usage == u } }
        guard let tip = find(.tipSwitch), let x = find(.genericX), let y = find(.genericY) else { return nil }
        reportID = id
        usesReportIDs = descriptor.usesReportIDs
        reportLength = descriptor.reportLength(kind: .input, reportID: id)
        self.tip = tip
        self.x = x
        self.y = y
        inRange = find(.inRange)
        pressure = find(.tipPressure)
        barrel = find(.barrelSwitch)
        eraser = find(.eraser)
    }

    public func decode(_ report: [UInt8]) -> PenSample? {
        let data: ArraySlice<UInt8>
        if usesReportIDs {
            guard report.first == reportID else { return nil }
            data = report.dropFirst()
        } else {
            data = report[...]
        }
        guard data.count >= reportLength,
              let t = tip.value(in: data),
              let px = x.normalized(in: data),
              let py = y.normalized(in: data) else { return nil }
        return PenSample(
            tip: t != 0,
            inRange: inRange?.value(in: data).map { $0 != 0 } ?? (t != 0),
            x: px, y: py,
            pressure: pressure?.normalized(in: data),
            barrel: barrel?.value(in: data).map { $0 != 0 } ?? false,
            eraser: eraser?.value(in: data).map { $0 != 0 } ?? false
        )
    }
}

/// Feature-Report „Device Mode“: 0 = Maus, 1 = Single-Input, 2 = Multi-Input.
public struct DeviceModeReport: Sendable {
    public let reportID: UInt8
    let mode: HIDField
    let identifier: HIDField?
    let length: Int

    public init?(descriptor: HIDDescriptor) {
        guard let mode = descriptor.fields.first(where: { $0.kind == .feature && $0.usage == .deviceMode }) else { return nil }
        reportID = mode.reportID
        self.mode = mode
        identifier = descriptor.fields.first { $0.kind == .feature && $0.reportID == mode.reportID && $0.usage == .deviceIdentifier }
        length = descriptor.reportLength(kind: .feature, reportID: mode.reportID)
    }

    /// Bytes inklusive Report-ID für IOHIDDeviceSetReport.
    public func bytes(mode value: Int32 = 2, identifier id: Int32 = 0) -> [UInt8] {
        var data = [UInt8](repeating: 0, count: length)
        BitReader.write(UInt32(value), into: &data, bitOffset: mode.bitOffset, bitSize: mode.bitSize)
        if let identifier {
            BitReader.write(UInt32(id), into: &data, bitOffset: identifier.bitOffset, bitSize: identifier.bitSize)
        }
        return [reportID] + data
    }
}

/// Macht aus Stift-Reports Zeichen-Ereignisse (mit Schweben, falls das Gerät „In Range“ meldet).
public struct PenTracker: Sendable {
    private var isDown = false
    private var last: Point?

    public init() {}

    public mutating func process(_ s: PenSample) -> [GestureOutput] {
        let p = Point(s.x, s.y)
        defer { last = p }
        switch (s.tip, isDown) {
        case (true, false):
            isDown = true
            return [.move(p), .down(p, clickCount: 1, pressure: s.pressure ?? 1)]
        case (true, true):
            return p == last ? [] : [.drag(p, pressure: s.pressure ?? 1)]
        case (false, true):
            isDown = false
            return [.up(p, clickCount: 1)]
        case (false, false):
            return s.inRange && p != last ? [.move(p)] : []
        }
    }
}
