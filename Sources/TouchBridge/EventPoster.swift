import CoreGraphics
import TouchBridgeCore

/// Erzeugt aus Gesten echte macOS-Ereignisse (CGEvent).
final class EventPoster {
    private let source = CGEventSource(stateID: .hidSystemState)
    private var scroll = ScrollAccumulator()
    private var buttonDown = false

    /// `asTablet`: Ereignisse als Grafiktablett-Stift kennzeichnen (Browser melden dann pointerType „pen“ mit Druck).
    func post(_ outputs: [GestureOutput], mapping: ScreenMapping, asTablet: Bool) {
        for o in outputs { post(o, mapping: mapping, asTablet: asTablet) }
    }

    private func post(_ o: GestureOutput, mapping: ScreenMapping, asTablet: Bool) {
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
        }
        ev.post(tap: .cghidEventTap)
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
