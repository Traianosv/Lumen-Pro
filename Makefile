# Lumen Pro — top-level build (playbook 1.1).
# Targets: core, rs, ios, test, ios-test, golden, perf, lint.

BUILD      := build
SWIFT_PKG  := apps/ios/LumenCore
# SwiftPM build products live outside ~/Documents: iCloud Drive syncs that
# folder and touches files mid-build ("modified during the build"), and would
# upload gigabytes of build output.
SWIFT_SCRATCH ?= $(HOME)/Library/Caches/LumenPro/swiftpm
SWIFTPM := --scratch-path "$(SWIFT_SCRATCH)"
JOBS       ?= $(shell sysctl -n hw.ncpu 2>/dev/null || echo 4)
# Simulator for ios-test; CI overrides it with whatever iPad the runner has.
IOS_DEST   ?= platform=iOS Simulator,name=iPad Pro 13-inch (M4)

.PHONY: all core core-test core-asan core-tsan rs rs-test rs-xcframework swift-test mac-run mac-snapshot ios ios-test \
        test golden golden-update perf perf-update lint clean

all: core rs

# --- C++ core -----------------------------------------------------------------
core:
	cmake -S core -B $(BUILD)/core -DCMAKE_BUILD_TYPE=Release
	cmake --build $(BUILD)/core -j $(JOBS)

core-test: core
	ctest --test-dir $(BUILD)/core --output-on-failure

core-asan:
	cmake -S core -B $(BUILD)/core-asan -DCMAKE_BUILD_TYPE=Debug -DLUMEN_SANITIZER=address
	cmake --build $(BUILD)/core-asan -j $(JOBS)
	ctest --test-dir $(BUILD)/core-asan --output-on-failure

core-tsan:
	cmake -S core -B $(BUILD)/core-tsan -DCMAKE_BUILD_TYPE=Debug -DLUMEN_SANITIZER=thread
	cmake --build $(BUILD)/core-tsan -j $(JOBS)
	ctest --test-dir $(BUILD)/core-tsan --output-on-failure

# --- Rust core ----------------------------------------------------------------
rs:
	cd core-rs && cargo build --workspace

rs-test:
	cd core-rs && cargo test --workspace

# --- Swift package (C ABI bridge) ----------------------------------------------
# With only the Command Line Tools installed, Swift Testing lives outside the
# default search path; add it explicitly. Full Xcode needs no flags.
CLT_FW := /Library/Developer/CommandLineTools/Library/Developer/Frameworks
CLT_LIB := /Library/Developer/CommandLineTools/Library/Developer/usr/lib
ifeq ($(shell xcode-select -p 2>/dev/null),/Library/Developer/CommandLineTools)
# Cross-import overlays (_Testing_Foundation) are not usable from the CLT.
SWIFT_TEST_FLAGS := -Xswiftc -F$(CLT_FW) -Xlinker -F$(CLT_FW) \
  -Xswiftc -Xfrontend -Xswiftc -disable-cross-import-overlays \
  -Xlinker -rpath -Xlinker $(CLT_FW) -Xlinker -rpath -Xlinker $(CLT_LIB)
endif

# Rust core packaged for SwiftPM (ADR-008). IOS=1 requires the iOS slices.
XCFRAMEWORK := $(SWIFT_PKG)/Frameworks/LumenRS.xcframework
rs-xcframework:
	scripts/build-rust-xcframework.sh $(if $(IOS),--require-ios,)

swift-test: rs-xcframework
	cd $(SWIFT_PKG) && swift test $(SWIFTPM) $(SWIFT_TEST_FLAGS)

# --- macOS dev harness (no Xcode needed, ADR-006) ----------------------------
mac-run: rs-xcframework
	cd $(SWIFT_PKG) && swift run $(SWIFTPM) LumenDevMac

mac-snapshot: rs-xcframework
	mkdir -p $(BUILD)/snapshots
	cd $(SWIFT_PKG) && swift run $(SWIFTPM) LumenDevMac --snapshot "$(CURDIR)/$(BUILD)/snapshots"

# --- iOS app: needs full Xcode, so it runs in CI (ADR-006), not on this Mac --
ios:
	$(MAKE) rs-xcframework IOS=1
	@command -v xcodegen >/dev/null || { echo "xcodegen missing: brew install xcodegen"; exit 1; }
	cd apps/ios && xcodegen generate
	xcodebuild -project apps/ios/Lumen.xcodeproj -scheme Lumen \
	  -destination 'generic/platform=iOS Simulator' build

ios-test:
	$(MAKE) rs-xcframework IOS=1
	@command -v xcodegen >/dev/null || { echo "xcodegen missing: brew install xcodegen"; exit 1; }
	cd apps/ios && xcodegen generate
	xcodebuild -project apps/ios/Lumen.xcodeproj -scheme Lumen \
	  -destination '$(IOS_DEST)' test

# --- Aggregate ---------------------------------------------------------------
test: core-test rs-test swift-test

# --- Golden-image and performance harness (playbook 1.3) ---------------------
GOLDEN_DIR := tests/golden
PERF_BASELINES := tests/perf/baselines.json
MACHINE := $(shell echo "$$(sysctl -n hw.model 2>/dev/null || uname -n)-$$(uname -m)")

golden: core
	$(BUILD)/core/lumen_golden run $(GOLDEN_DIR)

golden-update: core
	@test "$(CONFIRM)" = "1" || { echo "Refusing: this overwrites reference images. Check the renders, then pass CONFIRM=1"; exit 1; }
	$(BUILD)/core/lumen_golden update $(GOLDEN_DIR) --confirm

# NFR-P5: ingest copy + verify (release), also fails under 200 MB/s.
INGEST_BENCH = cd core-rs && cargo run --quiet --release -p ingest --bin ingest_bench -- "$(MACHINE)"

perf: core rs-xcframework
	$(BUILD)/core/lumen_perf "$(MACHINE)" > $(BUILD)/perf.json
	$(INGEST_BENCH) > $(CURDIR)/$(BUILD)/perf-ingest.json
	python3 scripts/perf_compare.py $(BUILD)/perf.json,$(BUILD)/perf-ingest.json $(PERF_BASELINES)
	# NFR-P10: library search on 100k items, release build, gated outside CI.
	cd $(SWIFT_PKG) && swift test $(SWIFTPM) -c release -Xswiftc -enable-testing --filter nfrP10 $(SWIFT_TEST_FLAGS)

perf-update: core
	@test "$(CONFIRM)" = "1" || { echo "Refusing: this replaces this machine's baseline. Pass CONFIRM=1"; exit 1; }
	$(BUILD)/core/lumen_perf "$(MACHINE)" > $(BUILD)/perf.json
	$(INGEST_BENCH) > $(CURDIR)/$(BUILD)/perf-ingest.json
	python3 scripts/perf_compare.py $(BUILD)/perf.json,$(BUILD)/perf-ingest.json $(PERF_BASELINES) --update

lint:
	find core -name '*.cpp' -o -name '*.h' | xargs clang-format --dry-run --Werror
	cd core-rs && cargo fmt --all -- --check && cargo clippy --workspace --all-targets -- -D warnings

clean:
	rm -rf $(BUILD) core-rs/target $(SWIFT_PKG)/.build "$(SWIFT_SCRATCH)"
