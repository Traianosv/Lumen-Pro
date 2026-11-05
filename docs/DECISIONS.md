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

## ADR-002 — OEF numeric units live in the key suffix
- Date: 2026-11-05
- Decision: A numeric field with a physical unit carries it as a key suffix (`temp_k`, `exposure_ev`, `angle_deg`). Unitless sliders use a documented range in the schema (`-100..100`, or `0..1` for opacity/normalised coordinates), and the schema `description` states the unit.
- Options considered: (a) unit suffix in key, matching the PRD 6.4 example; (b) `{"value": x, "unit": "ev"}` objects for every slider.
- Reason: (a) matches the PRD example and keeps files readable; (b) doubles file size and complicates every reader. Raised as a PRD inconsistency in docs/PRD-REVIEW.md, item 2.3.

## ADR-003 — Virtual copies and snapshots inside the OEF package
- Date: 2026-11-05
- Decision: `edit.json` is the master edit. Virtual copies (LIB-03) are `copies/<copy_id>/edit.json`. Snapshots (LIB-05) are stored in `edit.json` under `snapshots[]`, each a full copy of the settings with a name and timestamp.
- Options considered: separate top-level files per snapshot; storing snapshots only as history indices.
- Reason: the PRD 6.4 package does not define either (review item 2.3). Snapshots as history indices break if history is compacted.
