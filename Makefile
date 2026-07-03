.PHONY: all build sign install clean

BUILD_FLAGS := -c release
BINARY := .build/arm64-apple-macosx/release/Poda
APP := /Applications/Poda.app/Contents/MacOS/Poda

all: build sign install

build:
	swift build $(BUILD_FLAGS)

sign:
	codesign --force --deep --sign - $(BINARY)

install:
	killall Poda 2>/dev/null; sleep 1
	cp $(BINARY) $(APP)
	codesign --force --deep --sign - /Applications/Poda.app
	@echo "→ Poda installed"

clean:
	swift package clean
	rm -f /tmp/poda-notification.log
