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

@MainActor
final class Swiper: NSObject, NSApplicationDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var displayedMode: Bool?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let button = item.button!
        button.target = self
        button.action = #selector(click)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        refresh()

        // Pick up changes from System Settings without monitoring input devices.
        let timer = Timer.scheduledTimer(timeInterval: 2, target: self, selector: #selector(refresh),
                                         userInfo: nil, repeats: true)
        timer.tolerance = 0.5
    }

    @objc private func refresh() {
        let trackpad = naturalScrolling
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

let app = NSApplication.shared
let swiper = Swiper()
app.delegate = swiper
app.run()
