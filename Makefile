APP_NAME = StatsKun
CACHE_DIR = .build-cache
SIGN_IDENTITY ?= Developer ID Application: Masaki TAKAGI (G72M73C546)

.PHONY: app run clean

app:
	swift build -c release
	rm -rf $(APP_NAME).app
	mkdir -p $(APP_NAME).app/Contents/MacOS $(APP_NAME).app/Contents/Resources
	cp Info.plist $(APP_NAME).app/Contents/Info.plist
	cp Resources/AppIcon.icns $(APP_NAME).app/Contents/Resources/AppIcon.icns
	cp "$$(swift build -c release --show-bin-path)/$(APP_NAME)" $(APP_NAME).app/Contents/MacOS/$(APP_NAME)
ifeq ($(AD_HOC),1)
	codesign --force --deep --sign - $(APP_NAME).app
else
	codesign --force --deep --options runtime --timestamp --sign "$(SIGN_IDENTITY)" $(APP_NAME).app
endif

run: app
	open $(APP_NAME).app

clean:
	rm -rf .build $(CACHE_DIR) $(APP_NAME).app
