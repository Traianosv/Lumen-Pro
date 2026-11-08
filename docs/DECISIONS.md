# Decisions (ADR log)

Template:

```
## ADR-NNN — <title>
- Date: YYYY-MM-DD
- Decision:
- Options considered:
- Reason:
```

## ADR-001 — Stable C ABI between UI and core engine
- Date: 2026-11-05
- Decision: `core/include/lumen.h` is a plain C header. All engine objects are opaque handles (`lumen_engine`, `lumen_image`, `lumen_render_job`) with explicit create/destroy. Every fallible call returns `lumen_status`; details come from `lumen_last_error()`, which is thread-local. No C++ types or exceptions cross the boundary: every exported function catches all exceptions and maps them to `LUMEN_E_INTERNAL`. Thread safety is documented per function in the header.
- Options considered: (a) C ABI with opaque handles; (b) Swift/C++ interop directly on C++ headers; (c) a Rust-only core with `cbindgen`.
- Reason: (a) works identically from Swift (module map) and Kotlin (JNI), which is the PRD 6.1 rule. Swift/C++ interop (b) does not help Android. (c) would leave the GPU pipeline outside C++, against PRD 6.2.

## ADR-002 — OEF numeric units are declared in the schema
- Date: 2026-11-05
- Decision: Field names follow the PRD 6.4 example exactly (`temp_k`, `exposure_ev`, `contrast`, `angle`). Every numeric field in `spec/oef/schema.json` carries an `x-unit` annotation (`kelvin`, `EV (stops)`, `degrees`, `slider (-100..100)`, `fraction`, `normalised`). A test fails if any numeric field lacks one.
- Options considered: (a) unit in the schema; (b) rename every key with a unit suffix (`angle_deg`); (c) `{"value": x, "unit": "ev"}` objects in every file.
- Reason: (a) keeps the PRD example valid and files small, and still states every unit in one machine-readable place. (b) breaks the PRD example. (c) doubles file size and complicates every reader. Raised as a PRD inconsistency in docs/PRD-REVIEW.md, item 2.3.

## ADR-003 — Virtual copies and snapshots inside the OEF package
- Date: 2026-11-05
- Decision: `edit.json` is the master edit. Virtual copies (LIB-03) are `copies/<copy_id>/edit.json`. Snapshots (LIB-05) are stored in `edit.json` under `snapshots[]`, each a full copy of the settings with a name and timestamp.
- Options considered: separate top-level files per snapshot; storing snapshots only as history indices.
- Reason: the PRD 6.4 package does not define either (review item 2.3). Snapshots as history indices break if history is compacted.

## ADR-004 — Minimal C++ test harness until GoogleTest is approved
- Date: 2026-11-05
- Decision: core/tests/abi_test.cpp uses a 30-line CHECK/runner harness instead of GoogleTest. Test names carry the area prefix (`abi_…`).
- Options considered: GoogleTest via CMake FetchContent (needs a network fetch at configure time and a pinned version); vendoring GoogleTest; a minimal harness.
- Reason: CLAUDE.md requires approval before adding dependencies. Swap in GoogleTest (BSD-3-Clause) once approved; the test bodies port directly.

## ADR-005 — Swift package builds the C++ core from the same sources
- Date: 2026-11-05
- Decision: apps/ios/LumenCore/Sources/CLumen symlinks to the core/include and core/src folders (whole folders, so new engine files are picked up), so SwiftPM compiles the engine directly. The app consumes it as a local package (apps/ios/project.yml, XcodeGen).
- Options considered: prebuilt XCFramework from CMake; SwiftPM symlinks.
- Reason: one source tree, no separate build step, and `swift test` works with only the Command Line Tools. Revisit when the core gains Metal shaders and LibRaw, which may need an XCFramework built by CMake.

## ADR-006 — No local Xcode: Mac dev harness + cloud builds for iPadOS
- Date: 2026-11-06
- Decision: The developer Mac has only the Command Line Tools (no Xcode, no iOS SDK), by the owner's choice. So:
  1. All screens live in the `LumenUI` SwiftUI target, which compiles for both iPadOS and macOS.
  2. `LumenDevMac` (SwiftPM executable) runs those screens with the real engine on the Mac: `make mac-run` opens a window, `make mac-snapshot` renders the screen to `build/snapshots/launch.png` at iPad Pro 13" size.
  3. The iPadOS app is built and tested only in CI on GitHub's macOS runners, which have Xcode and simulators (`.github/workflows/ci.yml`). ASan/TSan also run there.
  4. On-device checks use TestFlight builds produced by CI (a signing + upload job is added when the Apple Developer account and App Store Connect API key exist).
- Options considered: install Xcode (declined); rent a cloud Mac (MacStadium, AWS EC2 Mac) and work over remote desktop; switch to Android first (needs Android Studio/NDK locally, and the PRD makes iPad primary); cross-platform UI such as Flutter or React Native (still needs Xcode to build for iOS).
- Reason: keeps the PRD's iPad-first, SwiftUI architecture and the playbook unchanged, while every local loop (engine, OEF, UI logic, screen rendering) runs without Xcode.
- Limits: UIKit-only APIs (Apple Pencil, PencilKit, UIDocumentPicker, ImageCaptureCore on iPadOS) must sit behind `#if os(iOS)` and are only compiled and tested in CI. Every iOS-only change needs a CI run before it counts as verified. macOS CI minutes cost more than Linux ones on private repos; check GitHub's current pricing and budget for it.

## ADR-007 — Golden and performance harness design
- Date: 2026-11-06
- Decision:
  1. Golden tests run on the host (Mac and CI) through the public C ABI, comparing renders with references by CIEDE2000 in CIELAB (D65). Gate: mean ΔE < 1.0; p99 and max are reported. `make golden-update` and the runner both require explicit confirmation.
  2. Image IO is in-house and dependency-free: uncompressed baseline TIFF (8/16-bit RGB) read/write and stored-deflate PNG for heat maps. References must be exported uncompressed in sRGB.
  3. CIEDE2000 lives in the engine (`core/src/color`) because CLR-03 needs it; it is verified against all 34 pairs of Sharma et al. (2005).
  4. Perf: `lumen_perf` times named engine operations as best-of-30 (median-of-15 varied ±37% on 1 ms operations), and `scripts/perf_compare.py` fails on > 10% regression against `tests/perf/baselines.json`, keyed per machine. CI runs it report-only: shared runners vary too much to keep a baseline.
- Options considered: LibTIFF and libpng (new dependencies needing approval, and only a narrow format subset is needed); comparing in RGB (not perceptual; the gate is defined in ΔE2000); medians for timing (too noisy at this scale).
- Reason: no new dependencies, fast, and the same comparison code serves the colour-validation feature later.
- Limits: ProPhoto/Adobe RGB references and compressed TIFFs are not supported yet; add them when a real reference needs it. On-device NFR-P numbers need XCTest metrics on a real iPad (TestFlight), not host timings.

## ADR-008 — Rust core reaches Swift as an XCFramework; library built before Phases 1–2 finish
- Date: 2026-11-06
- Decision:
  1. `core-rs/ffi` exposes OEF through a C API (`core-rs/ffi/include/lumen_rs.h`, same conventions as ADR-001). `scripts/build-rust-xcframework.sh` builds the static library per target and assembles `LumenRS.xcframework` by hand (no xcodebuild needed), used by SwiftPM as a binary target. Locally only the macOS slice builds (Homebrew Rust has no iOS standard library); CI adds the iOS device and simulator slices with rustup.
  2. Step 3.2 (library) runs before the Phase 1 and 2 gates pass. The owner asked to keep building to the PRD; the gates are blocked on hardware (spikes S1–S6) and sample RAWs, and the library does not depend on RAW decoding. Capture fields (camera, lens, ISO, dates) stay empty until RAW-01/META-01.
- Options considered: a Swift copy of the OEF model (two validators that can drift); cbindgen for the header (new dependency); waiting for the gates (no progress possible without hardware).
- Reason: one OEF implementation, as PRD 6.2 assigns OEF to Rust.

## ADR-009 — What the library database holds, and how rebuild restores everything
- Date: 2026-11-06
- Decision: NFR-R3 requires "Rebuild from sidecars restores everything", so nothing user-visible may exist only in SQLite:
  - Items, ratings, keywords, IPTC, virtual copies, snapshots: from OEF sidecars.
  - Job (session) membership: written to each sidecar under `extensions["pro.lumen"].job`, so it also travels with the files.
  - Collections (manual and smart, with rules and order): mirrored to `collections.json` next to the database after every change, re-imported by rebuild.
  - Volumes (folder bookmarks) are the one exception: bookmarks are device-specific, so after deleting the database the user re-adds folders and then rebuilds.
  - Hierarchical keywords link every level ("People|Bride" is also "People"), so parents can be searched and counted.
  - Smart-collection rules accept fixed fields, `keyword`, `iptc:<field>` and `edit:<JSON path>` (validated against a strict pattern; values are always bound parameters).
  - Search: the text match is a single FTS5 sub-query joined by primary key; facets come from one `GROUP BY` over all facet columns, folded in Swift. Measured on 100k synthetic items in a release build on the Mac: 110–255 ms (NFR-P10). The 300 ms gate runs in `make perf` (release); debug test runs and CI only report, because they run 1.5–3× slower and vary between runs.
- Options considered: jobs and collections only in SQLite (lost on rebuild, against NFR-R3); a facet query per facet (8 table scans, 418–697 ms); a row-by-row Swift scan (368 ms for 100k items).

## ADR-010 — App shell (playbook 3.1): platform limits and choices
- Date: 2026-11-06
- Decision:
  1. **Strings:** every UI string goes through `L10n.string(key, english)` and lives in `LumenUI/Resources/Localizable.xcstrings`, generated from the code by `scripts/update-string-catalog.py`. SwiftPM compiles String Catalogs only with full Xcode, so builds with the Command Line Tools show the English default instead of the raw key; CI's Xcode build uses the catalog. Translations into the 7 languages are step 5.8.
  2. **Shortcut overlay:** `onModifierKeysChanged` is macOS-only. On iPadOS, holding ⌘ shows the system shortcut overlay for the commands registered through SwiftUI `.commands` (`ShortcutCommands`). The in-app overlay (⌘/ or the keyboard button) shows the user's remapped map on both platforms; the Mac dev harness also opens it while ⌘ is held.
  3. **18% grey tone:** the surround around the image is exactly 18% reflectance (sRGB 0.466, L* 50). Panels are slightly lighter (0.53) so black text meets WCAG AA 4.5:1; near-black text on 18% grey only reaches 4.4:1, and 3.7:1 on a darker panel.
  4. **Precision slider accessibility:** the track is the adjustable VoiceOver element; the value above it is a separate button for typed entry, so VoiceOver users keep typed input.
  5. **Canvas:** Metal, shader compiled at runtime (works with the Command Line Tools), drawn on demand only. At 100% and above, nearest-neighbour sampling shows true pixels. Pixels pass through unchanged until the colour-managed display transform (CLR-01).
  6. **Snapshots:** `ImageRenderer` cannot draw MTKView or ScrollView contents, so `make mac-snapshot` sets `canvasSnapshotMode`, which draws the canvas with Core Graphics and lays out scroll content directly. The real app is unaffected.
- Not verifiable on this Mac (CI or device only): two-finger fine drag (UIKit gesture), the iPhone bottom sheet (max 30% height), the iPadOS ⌘-hold overlay, Apple Pencil input.

## ADR-011 — Ingest (playbook 3.3): copy engine in Rust, orchestration in Swift, metadata from ImageIO
- Date: 2026-11-08
- Decision:
  1. **Split.** 3.3 runs as five sub-steps (3.3a copy engine, 3.3b rename + pairing, 3.3c sources + previews + selection, 3.3d import session, 3.3e sheet UI), each its own PR under 600 lines.
  2. **Copy engine in Rust** (`core-rs/ingest`, reached through `lumen_rs.h`). One read of the source, written to every destination at once (ING-05), XXH64 computed while reading. Each copy goes to a hidden temp file (`.NAME.ingest-PID-N`), is fsynced, read back and compared with the source hash, and only then renamed to its final name and the folder fsynced. So a file under its final name is always complete and verified. A failed or mismatched copy is deleted; a different file already at the name is never overwritten (`exists`); an identical one counts as verified (`already_present`, covers a crash between rename and journal write).
  3. **Card removed mid-copy (PRD 7.7):** a read error stops that file with `LUMEN_RS_E_SOURCE_LOST`, removes every temp file, and leaves verified files alone.
  4. **Resume journal:** JSON Lines at a path the caller picks (planned: `<primary>/.lumen-ingest/<session>.jsonl`), one fsynced line per finished file, keyed by the path relative to the card root plus size and mtime (a reformatted card reuses names). A torn last line is ignored. Stale temp files from a killed run are removed when that file is copied again.
  5. **Metadata and embedded previews** (3.3c) come from Apple ImageIO behind a `MetadataReader` protocol, by the owner's choice: no new dependency, broad RAW coverage including CR3. LibRaw (2.1) can replace it later and is needed for Android.
  6. **Rename and pairing** (3.3b) are Swift, because PRD 5.7 asks for locale-aware date tokens and Foundation provides them.
  7. **NFR-P5 gate:** `make perf` runs `ingest_bench` (512 MiB, primary + backup, verified, best of 3, release) and fails under 200 MB/s. `perf_compare.py` now accepts several result files separated by commas.
- Options considered: Swift copy engine (not reusable on Android); copy then hash in a second pass over the source (reads the card twice: half the throughput); verifying after rename (a corrupt file could be seen under its final name).
- Limits: the read-back may be served from the OS page cache rather than the media, so it proves what the OS will hand back, not necessarily what is on the platter. Bypassing the cache (`F_NOCACHE`) needs `unsafe` libc calls outside the ffi crate; revisit if a field failure shows it matters. Host throughput includes the page cache and an internal SSD; device numbers need an iPad and a UHS-II reader. No regression baseline for `ingest_copy_512mb_x2` yet, since host runs varied more than 10% (382–591 MB/s).

## ADR-012 — Rename tokens and pairing rules (playbook 3.3b)
- Date: 2026-11-09
- Decision:
  1. **Tokens:** `{date[:pattern]}` (default `yyyyMMdd`), `{time[:pattern]}` (default `HHmmss`), `{serial}`, `{seq[:digits]}` (default 4, 1–9), `{job}`, `{original}`. Patterns are Unicode date field patterns, formatted with the user's locale and Gregorian calendar, so month and weekday names follow PRD 5.7. Unknown tokens and bad arguments are rejected when the template is saved, not at import time. The original extension is always kept.
  2. **Missing values:** no capture date uses the file date; an empty `{serial}` or `{job}` is dropped together with one neighbouring separator; an empty result falls back to the original name.
  3. **Sequence digits are ASCII** in every locale. PRD 5.7 asks for locale-aware number tokens, but file names must sort the same in every app, OS and FTP server, and the 7 v1.0 languages all use ASCII digits anyway. Revisit if a language with its own digits is added.
  4. **Safe names:** `/ \ : * ? " < > |` and control characters become `_`; leading/trailing spaces and dots are removed; 200-character cap (exFAT allows 255 UTF-16 units).
  5. **Collisions** are checked ignoring case (exFAT, default APFS) against the destination and earlier names in the same import; a suffix `-2`, `-3`… is added. A RAW+JPEG pair takes one base name that is free for every extension.
  6. **Pairing:** files form one image when base name (ignoring case) and capture second match, across folders and card slots, which covers RAW-to-slot-1 / JPEG-to-slot-2. Without a capture time, only files in the same folder and slot pair. Within an image, files with the same name, size and capture second on different slots are duplicates (backup mode).
  7. **Choices:** formats (both, RAW only, JPEG only; an image without the other format keeps what it has) and slots (all, or one copy of each duplicate preferring slot N; files on one card only are always kept). Nothing is dropped silently: the import sheet (3.3e) shows the counts.
- Options considered: locale digits for `{seq}` (sorting breaks across tools); pairing by name only (folder roll-over and two bodies with the same counter would merge different photos); pairing by hash for duplicates (needs reading every file twice before the copy; name + size + time is enough to group, and ING-04 verifies the bytes that are copied).

