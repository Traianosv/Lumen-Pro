# Execution Playbook — building Lumen Pro with Claude Code

Follow this tab top to bottom: every step has a copy-paste prompt, the requirement IDs it covers, and the check that proves it is done. Export it to `docs/PLAYBOOK.md` next to `docs/PRD.md` so Claude Code can read it too.

## How to use this playbook

You never need to remember features: `docs/PROGRESS.md` remembers them, and every step below tells Claude Code exactly which requirement IDs to build next.

### The session ritual (every step, every time)

1. Open a **fresh** Claude Code session in the repo (or run `/clear`).
2. Paste **P-START** (below). Claude reads the PRD, the playbook, PROGRESS.md and DECISIONS.md and tells you what's next.
3. Paste the **step prompt** for that step. Claude enters plan mode and writes a plan.
4. Read the plan. Answer its questions. Reply **"Approved"** or correct it.
5. Claude implements with **P-LOOP**: tests first, code, run tests, fix, repeat.
6. Paste **P-REVIEW**. A separate reviewer subagent checks the work against the PRD.
7. Run the app on your **real iPad** for the checks marked "On device".
8. Paste **P-END**. Claude updates PROGRESS.md and DECISIONS.md, commits and pushes.
9. Tick the step in the checklist at the bottom of this tab.

### Rules you enforce

- One step per session. If a step feels too big, ask Claude to split it with **P-SPLIT**.
- Never move to the next phase until its **Gate** passes.
- Never accept "should work". Only passing tests, a build log, or what you saw on the iPad count.
- If Claude says something exists (an API, a library function, a setting), ask: "Show me the doc page."
- If a session goes wrong, don't argue: `git reset --hard` to the last good commit and start a fresh session.
- Keep App Store Connect keys, signing certificates and passwords out of the repo and out of Claude Code's reach.

### Files Claude Code relies on

| File | Purpose | Who updates it |
| --- | --- | --- |
| `docs/PRD.md` | What to build (export of the main tab) | You, when the PRD changes |
| `docs/PLAYBOOK.md` | How to build it (export of this tab) | You |
| `docs/PROGRESS.md` | Status of every requirement ID | Claude, at every P-END |
| `docs/DECISIONS.md` | Architecture decisions and why | Claude, when a decision is made |
| `docs/SPIKES.md` | Results of risky experiments | Claude, in phase 1 |
| `CLAUDE.md` | Permanent rules for Claude Code | You (Claude may propose edits) |
| `THIRD_PARTY_LICENSES.md` | Every dependency, version and licence | Claude, when adding a dependency |

## Step 0 — One-time setup

Do 0.1 by hand, then run 0.2 to 0.5 as Claude Code sessions; after this, every later step only needs the prompts below.

### 0.1 You do this by hand (about 2 hours)

- [ ] Mac with Xcode (latest stable), Homebrew, CMake, Rust (`rustup`), Python 3.12, Git.
- [ ] Apple Developer Program membership; a test iPad Pro (M-series) registered as a device.
- [ ] A private GitHub repo called `lumen`; clone it locally.
- [ ] Install Claude Code and sign in; open it inside the `lumen` folder.
- [ ] Export the PRD main tab as Markdown to `docs/PRD.md` and this tab to `docs/PLAYBOOK.md`.
- [ ] Put 20 sample RAW files you own the rights to (Canon CR3, Nikon NEF, Sony ARW, Fujifilm RAF, DNG) in `tests/golden/raw/`.
- [ ] Optional: install XcodeBuild MCP so Claude Code can build and run iOS targets directly.

### 0.2 Prompt — create CLAUDE.md

```
Create CLAUDE.md at the repo root with exactly this content, then commit it with the message "chore: add CLAUDE.md".

# Lumen Pro — rules for Claude Code

## Always read first
- docs/PRD.md (what), docs/PLAYBOOK.md (how), docs/PROGRESS.md (status), docs/DECISIONS.md (why).

## Scope
- Build only the requirement IDs named in the current step. Never implement P1/P2 items unless the step names them.
- Cite requirement IDs (e.g. CUL-01) in code comments, test names and commit messages.
- If the PRD is unclear or contradicts itself, stop and ask. Do not guess.

## Truthfulness
- Never claim something works unless a test, build log or command output in this session proves it. Quote the output.
- Before using any API or library function, open its official documentation and cite the URL in a comment. If you cannot find documentation, say so and propose an alternative.
- Never invent file paths, functions, versions or settings. Check they exist first.
- When you are unsure, say "I am not sure" and explain what would confirm it.

## Architecture
- Core engine: core/ (C++20) and core-rs/ (Rust). UI never calls third-party libraries directly; only through core/include/lumen.h.
- Originals are read-only. Edits go to OEF sidecars (spec/oef/schema.json). Writes are atomic (temp file, fsync, rename).
- No network calls outside core-rs/net, and only for FTP, sync and licensing.
- All AI runs on device through ml/runtime wrappers.

## Quality gates
- Tests first. Every requirement ID gets at least one test that names it.
- Golden render tests in tests/golden must stay within Delta E 2000 < 1.0.
- Performance tests for NFR-P targets; a regression over 10% fails the build.
- Commands: make test (core), cargo test (core-rs), make ios-test (Xcode tests).

## Dependencies
- Pin exact versions. Record each dependency, version, licence and URL in THIRD_PARTY_LICENSES.md.
- No GPL. No LGPL linked statically into the iOS app. Ask before adding any dependency.

## Style
- Swift 6 strict concurrency, SwiftUI, no force unwraps, no singletons except where documented.
- C++: clang-format (Google style, 100 cols), RAII, no exceptions across the C ABI.
- Rust: clippy clean, no unsafe outside ffi modules.

## Workflow
- Plan mode first; list the IDs, files, APIs (with doc links) and tests; wait for approval.
- Small commits after each passing test. Pull requests under 600 changed lines.
- At the end of a session, update docs/PROGRESS.md and docs/DECISIONS.md.

## Never
- Never read or write files in secrets/, *.p12, *.mobileprovision, .env.
- Never run destructive git commands (reset --hard, push --force) unless the user typed them.
- Never disable or skip a failing test to make the build pass.
```

### 0.3 Prompt — create PROGRESS.md, DECISIONS.md and SPIKES.md

```
Read docs/PRD.md completely. Create docs/PROGRESS.md containing one table per PRD module (ING, TET, LIB, CUL, RAW, ADJ, LOC, RET, GEO, BAT, META, CLR, EXP, AUT, AIE, GEN, CMP, CAP, HDR, PLT and all NFR IDs).
Columns: ID | Short title | Priority | Status | Tests | Notes. Status values: Not started, In progress, Done, Blocked.
Every ID in the PRD must appear exactly once. At the end, print a count of IDs per module and the total, and list any ID you found twice or with an unclear priority.
Also create docs/DECISIONS.md (empty ADR log with a template: ID, date, decision, options considered, reason) and docs/SPIKES.md (empty, with a template: spike, question, result, evidence, decision).
Commit with "docs: add progress, decisions and spikes logs".
```

Check: open PROGRESS.md and spot-check five IDs against the PRD.

### 0.4 Prompt — hooks and permissions

```
Create .claude/settings.json for this repo so that:
1. After any Edit or Write to files under core/, core-rs/ or apps/, a PostToolUse hook runs scripts/quick-check.sh (format + fast unit tests for the touched area) and shows failures to you.
2. A PreToolUse hook on Bash blocks commands containing "rm -rf /", "git push --force", "git reset --hard" and any access to secrets/.
3. Permissions deny reading secrets/**, **/*.p12, **/*.mobileprovision and .env.
Create scripts/quick-check.sh as an executable script that exits non-zero on failure. Look up the current Claude Code hooks and settings documentation first and cite the URL in a comment at the top of the script. Show me the final settings.json and explain each entry before committing.
```

### 0.5 Prompt — subagents

```
Create three project subagents in .claude/agents/, following the current Claude Code subagents documentation (cite the URL):
1. reviewer.md — read-only. Given a list of requirement IDs, checks the code and tests against docs/PRD.md, lists every gap, unverified claim, missing test, licence risk and security issue. Never edits files. Ends with PASS or FAIL.
2. test-writer.md — writes failing tests for given requirement IDs before implementation, with test names containing the ID.
3. doc-checker.md — for any API or library used in a diff, finds the official documentation page and reports whether the usage matches it.
Commit with "chore: add subagents".
```

### 0.6 Gate

- [ ] CLAUDE.md, settings.json, three subagents and the three docs files are committed.
- [ ] Running a test edit triggers the hook (ask Claude to add a comment to a file and confirm the check ran).

## Standard prompts

These eight prompts wrap every step; the step prompts later only add which IDs to build.

### P-START — open every session

```
Read CLAUDE.md, docs/PROGRESS.md, docs/DECISIONS.md and docs/SPIKES.md, then the parts of docs/PRD.md and docs/PLAYBOOK.md I name next.
Summarise in 10 lines or less: what is Done, what is In progress or Blocked, any failing tests on main (run the full test suite now and show the result), and which playbook step is next.
Do not change any files yet.
```

### P-PLAN — added automatically by each step prompt

```
Enter plan mode. For the requirement IDs in this step, write a plan that lists:
1. Each requirement ID and how you will satisfy it.
2. Files you will create or change.
3. Every external API or library function you will use, with its official documentation URL.
4. The tests that prove each ID (test name contains the ID), including performance tests for any NFR target.
5. Risks, assumptions, and open questions for me.
Do not write code until I reply "Approved".
```

### P-LOOP — after you approve the plan

```
Implement the approved plan in this order, one requirement ID at a time:
1. Use the test-writer subagent to write failing tests for the ID. Run them and show that they fail.
2. Write the code.
3. Run the tests for that area and show the output.
4. If anything fails, fix it and re-run. Never skip or weaken a test.
5. Commit with "feat(<module>): <ID> <short title>".
After all IDs: run the full test suite and the golden render tests, and show the summary.
If you hit something the plan did not expect, stop and tell me before changing direction.
```

### P-REVIEW — before you trust the step

```
Use the reviewer subagent on the requirement IDs of this step, then the doc-checker subagent on today's diff.
Report every finding with file and line. Fix all FAIL items, re-run tests, and show me the final reviewer verdict.
```

### P-END — close every session

```
Update docs/PROGRESS.md for every ID touched today (status, test names, notes).
Add any decision you made to docs/DECISIONS.md.
List anything I must check on a real iPad, as a numbered checklist.
Commit, push the branch, and open a pull request titled with the step name, with a summary and the test results.
```

### P-BUG — when something is broken

```
Bug: <what you saw, on which device, steps to reproduce, screenshot or log>.
First write a failing test that reproduces it and show it failing. Then find the root cause and explain it before fixing. Then fix, show the test passing, run the full suite, and commit as "fix(<module>): <short title>".
```

### P-STUCK — when Claude goes in circles (twice the same failure)

```
Stop. Do not change code. Summarise: what you tried, the exact error output, and three different hypotheses for the cause with how to test each. Search the official documentation and issue trackers for the error. Then propose the smallest experiment to tell the hypotheses apart.
```

If it is still stuck after this, start a fresh session with P-START and paste its summary.

### P-SPLIT — when a step is too big

```
This step is too big for one session. Split its requirement IDs into sub-steps that each fit one session (one module, under 600 changed lines, each independently testable). Write them into docs/PROGRESS.md under "Sub-steps" and stop.
```

## Phase 1 — Foundation and spikes (weeks 1 to 6)

Phase 1 builds the empty skeleton and proves the five riskiest assumptions before any feature depends on them. Start every step with P-START.

### 1.1 Monorepo scaffold

Covers: PRD 6.2, 6.7.

```
Read docs/PRD.md sections 6.1, 6.2 and 6.7. Then follow P-PLAN.
Goal: scaffold the repository exactly as in 6.7: core/ (CMake, C++20), core-rs/ (Cargo workspace with crates oef, c2pa_bridge, net, crypto, ffi), shaders/, ml/, apps/ios/ (Xcode project, SwiftUI app target "Lumen", unit-test and UI-test targets, iPadOS 18 minimum), spec/oef/, tests/golden/, docs/.
Add a top-level Makefile with targets: core, rs, ios, test, ios-test, golden, perf, lint.
Add GitHub Actions CI on macOS that builds all three and runs tests on every pull request.
The app should launch to an empty screen that shows the core engine version string returned through the C ABI (proves Swift -> C -> C++ works).
```

Done when: CI is green; the app launches on simulator and shows the engine version. On device: install on your iPad from Xcode and confirm the version string shows.

### 1.2 C ABI and Swift bridge

Covers: PRD 6.1 (C ABI rule).

```
Follow P-PLAN. Design core/include/lumen.h as a stable C ABI: opaque handles (lumen_engine, lumen_image, lumen_render_job), explicit create/destroy, error codes plus a lumen_last_error() string, no C++ types or exceptions across the boundary, thread-safety documented per function.
Wrap it in a Swift package apps/ios/LumenCore with async/await APIs and automatic handle cleanup.
Write tests for creation, destruction, error paths and concurrent use from 8 threads. Run them under Address Sanitizer and Thread Sanitizer and show the results.
Record the ABI design as ADR-001 in docs/DECISIONS.md.
```

Done when: tests pass with ASan and TSan clean.

### 1.3 Golden-test and performance harness

Covers: NFR-P (harness), quality gates in CLAUDE.md.

```
Follow P-PLAN. Build tests/golden: a runner that renders each RAW in tests/golden/raw/ with a named settings file, compares to tests/golden/expected/ using CIEDE2000 (average and 99th percentile), writes a diff heat-map PNG on failure, and fails when average Delta E >= 1.0.
Add "make golden-update" to regenerate expected images, which must refuse to run unless I pass CONFIRM=1.
Build a perf harness that times named operations on device (XCTest metrics) and compares against baselines in tests/perf/baselines.json, failing on >10% regression.
Use the expected images from a trusted reference (I will supply exported TIFFs later); for now create the harness and one placeholder test.
```

Done when: `make golden` and `make perf` run and report.

### 1.4 Spikes — run each as its own session

For each spike, paste this prompt with the spike text filled in. Results go into docs/SPIKES.md. If a spike fails, update the PRD before Phase 2.

```
This is a spike, not production code. Work in spikes/<name>/ and do not touch the main app.
Question: <spike question>.
Success criteria: <criteria>.
Use only official documentation and cite every URL. Build the smallest thing that answers the question, run it, and record the exact result (numbers, logs, screenshots I take on device) in docs/SPIKES.md with a recommendation: proceed, change approach, or drop the feature.
```

| Spike | Question | Success criteria |
| --- | --- | --- |
| S1 LibRaw on iOS | Does LibRaw build for iOS arm64 under its CDDL option and decode CR3, NEF, ARW, RAF and DNG? | All five decode on the iPad; decode time of a 45 MP file under 1.5 s |
| S2 Colorimeter | Can a Calibrite or Datacolor colorimeter be read from iPadOS over USB-C without an MFi agreement? | Raw XYZ readings received in an app on the iPad; else document the desktop-helper fallback |
| S3 Tethering | Can ImageCaptureCore on iPadOS trigger the shutter and receive RAW files from Canon, Nikon and Sony bodies? | Shutter fires and the RAW arrives in under 3 s over USB-C |
| S4 Metal pipeline | Can a Metal compute pipeline process a 45 MP 32-bit float image fast enough for live sliders? | 60 fps on a 2560 px preview; full-res render under 600 ms |
| S5 Core ML | Can a segmentation model and a small denoise model run on the Neural Engine within targets? | Subject mask under 1.5 s; denoise of a 45 MP file under 10 s; model licence allows commercial use |
| S6 C2PA | Does c2pa-rs read a Nikon/Leica C2PA manifest and append a signed edit action on iOS? | Round trip verified with an external C2PA viewer |

### 1.5 Open Edit Format (OEF) v1

Covers: AUT-03, NFR-R1, NFR-R2, LIB-04.

```
Read docs/PRD.md section 6.4. Follow P-PLAN.
Write spec/oef/schema.json (JSON Schema draft 2020-12) for edit.json and history.jsonl exactly as in 6.4, with units for every numeric field and an oef_version field.
Implement core-rs/oef: read, validate, write (atomic: temp file, fsync, rename), append history, migrate between versions, and rebuild an index entry from a sidecar.
Tests: round trip of 50 generated edits; corrupted file handling; power-loss simulation (kill mid-write, original sidecar intact); schema validation of every write.
Write spec/oef/README.md documenting the format for third parties, under CC BY 4.0.
```

Done when: all tests pass; the README explains every field.

### Phase 1 Gate

- [ ] CI green on main; app runs on the iPad.
- [ ] All six spikes recorded in SPIKES.md with a decision; PRD updated where a spike failed.
- [ ] OEF schema and library merged.

## Phase 2 — RAW engine (weeks 7 to 16)

Phase 2 builds the image quality that everything else depends on; it ends only when golden renders pass. Each prompt below starts after P-START and is followed by P-LOOP, P-REVIEW and P-END.

### 2.1 RAW decode

```
Read docs/PRD.md 4.5 and docs/SPIKES.md (S1). Follow P-PLAN for RAW-01 and RAW-02.
Integrate LibRaw (pinned version, CDDL option, recorded in THIRD_PARTY_LICENSES.md) in core/decode.
Expose: open file -> metadata (EXIF, MakerNotes basics, embedded JPEG), raw mosaic buffer with black/white levels, CFA pattern (Bayer or X-Trans), camera colour matrices.
Also decode JPEG, HEIC, TIFF and PNG through platform codecs behind the same interface.
Tests: every file in tests/golden/raw decodes; metadata matches exiftool output for 10 fields; corrupted files fail cleanly.
Add scripts/camera-support-report.sh that lists supported camera models from LibRaw, for RAW-02 tracking.
```

### 2.2 GPU render graph

```
Read docs/PRD.md 6.3 and SPIKES.md (S4). Follow P-PLAN for RAW-09.
Build core/pipeline: a fixed-order node graph matching the 14 stages in 6.3, 32-bit float, Rec.2020 linear working space, tiled processing for files up to 150 MP, per-node cache keyed by a hash of upstream settings so moving one slider re-renders only downstream nodes.
Shaders in shaders/ written in Slang and compiled to Metal; if Slang to Metal is not viable, record ADR and write MSL directly behind an abstraction.
Two render modes: interactive preview (screen size, 60 fps target) and full-resolution export.
Tests: cache invalidation correctness; tiled vs untiled output identical (max channel difference < 1e-4); perf tests for NFR-P2 and NFR-P3.
```

### 2.3 Demosaic

```
Follow P-PLAN for RAW-03. Implement RCD and AMaZE-style demosaic for Bayer, and Markesteijn 3-pass for X-Trans, as GPU nodes. Cite the papers or reference implementations and their licences; do not copy GPL code.
Tests: golden comparisons on all sample RAWs; zipper and maze artefact test charts; performance under 150 ms for 45 MP on device.
```

### 2.4 Colour management core and camera profiles

```
Follow P-PLAN for CLR-01 and RAW-04. Integrate LittleCMS 2 (pinned). Implement: camera matrix -> working space; DCP profile support (forward matrices, hue/sat maps, look tables); ICC input profiles; a ColorChecker-based profile builder (detect chart, fit matrix + LUT); display transform to the current screen profile; output transforms for sRGB, Display P3, Adobe RGB, ProPhoto, Rec.2020.
Tests: known XYZ patches round-trip within Delta E < 0.5; profile builder on a reference chart image.
```

### 2.5 Lens corrections and highlight recovery

```
Follow P-PLAN for RAW-05 and RAW-06. Use the Lensfun database as data only (CC BY-SA; record attribution) and write our own correction maths for distortion (poly3, poly5, ptlens), vignetting and transverse CA. Also read embedded lens correction data where cameras provide it.
Implement highlight reconstruction that rebuilds clipped channels from unclipped ones with a smooth blend.
Tests: straight-line test chart residual distortion < 0.1%; clipped-sky golden images.
```

### 2.6 Global adjustments

```
Read docs/PRD.md 4.6. Follow P-PLAN for ADJ-01 to ADJ-11. Split with P-SPLIT if needed (suggested: tone, colour, detail, effects).
Each adjustment: a pipeline node, an OEF field with units, defaults that leave the image unchanged, and a documented range.
Tests per ID: neutral defaults produce identical output; known inputs give expected outputs; golden images for each tool at three strengths.
```

### 2.7 Basic export (needed to verify the engine)

```
Follow P-PLAN for EXP-01 and EXP-02 (formats JPEG, 16-bit TIFF, PNG, DNG first; HEIC, AVIF, JPEG XL and layered files can be a later sub-step).
Implement export presets with size, resolution, colour space, output sharpening, metadata scope and file-naming tokens.
Tests: exported files open in macOS Preview and exiftool shows the right profile and metadata; export matches the full-res render pixel for pixel before encoding.
```

### Phase 2 Gate

- [ ] All golden renders pass (average Delta E < 1.0) against reference exports you supply.
- [ ] NFR-P2 and NFR-P3 met on the iPad.
- [ ] You compare 20 of your own RAWs side by side with Lightroom exports and write your verdict in DECISIONS.md.

## Phase 3 — App shell, library, ingest and cull (weeks 17 to 24)

Phase 3 turns the engine into an app a photographer can use for culling a real shoot.

### 3.1 App shell and design system

```
Read docs/PRD.md 7.1 and 7.6. Follow P-PLAN.
Build the SwiftUI app shell: tab bar with Library, Cull, Edit, Retouch, Deliver; an 18% grey neutral theme plus dark; a Metal-backed canvas view with pan, pinch-zoom and 100% zoom; the right tool panel (380 pt) on iPad and a bottom sheet on iPhone; a reusable precision slider (typed value, two-finger fine drag at 10x, keyboard arrows, double-tap reset); a keyboard shortcut map with an overlay (hold Cmd).
Accessibility labels on every control (5.6). All strings in a String Catalog.
UI tests: navigation, slider precision input, shortcut overlay.
```

On device: check the slider feels precise with finger, Pencil and keyboard.

### 3.2 Library and database

```
Read docs/PRD.md 4.3 and 6.5. Follow P-PLAN for LIB-01 to LIB-07.
SQLite via GRDB with FTS5; tables as in 6.5; the database is a rebuildable cache over OEF sidecars ("Rebuild library" command). Jobs, collections, smart collections (rule builder over any metadata or edit field), virtual copies, snapshots, history, faceted search, and smart previews (2560 px lossy DNG) for offline originals.
File-based: originals stay in user-visible folders via security-scoped bookmarks; support external drives and track volumes.
Tests: rebuild from sidecars restores everything; 100,000 synthetic assets search under 300 ms (NFR-P10); external drive removal and reconnection.
```

### 3.3 Ingest

```
Read docs/PRD.md 4.1 and flow 7.2 steps 1 to 3. Follow P-PLAN for ING-01 to ING-09.
Sources: SD/CFexpress readers and Files (UIDocumentPicker / FileManager), cameras over USB-C via ImageCaptureCore (per SPIKES.md S3).
Show embedded JPEG previews within 1 s of mount; selection by date, folder, in-camera rating or protect flag; copy with xxHash64 verification to primary and backup destinations at once; resumable after interruption; rename templates; RAW+JPEG and dual-slot pairing; apply IPTC template, keywords and develop preset on import; background import while culling.
Edge cases from 7.7: card removed mid-copy, low storage.
Tests: checksum mismatch detection; resume after simulated unplug; rename token output; throughput test for NFR-P5.
```

On device: import a real 64 GB card; pull it out mid-copy; reinsert; confirm resume and verification.

### 3.4 Cull workspace

```
Read docs/PRD.md 4.4 and 7.2 step 4. Follow P-PLAN for CUL-01 to CUL-05.
Full-screen loupe on embedded previews with predictive prefetch (next 10, previous 3) to hit under 80 ms (NFR-P1); flags, stars, colour labels with Lightroom-style shortcuts (P, X, U, 0-5, 6-9) and Pencil gestures; synced 100% zoom across consecutive images; compare (2-up) and survey (up to 9); burst stacking by time gap and visual similarity.
Tests: perf test for NFR-P1 on 3,000 files; shortcut tests; stack grouping accuracy on a labelled burst set.
```

### 3.5 Cull AI

```
Read docs/PRD.md 4.4 (CUL-06) and 6.6, and SPIKES.md (S5). Follow P-PLAN for CUL-06.
On-device scores per image from embedded previews: eye sharpness and eyes-open per face (Apple Vision face landmarks plus a small classifier), motion blur, exposure, duplicates. Show as badges and filters; never delete or reject automatically.
All models in ml/ with licence records and an evaluation script; report precision and recall on a labelled set of 500 images I provide.
Tests: score stability; badge filters; under 20 ms per image.
```

### Phase 3 Gate

- [ ] You ingest and cull a real 3,000-image shoot on the iPad without a laptop.
- [ ] NFR-P1, NFR-P5, NFR-P10 pass on device.
- [ ] Eyes-closed detection precision at least 90% on your labelled set.

## Phase 4 — Edit, retouch and AI enhancement (weeks 25 to 38)

Phase 4 delivers the editing and retouching tools; finish 4.1 to 4.6 before the AI tools in 4.7 and 4.8.

### 4.1 Edit workspace

```
Read docs/PRD.md 7.1, 7.6 and 4.6. Follow P-PLAN.
Wire every ADJ tool into the Edit workspace panels (Light, Colour, Detail, Optics, Geometry, Layers, Effects, Metadata) using the precision slider; histogram with EXIF; before/after split and toggle; clipping overlay (CLR-06); history scrubber and snapshots; undo/redo; copy/paste settings shortcut.
Edits autosave to OEF every 2 s and on backgrounding (NFR-R5).
UI tests for each panel; perf test NFR-P3 while dragging any slider.
```

### 4.2 Layers and masks

```
Read docs/PRD.md 4.7. Follow P-PLAN for LOC-01 to LOC-08 and AIE-07.
Adjustment layers with opacity and blend modes; brush with Pencil pressure and tilt (size, flow, feather) and hover preview; linear and radial gradients; luminance, colour and depth range masks; add, subtract, intersect, invert; mask overlay views; feather and edge sliders on AI masks.
AI masks (subject, sky, background, people, person parts, tap-to-select object) using the segmentation model from SPIKES.md S5; masks store their recipe in OEF and a cached raster; recomputed per image when synced (LOC-07).
Tests: mask maths correctness; OEF round trip with masks; perf NFR-P6.
```

On device: paint a mask with Pencil and check pressure and hover feel right.

### 4.3 Healing, clone, remove and dust

```
Read docs/PRD.md 4.8. Follow P-PLAN for RET-01, RET-02 and RET-07.
Heal, clone and content-aware remove with an on-device inpainting model (removal only, no invented subjects); pixel layers stored as lossless tiles in the OEF package; dust spot visualiser and auto dust removal synced across a selection.
Tests: OEF round trip with pixel layers; sync of dust spots across 50 images.
```

### 4.4 Portrait retouching

```
Follow P-PLAN for RET-03, RET-04, RET-05 and AIE-05.
Frequency separation (2-band and 3-band; Gaussian and edge-preserving blur choices) that auto-builds layers; dodge and burn on neutral layers with Pencil pressure and a luminosity helper view; AI skin smoothing that preserves texture; auto blemish and acne removal that keeps freckles and moles by default.
Tests: frequency separation recombines to the original within 1 code value when untouched; golden images for skin tools.
```

On device: retouch 5 portraits yourself and note anything that feels slower than Photoshop.

### 4.5 Geometry

```
Follow P-PLAN for GEO-01 and GEO-02. Crop with aspect presets and overlays; straighten and auto-level; Upright (auto, vertical, guided with drawn lines) and manual transform.
Tests: guided Upright on architecture test images; crop stored in normalised coordinates in OEF.
```

### 4.6 Batch and presets

```
Follow P-PLAN for BAT-01 to BAT-04. Copy/paste with a module checklist; sync across selection and auto-sync mode; match exposure and white balance to a reference image; presets and adaptive presets whose masks recompute per image. Import Lightroom .xmp presets for the settings we support and report what was skipped.
Tests: sync 500 images under 30 s; preset import report accuracy.
```

### 4.7 AI enhancement tools

```
Read docs/PRD.md 4.15. Follow P-PLAN for AIE-01, AIE-02, AIE-03 and AIE-04. Use P-SPLIT: one session per ID.
AI Sharpen (motion and focus blur), 2x/4x upscale up to 100 MP, Lens Blur with editable depth map and bokeh controls, distraction removal (people, wires, reflections, including shadows).
For every model: licence check, size budget (under 150 MB each), INT8/FP16 quantisation, tiled processing, thermal handling (NFR-R6), and an evaluation report in ml/eval/ comparing against a baseline.
```

### 4.8 Natural-language search

```
Follow P-PLAN for AIE-08. Compute on-device image embeddings during ingest (background, on charger for large jobs), store them in SQLite, and add a search bar that matches text queries to images, combined with metadata filters.
Tests: top-10 precision on a labelled query set of 50 queries I provide.
```

### Phase 4 Gate

- [ ] A pro retoucher (or you) completes 10 portrait retouches on the iPad and signs off quality.
- [ ] All Phase 4 golden and perf tests pass on device.

## Phase 5 — AI, colour, metadata and delivery (weeks 39 to 50)

Phase 5 adds the features that put Lumen Pro ahead of Adobe: style AI, denoise, screen profiling, IPTC, FTP and provenance.

### 5.1 RAW denoise

```
Read docs/PRD.md 4.5 (RAW-07) and 6.6. Follow P-PLAN.
Training track (ml/denoise): data loader for licensed RAW noisy/clean pairs I provide, a U-Net on mosaic data (Bayer and X-Trans variants), training script for a cloud GPU, evaluation (PSNR, SSIM, and visual crops at ISO 3200, 6400, 12800), export to Core ML with FP16.
App track: a pipeline node before demosaic, tiled, with a strength slider and "Create denoised DNG" option.
Do not start training; produce the scripts, a README with exact commands and expected cost, and run a 10-minute smoke training on CPU to prove the pipeline works.
```

You: run the real training on a rented GPU, then paste the eval report into the next session.

### 5.2 Personal Style Model

```
Read docs/PRD.md 4.10, 4.15 (AIE-06) and flow 7.5. Follow P-PLAN for BAT-05, BAT-06 and AIE-06.
Features per image: on-device image embedding + EXIF (ISO, shutter, aperture, focal, WB as shot, scene tags). Targets: every global slider value in OEF. Model: gradient-boosted trees per slider (or a small MLP if trees fail), trained on device in a background task on charger.
UI: train from 200+ selected images, held-out test view (suggestion vs user edit, accuracy score), confidence per image, suggestions always editable sliders, multiple named profiles.
Tests: training on a synthetic dataset recovers known mappings; training of 500 images under 5 minutes on device (NFR-P9); acceptance metric logged locally.
```

On device: train on 300 of your own edited images; record how many suggestions you accept unchanged.

### 5.3 Display profiling and colour checks

```
Read docs/PRD.md 4.12, flow 7.4 and SPIKES.md (S2). Follow P-PLAN for CLR-02 to CLR-06.
Implement the profiling method chosen in the spike (direct USB-C, or desktop helper that produces an ICC profile). Patch sequence, measurement, matrix + 1D LUT profile, validation report with Delta E 2000 per patch, profile age reminder after 30 days.
System checks with guidance: True Tone, Night Shift, auto-brightness, Reduce White Point, Low Power Mode.
Soft proofing with printer/paper ICC profiles and gamut warning overlay.
Tests: profile maths on recorded measurement files; soft-proof transforms against LittleCMS reference output.
```

On device: profile your iPad and compare a print or a calibrated monitor side by side.

### 5.4 HDR

```
Follow P-PLAN for CLR-07 and HDR-01. HDR editing on HDR displays with a headroom limit slider and an SDR preview; export JPEG with gain map (Ultra HDR / ISO 21496-1), HEIC and AVIF HDR. Cite the format specifications.
Tests: exported files show HDR in iOS Photos and pass a gain-map validator.
```

### 5.5 Metadata and IPTC

```
Read docs/PRD.md 4.11 and flow 7.3. Follow P-PLAN for META-01 to META-06.
EXIF viewer with focus-point overlay; full IPTC Core and Extension editor with show/hide fields; templates with variables; batch captioning; code replacements imported from CSV; hierarchical keywords with synonyms and keyword sets. Read and write IPTC/XMP in exported files and in OEF.
Tests: round trip of every IPTC field through export, verified with exiftool; code replacement expansion; 200-image batch caption under 2 s.
```

### 5.6 Export, watermarks and FTP delivery

```
Follow P-PLAN for EXP-01 (remaining formats), EXP-03 to EXP-06.
HEIC, AVIF, JPEG XL and layered TIFF/PSD; watermarks with placement rules; background export queue with notifications; FTP, FTPS and SFTP with saved destinations in Keychain (NFR-S4), queue, retry and resume; share to Files, Photos, AirDrop, email.
Tests: export throughput NFR-P8; FTP against a local test server including dropped connections.
```

On device: send 20 images to a real FTP server over phone hotspot.

### 5.7 Provenance and portability

```
Follow P-PLAN for AUT-01, AUT-02, AUT-04 and AUT-05, using SPIKES.md S6.
Read and preserve camera C2PA manifests; append signed actions for every edit at export; mark AI-assisted steps; XMP fallback for basic settings; "edit bundle" export (originals + OEF + previews).
Tests: verify exports with an external C2PA verifier; XMP opens in another raw editor with crop, WB, exposure, ratings and keywords intact.
```

### 5.8 Privacy, accessibility and localisation pass

```
Read docs/PRD.md 5.4, 5.6 and 5.7. Follow P-PLAN.
Audit the codebase: prove there are no network calls outside core-rs/net (static check script plus a runtime test with networking blocked); add opt-in crash reporting without image data; app lock with Face ID; per-job encryption at rest.
Accessibility audit with the Xcode Accessibility Inspector; fix every issue. Translate all strings into the 7 v1.0 languages using a translation file I will review.
```

### Phase 5 Gate

- [ ] Style acceptance at least 70% on your own images.
- [ ] Display profile validation average Delta E under 2.
- [ ] Flow B (photojournalist, file in 5 minutes) works end to end on the iPad.

## Phase 6 — Hardening, App Store and launch (weeks 51 to 60)

Phase 6 turns a working app into a shippable one: speed, stability, licensing, onboarding, store listing and beta.

### 6.1 Performance pass

```
Read docs/PRD.md 5.2. Follow P-PLAN.
Run every NFR-P1 to NFR-P10 test on the iPad Pro and the iPad Air reference devices and on an iPhone 15 Pro. Produce a table of target vs measured. For every miss: profile with Instruments (Time Profiler, Metal System Trace, Allocations), explain the cause, fix, re-measure. Also measure cold launch time and memory peak with a 45 MP file open; target launch under 1.5 s and no memory warning.
```

### 6.2 Reliability and edge states

```
Read docs/PRD.md 5.3 and 7.7. Follow P-PLAN.
Implement and test every edge state in 7.7. Add a fuzz test for OEF parsing and RAW decode (1,000 mutated files, no crash). Add a soak test: cull and edit 3,000 images in one session with no memory growth beyond 10%. Thermal: verify long exports slow down and resume under thermal pressure (NFR-R6).
Target crash-free sessions at least 99.8% (NFR-R4) in TestFlight.
```

### 6.3 Licensing and purchases

```
Read docs/PRD.md 8.1. Follow P-PLAN.
Implement purchases with StoreKit 2 (cite Apple docs): a 14-day full trial (watermark on export after day 14), a non-consumable "Pro licence", and an optional yearly "Update plan" that unlocks features released after the purchase date while keeping everything already unlocked. Licence check works 60 days offline (5.5). Restore purchases. Family Sharing setting.
Confirm App Store Review Guidelines on trials and paid upgrades allow this design, quote the relevant guideline numbers, and propose changes if they do not.
Tests: StoreKit configuration file tests for every purchase state, expiry, refund and offline.
```

### 6.4 Onboarding and first run

```
Follow P-PLAN. First-run flow: welcome, choose persona (wedding, press, portrait, landscape, commercial) to set default workspace and shortcuts, colour setup (flow 7.4, skippable), import first card, optional style-model training later. Include an empty-state sample job with 10 bundled RAWs I supply. Max 5 screens before the user sees images.
UI tests for every path including skip.
```

### 6.5 App Store listing and compliance

```
Follow P-PLAN. Prepare (do not submit):
1. App Privacy "nutrition label" answers that match the actual code (no data collected by default; crash reports opt-in). Show me the code that justifies each answer.
2. Privacy policy and terms (plain language, GDPR) as Markdown for my website.
3. App Store description, keywords, subtitle and What's New, in English and Greek; claims must be true and match shipped features.
4. A screenshot plan for iPad 13" and iPhone 6.9": 8 scenes with captions; automate captures with UI tests.
5. Export compliance answer for encryption (we use standard encryption for sync and FTP).
6. A pre-submission checklist against the current App Store Review Guidelines, with links.
```

You: create the App Store Connect record, upload screenshots, enrol in the App Store Small Business Program if eligible, and submit.

### 6.6 TestFlight beta (50 professional photographers)

```
Follow P-PLAN. Add an in-app "Send feedback" sheet (screenshot + text + optional log, no images unless the user attaches one). Write the beta tester guide: what to test (flows A to D in PRD 7.2 to 7.5), how to report, known issues. Create a GitHub issue template for beta bugs with device, iPadOS version, steps, expected, actual.
Each week I will paste the top 20 beta issues; triage them into P0 (blocks launch), P1, P2 with a reason each.
```

Repeat weekly: paste the issues, then fix P0s with P-BUG one per session.

### 6.7 Release candidate

```
Run the full test suite, golden renders and perf tests on all reference devices and show results. Confirm docs/PROGRESS.md shows every P0 ID as Done with test names. List any P0 not Done. Bump version to 1.0.0, write release notes from merged PRs, tag the release, and produce the archive build steps for me to run in Xcode.
```

### Phase 6 Gate (launch)

- [ ] Every P0 ID Done in PROGRESS.md, each with a passing test.
- [ ] Crash-free sessions at least 99.8% over the last two TestFlight weeks.
- [ ] Flow A (wedding, card to delivery) done by three beta photographers on real jobs.
- [ ] App Review approved; launch.

## After v1.0 — backlog and step checklist

After launch, use one generic prompt per module; the PRD already holds the details.

### Generic module prompt (any P1 or P2 module)

```
Read docs/PRD.md section <section> and docs/PROGRESS.md. Follow P-PLAN for <IDs>. Respect everything already shipped in v1.0: no breaking changes to OEF without a migration and a version bump; no regressions in golden or perf tests.
```

| Release | Module | Section | IDs |
| --- | --- | --- | --- |
| v1.1 | Tethering | 4.2 | TET-01 to TET-04 |
| v1.1 | HDR, panorama, focus stacking | 4.9 | GEO-03 to GEO-05 |
| v1.1 | Generative tools (opt-in) | 4.16 | GEN-01 to GEN-03 |
| v1.1 | Compositing | 4.17 | CMP-01 to CMP-04 |
| v1.1 | Pro camera | 4.18 | CAP-01 to CAP-04 |
| v1.1 | Library extras | 4.3, 4.4 | LIB-08, LIB-09, CUL-07, CUL-08, ING-10, ING-11 |
| v1.1 | Style and metadata extras | 4.10, 4.11 | BAT-07 to BAT-09, META-07, META-08 |
| v1.1 | Retouch and AI extras | 4.8, 4.15 | RET-06, AIE-09, AIE-10 |
| v1.1 | Android app | 6.2 | Port apps/ios to apps/android with Compose; same core |
| v1.2 | Client proofing and web viewer | 4.13, 4.18 | EXP-07, PLT-02, TET-05 |
| v1.2 | Tutorials | 4.18 | PLT-01 |
| v1.2 | Personal culling model | 4.4 | CUL-09 |
| v2.0 | macOS app and plugin SDK | 4.18 | PLT-03, PLT-04 |

For the Android port, start with this prompt:

```
Read docs/PRD.md 5.1, 6.1 and 6.2 and the iOS app structure. Follow P-PLAN. Create apps/android (Kotlin, Jetpack Compose, minimum Android 14) using the same core engine through JNI, Vulkan for shaders and LiteRT for models. Port one workspace per session in this order: shell, library, ingest, cull, edit, retouch, deliver. Every iOS UI test gets an Android equivalent.
```

### Step checklist — tick as you go

- [ ] 0.1 Manual setup
- [ ] 0.2 CLAUDE.md
- [ ] 0.3 PROGRESS, DECISIONS, SPIKES
- [ ] 0.4 Hooks and permissions
- [ ] 0.5 Subagents
- [ ] 1.1 Monorepo scaffold
- [ ] 1.2 C ABI and Swift bridge
- [ ] 1.3 Golden and perf harness
- [ ] 1.4 Spikes S1 to S6
- [ ] 1.5 OEF v1
- [ ] Phase 1 Gate
- [ ] 2.1 RAW decode
- [ ] 2.2 GPU render graph
- [ ] 2.3 Demosaic
- [ ] 2.4 Colour core and camera profiles
- [ ] 2.5 Lens and highlights
- [ ] 2.6 Global adjustments
- [ ] 2.7 Basic export
- [ ] Phase 2 Gate
- [ ] 3.1 App shell
- [ ] 3.2 Library
- [ ] 3.3 Ingest
- [ ] 3.4 Cull workspace
- [ ] 3.5 Cull AI
- [ ] Phase 3 Gate
- [ ] 4.1 Edit workspace
- [ ] 4.2 Layers and masks
- [ ] 4.3 Heal, clone, remove, dust
- [ ] 4.4 Portrait retouching
- [ ] 4.5 Geometry
- [ ] 4.6 Batch and presets
- [ ] 4.7 AI enhancement (AIE-01 to AIE-04)
- [ ] 4.8 Natural-language search
- [ ] Phase 4 Gate
- [ ] 5.1 RAW denoise
- [ ] 5.2 Personal Style Model
- [ ] 5.3 Display profiling
- [ ] 5.4 HDR
- [ ] 5.5 Metadata and IPTC
- [ ] 5.6 Export and FTP
- [ ] 5.7 Provenance and portability
- [ ] 5.8 Privacy, accessibility, localisation
- [ ] Phase 5 Gate
- [ ] 6.1 Performance pass
- [ ] 6.2 Reliability
- [ ] 6.3 Licensing and purchases
- [ ] 6.4 Onboarding
- [ ] 6.5 App Store listing
- [ ] 6.6 TestFlight beta
- [ ] 6.7 Release candidate
- [ ] Launch
