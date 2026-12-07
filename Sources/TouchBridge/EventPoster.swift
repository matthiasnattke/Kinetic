import CoreGraphics
import TouchBridgeCore

/// Erzeugt aus Gesten echte macOS-Ereignisse (CGEvent).
final class EventPoster {
    private let source = CGEventSource(stateID: .hidSystemState)
    private var scroll = ScrollAccumulator()
    private var buttonDown = false
    /// Radierer-Spitze ist „in der Nähe“: Maus-Ereignisse gehen als Tablett-Ereignisse dieser Spitze raus.
    private var eraserActive = false
    private static let tabletDeviceID: Int64 = 0x5442 // „TB“

    /// `asTablet`: Ereignisse als Grafiktablett-Stift kennzeichnen (Browser melden dann pointerType „pen“ mit Druck).
    func post(_ outputs: [GestureOutput], mapping: ScreenMapping, asTablet: Bool) {
        for o in outputs { post(o, mapping: mapping, asTablet: asTablet) }
    }

    private func post(_ o: GestureOutput, mapping: ScreenMapping, asTablet: Bool) {
        let asTablet = asTablet || eraserActive
        switch o {
        case let .move(p):
            mouse(buttonDown ? .leftMouseDragged : .mouseMoved, at: mapping.point(p))
        case let .down(p, count, pressure):
            buttonDown = true
            mouse(.leftMouseDown, at: mapping.point(p), clickCount: count, pressure: pressure, tablet: asTablet)
        case let .drag(p, pressure):
            mouse(.leftMouseDragged, at: mapping.point(p), pressure: pressure, tablet: asTablet)
        case let .up(p, count):
            buttonDown = false
            mouse(.leftMouseUp, at: mapping.point(p), clickCount: count, pressure: 0, tablet: asTablet)
        case let .rightClick(p):
            let pt = mapping.point(p)
            mouse(.rightMouseDown, at: pt, button: .right)
            mouse(.rightMouseUp, at: pt, button: .right)
        case let .scroll(dx, dy, phase):
            let d = mapping.scrollDelta(dx: dx, dy: dy)
            if phase == .began { scroll.reset() }
            let raw: Int64 = switch phase {
            case .began: 1
            case .changed: 2
            case .ended: 4
            }
            wheel(d, scrollPhase: raw, momentumPhase: 0)
        case let .magnify(m, phase):
            gesture(hidType: 8, phase: phase) { $0.setDoubleValueField(Self.field(113), value: m) }
        case let .rotate(degrees, phase):
            gesture(hidType: 5, phase: phase) { $0.setDoubleValueField(Self.field(114), value: degrees) }
        case let .eraser(entering, p):
            proximity(entering: entering, eraser: true, at: mapping.point(p))
            eraserActive = entering
        case let .momentum(dx, dy, phase):
            let d = mapping.scrollDelta(dx: dx, dy: dy)
            let raw: Int64 = switch phase {
            case .began: 1
            case .changed: 2
            case .ended: 3
            }
            wheel(d, scrollPhase: 0, momentumPhase: raw)
        }
    }

    private func mouse(_ type: CGEventType, at p: (x: Double, y: Double), button: CGMouseButton = .left,
                       clickCount: Int = 1, pressure: Double? = nil, tablet: Bool = false) {
        guard let ev = CGEvent(mouseEventSource: source, mouseType: type,
                               mouseCursorPosition: CGPoint(x: p.x, y: p.y), mouseButton: button) else { return }
        ev.setIntegerValueField(.mouseEventClickState, value: Int64(clickCount))
        if let pressure {
            ev.setDoubleValueField(.mouseEventPressure, value: pressure)
        }
        if tablet {
            ev.setIntegerValueField(.mouseEventSubtype, value: Int64(CGEventMouseSubtype.tabletPoint.rawValue))
            ev.setDoubleValueField(.tabletEventPointPressure, value: pressure ?? 1)
            ev.setIntegerValueField(.tabletEventDeviceID, value: Self.tabletDeviceID)
        }
        ev.post(tap: .cghidEventTap)
    }

    /// Tablett-Proximity: meldet, welche Spitze (Stift oder Radierer) gerade benutzt wird.
    /// Programme mit Tablett-Unterstützung (und Browser: PointerEvent mit Radierer-Taste) schalten damit um.
    private func proximity(entering: Bool, eraser: Bool, at p: (x: Double, y: Double)) {
        guard let ev = CGEvent(source: source) else { return }
        ev.type = .tabletProximity
        ev.location = CGPoint(x: p.x, y: p.y)
        ev.setIntegerValueField(.tabletProximityEventDeviceID, value: Self.tabletDeviceID)
        ev.setIntegerValueField(.tabletProximityEventSystemTabletID, value: 1)
        ev.setIntegerValueField(.tabletProximityEventPointerID, value: eraser ? 2 : 1)
        ev.setIntegerValueField(.tabletProximityEventPointerType, value: eraser ? 3 : 1) // 1 Stift, 3 Radierer
        ev.setIntegerValueField(.tabletProximityEventCapabilityMask, value: 0x0447) // ID, x, y, Tasten, Druck
        ev.setIntegerValueField(.tabletProximityEventEnterProximity, value: entering ? 1 : 0)
        ev.post(tap: .cghidEventTap)
    }

    /// Trackpad-Geste (Zoomen/Drehen). macOS bietet dafür keine öffentliche API; die Felder sind die
    /// des Fenstersystems: 55 = Ereignistyp (29 = Geste), 110 = HID-Gestentyp (8 = Zoom, 5 = Drehen),
    /// 132 = Phase (1 Beginn, 2 Änderung, 4 Ende), 113 = Zoomwert, 114 = Drehwinkel in Grad.
    private func gesture(hidType: Int64, phase: ScrollPhase, value: (CGEvent) -> Void) {
        guard let ev = CGEvent(source: source) else { return }
        ev.setIntegerValueField(Self.field(55), value: 29)
        ev.setIntegerValueField(Self.field(110), value: hidType)
        let raw: Int64 = switch phase {
        case .began: 1
        case .changed: 2
        case .ended: 4
        }
        ev.setIntegerValueField(Self.field(132), value: raw)
        value(ev)
        ev.post(tap: .cghidEventTap)
    }

    private static func field(_ raw: UInt32) -> CGEventField {
        unsafeBitCast(raw, to: CGEventField.self)
    }

    private func wheel(_ d: (x: Double, y: Double), scrollPhase: Int64, momentumPhase: Int64) {
        let px = scroll.take(d.x, d.y)
        guard let ev = CGEvent(scrollWheelEvent2Source: source, units: .pixel, wheelCount: 2,
                               wheel1: px.y, wheel2: px.x, wheel3: 0) else { return }
        ev.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        ev.setIntegerValueField(.scrollWheelEventScrollPhase, value: scrollPhase)
        ev.setIntegerValueField(.scrollWheelEventMomentumPhase, value: momentumPhase)
        ev.post(tap: .cghidEventTap)
    }
}
