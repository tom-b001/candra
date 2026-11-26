DERIVED_DATA := build/DerivedData
APP := $(DERIVED_DATA)/Build/Products/Debug/Candra.app

.PHONY: check setup project test app open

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
