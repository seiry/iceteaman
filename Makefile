SIGN_IDENTITY ?=

.PHONY: app test install clean

app:
	SIGN_IDENTITY="$(SIGN_IDENTITY)" scripts/build-app.sh

test:
	swift test

install: app
	pkill -x Doppio && while pgrep -x Doppio >/dev/null; do sleep 0.1; done || true
	/bin/rm -rf /Applications/Doppio.app
	ditto build/Doppio.app /Applications/Doppio.app
	open /Applications/Doppio.app

clean:
	/bin/rm -rf .build build
