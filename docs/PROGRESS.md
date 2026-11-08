# Progress

Status of every requirement ID in docs/PRD.md. Status values: Not started, In progress, Done, Blocked.
Updated by Claude at every P-END.

## ING

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| ING-01 | Import from SD/CFexpress reader, camera over USB-C (PTP/MTP), Files app and external SSD | P0 | Not started | |  |
| ING-02 | Show embedded JPEG previews within 1 s of card mount, before copying | P0 | Not started | |  |
| ING-03 | Select by date, folder, rating set in camera, or protected flag | P0 | Not started | |  |
| ING-04 | Copy with checksum (xxHash64) verification; resume after interruption | P0 | In progress | ingest copy_tests + resume_tests: ing_04_* (6 tests, incl. kill -9 mid-copy, card pulled mid-read; mutation-checked); lumen_ffi ing_04_*; IngestCopyTests ing04* | 3.3a: copy engine + resume journal in core-rs/ingest (ADR-011). Import session wiring is 3.3d. Not yet tried with a real card pulled on an iPad. |
| ING-05 | Simultaneous primary + backup destination (internal + external SSD) | P0 | In progress | ingest copy_tests: ing_05_* (2 tests); IngestCopyTests ing05CopiesToPrimaryAndBackupVerified | 3.3a: one read, written to every destination at once, each verified. Destination pickers are 3.3e. Not yet tried with an external SSD on an iPad. |
| ING-06 | Rename templates with tokens: date, time, camera serial, sequence, job name | P0 | In progress | RenameTemplateTests: ing06* (6 tests) | 3.3b: tokens {date[:pattern]} {time[:pattern]} {serial} {seq[:digits]} {job} {original}; locale-aware dates (en, el, ja, de tested); safe names; case-insensitive collision suffix (ADR-012). Camera serial and capture date come from 3.3c; template picker UI is 3.3e. |
| ING-07 | Pair RAW+JPEG and dual-slot duplicates; user chooses which to keep | P0 | In progress | PairingTests: ing07* (7 tests); RenameTemplateTests: ing07RawJpegPairsShareName (mutation-checked) | 3.3b: groups by base name + capture second across folders and slots; RAW only / JPEG only / both; prefer slot 1 or 2 (ADR-012). Choice UI is 3.3e. Not yet tried with files from a real dual-slot camera. |
| ING-08 | Apply IPTC template, keywords and develop preset on import | P0 | Not started | |  |
| ING-09 | Import in background while culling already-copied files | P0 | Not started | |  |
| ING-10 | Optional "eject when done" and "format reminder" | P1 | Not started | |  |
| ING-11 | Reference files in place (no copy) from external drives | P1 | Not started | |  |

## TET

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| TET-01 | Wired USB-C tethering for Canon, Nikon, Sony, Fujifilm (vendor SDKs or libgphoto2 port) | P1 | Not started | | Drop libgphoto2 option (review C10) |
| TET-02 | Live view with focus peaking, histogram and remote shutter, ISO, aperture, speed | P1 | Not started | |  |
| TET-03 | Wireless tethering that transfers embedded JPEG instantly and the RAW in background, ma... | P1 | Not started | |  |
| TET-04 | Auto-apply next-capture adjustments | P1 | Not started | |  |
| TET-05 | Client view: mirror selected images to a second device on the local network, view-only,... | P2 | Not started | |  |

## LIB

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| LIB-01 | File-based library: originals stay in user-visible folders; database is an index that c... | P0 | In progress | LibraryTests: lib01AddOriginalIndexesItemAndNeverWritesOriginal, lib01DriveRemovalMarksOfflineThenReconnects | File-based library, volumes with bookmarks, offline/online, sidecar next to original. Security-scoped access on iPadOS compiled in CI only; not tried with a real external drive on an iPad yet. |
| LIB-02 | Jobs (sessions) and collections; smart collections by any metadata or edit field | P0 | Done | LibraryTests: lib02JobsLiveInSidecars, lib02SmartCollectionsOnMetadataAndEditFields, lib02ManualCollectionsKeepOrder | Smart rules on fixed fields, keyword, iptc:<field>, edit:<JSON path>; all/any; job-scoped. UI comes with the workspaces. |
| LIB-03 | Virtual copies with independent edits | P0 | Done | LibraryTests: lib03VirtualCopiesHaveIndependentEdits; oef_tests lib_03_* | copies/<id>/edit.json (ADR-003). |
| LIB-04 | Full non-destructive edit history per image, stored in the sidecar | P0 | Done | LibraryTests: lib04AndLib05SnapshotsAndHistory; oef_tests lib_04_*; OEFTests lib04HistoryRoundTrip | history.jsonl per asset. History scrubber UI is 4.1. |
| LIB-05 | Snapshots (named states) | P0 | Done | LibraryTests: lib04AndLib05SnapshotsAndHistory | Create, list, restore (restore recorded in history). |
| LIB-06 | Full-text and faceted search: camera, lens, ISO, date, rating, keyword, face cluster, l... | P0 | In progress | LibraryTests: lib06SearchTextFiltersAndFacets, nfrP10SearchUnder300msWith100kAssets | FTS5 text + camera, lens, ISO, date, rating, flag, label, keyword, location, file type. Face-cluster facet waits for face detection (CUL-06/CUL-08). Camera/lens/ISO/date values need EXIF decode (RAW-01, META-01). |
| LIB-07 | Smart previews (2560 px lossy DNG) to edit when originals are offline | P0 | Blocked |  | Needs RAW decode (2.1) and DNG export (2.7). |
| LIB-08 | Optional end-to-end encrypted sync between user devices over local network or user's ow... | P1 | Not started | |  |
| LIB-09 | Import of Lightroom Classic catalogs and XMP, with a migration report | P1 | Not started | |  |

## CUL

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| CUL-01 | Full-screen loupe using embedded previews; next image under 80 ms | P0 | Not started | |  |
| CUL-02 | Flags (pick/reject), 0 to 5 stars, 6 colour labels; hardware keyboard shortcuts and Pen... | P0 | Not started | |  |
| CUL-03 | Synced 100% zoom at the same point across consecutive images | P0 | Not started | |  |
| CUL-04 | Compare (2-up) and survey (up to 9) views | P0 | Not started | |  |
| CUL-05 | Auto-stack bursts by time gap and visual similarity | P0 | Not started | |  |
| CUL-06 | On-device AI scores: focus on eyes, closed eyes, blink, motion blur, exposure, duplicat... | P0 | Not started | |  |
| CUL-07 | "Best of stack" suggestion the user confirms | P1 | Not started | |  |
| CUL-08 | Face clusters to check every guest appears (event coverage report) | P1 | Not started | |  |
| CUL-09 | Personal culling model learns from the user's past picks | P2 | Not started | |  |

## RAW

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| RAW-01 | Decode RAW from Canon, Nikon, Sony, Fujifilm (incl. X-Trans), Panasonic, OM System, Lei... | P0 | Not started | |  |
| RAW-02 | New camera support within 30 days of release | P0 | Not started | |  |
| RAW-03 | Demosaic: AMaZE/RCD for Bayer, Markesteijn for X-Trans; GPU (Metal/Vulkan) | P0 | Not started | |  |
| RAW-04 | Camera profiles: DCP and ICC input profiles; user-created profiles from a ColorChecker ... | P0 | Not started | |  |
| RAW-05 | Lens corrections: Lensfun database plus embedded lens data; distortion, vignetting, CA | P0 | Not started | |  |
| RAW-06 | Highlight reconstruction | P0 | Not started | |  |
| RAW-07 | AI denoise on RAW (pre-demosaic) on device, under 10 s for 45 MP on M-series iPad | P0 | Not started | |  |
| RAW-08 | AI super-resolution 2x | P1 | Not started | | Superseded by AIE-02 (review C3) |
| RAW-09 | Scene-referred, 32-bit float pipeline in a wide working space (Rec.2020 linear) | P0 | Not started | |  |

## ADJ

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| ADJ-01 | White balance (temperature/tint, picker, presets) | P0 | Not started | |  |
| ADJ-02 | Exposure, contrast, highlights, shadows, whites, blacks | P0 | Not started | |  |
| ADJ-03 | Tone curves: parametric, point, and per channel R/G/B, plus luminance-only curve | P0 | Not started | |  |
| ADJ-04 | HSL / colour mixer with 8 bands and adjustable band edges | P0 | Not started | |  |
| ADJ-05 | Point colour: pick a colour, adjust hue/sat/lum with range and falloff | P0 | Not started | |  |
| ADJ-06 | Colour grading wheels (shadows, mids, highlights, global) with balance and blending | P0 | Not started | |  |
| ADJ-07 | Channel mixer (incl. infrared and monochrome mixes) and calibration panel | P0 | Not started | |  |
| ADJ-08 | Texture, clarity, dehaze, vibrance, saturation | P0 | Not started | |  |
| ADJ-09 | Sharpening (capture + output), grain, vignette | P0 | Not started | |  |
| ADJ-10 | Import 3D LUTs (.cube) as a layer with opacity | P0 | Not started | |  |
| ADJ-11 | Black and white with film-style colour filters | P0 | Not started | |  |

## LOC

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| LOC-01 | Adjustment layers with opacity and blend modes; any global tool available per layer | P0 | Not started | |  |
| LOC-02 | AI masks on device: subject, sky, background, people, person parts (skin, hair, eyes, l... | P0 | Not started | |  |
| LOC-03 | Brush with Apple Pencil pressure and tilt for size, flow and feather | P0 | Not started | |  |
| LOC-04 | Linear and radial gradients | P0 | Not started | |  |
| LOC-05 | Range masks: luminance, colour, depth (when available) | P0 | Not started | |  |
| LOC-06 | Mask maths: add, subtract, intersect, invert | P0 | Not started | |  |
| LOC-07 | Masks re-computed per image when synced across a batch | P0 | Not started | |  |
| LOC-08 | Mask overlay views (colour, B/W, red overlay) | P0 | Not started | |  |

## RET

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| RET-01 | Heal, clone and content-aware remove (on-device inpainting; no invented subjects) | P0 | Not started | |  |
| RET-02 | Pixel layers with rasterised edits stored as separate lossless tiles in the sidecar pac... | P0 | Not started | |  |
| RET-03 | Frequency separation: 2-band and 3-band, with Gaussian and edge-preserving blurs, auto-... | P0 | Not started | |  |
| RET-04 | Dodge and burn on neutral layers with Pencil pressure, with a luminosity helper view | P0 | Not started | |  |
| RET-05 | AI skin smoothing that keeps texture, with strength slider and mask | P0 | Not started | |  |
| RET-06 | Face-aware liquify (eyes, nose, mouth, face shape) and free liquify | P1 | Not started | |  |
| RET-07 | Dust spot visualiser and auto dust removal synced across images | P0 | Not started | |  |
| RET-08 | Reflection and glare reduction | P2 | Not started | | Superseded by AIE-04 (review C4) |

## GEO

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| GEO-01 | Crop with aspect presets, custom ratios, overlays (thirds, golden, grid) | P0 | Not started | |  |
| GEO-02 | Straighten, auto-level, Upright (auto, vertical, guided) and manual transform | P0 | Not started | |  |
| GEO-03 | HDR merge to DNG (bracket alignment, deghosting) | P1 | Not started | |  |
| GEO-04 | Panorama merge (spherical, cylindrical, perspective) | P1 | Not started | |  |
| GEO-05 | Focus stacking of up to 100 frames with alignment and depth map | P1 | Not started | |  |

## BAT

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| BAT-01 | Copy and paste settings with a checklist of which modules | P0 | Not started | |  |
| BAT-02 | Sync settings across a selection; auto-sync mode | P0 | Not started | |  |
| BAT-03 | Match exposure and white balance across a set to a reference image | P0 | Not started | |  |
| BAT-04 | Presets and adaptive presets (masks recompute per image) | P0 | Not started | |  |
| BAT-05 | Personal Style Model: trains on device from 200+ of the user's finished edits; predicts... | P0 | Not started | |  |
| BAT-06 | Style suggestions are fully editable sliders, never baked pixels; confidence shown per ... | P0 | Not started | |  |
| BAT-07 | Multiple style profiles (e.g. "Wedding warm", "Editorial B/W") | P1 | Not started | |  |
| BAT-08 | Model retrains incrementally as the user corrects suggestions | P1 | Not started | |  |
| BAT-09 | Export and import of a style profile file (for studios with second shooters) | P1 | Not started | |  |

## META

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| META-01 | Full EXIF/MakerNotes viewer incl. focus point overlay | P0 | Not started | |  |
| META-02 | Full IPTC Core and Extension editor; fields can be shown or hidden | P0 | Not started | |  |
| META-03 | IPTC templates and variables ({date}, {city}, {filename}); apply on import or later | P0 | Not started | |  |
| META-04 | Batch captioning of a selection | P0 | Not started | |  |
| META-05 | Code replacements (e.g. `#jd` expands to a player's full name and number), importable a... | P0 | Not started | |  |
| META-06 | Hierarchical keywords with synonyms and keyword sets | P0 | Not started | |  |
| META-07 | GPS from EXIF, from a GPX track, or from map placement | P1 | Not started | |  |
| META-08 | Voice-to-caption on device | P1 | Not started | |  |

## CLR

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| CLR-01 | Colour-managed rendering in every view with ICC v4 | P0 | Not started | |  |
| CLR-02 | Display profiling: connect a supported colorimeter (Calibrite, Datacolor via USB-C) and... | P0 | Not started | |  |
| CLR-03 | Display validation report with Delta E 2000 values | P0 | Not started | |  |
| CLR-04 | Guidance and checks: True Tone, Night Shift, Reduce White Point and auto-brightness war... | P0 | Not started | |  |
| CLR-05 | Soft proofing with printer/paper ICC profiles; gamut warning overlay | P0 | Not started | |  |
| CLR-06 | Highlight and shadow clipping warnings | P0 | Not started | |  |
| CLR-07 | HDR editing on HDR displays; export with gain maps (JPEG Ultra HDR, HEIC, AVIF) | P1 | Not started | | PRD table says P1; HDR-01 promotes to P0 (review C2) |

## EXP

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| EXP-01 | Export JPEG, 8/16-bit TIFF, PNG, DNG, HEIC, AVIF, JPEG XL, layered PSD/TIFF | P0 | Not started | |  |
| EXP-02 | Export presets: size, resolution, colour space, output sharpening, metadata scope, file... | P0 | Not started | |  |
| EXP-03 | Watermarks (text and image) with placement rules | P0 | Not started | |  |
| EXP-04 | Background export queue with progress and notification | P0 | Not started | |  |
| EXP-05 | FTP, SFTP and FTPS upload with multiple saved destinations, queue and retry | P0 | Not started | |  |
| EXP-06 | Share to Files, Photos, AirDrop, email | P0 | Not started | |  |
| EXP-07 | Client proofing gallery: user-hosted (S3, Backblaze B2, own server) static gallery with... | P2 | Not started | | PLT-02 says promoted to P1 (review C5) |
| EXP-08 | Round-trip to other apps (Photoshop, Affinity) via Files with edits preserved | P1 | Not started | |  |

## AUT

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| AUT-01 | Read and preserve C2PA manifests from cameras | P0 | Not started | |  |
| AUT-02 | Append signed C2PA actions for every edit on export; mark any AI-assisted step | P0 | Not started | |  |
| AUT-03 | Open Edit Format (OEF) sidecar: documented JSON schema with full history (see 6.4) | P0 | Done | oef_tests: aut_03_*; ffi tests; OEFTests (Swift -> C -> Rust) | Schema + core-rs/oef + C API (lumen_rs.h) + Swift wrapper. |
| AUT-04 | XMP fallback write for basic settings (crop, WB, exposure, ratings, keywords) | P0 | Not started | |  |
| AUT-05 | Export "edit bundle": originals + sidecars + rendered previews in a folder structure | P0 | Not started | |  |

## AIE

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| AIE-01 | AI Sharpen: recover motion blur and missed focus on RAW and JPEG, strength slider, on d... | P0 | Not started | |  |
| AIE-02 | AI upscale 2x and 4x on device, up to 100 MP output; replaces RAW-08 | P0 | Not started | |  |
| AIE-03 | Lens Blur: AI depth map, tap to set focus plane, aperture and bokeh shape controls, edi... | P0 | Not started | |  |
| AIE-04 | Distraction removal: people, wires and power lines, reflections in glass, including the... | P0 | Not started | |  |
| AIE-05 | Auto blemish and acne removal with a single strength slider, keeps freckles and moles b... | P0 | Not started | |  |
| AIE-06 | Smart suggestions: per-image edits predicted by the user's own style model, one-tap app... | P0 | Not started | |  |
| AIE-07 | Mask refinement: feather and edge sliders on every AI mask; hair and fur edge refine | P0 | Not started | |  |
| AIE-08 | Natural-language search on device ("bride laughing by the window", "blue jersey #10") u... | P0 | Not started | |  |
| AIE-09 | Auto horizon and perspective suggestions | P1 | Not started | |  |
| AIE-10 | AI colour match: copy the look of a reference image onto another, as editable sliders | P1 | Not started | |  |

## GEN

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| GEN-01 | Generative Expand up to 25% beyond the frame, on-device model | P1 | Not started | |  |
| GEN-02 | Generative Fill with a text prompt: on-device model, or the user's own API key for a pr... | P1 | Not started | |  |
| GEN-03 | Every generative step is marked in C2PA and shown as a badge in the library; exports ca... | P1 | Not started | |  |
| GEN-04 | Generative tools are off by default, never run during ingest or batch, and cannot be pa... | P0 | Not started | | Not scheduled in playbook (review C12) |

## CMP

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| CMP-01 | Selections: lasso, quick select, select subject, colour range; save selection as mask | P1 | Not started | |  |
| CMP-02 | Place other images as layers with free transform, layer masks and blend modes | P1 | Not started | |  |
| CMP-03 | Colour and light harmonise between layers (match white balance, exposure, colour) | P1 | Not started | |  |
| CMP-04 | Text layers for titles and watermarks, with fonts from Files | P1 | Not started | |  |

## CAP

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| CAP-01 | Pro camera on iPhone and iPad: RAW/ProRAW, manual ISO, shutter, focus, white balance | P1 | Not started | |  |
| CAP-02 | Focus peaking, zebras, live histogram, level | P1 | Not started | |  |
| CAP-03 | Exposure and focus bracketing that feeds GEO-03 and GEO-05 | P1 | Not started | |  |
| CAP-04 | Signed C2PA at capture | P1 | Not started | |  |

## HDR

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| HDR-01 | HDR headroom limit slider and SDR preview of HDR edits; CLR-07 becomes P0 | P0 | Not started | |  |

## PLT

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| PLT-01 | In-app interactive tutorials for each tool, offline | P1 | Not started | |  |
| PLT-02 | Web viewer for client galleries (EXP-07 promoted to P1) | P1 | Not started | |  |
| PLT-03 | Plugin SDK: sandboxed WebAssembly filters with a declared parameter UI | P2 | Not started | |  |
| PLT-04 | macOS app on the same engine and OEF | P2 | Not started | |  |

## NFR

| ID | Short title | Priority | Status | Tests | Notes |
| --- | --- | --- | --- | --- | --- |
| NFR-P1 | Cull next image (embedded preview): under 80 ms | P0 | Not started | | |
| NFR-P2 | First full-quality render on opening an image: under 600 ms | P0 | Not started | | |
| NFR-P3 | Slider drag preview update: 60 fps (120 fps on ProMotion) | P0 | Not started | | |
| NFR-P4 | 100% zoom: under 150 ms | P0 | Not started | | |
| NFR-P5 | Ingest throughput (UHS-II reader): at least 200 MB/s, limited by the card | P0 | In progress | ingest perf_tests: nfr_p5_throughput_reported; `make perf` ingest_bench (fails < 200 MB/s) | Host (Mac16,12, internal SSD, release): 382–591 MB/s for primary + backup with verification. No regression baseline recorded yet (runs vary > 10%). Device number needs a UHS-II reader on an iPad. |
| NFR-P6 | AI subject mask: under 1.5 s | P0 | Not started | | |
| NFR-P7 | AI denoise: under 10 s | P0 | Not started | | |
| NFR-P8 | Batch export, full-res JPEG: at least 60 images per minute | P0 | Not started | | |
| NFR-P9 | Style model training (500 images): under 5 minutes, on charger | P0 | Not started | | |
| NFR-P10 | Library with 100,000 assets: search results under 300 ms | P0 | In progress | LibraryTests: nfrP10SearchUnder300msWith100kAssets (gated by `make perf`, release build) | Mac M-series, release build, 100k synthetic items, results + facets: filtered 110-142 ms, one word 144-177 ms, whole library 213-255 ms (3 runs, machine under load). Debug builds and CI only report. Worst case (every facet combination unique) not yet measured in release. Not yet measured on an iPad. |
| NFR-R1 | No original file is ever modified; all edits live in sidecars. | P0 | In progress | oef_tests: nfr_r1_* (2 tests); ingest copy_tests: nfr_r1_ingest_never_opens_source_for_write | OEF library never writes originals; ingest copies from a read-only source unchanged (3.3a). Export (2.7) still to prove. |
| NFR-R2 | Sidecar writes are atomic (write to temp, fsync, rename). | P0 | Done | oef_tests: nfr_r2_* (2 tests, incl. kill -9 mid-write); mutation-checked | Atomic write: temp, fsync, rename, fsync dir. |
| NFR-R3 | Database is a rebuildable cache; "Rebuild from sidecars" restores everything. | P0 | Done | LibraryTests: nfrR3RebuildFromSidecarsRestoresEverything; oef_tests nfr_r3_* | Rebuild in place and from a deleted database restore items, ratings, keywords, IPTC, virtual copies, snapshots, jobs (from sidecars) and collections (collections.json). Volumes must be re-added after deleting the database (bookmarks are library-only, ADR-009). |
| NFR-R4 | Crash-free sessions at least 99.8%. | P0 | Not started | | |
| NFR-R5 | Autosave edit state every 2 s and on backgrounding. | P0 | Not started | | |
| NFR-R6 | Thermal management: long jobs pause or slow down when the device is thermally critical ... | P0 | Not started | | |
| NFR-S1 | All editing, AI and culling run on device; no network call unless the user starts sync,... | P0 | Not started | | |
| NFR-S2 | No analytics by default; opt-in crash reports with image data stripped. | P0 | Not started | | |
| NFR-S3 | User images are never used to train any shared model. | P0 | Not started | | |
| NFR-S4 | FTP/SFTP credentials stored in Keychain / Android Keystore. | P0 | Not started | | |
| NFR-S5 | Optional app lock (Face ID / biometrics) and per-job encryption at rest. | P0 | Not started | | |
| NFR-S6 | GDPR compliant; the app holds no personal data on our servers beyond licence records. | P0 | Not started | | |

## Counts

ING 11, TET 5, LIB 9, CUL 9, RAW 9, ADJ 11, LOC 8, RET 8, GEO 5, BAT 9, META 8, CLR 7, EXP 8, AUT 5, AIE 10, GEN 4, CMP 4, CAP 4, HDR 1, PLT 4, NFR 22.
Total: 161 IDs.

Duplicates found: none. Unclear priority: CLR-07, EXP-07, RAW-08, RET-08 (see docs/PRD-REVIEW.md).

## Playbook steps

| Step | Status | Evidence / blocker |
| --- | --- | --- |
| 0.1 Manual setup | In progress | Xcode replaced by CI (ADR-006). GitHub repo Traianosv/Lumen-Pro (private) created 2026-11-05. Still needed: Apple Developer account (TestFlight), sample RAWs in tests/golden/raw. CMake 4.4.5, Rust 1.99.1, clang-format installed via Homebrew. |
| 0.2 CLAUDE.md | Done | CLAUDE.md (verbatim from playbook 0.2) |
| 0.3 PROGRESS, DECISIONS, SPIKES | Done | 161 IDs, each once |
| 0.4 Hooks and permissions | Done | .claude/settings.json; guard hook blocked a real command in this session; PostToolUse quick-check ran on every edit |
| 0.5 Subagents | Done | .claude/agents/{reviewer,test-writer,doc-checker}.md |
| 1.1 Monorepo scaffold | In progress | CI green: run #2 (https://github.com/Traianosv/Lumen-Pro/actions/runs/42125177816) built the iPadOS app with Xcode 16.4 and passed on an iPad Pro 13-inch (M5) simulator: unit test appLinksTheCoreEngine + UI test testLaunchShowsEngineVersion (app launched, "Engine 0.1.0" label found). Remaining: on-device launch (needs TestFlight). |
| 1.2 C ABI and Swift bridge | Done | 9 C++ ABI tests + 5 Swift bridge tests (8-thread / 8-task concurrency). ASan and TSan clean in CI run #1 and #2 (they cannot run on the local Command Line Tools). |
| 1.3 Golden and perf harness | Done (harness) | `make golden`: CIEDE2000 gate (mean < 1.0, p99/max reported), heat map + actual TIFF on failure, `golden-update` needs CONFIRM=1. 5 colour tests (all 34 Sharma 2005 pairs) + 8 harness tests. Placeholder case synthetic/chart passes at dE 0. `make perf`: best-of-30 timings vs tests/perf/baselines.json, fails > 10%; baseline recorded for Mac16,12-arm64. Waiting on you: RAWs + uncompressed 16-bit sRGB TIFF references (tests/golden/README.md). Device timings need XCTest on a real iPad. |
| 1.4 Spikes S1–S6 | Not started | Need iPad, Xcode, camera, colorimeter |
| 3.1 App shell and design system | In progress | Tab bar (5 workspaces), top bar, 380 pt tool panel / iPhone sheet (30% max), filmstrip, left rail, dark and 18% grey tones (WCAG-tested), Metal canvas with pan / pinch / double-tap 100% (GPU read-back tests), precision slider (typed, 10x fine drag, arrows, double-tap reset, VoiceOver adjustable), remappable shortcut map + overlay + menu commands, String Catalog (77 strings). 30 model/renderer tests on Mac (GPU tests also pass on CI runners). CI run #9 (https://github.com/Traianosv/Lumen-Pro/actions/runs/42292477223): 4 iPad UI tests passed on the simulator (navigation, typed slider value, shortcut overlay, engine version). Not yet checked: on-device slider feel with finger, Pencil and keyboard; two-finger fine drag; iPhone sheet; iPadOS ⌘-hold overlay. |
| 3.3 Ingest | In progress | Split into 3.3a–e (see Sub-steps). 3.3a copy engine and 3.3b rename + pairing done on host. |
| 3.2 Library and database | In progress (out of phase order, ADR-008) | LIB-02..05 and NFR-R3 done; LIB-01, LIB-06, NFR-P10 need on-device checks; LIB-07 blocked. 10 library tests + 4 OEF bridge tests. |
| 1.5 OEF v1 | Done | 21 Rust tests; README documents every field |

## Sub-steps

| Sub-step | Status | Evidence |
| --- | --- | --- |
| 3.3a Copy engine (ING-04, ING-05) | Done (host) | core-rs/ingest: 10 tests; FFI 2 tests; Swift bridge 3 tests; `make perf` NFR-P5 382–591 MB/s |
| 3.3b Rename + pairing (ING-06, ING-07) | Done (host) | LumenIngest target: 14 tests; `make test` 61 Swift tests passed |
| 3.3c Sources, previews, selection (ING-01..03) | Not started | Metadata via Apple ImageIO (owner decision 2026-11-08) |
| 3.3d Import session (ING-08, ING-09, 7.7 storage) | Not started | |
| 3.3e Ingest sheet UI | Not started | |
