DERIVED_DATA := build/DerivedData
APP := $(DERIVED_DATA)/Build/Products/Debug/Candra.app

RELEASE_APP := $(DERIVED_DATA)/Build/Products/Release/Candra.app
INSTALL_DIR := $(HOME)/Applications

.PHONY: check setup project test app open install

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

# Release build, copied to ~/Applications/Candra.app (replacing any previous copy).
install: project
	mise exec -- xcodebuild -project Candra.xcodeproj -scheme Candra -configuration Release -destination "platform=macOS,arch=$(shell uname -m)" \
		-derivedDataPath $(DERIVED_DATA) -quiet build
	test -d "$(RELEASE_APP)"
	test -n "$(HOME)"
	mkdir -p "$(INSTALL_DIR)"
	rm -rf "$(INSTALL_DIR)/Candra.app"
	ditto "$(RELEASE_APP)" "$(INSTALL_DIR)/Candra.app"
