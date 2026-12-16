import AppKit

@main
struct ScrollTests {
    static func main() {
        for inverted in [false, true] {
            var mode = ScrollMode()
            func check(_ units: CGScrollEventUnit, natural: Bool, momentum: Bool = false) {
                let event = CGEvent(scrollWheelEvent2Source: nil, units: units, wheelCount: 2,
                                    wheel1: 3, wheel2: -2, wheel3: 0)!
                event.setIntegerValueField(CGEventField(rawValue: 137)!, value: inverted ? 1 : 0)
                if momentum { event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: 2) }
                let fields: [CGEventField] = [.scrollWheelEventDeltaAxis1, .scrollWheelEventDeltaAxis2,
                    .scrollWheelEventPointDeltaAxis1, .scrollWheelEventPointDeltaAxis2,
                    .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis2]
                let before = fields.map { event.getIntegerValueField($0) }
                mode.apply(to: event)
                precondition(NSEvent(cgEvent: event)!.isDirectionInvertedFromDevice == natural)
                for (field, delta) in zip(fields, before) {
                    precondition(event.getIntegerValueField(field) == (natural == inverted ? delta : -delta))
                }
                precondition(mode.natural == (momentum ? false : natural))
            }

            check(.pixel, natural: true)
            check(.line, natural: false)
            check(.pixel, natural: true, momentum: true)
            check(.pixel, natural: true)
            mode.toggle(from: true)
            check(.pixel, natural: false)
            check(.line, natural: false)
            check(.pixel, natural: true)
        }
    }
}
