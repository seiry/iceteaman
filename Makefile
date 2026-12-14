SIGN_IDENTITY ?=
BUILT_APP = build/IceTea, Man!.app
INSTALLED_APP = /Applications/IceTea, Man!.app

.PHONY: app test install clean

app:
	SIGN_IDENTITY="$(SIGN_IDENTITY)" scripts/build-app.sh

test:
	swift test

install: app
	pkill -x IceTeaMan && while pgrep -x IceTeaMan >/dev/null; do sleep 0.1; done || true
	/bin/rm -rf "$(INSTALLED_APP)"
	ditto "$(BUILT_APP)" "$(INSTALLED_APP)"
	open "$(INSTALLED_APP)"

clean:
	/bin/rm -rf .build build
