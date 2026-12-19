import AppKit

// The system setter updates the running window server as well as the preference.
private let setNaturalScrolling: (@convention(c) (Int) -> Void)? = {
    guard let framework = dlopen("/System/Library/PrivateFrameworks/PreferencePanesSupport.framework/PreferencePanesSupport", RTLD_LAZY),
          let setter = dlsym(framework, "setSwipeScrollDirection") else { return nil }
    return unsafeBitCast(setter, to: (@convention(c) (Int) -> Void).self)
}()

private var naturalScrolling: Bool {
    // Fresh accounts have no stored value and default to natural scrolling.
    UserDefaults.standard.object(forKey: "com.apple.swipescrolldirection") as? Bool ?? true
}

private func deviceIcon(trackpad: Bool) -> NSImage {
    let image = NSImage(size: NSSize(width: 20, height: 20), flipped: true) { _ in
        let body = trackpad ? NSRect(x: 1, y: 3, width: 18, height: 14)
                            : NSRect(x: 3.5, y: 1, width: 13, height: 18)
        let radius: CGFloat = trackpad ? 3 : 6.5
        NSColor.black.setFill()
        NSBezierPath(roundedRect: body, xRadius: radius, yRadius: radius).fill()

        let context = NSGraphicsContext.current!.cgContext
        context.setBlendMode(.clear)
        context.setLineWidth(2.4)
        context.setLineCap(.round)
        if trackpad {
            context.strokeLineSegments(between: [CGPoint(x: 7.5, y: 11), CGPoint(x: 8.5, y: 8),
                                                 CGPoint(x: 11.5, y: 12), CGPoint(x: 12.5, y: 9)])
        } else {
            context.strokeLineSegments(between: [CGPoint(x: 10, y: 4.8), CGPoint(x: 10, y: 8.2)])
        }
        return true
    }
    image.isTemplate = true
    return image
}

@main
@MainActor
final class Swiper: NSObject, NSApplicationDelegate {
    static func main() {
        let app = NSApplication.shared
        let swiper = Swiper()
        app.delegate = swiper
        withExtendedLifetime(swiper) { app.run() }
    }

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var displayedMode: Bool?
    private var mode = ScrollMode()
    private var tap: CFMachPort?
    private var activity = Activity()
    private var observer: CFMachPort?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let button = item.button!
        button.target = self
        button.action = #selector(click)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        if !AXIsProcessTrusted() && !UserDefaults.standard.bool(forKey: "askedForAccessibility") {
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
            UserDefaults.standard.set(true, forKey: "askedForAccessibility")
        }
        refresh()

        // Notice permission changes and follow System Settings in manual-only mode.
        let timer = Timer.scheduledTimer(timeInterval: 2, target: self, selector: #selector(refresh),
                                         userInfo: nil, repeats: true)
        timer.tolerance = 0.5
    }

    private func makeTap(probe: Bool) -> CFMachPort? {
        CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: probe ? 0 : 1 << CGEventType.scrollWheel.rawValue,
            callback: { _, type, event, context in
                MainActor.assumeIsolated {
                    let swiper = Unmanaged<Swiper>.fromOpaque(context!).takeUnretainedValue()
                    if type == .scrollWheel {
                        swiper.mode.apply(to: event, identifiedTrackpad: swiper.activity.trackpad(for: event))
                        if let natural = swiper.mode.natural { swiper.display(trackpad: natural) }
                    } else {
                        swiper.refresh()
                    }
                }
                return Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque())
    }

    private func observeActivity() {
        // A passive tap keeps pointer movement and native gestures independent of our run loop.
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
            options: .listenOnly, eventsOfInterest: Activity.mask,
            callback: { _, type, event, context in
                guard type != .tapDisabledByTimeout, type != .tapDisabledByUserInput else { return nil }
                MainActor.assumeIsolated {
                    let swiper = Unmanaged<Swiper>.fromOpaque(context!).takeUnretainedValue()
                    if let trackpad = swiper.activity.trackpad(for: event) {
                        swiper.display(trackpad: swiper.mode.use(trackpad: trackpad))
                    }
                }
                return Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        observer = port
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
    }

    @objc private func refresh() {
        // After revocation both AX trust and the old port can look valid while
        // swallowing scrolls. Only a fresh tap checks the current grant.
        let probing = tap.map { CFMachPortIsValid($0) } ?? false
        let candidate = AXIsProcessTrusted() ? makeTap(probe: probing) : nil
        if let tap, candidate == nil || !probing {
            CFMachPortInvalidate(tap)
            self.tap = nil
            if let observer { CFMachPortInvalidate(observer) }
            observer = nil
            mode = ScrollMode()
        }
        if let candidate {
            if let tap {
                CFMachPortInvalidate(candidate)
                if !CGEvent.tapIsEnabled(tap: tap) { CGEvent.tapEnable(tap: tap, enable: true) }
            } else {
                tap = candidate
                CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, candidate, 0), .commonModes)
            }
            if let observer, CFMachPortIsValid(observer) {
                if !CGEvent.tapIsEnabled(tap: observer) { CGEvent.tapEnable(tap: observer, enable: true) }
            } else {
                observeActivity()
            }
        }
        display(trackpad: mode.natural ?? naturalScrolling)
    }

    private func display(trackpad: Bool) {
        guard displayedMode != trackpad else { return }
        displayedMode = trackpad
        let label = trackpad ? "Trackpad · Natural scrolling on" : "Mouse · Natural scrolling off"
        item.button?.image = deviceIcon(trackpad: trackpad)
        item.button?.toolTip = label
        item.button?.setAccessibilityLabel(label)
    }

    @objc private func click() {
        if NSApp.currentEvent?.type == .rightMouseUp || NSApp.currentEvent?.modifierFlags.contains(.control) == true {
            let menu = NSMenu()
            menu.addItem(withTitle: "Quit Swiper", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            item.menu = menu
            item.button?.performClick(nil)
            item.menu = nil
            return
        }

        refresh()
        if tap != nil {
            mode.toggle(from: mode.natural ?? naturalScrolling)
            display(trackpad: mode.natural ?? naturalScrolling)
            return
        }

        let requested = !naturalScrolling
        setNaturalScrolling?(requested ? 1 : 0)
        refresh()
        if naturalScrolling != requested {
            let alert = NSAlert()
            alert.messageText = "Swiper couldn’t change natural scrolling."
            alert.informativeText = "Change it in System Settings under Mouse or Trackpad."
            alert.runModal()
        }
    }
}
