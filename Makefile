app = build/Swiper.app

$(app)/Contents/MacOS/Swiper: Swiper.swift Info.plist Makefile
	mkdir -p $(@D)
	cp Info.plist $(app)/Contents/
	xcrun swiftc -target $$(uname -m)-apple-macos13.0 -swift-version 6 -O Swiper.swift -o $@
	codesign --force --sign - $(app)

.PHONY: run
run: $(app)/Contents/MacOS/Swiper
	open $(app)
