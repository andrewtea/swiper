import AppKit
import IOKit

struct Activity {
    // Quartz type 29 carries gestures, 30 carries Dock controls (including Spaces).
    static let mask: CGEventMask = NSEvent.EventTypeMask([.mouseMoved, .leftMouseDragged,
        .rightMouseDragged, .otherMouseDragged, .gesture]).rawValue | (1 << 30)

    private var lastSender: Int64?
    private var lastSource: Bool?
    private var lookupTime: UInt64 = 0
    private var motionStart: UInt64 = 0
    private var motion = CGPoint.zero

    mutating func trackpad(for event: CGEvent, resolve: (Int64) -> Bool? = source) -> Bool? {
        // The sender is an IORegistry service ID, not the currently connected device list.
        let sender = event.getIntegerValueField(CGEventField(rawValue: 87)!)
        guard sender != 0 else { return nil }
        if lastSender != sender || (lastSource == nil && event.timestamp &- lookupTime >= 2_000_000_000) {
            lastSender = sender
            lastSource = resolve(sender)
            lookupTime = event.timestamp
            motion = .zero
        }
        guard let trackpad = lastSource else { return nil }
        if event.type == .scrollWheel { return trackpad }
        return isDeliberate(event, trackpad: trackpad) ? trackpad : nil
    }

    private static func source(_ sender: Int64) -> Bool? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IORegistryEntryIDMatching(UInt64(bitPattern: sender)))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var properties: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &properties, nil, 0) == KERN_SUCCESS,
              let values = properties?.takeRetainedValue() as? [String: Any] else { return nil }
        return classify(values)
    }

    static func classify(_ values: [String: Any]) -> Bool? {
        guard let product = (values["Product"] as? String)?.lowercased(), !product.contains("virtual"),
              let transport = values["Transport"] as? String else { return nil }
        let external = ["USB", "Bluetooth", "BluetoothLowEnergy", "Bluetooth Low Energy"].contains(transport)
        let acceleration = values["HIDPointerAccelerationType"] as? String
        if acceleration == "HIDTrackpadAcceleration" {
            return external || transport == "SPI" || transport == "FIFO" || values["Built-In"] as? Bool == true ? true : nil
        }
        // DriverKit receivers can list a keyboard first and omit the acceleration property.
        guard external, acceleration == nil || acceleration == "HIDMouseAcceleration",
              !product.contains("trackpad"), !product.contains("touchpad"),
              values["Built-In"] as? Bool != true, values["Digitizer"] == nil else { return nil }
        let pairs = values["DeviceUsagePairs"] as? [[String: Int]] ?? []
        guard !pairs.contains(where: { $0["DeviceUsagePage"] == 13 }) else { return nil }
        let mouse = pairs.contains { $0["DeviceUsagePage"] == 1 && $0["DeviceUsage"] == 2 }
            || (values["PrimaryUsagePage"] as? Int == 1 && values["PrimaryUsage"] as? Int == 2)
        return mouse ? false : nil
    }

    private mutating func isDeliberate(_ event: CGEvent, trackpad: Bool) -> Bool {
        switch event.type.rawValue {
        case 29, 30:
            // Undocumented Quartz gesture fields: phase, HID subtype and progress.
            let phase = event.getIntegerValueField(CGEventField(rawValue: 132)!)
            guard trackpad, phase == 1 || phase == 2 else { return false }
            let subtype = event.getIntegerValueField(CGEventField(rawValue: 110)!)
            switch (event.type.rawValue, subtype) {
            case (29, 8): // Pinch
                return event.getDoubleValueField(CGEventField(rawValue: 113)!) != 0
            case (30, 23): // Horizontal Dock swipe
                return event.getIntegerValueField(CGEventField(rawValue: 123)!) == 1
                    && event.getDoubleValueField(CGEventField(rawValue: 124)!) != 0
            default:
                return false
            }
        default:
            guard [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged].contains(event.type) else { return false }
            // Require net travel within a quarter second so idle jitter doesn't add up.
            if motion == .zero || event.timestamp &- motionStart > 250_000_000 {
                motionStart = event.timestamp
                motion = .zero
            }
            motion.x += CGFloat(event.getIntegerValueField(.mouseEventDeltaX))
            motion.y += CGFloat(event.getIntegerValueField(.mouseEventDeltaY))
            guard abs(motion.x) + abs(motion.y) >= 8 else { return false }
            motion = .zero
            return true
        }
    }
}
