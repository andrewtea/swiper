import AppKit

struct ScrollMode {
    private var lastTrackpad: Bool?
    private var gestureNatural = true
    private(set) var natural: Bool?

    mutating func toggle(from current: Bool) {
        natural = lastTrackpad == nil && natural != nil ? nil : !current
        if lastTrackpad == true { gestureNatural = !current }
    }

    mutating func use(trackpad: Bool) -> Bool {
        let target = lastTrackpad == nil || lastTrackpad == trackpad ? (natural ?? trackpad) : trackpad
        lastTrackpad = trackpad
        natural = target
        return target
    }

    mutating func apply(to event: CGEvent) {
        guard let scroll = NSEvent(cgEvent: event), !scroll.phase.contains(.mayBegin) else { return }
        let target: Bool
        if !scroll.momentumPhase.isEmpty || scroll.phase.contains(.ended) || scroll.phase.contains(.cancelled) {
            // A gesture can finish after the first wheel tick. Don't switch back.
            target = gestureNatural
        } else {
            let trackpad = scroll.hasPreciseScrollingDeltas
            target = use(trackpad: trackpad)
            if trackpad { gestureNatural = target }
        }

        // The system already applied its direction to this event, even on the first tick.
        guard scroll.isDirectionInvertedFromDevice != target else { return }
        // Writing line deltas recalculates both finer units. Save them before writing.
        let fields: [CGEventField] = [.scrollWheelEventDeltaAxis1, .scrollWheelEventDeltaAxis2,
                                     .scrollWheelEventPointDeltaAxis1, .scrollWheelEventPointDeltaAxis2,
                                     .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis2]
        let deltas = fields.map { event.getIntegerValueField($0) }
        for (field, delta) in zip(fields, deltas) {
            event.setIntegerValueField(field, value: -delta)
        }
        // Quartz has no public name for NSEvent.isDirectionInvertedFromDevice.
        event.setIntegerValueField(CGEventField(rawValue: 137)!, value: target ? 1 : 0)
    }
}
