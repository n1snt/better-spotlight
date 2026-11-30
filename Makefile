APP := target/Better Spotlight.app
BIN := target/release/better-spotlight
CURRENCY_SOURCES := native/CurrencyAmount.m native/RateTable.m native/CurrencyRates.m
PANEL_SOURCES := native/Panel.m native/SearchSurface.m native/ResultsList.m native/ResultCell.m native/LauncherSettings.m $(CURRENCY_SOURCES)
export MACOSX_DEPLOYMENT_TARGET := 12.0

.PHONY: test app bundle universal dmg bench
test:
	scripts/check-version
	cargo fmt --check
	cargo clippy --all-targets -- -D warnings
	cargo test
	xcrun clang -fobjc-arc -Wall -Wextra -Werror -Os tests/PanelResults.m $(PANEL_SOURCES) \
		-framework AppKit -o target/panel-results-test
	target/panel-results-test
	xcrun clang -fobjc-arc -Wall -Wextra -Werror -Os tests/Settings.m native/SettingsWindow.m \
		native/LauncherSettings.m native/ExcludedAppsView.m native/SettingsPage.m native/PointField.m \
		-framework AppKit -o target/settings-test
	target/settings-test
	xcrun clang -fobjc-arc -Wall -Wextra -Werror -Os tests/Currency.m $(CURRENCY_SOURCES) \
		-framework Foundation -o target/currency-test
	target/currency-test

app:
	cargo build --release --locked
	$(MAKE) bundle

universal: APP = target/universal/Better Spotlight.app
universal:
	cargo build --release --locked --target aarch64-apple-darwin
	cargo build --release --locked --target x86_64-apple-darwin
	mkdir -p target/universal
	lipo -create target/aarch64-apple-darwin/release/better-spotlight \
		target/x86_64-apple-darwin/release/better-spotlight -output target/universal/better-spotlight
	$(MAKE) bundle APP="$(APP)" BIN=target/universal/better-spotlight

bundle: target/Launcher.icns
	scripts/check-version
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	cp target/Launcher.icns "$(APP)/Contents/Resources/"
	cp resources/Info.plist "$(APP)/Contents/"
	cp "$(BIN)" "$(APP)/Contents/MacOS/better-spotlight"
	codesign --force --sign - "$(APP)"
	codesign --verify --strict "$(APP)"

dmg:
	scripts/release-package "$$(cat VERSION)"

target/Launcher.icns: resources/Launcher.svg
	mkdir -p target/Launcher.iconset
	@set -e; for size in 16 32 128 256 512; do \
		base="target/Launcher.iconset/icon_$${size}x$${size}"; \
		sips -s format png -z $$size $$size "$<" --out "$$base.png" >/dev/null; \
		double=$$((size * 2)); \
		sips -s format png -z $$double $$double "$<" --out "$$base@2x.png" >/dev/null; \
	done
	iconutil -c icns target/Launcher.iconset -o "$@"

bench:
	cargo test --release benchmark_installed_apps -- --ignored --nocapture
	xcrun clang -fobjc-arc -Wall -Wextra -Werror -Os benchmarks/PanelOpen.m \
		$(PANEL_SOURCES) \
		-framework AppKit -framework QuartzCore -o target/panel-open-bench
	target/panel-open-bench
