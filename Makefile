APP_NAME = StatsKun
CACHE_DIR = .build-cache
SPARKLE_FRAMEWORK = Vendor/Sparkle.framework
SIGN_IDENTITY ?= Developer ID Application: Masaki TAKAGI (G72M73C546)

.PHONY: app run clean

app:
	mkdir -p $(CACHE_DIR)
	rm -f $(CACHE_DIR)/$(APP_NAME)
	CLANG_MODULE_CACHE_PATH=$(CACHE_DIR)/clang SWIFT_MODULE_CACHE_PATH=$(CACHE_DIR)/swift \
		swiftc Sources/StatsKun/*.swift -o $(CACHE_DIR)/$(APP_NAME) \
		-framework AppKit -framework SwiftUI -framework ServiceManagement -framework IOKit \
		-F Vendor -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks
	rm -rf $(APP_NAME).app
	mkdir -p $(APP_NAME).app/Contents/MacOS $(APP_NAME).app/Contents/Frameworks $(APP_NAME).app/Contents/Resources
	cp Info.plist $(APP_NAME).app/Contents/Info.plist
	cp Resources/AppIcon.icns $(APP_NAME).app/Contents/Resources/AppIcon.icns
	cp $(CACHE_DIR)/$(APP_NAME) $(APP_NAME).app/Contents/MacOS/$(APP_NAME)
	cp -R $(SPARKLE_FRAMEWORK) $(APP_NAME).app/Contents/Frameworks/
ifeq ($(AD_HOC),1)
	codesign --force --deep --sign - $(APP_NAME).app
else
	codesign --force --deep --options runtime --timestamp --sign "$(SIGN_IDENTITY)" $(APP_NAME).app
endif

run: app
	open $(APP_NAME).app

clean:
	rm -rf $(CACHE_DIR) $(APP_NAME).app
