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
- Commands: make test (core + core-rs + Swift bridge), make mac-snapshot (render screens to PNG), make ios-test (Xcode tests).
- This Mac has no Xcode (ADR-006): iOS-only code is verified only by CI. Never claim an iOS build or UI test passed without a CI run link.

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
