APK := app/build/outputs/apk/debug/app-debug.apk
SHELL := /bin/bash

.PHONY: build_debug_APK install_via_adb

build_debug_APK:
	JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64 ./gradlew assembleDebug

install_via_adb:
	@echo "Looking for connected physical device..."
	@DEVICE=$$(adb devices | grep -v 'List of devices' | grep -v 'emulator' | awk '{print $$1}' | head -n1); \
	if [ -z "$$DEVICE" ]; then \
		echo "Error: No physical device found. Check USB connection and debugging is enabled."; \
		exit 1; \
	fi; \
	echo "Found device: $$DEVICE"; \
	if [ ! -f "$(APK)" ]; then \
		echo "Error: APK not found at $(APK). Build the project first."; \
		exit 1; \
	fi; \
	echo "Installing $(APK)..."; \
	adb -s $$DEVICE install -r $(APK); \
	echo "Done."

