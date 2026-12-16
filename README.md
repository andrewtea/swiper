# Swiper

Swiper switches on the first scroll, even with both devices connected. The menu bar icon shows the effective direction: a trackpad for natural scrolling, a mouse for the opposite. Click to override it until you switch input types. Right-click to quit.

Run `make run` on a Mac with Swift 6 (Xcode 16 or newer, or its command line tools). To install, move `build/Swiper.app` to Applications.

Allow Swiper in System Settings → Privacy & Security → Accessibility for automatic switching. Swiper listens only for scroll events and adjusts them without changing the global setting. Before the first scroll the icon defaults to that setting. If macOS denies access, clicking still changes the global setting and it persists after quitting.

Swiper asks once. After rebuilding the ad hoc signed app, quit Swiper, remove it from the Accessibility list, then add and enable the new copy. macOS can show the old copy as enabled even when the new one lacks permission.

Swiper treats precise pixel scrolling as a trackpad and discrete wheel ticks as a mouse. A Magic Mouse or a smooth-scrolling driver can look like a trackpad. Click to correct the direction when the two inputs look alike. A click before any scrolling applies to the first input you use. Apple may change the undocumented direction flag or the private `setSwipeScrollDirection` function used for manual fallback.

Run `make test` for simulated scroll events. To check hardware, start halfway down a long page. Swipe up with two fingers, roll the wheel one notch toward you, then swipe up again. The page should advance each time, including the first movement after each switch. Check that the icon follows each change.
