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
- Decision: apps/ios/LumenCore/Sources/CLumen symlinks to core/include and core/src, so SwiftPM compiles the engine directly. The app consumes it as a local package (apps/ios/project.yml, XcodeGen).
- Options considered: prebuilt XCFramework from CMake; SwiftPM symlinks.
- Reason: one source tree, no separate build step, and `swift test` works with only the Command Line Tools. Revisit when the core gains Metal shaders and LibRaw, which may need an XCFramework built by CMake.
