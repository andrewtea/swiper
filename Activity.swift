import AppKit
import IOKit

struct Activity {
    // Quartz type 29 carries gestures, 30 carries Dock controls (including Spaces).
    static let mask: CGEventMask = NSEvent.EventTypeMask([.mouseMoved, .leftMouseDragged,
        .rightMouseDragged, .otherMouseDragged, .gesture]).rawValue | (1 << 30)

    private var lastSender: Int64?
    private var lastSource: Bool?

    mutating func trackpad(for event: CGEvent, resolve: (Int64) -> Bool? = source) -> Bool? {
        // The sender is an IORegistry service ID, not the currently connected device list.
        let sender = event.getIntegerValueField(CGEventField(rawValue: 87)!)
        guard sender != 0 else { return nil }
        if lastSender != sender {
            lastSender = sender
            lastSource = resolve(sender)
        }
        guard let trackpad = lastSource else { return nil }
        return Self.isDeliberate(event, trackpad: trackpad) ? trackpad : nil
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
        let external = ["USB", "Bluetooth", "BluetoothLowEnergy"].contains(transport)
        let pad = product.contains("trackpad") || product.contains("touchpad")
        switch values["HIDPointerAccelerationType"] as? String {
        case "HIDTrackpadAcceleration" where external || transport == "SPI" || values["Built-In"] as? Bool == true:
            return true
        case "HIDMouseAcceleration" where external && !pad && values["Built-In"] as? Bool != true
            && values["PrimaryUsagePage"] as? Int == 1 && values["PrimaryUsage"] as? Int == 2
            && values["Digitizer"] == nil:
            return false
        default:
            return nil
        }
    }

    private static func isDeliberate(_ event: CGEvent, trackpad: Bool) -> Bool {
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
            return event.getIntegerValueField(.mouseEventDeltaX) != 0 || event.getIntegerValueField(.mouseEventDeltaY) != 0
        }
    }
}
