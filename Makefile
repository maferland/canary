.PHONY: build test release install clean app update-homebrew-tap

VERSION ?= $(shell git describe --tags --abbrev=0 2>/dev/null || echo "v0.0.0")
NEXT_VERSION ?= $(VERSION)

build:
	swift build -c release

test:
	swift test

app: test
	./scripts/package_app.sh $(NEXT_VERSION)

install: app
	cp -R Canary.app /Applications/
	@echo "Installed Canary.app to /Applications"

clean:
	rm -rf .build *.dmg Canary.app

update-homebrew-tap:
	./scripts/update_homebrew_tap.sh $(NEXT_VERSION) Canary-$(NEXT_VERSION)-macos.dmg

release: app
	@if [ "$(VERSION)" = "$(NEXT_VERSION)" ]; then \
		echo "Error: specify NEXT_VERSION=vX.Y.Z"; exit 1; \
	fi
	gh release create $(NEXT_VERSION) Canary-$(NEXT_VERSION)-macos.dmg \
		--title "Canary $(NEXT_VERSION)" \
		--generate-notes
	$(MAKE) update-homebrew-tap
	@rm Canary-$(NEXT_VERSION)-macos.dmg
