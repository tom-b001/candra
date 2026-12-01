DERIVED_DATA := build/DerivedData
APP := $(DERIVED_DATA)/Build/Products/Debug/Candra.app

RELEASE_APP := $(DERIVED_DATA)/Build/Products/Release/Candra.app
INSTALL_DIR := $(HOME)/Applications

PACKAGE_DERIVED_DATA := build/PackageDerivedData
PACKAGE_APP := $(PACKAGE_DERIVED_DATA)/Build/Products/Release/Candra.app
PACKAGE_ZIP := build/Candra-macos-arm64.zip

.PHONY: check setup project test app open install package release icon

# Everything, from a fresh checkout.
check: setup test app

setup:
	mise trust --quiet .
	mise install

project:
	mise exec -- xcodegen generate --quiet

test:
	cd CandraCore && mise exec -- swift test

app: project
	mise exec -- xcodebuild -project Candra.xcodeproj -scheme Candra -configuration Debug -destination "platform=macOS,arch=$(shell uname -m)" \
		-derivedDataPath $(DERIVED_DATA) -quiet build

open: app
	open $(APP)

# Redraws the app icon PNGs in App/Assets.xcassets/AppIcon.appiconset.
icon:
	mise exec -- swift scripts/make-app-icon.swift

# Release build, copied to ~/Applications/Candra.app (replacing any previous copy).
install: project
	mise exec -- xcodebuild -project Candra.xcodeproj -scheme Candra -configuration Release -destination "platform=macOS,arch=$(shell uname -m)" \
		-derivedDataPath $(DERIVED_DATA) -quiet build
	test -d "$(RELEASE_APP)"
	test -n "$(HOME)"
	mkdir -p "$(INSTALL_DIR)"
	rm -rf "$(INSTALL_DIR)/Candra.app"
	ditto "$(RELEASE_APP)" "$(INSTALL_DIR)/Candra.app"

# Ad-hoc signed arm64 Release build, zipped for sharing (install keeps the team signing).
package: project
	mise exec -- xcodebuild -project Candra.xcodeproj -scheme Candra -configuration Release -destination "platform=macOS,arch=arm64" \
		-derivedDataPath $(PACKAGE_DERIVED_DATA) -quiet build \
		ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM="" $(if $(MARKETING_VERSION),MARKETING_VERSION=$(MARKETING_VERSION))
	test -d "$(PACKAGE_APP)"
	rm -f "$(PACKAGE_ZIP)"
	ditto -c -k --keepParent "$(PACKAGE_APP)" "$(PACKAGE_ZIP)"

# Publish to GitHub Releases: make release VERSION=x.y.z (from a clean, pushed commit)
release:
	@test -n "$(VERSION)" || { echo "usage: make release VERSION=x.y.z"; exit 1; }
	@case "$(VERSION)" in v*) echo "VERSION must not start with v"; exit 1;; esac
	@git diff --quiet HEAD || { echo "working tree isn't clean"; exit 1; }
	@git merge-base --is-ancestor HEAD "@{upstream}" || { echo "HEAD isn't pushed"; exit 1; }
	$(MAKE) package MARKETING_VERSION=$(VERSION)
	gh release create "v$(VERSION)" "$(PACKAGE_ZIP)" --generate-notes --target "$$(git rev-parse HEAD)"
