# PRD review — Lumen Pro (Tab 1 + Execution Playbook)

Reviewed 2026-11-05 against the doc revision of 2026-11-04. Scope: internal consistency, feasibility, licensing, App Store risk, and whether the playbook covers every P0.

**Verdict:** the product thesis is sharp and the build method (IDs, tests first, gates, spikes) is strong. Before Phase 2, fix 12 contradictions that will otherwise produce a wrong `PROGRESS.md` and conflicting tests, and cut scope: 96 P0 IDs + 22 NFRs in 60 solo weeks is about 3 working days per requirement, including AI model training, colour science and an App Store launch.

## 1. Contradictions to fix in the PRD (blocking for PROGRESS.md)

| # | Where | Problem | Suggested fix |
|---|---|---|---|
| C1 | 4 intro | Says "14 modules"; there are 20 prefixes (ING … PLT, plus HDR). | "20 modules". |
| C2 | 4.12 vs 3.2 / HDR-01 | CLR-07 is listed P1, but HDR-01 and 3.2 say it is promoted to P0. | Change CLR-07 to P0 in the table. |
| C3 | 4.5, 6.6 vs AIE-02 | RAW-08 (P1) is "replaced" by AIE-02 (P0); 6.6 still lists super-resolution as P1. | Mark RAW-08 "Superseded by AIE-02"; update 6.6. |
| C4 | 4.8 vs AIE-04 | RET-08 (P2) is "replaced" by AIE-04 (P0) but still listed. | Mark RET-08 superseded. |
| C5 | 4.13 vs PLT-02 | PLT-02 says EXP-07 is promoted to P1; EXP-07 is still P2; playbook schedules both for v1.2. | Pick one: P1/v1.1 or P2/v1.2. |
| C6 | 1.3 G4 vs 6.4 | G4 names the sidecar `.lumen.json`; 6.4 defines a folder package `IMG_0001.lumen/`. | Use the package name everywhere. |
| C7 | 8.3 | Roadmap figure says "6 phases, 52 weeks"; text and playbook say 60 weeks. | Redraw the figure for 60 weeks. |
| C8 | 8.3 vs playbook 4.7/4.8 | PRD: run AIE-01..08 *after* the Phase 4 gate. Playbook: AIE tools are steps *inside* Phase 4, before its gate. | Pick one; the playbook order is more practical. |
| C9 | 5.4 NFR-S1 vs 6.6, 7.7, NFR-S2, GEN-02 | Network is allowed only for sync, FTP, licence. But models are "downloaded once over HTTPS", unsupported cameras are "logged (with consent)", crash reports are opt-in uploads, and GEN-02 calls a user-chosen API. | List every permitted network purpose in NFR-S1 and the CLAUDE.md network rule. |
| C10 | 4.2 TET-01 vs 6.2 / 8.4 | TET-01 suggests a "libgphoto2 port" (LGPL); 6.2 and the risk table forbid it. | Delete "or libgphoto2 port". |
| C11 | 8.5 vs playbook 0.2 | Two different CLAUDE.md texts (e.g. `xcodebuild test` vs `make ios-test`). | The playbook version wins; drop the PRD copy or point to it. |
| C12 | GEN-04 (P0) | The only P0 not scheduled in any playbook step. | Add a guard test in 5.2 (style profiles reject generative ops) and in OEF schema. |

## 2. Technical issues

1. **NFR-P2 vs spike S1.** First full-quality render must be under 600 ms, but S1 accepts LibRaw decode of a 45 MP file at up to 1.5 s. Both cannot hold unless P2 is measured from a cached decode, or the decode is the embedded preview. Define what P2 starts from.
2. **Pipeline order 6.3.** Highlight reconstruction (step 6) runs after the camera-to-Rec.2020 matrix (step 5). Clipping is per channel in camera space; once the matrix mixes channels the clipped data cannot be found cleanly. Move highlight reconstruction before the matrix (after WB multipliers). Also state the coordinate space for masks and pixel layers (steps 10–11), since geometry (step 12) runs after them.
3. **OEF gaps (6.4).** No place for virtual copies (LIB-03) or named snapshots (LIB-05) in the package. Units are inconsistent: `temp_k`, `exposure_ev` carry units in the key, while `contrast: 8` has none, yet the rule says every slider stores its unit. Decide one convention before writing `schema.json` (step 1.5). I used: unit in the key suffix; unitless sliders are documented as `-100..100` in the schema.
4. **Data model (6.5).** `asset.volume_id` has no `volume` table; no tables for snapshots, history index, or the AIE-08 image embeddings.
5. **RAW-02 "new cameras within 30 days".** LibRaw public releases are infrequent; the 30-day SLA effectively means maintaining your own LibRaw fork. Budget for it or soften it to "within 30 days of LibRaw support, DNG fallback immediately".
6. **CLR-02 colorimeter on iPadOS.** Realistic path is DriverKit/USBDriverKit on M-series iPads, which needs an entitlement from Apple, plus the vendor's protocol. Treat the desktop-helper fallback as the plan, not the fallback, until S2 proves otherwise.
7. **Licences.** LibRaw under CDDL is file-level copyleft: any modified LibRaw file must be published. Lensfun data is CC BY-SA 3.0: attribution, and share-alike for any edits to the database. Record both in `THIRD_PARTY_LICENSES.md`.
8. **Personas not served by v1.0.** Commercial (tethering, client view) needs TET-01..05, all P1/P2. Landscape needs merges (GEO-03..05, P1). Differentiator 5 and problem 8 promise focus stacking, which is P1. Either reword the v1.0 claims or accept that two of five personas wait for v1.1.

## 3. Business and App Store risks

1. **Studio plan "invoice billing".** Digital features unlocked in an iOS app must be sold through In-App Purchase (App Review Guideline 3.1.1). Use Apple Business Manager / volume purchasing for studios instead of invoices.
2. **"Update plan".** The App Store has no paid upgrades. An auto-renewing subscription that unlocks features released after a date works, but must be clearly described (3.1.2). Playbook 6.3 already asks for this check; do it in Phase 1, since it shapes the licensing code.
3. **14-day trial of a non-consumable.** Allowed via a free "trial" IAP item (3.1.1), but the watermark-after-day-14 rule must be stated in the purchase UI.
4. **North-star metric** comes only from opt-in counters, so "5,000 jobs per week" will be undercounted by an unknown factor. Define how you will estimate the true number.

## 4. Scope — the main risk

96 P0 IDs, plus 7 languages, StoreKit, onboarding and a 50-person beta, in 60 weeks, by one founder. Suggested cuts to P1 if Phase 2 slips (keeps the "field workflow" thesis intact):

- EXP-01: layered PSD and JPEG XL (keep JPEG, TIFF, PNG, DNG, HEIC, AVIF).
- AIE-01, AIE-02, AIE-03 (sharpen, upscale, lens blur): parity features, not differentiators.
- Localisation: ship English + Greek, add the other five in 1.1.
- CLR-02 in-app profiling, if S2 fails: ship the desktop helper + ICC import.

## 5. Playbook notes

- Phase 1 says "five riskiest assumptions"; there are six spikes.
- NFR-P4, NFR-P7 and NFR-R3 are never named in a step (only implied by "every NFR" in 6.1). Name them in 3.4, 5.1 and 3.2.
- CUL-02 has 6 colour labels; playbook shortcuts 6–9 cover 4.
- Step 0.1 requires full Xcode. The owner chose not to install it; ADR-006 replaces it with a macOS dev harness plus iPadOS builds in CI. Playbook "On device" checks then go through TestFlight.

## 6. What was built in this session

See `docs/PROGRESS.md` for status. Step 0 (0.2–0.5), most of 1.1 and 1.2, and all of 1.5 are in the repo; `make test` runs 9 C++ + 21 Rust + 5 Swift tests, all passing on macOS.

Verified in CI (ADR-006, run #2): the iPadOS app builds with Xcode 16.4 and its unit and UI tests pass on an iPad Pro simulator; ASan and TSan are clean. Not verified yet: launch on a real iPad (needs TestFlight). The shared UI is checked locally with `make mac-snapshot`. Spikes S1–S6 need an iPad and hardware.
