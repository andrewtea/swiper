# Swiper

Click the menu bar icon to switch the Mac’s global scrolling direction. The icon shows the **current** mode: a trackpad for natural scrolling on, a mouse for off. Swiper never switches when you connect a device. Right-click to quit and keep the current setting.

Run `make run` on a Mac with Swift 6 (Xcode 16 or newer, or its command line tools). To install, move `build/Swiper.app` to Applications.

Swiper calls Apple’s private `setSwipeScrollDirection` function to apply the change immediately. Apple may change or remove it. If switching fails, use System Settings → Mouse or Trackpad → Natural scrolling.

To check both modes, open a long page halfway down and move the wheel one notch. Click Swiper and repeat the same movement. The page should move the opposite way. Click again and repeat to confirm the original direction returns.
