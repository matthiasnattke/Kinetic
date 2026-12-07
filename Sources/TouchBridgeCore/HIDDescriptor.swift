// Parser für USB-HID-Report-Descriptoren (HID 1.11, Abschnitt 6.2.2).
// Ergebnis ist eine flache Liste von Feldern mit Bit-Position je Report-ID.

public struct HIDUsage: Hashable, Sendable, CustomStringConvertible {
    public let page: UInt16
    public let id: UInt16

    public init(page: UInt16, id: UInt16) {
        self.page = page
        self.id = id
    }

    public var description: String { String(format: "%02X:%02X", page, id) }

    // Häufig gebrauchte Usages
    public static let genericX = HIDUsage(page: 0x01, id: 0x30)
    public static let genericY = HIDUsage(page: 0x01, id: 0x31)
    public static let digitizerPen = HIDUsage(page: 0x0D, id: 0x02)
    public static let digitizerTouchScreen = HIDUsage(page: 0x0D, id: 0x04)
    public static let digitizerConfiguration = HIDUsage(page: 0x0D, id: 0x0E)
    public static let digitizerStylus = HIDUsage(page: 0x0D, id: 0x20)
    public static let digitizerFinger = HIDUsage(page: 0x0D, id: 0x22)
    public static let tipPressure = HIDUsage(page: 0x0D, id: 0x30)
    public static let inRange = HIDUsage(page: 0x0D, id: 0x32)
    public static let tipSwitch = HIDUsage(page: 0x0D, id: 0x42)
    public static let barrelSwitch = HIDUsage(page: 0x0D, id: 0x44)
    public static let eraser = HIDUsage(page: 0x0D, id: 0x45)
    public static let confidence = HIDUsage(page: 0x0D, id: 0x47)
    public static let width = HIDUsage(page: 0x0D, id: 0x48)
    public static let height = HIDUsage(page: 0x0D, id: 0x49)
    public static let contactID = HIDUsage(page: 0x0D, id: 0x51)
    public static let deviceMode = HIDUsage(page: 0x0D, id: 0x52)
    public static let deviceIdentifier = HIDUsage(page: 0x0D, id: 0x53)
    public static let contactCount = HIDUsage(page: 0x0D, id: 0x54)
    public static let contactCountMaximum = HIDUsage(page: 0x0D, id: 0x55)
}

public enum HIDReportKind: Sendable, Hashable {
    case input, output, feature
}

public struct HIDCollection: Hashable, Sendable {
    /// Fortlaufende Nummer im Descriptor – unterscheidet gleichartige Collections (z. B. Finger 1, 2, 3 …).
    public let index: Int
    public let usage: HIDUsage?
    /// 0x00 physical, 0x01 application, 0x02 logical …
    public let type: UInt8
}

public struct HIDField: Sendable, Equatable {
    public let kind: HIDReportKind
    public let reportID: UInt8
    /// Bit-Position ab dem ersten Datenbyte (ohne Report-ID-Byte).
    public let bitOffset: Int
    public let bitSize: Int
    public let usage: HIDUsage?
    public let logicalMin: Int32
    public let logicalMax: Int32
    public let isConstant: Bool
    public let isVariable: Bool
    public let isRelative: Bool
    /// Collections von außen nach innen.
    public let collections: [HIDCollection]

    /// Liest den Rohwert aus einem Report (ohne Report-ID-Byte), vorzeichenrichtig.
    public func value(in data: ArraySlice<UInt8>) -> Int32? {
        guard let raw = BitReader.read(data, bitOffset: bitOffset, bitSize: bitSize) else { return nil }
        if logicalMin < 0, bitSize < 32 {
            let sign: UInt32 = 1 << UInt32(bitSize - 1)
            if raw & sign != 0 {
                return Int32(bitPattern: raw | ~((sign << 1) &- 1))
            }
        }
        return Int32(bitPattern: raw)
    }

    /// Wert auf 0…1 bezogen auf den logischen Bereich.
    public func normalized(in data: ArraySlice<UInt8>) -> Double? {
        guard let v = value(in: data), logicalMax > logicalMin else { return nil }
        let n = Double(v - logicalMin) / Double(logicalMax - logicalMin)
        return min(max(n, 0), 1)
    }

    public var applicationCollection: HIDCollection? {
        collections.first { $0.type == 0x01 }
    }
}

public struct HIDDescriptor: Sendable {
    public let fields: [HIDField]
    /// true, wenn der Descriptor Report-IDs verwendet (dann ist Byte 0 jedes Reports die ID).
    public let usesReportIDs: Bool

    public init(bytes: [UInt8]) throws {
        var parser = Parser()
        try parser.parse(bytes)
        fields = parser.fields
        usesReportIDs = parser.sawReportID
    }

    /// Länge eines Reports in Bytes (ohne Report-ID-Byte).
    public func reportLength(kind: HIDReportKind, reportID: UInt8) -> Int {
        let bits = fields
            .filter { $0.kind == kind && $0.reportID == reportID }
            .map { $0.bitOffset + $0.bitSize }
            .max() ?? 0
        return (bits + 7) / 8
    }

    public func reportIDs(kind: HIDReportKind) -> [UInt8] {
        Array(Set(fields.filter { $0.kind == kind }.map(\.reportID))).sorted()
    }

    public enum ParseError: Error, Equatable {
        case truncated(at: Int)
        case unbalancedCollection(at: Int)
        case popWithoutPush(at: Int)
    }

    private struct GlobalState {
        var usagePage: UInt16 = 0
        var logicalMin: Int32 = 0
        var logicalMaxSigned: Int32 = 0
        var logicalMaxUnsigned: UInt32 = 0
        var reportSize = 0
        var reportCount = 0
        var reportID: UInt8 = 0
    }

    private struct LocalState {
        var usages: [HIDUsage] = []
        var usageMin: HIDUsage?
        var usageMax: HIDUsage?

        func usage(at i: Int) -> HIDUsage? {
            if let lo = usageMin, let hi = usageMax, lo.page == hi.page, hi.id >= lo.id, usages.isEmpty {
                let id = min(Int(lo.id) + i, Int(hi.id))
                return HIDUsage(page: lo.page, id: UInt16(id))
            }
            if usages.isEmpty { return nil }
            return usages[min(i, usages.count - 1)]
        }
    }

    private struct Parser {
        var fields: [HIDField] = []
        var sawReportID = false
        var global = GlobalState()
        var globalStack: [GlobalState] = []
        var local = LocalState()
        var collections: [HIDCollection] = []
        var collectionCounter = 0
        var offsets: [Pair: Int] = [:]

        struct Pair: Hashable {
            let kind: HIDReportKind
            let id: UInt8
        }

        mutating func parse(_ bytes: [UInt8]) throws {
            var i = 0
            while i < bytes.count {
                let prefix = bytes[i]
                if prefix == 0xFE { // Long Item: überspringen
                    guard i + 2 < bytes.count else { throw ParseError.truncated(at: i) }
                    i += 3 + Int(bytes[i + 1])
                    continue
                }
                let sizeCode = Int(prefix & 0x03)
                let size = sizeCode == 3 ? 4 : sizeCode
                let type = (prefix >> 2) & 0x03
                let tag = prefix >> 4
                guard i + size < bytes.count else { throw ParseError.truncated(at: i) }
                var unsigned: UInt32 = 0
                for b in 0..<size {
                    unsigned |= UInt32(bytes[i + 1 + b]) << (8 * UInt32(b))
                }
                let signed: Int32 = {
                    switch size {
                    case 1: return Int32(Int8(bitPattern: UInt8(unsigned)))
                    case 2: return Int32(Int16(bitPattern: UInt16(unsigned)))
                    case 4: return Int32(bitPattern: unsigned)
                    default: return 0
                    }
                }()

                switch type {
                case 0: try main(tag: tag, data: unsigned, at: i)
                case 1: try globalItem(tag: tag, unsigned: unsigned, signed: signed, size: size, at: i)
                case 2: localItem(tag: tag, data: unsigned, size: size)
                default: break
                }
                i += 1 + size
            }
            if !collections.isEmpty { throw ParseError.unbalancedCollection(at: bytes.count) }
        }

        mutating func main(tag: UInt8, data: UInt32, at position: Int) throws {
            switch tag {
            case 0x8: addFields(.input, flags: data)
            case 0x9: addFields(.output, flags: data)
            case 0xB: addFields(.feature, flags: data)
            case 0xA:
                collections.append(HIDCollection(index: collectionCounter, usage: local.usage(at: 0), type: UInt8(truncatingIfNeeded: data)))
                collectionCounter += 1
            case 0xC:
                guard !collections.isEmpty else { throw ParseError.unbalancedCollection(at: position) }
                collections.removeLast()
            default:
                break // 0x00-Füllbytes am Ende u. ä.
            }
            local = LocalState()
        }

        mutating func addFields(_ kind: HIDReportKind, flags: UInt32) {
            let key = Pair(kind: kind, id: global.reportID)
            var offset = offsets[key] ?? 0
            let isConstant = flags & 0x01 != 0
            let isVariable = flags & 0x02 != 0
            let isRelative = flags & 0x04 != 0
            // Logical Maximum ist nur vorzeichenbehaftet, wenn auch das Minimum negativ ist
            // (viele Geräte schreiben z. B. 0x25 0xFF für 255).
            var lmin = global.logicalMin
            var lmax = lmin < 0 ? global.logicalMaxSigned : Int32(truncatingIfNeeded: Int64(global.logicalMaxUnsigned))
            if lmin > lmax { swap(&lmin, &lmax) }
            for n in 0..<global.reportCount {
                fields.append(HIDField(
                    kind: kind,
                    reportID: global.reportID,
                    bitOffset: offset,
                    bitSize: global.reportSize,
                    usage: isConstant ? nil : local.usage(at: n),
                    logicalMin: lmin,
                    logicalMax: lmax,
                    isConstant: isConstant,
                    isVariable: isVariable,
                    isRelative: isRelative,
                    collections: collections
                ))
                offset += global.reportSize
            }
            offsets[key] = offset
        }

        mutating func globalItem(tag: UInt8, unsigned: UInt32, signed: Int32, size: Int, at position: Int) throws {
            switch tag {
            case 0x0: global.usagePage = UInt16(truncatingIfNeeded: unsigned)
            case 0x1: global.logicalMin = signed
            case 0x2:
                global.logicalMaxSigned = signed
                global.logicalMaxUnsigned = unsigned
            case 0x7: global.reportSize = Int(unsigned)
            case 0x8:
                global.reportID = UInt8(truncatingIfNeeded: unsigned)
                sawReportID = true
            case 0x9: global.reportCount = Int(unsigned)
            case 0xA: globalStack.append(global)
            case 0xB:
                guard let top = globalStack.popLast() else { throw ParseError.popWithoutPush(at: position) }
                global = top
            default: break // Physical, Unit, Unit Exponent: für uns nicht nötig
            }
        }

        mutating func localItem(tag: UInt8, data: UInt32, size: Int) {
            let usage: HIDUsage = size == 4
                ? HIDUsage(page: UInt16(data >> 16), id: UInt16(data & 0xFFFF))
                : HIDUsage(page: global.usagePage, id: UInt16(truncatingIfNeeded: data))
            switch tag {
            case 0x0: local.usages.append(usage)
            case 0x1: local.usageMin = usage
            case 0x2: local.usageMax = usage
            default: break
            }
        }
    }
}

public enum BitReader {
    /// Liest bis zu 32 Bit, Little-Endian, niederwertigstes Bit zuerst (HID-Konvention).
    public static func read(_ data: ArraySlice<UInt8>, bitOffset: Int, bitSize: Int) -> UInt32? {
        guard bitSize > 0, bitSize <= 32 else { return nil }
        let start = data.startIndex
        guard (bitOffset + bitSize + 7) / 8 <= data.count else { return nil }
        var value: UInt64 = 0
        let firstByte = bitOffset / 8
        let lastByte = (bitOffset + bitSize - 1) / 8
        for (shift, b) in (firstByte...lastByte).enumerated() {
            value |= UInt64(data[start + b]) << UInt64(8 * shift)
        }
        value >>= UInt64(bitOffset % 8)
        value &= (UInt64(1) << UInt64(bitSize)) - 1
        return UInt32(value)
    }

    /// Gegenstück zu `read` – für Tests und die Wiedergabe aufgezeichneter Daten.
    public static func write(_ value: UInt32, into data: inout [UInt8], bitOffset: Int, bitSize: Int) {
        for bit in 0..<bitSize {
            let pos = bitOffset + bit
            let mask = UInt8(1 << (pos % 8))
            if value >> UInt32(bit) & 1 == 1 {
                data[pos / 8] |= mask
            } else {
                data[pos / 8] &= ~mask
            }
        }
    }
}

public extension HIDDescriptor {
    /// Liest einen Descriptor im Textformat von `upddutils diag` („0x05 0x0D …“, Kopfzeilen werden ignoriert).
    static func bytes(fromHexDump text: String) -> [UInt8] {
        text.split(whereSeparator: { $0.isWhitespace || $0 == "," })
            .compactMap { token -> UInt8? in
                guard token.hasPrefix("0x") || token.hasPrefix("0X") else { return nil }
                return UInt8(token.dropFirst(2), radix: 16)
            }
    }

    /// Entfernt Füllnullen am Ende eines Dumps (ein echter Descriptor endet mit End Collection 0xC0).
    static func trimmingPadding(_ bytes: [UInt8]) -> [UInt8] {
        var b = bytes
        while let last = b.last, last == 0x00 { b.removeLast() }
        return b
    }
}
