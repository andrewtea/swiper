import AppKit

@main
struct ScrollTests {
    static func checkActivity() {
        var activity = Activity()
        let mouse: [String: Any] = ["Product": "MX Master", "Transport": "BluetoothLowEnergy",
            "HIDPointerAccelerationType": "HIDMouseAcceleration", "PrimaryUsagePage": 1, "PrimaryUsage": 2]
        let pad: [String: Any] = ["Product": "Apple Internal Keyboard / Trackpad", "Transport": "SPI",
            "HIDPointerAccelerationType": "HIDTrackpadAcceleration"]
        var ambiguous = mouse
        ambiguous["Product"] = "USB Touchpad"
        let devices = [1: mouse, 2: pad, 3: ambiguous]
        func input(_ sender: Int64, type: Int64, fields: [UInt32: Double]) -> Bool? {
            let event = CGEvent(source: nil)!
            event.setIntegerValueField(CGEventField(rawValue: 55)!, value: type)
            event.setIntegerValueField(CGEventField(rawValue: 87)!, value: sender)
            for (key, value) in fields { event.setDoubleValueField(CGEventField(rawValue: key)!, value: value) }
            precondition(Activity.mask & (1 << type) != 0)
            return activity.trackpad(for: event) { devices[Int($0)].flatMap(Activity.classify) }
        }
        let move = [CGEventField.mouseEventDeltaY.rawValue: -4.0]
        precondition(input(1, type: 5, fields: move) == false)
        precondition(input(2, type: 5, fields: [:]) == nil)
        precondition(input(2, type: 29, fields: [:]) == nil)
        precondition(input(2, type: 5, fields: move) == true)
        for id: Int64 in [0, 3, 4] { precondition(input(id, type: 5, fields: move) == nil) }
        let pinch: [UInt32: Double] = [110: 8, 132: 2, 113: -0.03]
        precondition(input(1, type: 29, fields: pinch) == nil)
        precondition(input(2, type: 29, fields: pinch) == true)
        precondition(input(2, type: 29, fields: [110: 8, 132: 1]) == nil)
        var swipe: [UInt32: Double] = [110: 23, 132: 2, 123: 1, 124: 0.2]
        precondition(input(2, type: 30, fields: swipe) == true)
        swipe[132] = 4
        precondition(input(2, type: 30, fields: swipe) == nil)
    }

    static func main() {
        checkActivity()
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

            mode.toggle(from: false)
            precondition(mode.use(trackpad: false))
            check(.line, natural: true)
            precondition(mode.use(trackpad: true))
            check(.pixel, natural: true)
            precondition(!mode.use(trackpad: false))
            check(.pixel, natural: true, momentum: true)
            check(.line, natural: false)
            check(.pixel, natural: true)
            mode.toggle(from: true)
            precondition(!mode.use(trackpad: true))
            check(.pixel, natural: false)
            check(.line, natural: false)
            mode.toggle(from: false)
            for phase in [CGScrollPhase.mayBegin, .cancelled] {
                let rest = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1,
                                   wheel1: 0, wheel2: 0, wheel3: 0)!
                rest.setIntegerValueField(.scrollWheelEventScrollPhase, value: Int64(phase.rawValue))
                mode.apply(to: rest)
            }
            check(.line, natural: true)
            check(.pixel, natural: true)
        }
    }
}
