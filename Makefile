SIGN_IDENTITY ?=

.PHONY: app test install icon clean

app:
	SIGN_IDENTITY="$(SIGN_IDENTITY)" scripts/build-app.sh

test:
	swift test

install: app
	pkill -x Doppio && while pgrep -x Doppio >/dev/null; do sleep 0.1; done || true
	/bin/rm -rf /Applications/Doppio.app
	ditto build/Doppio.app /Applications/Doppio.app
	open /Applications/Doppio.app

icon:
	/bin/rm -rf build/AppIcon.iconset
	mkdir -p build
	swiftc -O -o build/make-icon scripts/make-icon/main.swift Sources/Doppio/TeaBottle.swift
	build/make-icon build/AppIcon.iconset
	iconutil --convert icns --output Resources/AppIcon.icns build/AppIcon.iconset

clean:
	/bin/rm -rf .build build
