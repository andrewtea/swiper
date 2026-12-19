# Swiper

Swiper can switch before the first scroll, even with both devices connected. The menu bar icon shows the effective direction: a trackpad for natural scrolling, a mouse for the opposite. Click to override it until you switch input types. Right-click to quit.

Run `make run` on a Mac with Swift 6 (Xcode 16 or newer, or its command line tools). To install, move `build/Swiper.app` to Applications.

Allow Swiper in System Settings → Privacy & Security → Accessibility for automatic switching. Swiper observes movement and gestures passively and adjusts only scroll events, without changing the global setting. Before the first recognized input the icon defaults to that setting. If macOS denies access, clicking still changes the global setting and it persists after quitting.

Move or drag the pointer with a mouse or trackpad, pinch to zoom, or swipe horizontally between desktops. Swiper checks which device sent the event. Connecting or disconnecting a mouse and resting a finger do nothing. After disconnecting the mouse, move the pointer on the trackpad to switch back.

Early switching depends on undocumented Quartz sender and gesture fields. macOS or a driver may hide the device identity or the system gesture. Swiper ignores unrecognized activity and still switches on scroll. It recognizes the desktop gesture rather than counting fingers, so the configured three- or four-finger swipe can work.

Swiper asks once. After rebuilding the ad hoc signed app, quit Swiper, remove it from the Accessibility list, then add and enable the new copy. macOS can show the old copy as enabled even when the new one lacks permission.

Swiper uses mouse direction even for precise scrolling from an identified mouse. If the sender is missing, it still treats precise pixel scrolling as a trackpad and discrete wheel ticks as a mouse. Drivers that hide the sender only when scrolling can therefore switch modes between movement and scrolling. A click before any recognized input applies to the first input you use. Apple may change the undocumented direction flag or the private `setSwipeScrollDirection` function used for manual fallback.

Run `make test` for simulated input. On hardware, alternate mouse movement with a pinch and a desktop swipe before scrolling. Check the icon and confirm zoom and desktop switching still work. Move the mouse again, disconnect it, rest a finger, then move the pointer on the trackpad. Only the last action should switch back.

To check scrolling, start halfway down a long page. Swipe up with two fingers, roll the wheel one notch toward you, then swipe up again. The page should advance each time, including the first movement after each switch. Check that the icon follows each change.
