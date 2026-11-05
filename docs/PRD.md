# Lumen Pro — Mobile Photo Editor PRD

Nov 4, 2026 · @Traianos Vasileiou

## 1. Overview

Lumen Pro is a local-first, professional RAW editor and field workflow app for iPad (primary), iPhone and Android tablets. It covers the full chain: ingest, cull, caption, edit, retouch, and deliver. It runs entirely on device, ships a portable open edit format, and offers a perpetual license.

### 1.1 Problem statement

Professional photographers cannot complete a paid job on a tablet today. Research across Adobe Community, Capture One and DxO forums, TalkPhotography, MacRumors, FredMiranda and Fstoppers shows ten recurring gaps:

1. Mobile apps lack desktop features (Point Color, AI Denoise, Super Resolution, local storage).
2. Tablets cannot be colour-profiled with a colorimeter; Reference Mode locks brightness at 100 nits.
3. No mobile app offers full IPTC editing with templates and FTP delivery.
4. RAW transfer and wireless tethering to tablets are slow.
5. Edits are locked to one vendor's engine; XMP does not transfer between apps.
6. Style-learning AI is cloud-only and needs 2,000 to 10,000 prior edits.
7. Vendors push generative AI while client files raise NDA and privacy concerns.
8. Frequency separation and focus stacking are missing on tablets.
9. HDR export and C2PA provenance break when files leave the app.
10. Subscription fatigue, slow zoom, and crashes on iPad Pro.

### 1.2 Vision

A working photographer leaves the laptop at home. They shoot a wedding, ingest 3,000 RAW files on an iPad, cull them in under an hour, apply their own learned style, retouch hero portraits, caption with IPTC, and deliver the same night. Nothing leaves the device unless they send it.

### 1.3 Goals (v1.0)

| ID | Goal | Measure |
| --- | --- | --- |
| G1 | Full pro job on tablet | 1 wedding (3,000 RAW) ingested, culled, edited and delivered with no desktop |
| G2 | Speed | Cull view: next image in under 80 ms; 100% zoom in under 150 ms on M-series iPad |
| G3 | Accurate colour | Display profiling with a supported colorimeter, Delta E 2000 average under 2 after profiling |
| G4 | No lock-in | Every edit exported as an open, documented sidecar (`.lumen.json`) plus XMP fallback |
| G5 | Private by default | Zero network calls during editing; all AI on device |
| G6 | Personal style | Style model trained on device from 200+ edits; user accepts 70%+ of suggestions without change |

### 1.4 Non-goals (v1.0)

- Video editing.
- Generative content by default: Generative Fill and Expand ship only as an opt-in module, off by default and labelled in C2PA (GEN-01 to GEN-04).
- Social network features, feeds or public profiles.
- Desktop app (planned after v1.0; the engine is shared).
- Print module beyond soft proofing and export for print.

## 2. Users and jobs to be done

Five personas drive v1.0; the wedding photographer and the photojournalist are primary because their volume and deadlines expose every gap.

| Persona | Volume per job | Top job to be done | Must-have modules |
| --- | --- | --- | --- |
| Wedding and event photographer (primary) | 2,000 to 6,000 RAW | Deliver a consistent gallery fast | Ingest, Cull, Style AI, Batch, Export |
| Photojournalist and sports shooter (primary) | 200 to 1,500 RAW | Caption and file to the desk within minutes | Ingest, Cull, IPTC, FTP |
| Portrait and fashion retoucher | 20 to 200 hero images | Skin and shape retouch with full control | Layers, Retouch, Frequency separation |
| Landscape and fine-art photographer | 10 to 100 images | Maximum quality and accurate colour | RAW engine, Masks, Merges, Colour management |
| Commercial and product photographer | 50 to 500 images, tethered | Shoot tethered with client watching | Tethering, Sessions, Soft proof |

### 2.1 Key user stories

- As a wedding photographer, I import two cards from a dual-slot camera and the app keeps one copy, verifies checksums, and backs up to an external SSD.
- As a wedding photographer, I cull 3,000 images by keyboard or Pencil without waiting for previews.
- As a wedding photographer, I apply my learned style to the whole set and only fix the 10% that miss.
- As a photojournalist, I apply an IPTC template on import, edit captions per image, and FTP the picks to my agency.
- As a retoucher, I run frequency separation and dodge and burn with Apple Pencil pressure, non-destructively.
- As a landscape photographer, I profile my iPad screen with my colorimeter and soft-proof for my lab's paper.
- As a commercial photographer, I shoot tethered over USB-C and the client sees images on a second iPad.
- As any user, I export my edits in an open format and open them in a future app without loss.

## 3. Competitive landscape

No current app combines a full field workflow, local-first AI, colour profiling and an open edit format; Lumen Pro wins by owning all four.

| App | Strength | Gap Lumen Pro fills | Pricing model |
| --- | --- | --- | --- |
| Lightroom (mobile/iPad) | Sync, masking, Generative Remove | Missing Point Color, Denoise on iPad, full IPTC; cloud-centric; no screen profiling | Subscription |
| Capture One (iPad) | Tethering, colour science | No IPTC on mobile; slow wireless RAW tethering; limited editing | Subscription or perpetual (desktop) |
| Snapseed 3.x | Free, fast, new masking and batch | No catalog, IPTC, tethering or client workflow | Free |
| Affinity Photo 2 (iPad) | Layers, full pixel editing | Weak RAW workflow and culling; no batch style | Perpetual |
| Photomator | Native, fast | No lens correction profiles; Apple-only | Subscription or perpetual |
| Photo Mechanic (desktop) | Ingest, culling, IPTC | No tablet version | Subscription or perpetual |
| Imagen / Aftershoot | AI culling and style editing | Cloud or desktop only; needs 2,000+ edits; ties to Lightroom Classic | Per-image or subscription |

### 3.1 Differentiators

1. **Field workflow in one app:** ingest, cull, IPTC, edit, FTP.
2. **On-device personal style AI** that trains from 200 edits, not 2,000.
3. **Display profiling** with a colorimeter and a custom ICC profile applied inside the app.
4. **Open Edit Format (OEF)**, documented, versioned, with full history.
5. **Pro retouching on tablet:** layers, frequency separation, dodge and burn, focus stacking.
6. **C2PA kept intact** from camera to export.
7. **Perpetual license** with optional paid yearly updates.

### 3.2 Head-to-head with Adobe (as of November 2026)

With the additions in 4.15 to 4.18, Lumen Pro leads Adobe on 7 of 19 capabilities, matches it on 8, and stays behind on 4: compositing, cross-device reach, video and plugins. Those four are Photoshop's general creative-suite territory and are deliberately not v1.0 targets.

| Capability | Adobe today | Lumen Pro | Verdict |
| --- | --- | --- | --- |
| AI culling on iPad | Desktop and Classic only, never on iPad ([Adobe](https://community.adobe.com/questions-680/assisted-culling-feature-in-lightroom-mobile-on-my-ipad-1553428)) | On device, on iPad (CUL-06) | Ahead |
| AI without internet | Generative Fill and Expand need a connection ([Adobe](https://www.adobe.com/cc-shared/fragments/products/photoshop/ai/personalization/ai-faq.plain.html)) | All AI on device; generative opt-in | Ahead |
| IPTC on mobile | Title, caption, copyright, ratings only | Full IPTC, templates, code replacements | Ahead |
| Display profiling | None | Colorimeter profiling in app | Ahead |
| Edit portability | Proprietary | Open Edit Format | Ahead |
| Personal style AI | Edit Suggestions (early access, generic) | Trained on the user's own edits | Ahead |
| Licence | Subscription only | Perpetual | Ahead |
| AI sharpen / deblur | AI Sharpen, June 2026 ([Adobe](https://community.adobe.com/announcements-678/lightroom-v9-4-is-live-add-motion-with-generate-video-reduce-blur-with-ai-sharpen-cull-people-shots-faster-and-organize-with-custom-color-labels-1627064)) | AIE-01 | Parity |
| Upscale | Firefly + Topaz Gigapixel, up to 56 MP ([Digital Camera World](https://www.digitalcameraworld.com/tech/software/photoshop-2026-is-here-but-its-best-features-are-actually-hidden-heres-what-you-missed-and-where-to-find-it)) | AIE-02, on device | Parity |
| Lens Blur | Yes | AIE-03 | Parity |
| Distraction and reflection removal | Yes, faster reflection removal in 2026 ([Adobe](https://helpx.adobe.com/tr/lightroom-cc/using/whats-new/release-notes.html)) | AIE-04 | Parity |
| Natural-language search | Lightroom desktop, April 2026 ([Adobe](https://community.adobe.com/announcements-678/discover-what-s-new-in-the-april-lightroom-release-1557468)) | AIE-08, on device, on iPad | Parity |
| Mask feather and edge sliders | Lightroom, August 2026 ([Adobe](https://helpx.adobe.com/in/lightroom/web/whats-new/release-notes.html)) | AIE-07 | Parity |
| HDR headroom control | HDR Limit slider | CLR-07 promoted to P0 + HDR-01 | Parity |
| Generative Fill and Expand | Photoshop on iPad | GEN-01 to GEN-04, opt-in | Parity (v1.1) |
| Compositing (Harmonize, partner models) | Photoshop 2026 | CMP module, basic | Behind |
| Desktop, web, TV ecosystem | Yes | iPad and iPhone; Android v1.1; Mac v2.0 | Behind |
| Video, Photo to Video | Yes | Non-goal | Behind by choice |
| Third-party plugins | Large ecosystem | SDK in v2 | Behind |

The lead that matters is the job: Adobe still cannot ingest, cull with AI, caption with IPTC, and deliver over FTP on one iPad offline. Lumen Pro can.

## 4. Functional requirements

Requirements are grouped into 14 modules. Priority: P0 = required for v1.0, P1 = v1.1, P2 = later. Each ID is stable and should be referenced in code, tests and commits.

### 4.1 Ingest (ING)

| ID | Requirement | Priority |
| --- | --- | --- |
| ING-01 | Import from SD/CFexpress reader, camera over USB-C (PTP/MTP), Files app and external SSD | P0 |
| ING-02 | Show embedded JPEG previews within 1 s of card mount, before copying | P0 |
| ING-03 | Select by date, folder, rating set in camera, or protected flag | P0 |
| ING-04 | Copy with checksum (xxHash64) verification; resume after interruption | P0 |
| ING-05 | Simultaneous primary + backup destination (internal + external SSD) | P0 |
| ING-06 | Rename templates with tokens: date, time, camera serial, sequence, job name | P0 |
| ING-07 | Pair RAW+JPEG and dual-slot duplicates; user chooses which to keep | P0 |
| ING-08 | Apply IPTC template, keywords and develop preset on import | P0 |
| ING-09 | Import in background while culling already-copied files | P0 |
| ING-10 | Optional "eject when done" and "format reminder" | P1 |
| ING-11 | Reference files in place (no copy) from external drives | P1 |

### 4.2 Capture and tethering (TET)

| ID | Requirement | Priority |
| --- | --- | --- |
| TET-01 | Wired USB-C tethering for Canon, Nikon, Sony, Fujifilm (vendor SDKs or libgphoto2 port) | P1 |
| TET-02 | Live view with focus peaking, histogram and remote shutter, ISO, aperture, speed | P1 |
| TET-03 | Wireless tethering that transfers embedded JPEG instantly and the RAW in background, mapped to the same asset ID | P1 |
| TET-04 | Auto-apply next-capture adjustments | P1 |
| TET-05 | Client view: mirror selected images to a second device on the local network, view-only, with star/heart voting | P2 |

### 4.3 Library and asset management (LIB)

| ID | Requirement | Priority |
| --- | --- | --- |
| LIB-01 | File-based library: originals stay in user-visible folders; database is an index that can be rebuilt from sidecars | P0 |
| LIB-02 | Jobs (sessions) and collections; smart collections by any metadata or edit field | P0 |
| LIB-03 | Virtual copies with independent edits | P0 |
| LIB-04 | Full non-destructive edit history per image, stored in the sidecar | P0 |
| LIB-05 | Snapshots (named states) | P0 |
| LIB-06 | Full-text and faceted search: camera, lens, ISO, date, rating, keyword, face cluster, location | P0 |
| LIB-07 | Smart previews (2560 px lossy DNG) to edit when originals are offline | P0 |
| LIB-08 | Optional end-to-end encrypted sync between user devices over local network or user's own storage (iCloud Drive, S3, WebDAV, NAS); no vendor cloud | P1 |
| LIB-09 | Import of Lightroom Classic catalogs and XMP, with a migration report | P1 |

### 4.4 Culling (CUL)

| ID | Requirement | Priority |
| --- | --- | --- |
| CUL-01 | Full-screen loupe using embedded previews; next image under 80 ms | P0 |
| CUL-02 | Flags (pick/reject), 0 to 5 stars, 6 colour labels; hardware keyboard shortcuts and Pencil gestures | P0 |
| CUL-03 | Synced 100% zoom at the same point across consecutive images | P0 |
| CUL-04 | Compare (2-up) and survey (up to 9) views | P0 |
| CUL-05 | Auto-stack bursts by time gap and visual similarity | P0 |
| CUL-06 | On-device AI scores: focus on eyes, closed eyes, blink, motion blur, exposure, duplicates; shown as badges, never auto-deleted | P0 |
| CUL-07 | "Best of stack" suggestion the user confirms | P1 |
| CUL-08 | Face clusters to check every guest appears (event coverage report) | P1 |
| CUL-09 | Personal culling model learns from the user's past picks | P2 |

### 4.5 RAW engine (RAW)

| ID | Requirement | Priority |
| --- | --- | --- |
| RAW-01 | Decode RAW from Canon, Nikon, Sony, Fujifilm (incl. X-Trans), Panasonic, OM System, Leica, Hasselblad, DNG, ProRAW; plus JPEG, HEIC, TIFF, PNG | P0 |
| RAW-02 | New camera support within 30 days of release | P0 |
| RAW-03 | Demosaic: AMaZE/RCD for Bayer, Markesteijn for X-Trans; GPU (Metal/Vulkan) | P0 |
| RAW-04 | Camera profiles: DCP and ICC input profiles; user-created profiles from a ColorChecker shot | P0 |
| RAW-05 | Lens corrections: Lensfun database plus embedded lens data; distortion, vignetting, CA | P0 |
| RAW-06 | Highlight reconstruction | P0 |
| RAW-07 | AI denoise on RAW (pre-demosaic) on device, under 10 s for 45 MP on M-series iPad | P0 |
| RAW-08 | AI super-resolution 2x | P1 |
| RAW-09 | Scene-referred, 32-bit float pipeline in a wide working space (Rec.2020 linear) | P0 |

### 4.6 Global adjustments (ADJ)

| ID | Requirement | Priority |
| --- | --- | --- |
| ADJ-01 | White balance (temperature/tint, picker, presets) | P0 |
| ADJ-02 | Exposure, contrast, highlights, shadows, whites, blacks | P0 |
| ADJ-03 | Tone curves: parametric, point, and per channel R/G/B, plus luminance-only curve | P0 |
| ADJ-04 | HSL / colour mixer with 8 bands and adjustable band edges | P0 |
| ADJ-05 | Point colour: pick a colour, adjust hue/sat/lum with range and falloff | P0 |
| ADJ-06 | Colour grading wheels (shadows, mids, highlights, global) with balance and blending | P0 |
| ADJ-07 | Channel mixer (incl. infrared and monochrome mixes) and calibration panel | P0 |
| ADJ-08 | Texture, clarity, dehaze, vibrance, saturation | P0 |
| ADJ-09 | Sharpening (capture + output), grain, vignette | P0 |
| ADJ-10 | Import 3D LUTs (.cube) as a layer with opacity | P0 |
| ADJ-11 | Black and white with film-style colour filters | P0 |

### 4.7 Local adjustments and layers (LOC)

| ID | Requirement | Priority |
| --- | --- | --- |
| LOC-01 | Adjustment layers with opacity and blend modes; any global tool available per layer | P0 |
| LOC-02 | AI masks on device: subject, sky, background, people, person parts (skin, hair, eyes, lips, teeth, clothes), objects by tap | P0 |
| LOC-03 | Brush with Apple Pencil pressure and tilt for size, flow and feather | P0 |
| LOC-04 | Linear and radial gradients | P0 |
| LOC-05 | Range masks: luminance, colour, depth (when available) | P0 |
| LOC-06 | Mask maths: add, subtract, intersect, invert | P0 |
| LOC-07 | Masks re-computed per image when synced across a batch | P0 |
| LOC-08 | Mask overlay views (colour, B/W, red overlay) | P0 |

### 4.8 Retouching (RET)

| ID | Requirement | Priority |
| --- | --- | --- |
| RET-01 | Heal, clone and content-aware remove (on-device inpainting; no invented subjects) | P0 |
| RET-02 | Pixel layers with rasterised edits stored as separate lossless tiles in the sidecar package | P0 |
| RET-03 | Frequency separation: 2-band and 3-band, with Gaussian and edge-preserving blurs, auto-built layers | P0 |
| RET-04 | Dodge and burn on neutral layers with Pencil pressure, with a luminosity helper view | P0 |
| RET-05 | AI skin smoothing that keeps texture, with strength slider and mask | P0 |
| RET-06 | Face-aware liquify (eyes, nose, mouth, face shape) and free liquify | P1 |
| RET-07 | Dust spot visualiser and auto dust removal synced across images | P0 |
| RET-08 | Reflection and glare reduction | P2 |

### 4.9 Geometry and merges (GEO)

| ID | Requirement | Priority |
| --- | --- | --- |
| GEO-01 | Crop with aspect presets, custom ratios, overlays (thirds, golden, grid) | P0 |
| GEO-02 | Straighten, auto-level, Upright (auto, vertical, guided) and manual transform | P0 |
| GEO-03 | HDR merge to DNG (bracket alignment, deghosting) | P1 |
| GEO-04 | Panorama merge (spherical, cylindrical, perspective) | P1 |
| GEO-05 | Focus stacking of up to 100 frames with alignment and depth map | P1 |

### 4.10 Batch and style AI (BAT)

| ID | Requirement | Priority |
| --- | --- | --- |
| BAT-01 | Copy and paste settings with a checklist of which modules | P0 |
| BAT-02 | Sync settings across a selection; auto-sync mode | P0 |
| BAT-03 | Match exposure and white balance across a set to a reference image | P0 |
| BAT-04 | Presets and adaptive presets (masks recompute per image) | P0 |
| BAT-05 | Personal Style Model: trains on device from 200+ of the user's finished edits; predicts per-image slider values | P0 |
| BAT-06 | Style suggestions are fully editable sliders, never baked pixels; confidence shown per image | P0 |
| BAT-07 | Multiple style profiles (e.g. "Wedding warm", "Editorial B/W") | P1 |
| BAT-08 | Model retrains incrementally as the user corrects suggestions | P1 |
| BAT-09 | Export and import of a style profile file (for studios with second shooters) | P1 |

### 4.11 Metadata (META)

| ID | Requirement | Priority |
| --- | --- | --- |
| META-01 | Full EXIF/MakerNotes viewer incl. focus point overlay | P0 |
| META-02 | Full IPTC Core and Extension editor; fields can be shown or hidden | P0 |
| META-03 | IPTC templates and variables ({date}, {city}, {filename}); apply on import or later | P0 |
| META-04 | Batch captioning of a selection | P0 |
| META-05 | Code replacements (e.g. `#jd` expands to a player's full name and number), importable as CSV | P0 |
| META-06 | Hierarchical keywords with synonyms and keyword sets | P0 |
| META-07 | GPS from EXIF, from a GPX track, or from map placement | P1 |
| META-08 | Voice-to-caption on device | P1 |

### 4.12 Colour management (CLR)

| ID | Requirement | Priority |
| --- | --- | --- |
| CLR-01 | Colour-managed rendering in every view with ICC v4 | P0 |
| CLR-02 | Display profiling: connect a supported colorimeter (Calibrite, Datacolor via USB-C) and build an in-app display profile; app renders through it | P0 |
| CLR-03 | Display validation report with Delta E 2000 values | P0 |
| CLR-04 | Guidance and checks: True Tone, Night Shift, Reduce White Point and auto-brightness warnings | P0 |
| CLR-05 | Soft proofing with printer/paper ICC profiles; gamut warning overlay | P0 |
| CLR-06 | Highlight and shadow clipping warnings | P0 |
| CLR-07 | HDR editing on HDR displays; export with gain maps (JPEG Ultra HDR, HEIC, AVIF) | P1 |

### 4.13 Export and delivery (EXP)

| ID | Requirement | Priority |
| --- | --- | --- |
| EXP-01 | Export JPEG, 8/16-bit TIFF, PNG, DNG, HEIC, AVIF, JPEG XL, layered PSD/TIFF | P0 |
| EXP-02 | Export presets: size, resolution, colour space, output sharpening, metadata scope, file naming | P0 |
| EXP-03 | Watermarks (text and image) with placement rules | P0 |
| EXP-04 | Background export queue with progress and notification | P0 |
| EXP-05 | FTP, SFTP and FTPS upload with multiple saved destinations, queue and retry | P0 |
| EXP-06 | Share to Files, Photos, AirDrop, email | P0 |
| EXP-07 | Client proofing gallery: user-hosted (S3, Backblaze B2, own server) static gallery with selections returned | P2 |
| EXP-08 | Round-trip to other apps (Photoshop, Affinity) via Files with edits preserved | P1 |

### 4.14 Authenticity and portability (AUT)

| ID | Requirement | Priority |
| --- | --- | --- |
| AUT-01 | Read and preserve C2PA manifests from cameras | P0 |
| AUT-02 | Append signed C2PA actions for every edit on export; mark any AI-assisted step | P0 |
| AUT-03 | Open Edit Format (OEF) sidecar: documented JSON schema with full history (see 6.4) | P0 |
| AUT-04 | XMP fallback write for basic settings (crop, WB, exposure, ratings, keywords) | P0 |
| AUT-05 | Export "edit bundle": originals + sidecars + rendered previews in a folder structure | P0 |

### 4.15 AI enhancement (AIE) — added to match and beat Adobe

| ID | Requirement | Priority |
| --- | --- | --- |
| AIE-01 | AI Sharpen: recover motion blur and missed focus on RAW and JPEG, strength slider, on device | P0 |
| AIE-02 | AI upscale 2x and 4x on device, up to 100 MP output; replaces RAW-08 | P0 |
| AIE-03 | Lens Blur: AI depth map, tap to set focus plane, aperture and bokeh shape controls, editable depth mask | P0 |
| AIE-04 | Distraction removal: people, wires and power lines, reflections in glass, including the object's shadow; replaces RET-08 | P0 |
| AIE-05 | Auto blemish and acne removal with a single strength slider, keeps freckles and moles by default | P0 |
| AIE-06 | Smart suggestions: per-image edits predicted by the user's own style model, one-tap apply, every value editable | P0 |
| AIE-07 | Mask refinement: feather and edge sliders on every AI mask; hair and fur edge refine | P0 |
| AIE-08 | Natural-language search on device ("bride laughing by the window", "blue jersey #10") using local image embeddings | P0 |
| AIE-09 | Auto horizon and perspective suggestions | P1 |
| AIE-10 | AI colour match: copy the look of a reference image onto another, as editable sliders | P1 |

### 4.16 Generative tools (GEN) — opt-in

| ID | Requirement | Priority |
| --- | --- | --- |
| GEN-01 | Generative Expand up to 25% beyond the frame, on-device model | P1 |
| GEN-02 | Generative Fill with a text prompt: on-device model, or the user's own API key for a provider they choose | P1 |
| GEN-03 | Every generative step is marked in C2PA and shown as a badge in the library; exports can exclude generated images | P1 |
| GEN-04 | Generative tools are off by default, never run during ingest or batch, and cannot be part of a style profile | P0 |

### 4.17 Compositing (CMP)

| ID | Requirement | Priority |
| --- | --- | --- |
| CMP-01 | Selections: lasso, quick select, select subject, colour range; save selection as mask | P1 |
| CMP-02 | Place other images as layers with free transform, layer masks and blend modes | P1 |
| CMP-03 | Colour and light harmonise between layers (match white balance, exposure, colour) | P1 |
| CMP-04 | Text layers for titles and watermarks, with fonts from Files | P1 |

### 4.18 Capture and platform (CAP, PLT)

| ID | Requirement | Priority |
| --- | --- | --- |
| CAP-01 | Pro camera on iPhone and iPad: RAW/ProRAW, manual ISO, shutter, focus, white balance | P1 |
| CAP-02 | Focus peaking, zebras, live histogram, level | P1 |
| CAP-03 | Exposure and focus bracketing that feeds GEO-03 and GEO-05 | P1 |
| CAP-04 | Signed C2PA at capture | P1 |
| HDR-01 | HDR headroom limit slider and SDR preview of HDR edits; CLR-07 becomes P0 | P0 |
| PLT-01 | In-app interactive tutorials for each tool, offline | P1 |
| PLT-02 | Web viewer for client galleries (EXP-07 promoted to P1) | P1 |
| PLT-03 | Plugin SDK: sandboxed WebAssembly filters with a declared parameter UI | P2 |
| PLT-04 | macOS app on the same engine and OEF | P2 (v2.0) |

## 5. Non-functional requirements

Performance and privacy targets are release gates: v1.0 does not ship if any P0 target below fails on the reference devices.

### 5.1 Reference devices

- iPad Pro M4/M5 (primary), iPad Air M2+, iPhone 15 Pro+.
- Android: Samsung Galaxy Tab S9/S10 Ultra, Pixel 9 Pro (P1 platform).
- Minimum: iPadOS 18, Android 14.

### 5.2 Performance

| ID | Metric | Target (45 MP RAW, iPad Pro M4) |
| --- | --- | --- |
| NFR-P1 | Cull next image (embedded preview) | under 80 ms |
| NFR-P2 | First full-quality render on opening an image | under 600 ms |
| NFR-P3 | Slider drag preview update | 60 fps (120 fps on ProMotion) |
| NFR-P4 | 100% zoom | under 150 ms |
| NFR-P5 | Ingest throughput (UHS-II reader) | at least 200 MB/s, limited by the card |
| NFR-P6 | AI subject mask | under 1.5 s |
| NFR-P7 | AI denoise | under 10 s |
| NFR-P8 | Batch export, full-res JPEG | at least 60 images per minute |
| NFR-P9 | Style model training (500 images) | under 5 minutes, on charger |
| NFR-P10 | Library with 100,000 assets | search results under 300 ms |

### 5.3 Reliability and data safety

- NFR-R1: No original file is ever modified; all edits live in sidecars.
- NFR-R2: Sidecar writes are atomic (write to temp, fsync, rename).
- NFR-R3: Database is a rebuildable cache; "Rebuild from sidecars" restores everything.
- NFR-R4: Crash-free sessions at least 99.8%.
- NFR-R5: Autosave edit state every 2 s and on backgrounding.
- NFR-R6: Thermal management: long jobs pause or slow down when the device is thermally critical and resume.

### 5.4 Privacy and security

- NFR-S1: All editing, AI and culling run on device; no network call unless the user starts sync, FTP or a licence check.
- NFR-S2: No analytics by default; opt-in crash reports with image data stripped.
- NFR-S3: User images are never used to train any shared model.
- NFR-S4: FTP/SFTP credentials stored in Keychain / Android Keystore.
- NFR-S5: Optional app lock (Face ID / biometrics) and per-job encryption at rest.
- NFR-S6: GDPR compliant; the app holds no personal data on our servers beyond licence records.

### 5.5 Offline

- Every feature except FTP, sync and licence activation works fully offline.
- Licence check tolerates 60 days offline.

### 5.6 Accessibility and input

- VoiceOver/TalkBack labels on all controls; Dynamic Type in non-canvas UI.
- Full hardware keyboard support with a remappable shortcut map and a shortcut overlay.
- Apple Pencil: pressure, tilt, hover preview, squeeze/double-tap to toggle tools.
- External displays: Stage Manager and a clean full-screen preview on an external monitor.
- Colour-blind-safe clipping and mask overlays.

### 5.7 Localisation

- v1.0: English, Greek, German, French, Spanish, Italian, Japanese.
- All UI strings externalised; locale-aware date and number tokens in rename and IPTC templates.

## 6. Technical architecture

Build one shared C++/Rust core engine with native UIs on top: iPad first in SwiftUI, Android second in Jetpack Compose. The engine is the product; the UIs are thin.

### 6.1 Architecture

&#91;embedded content: system architecture · 4 layers\]

The UI talks only to app services; services talk to the core engine through a C ABI (Swift via a module map, Kotlin via JNI). The engine never touches the network.

### 6.2 Technology stack

| Layer | Choice | Why |
| --- | --- | --- |
| iOS/iPadOS UI | Swift 6, SwiftUI + UIKit for the canvas, Metal views | Pencil, ProMotion and Stage Manager support |
| Android UI | Kotlin, Jetpack Compose, SurfaceView for canvas | Native performance; v1.1 |
| Core engine | C++20 (pipeline, GPU) + Rust (OEF, C2PA, sync, crypto) | Portable, fast, memory-safe where it matters |
| RAW decoding | LibRaw (CDDL licence option) | Widest camera coverage |
| Lens data | Lensfun database (CC BY-SA) with our own correction code | Avoids LGPL linking issues on iOS |
| Colour | LittleCMS 2 (MIT) | ICC v4, soft proofing |
| GPU compute | Metal (iOS), Vulkan (Android); shaders written once in Slang and cross-compiled | One shader codebase |
| ML runtime | Core ML (iOS), LiteRT/NNAPI (Android); models exported from PyTorch | Uses the Neural Engine and NPU |
| Database | SQLite (GRDB on iOS, Room on Android) with FTS5 | Fast search, rebuildable |
| Provenance | c2pa-rs (MIT/Apache-2.0) | Official C2PA SDK |
| Tethering | ImageCaptureCore on iPadOS (PTP); vendor SDKs where available | No LGPL; first-party API |
| FTP/SFTP | libssh2 + a Rust FTP client | FTPS and SFTP |
| Tests | XCTest, Swift Testing, GoogleTest, cargo test, image-diff golden tests | Render regressions caught by pixel tests |

### 6.3 Render pipeline order

The pipeline is a fixed-order node graph evaluated on GPU in 32-bit float, tiled for large files, with cached intermediate results per node.

1. RAW decode, black/white level, bad pixel map
2. AI denoise (optional, pre-demosaic)
3. Demosaic
4. Lens corrections (distortion, CA, vignetting)
5. White balance and camera input profile to Rec.2020 linear working space
6. Highlight reconstruction
7. Exposure and tone (scene-referred)
8. Colour: HSL, point colour, channel mixer, calibration, grading
9. Detail: texture, clarity, dehaze, sharpening
10. Local adjustment layers (masks applied in order)
11. Pixel layers: heal, clone, frequency separation, dodge and burn, liquify
12. Geometry: transform, Upright, crop
13. Effects: grain, vignette, LUT layers
14. Display transform (screen ICC profile) or output transform (export profile + output sharpening)

### 6.4 Open Edit Format (OEF)

Each image gets a sidecar package next to the original: `IMG_0001.CR3` + `IMG_0001.lumen/`. The format is published under CC BY 4.0 with a JSON Schema so any app can read it.

```
IMG_0001.lumen/
  edit.json        # current settings, layers, masks (vector), metadata
  history.jsonl    # append-only list of every edit step
  masks/           # rasterised AI masks, 16-bit PNG, regenerable
  pixels/          # pixel-layer tiles (lossless WebP)
  preview.jpg      # 2560 px rendered preview
  c2pa.json        # pending C2PA actions
```

Example `edit.json` (abridged):

```json
{
  "oef_version": "1.0",
  "asset": {"id": "0b7e…", "source": "IMG_0001.CR3", "xxhash64": "9f1c…"},
  "engine": {"name": "lumen", "version": "1.0.0", "process": 1},
  "global": {
    "wb": {"temp_k": 5450, "tint": 6},
    "tone": {"exposure_ev": 0.35, "contrast": 8, "highlights": -40, "shadows": 25},
    "curve": {"luma": [[0,0],[0.25,0.22],[0.75,0.80],[1,1]]}
  },
  "layers": [
    {"id": "l1", "type": "adjust", "name": "Subject lift", "opacity": 1.0,
     "mask": {"ops": [{"op": "add", "kind": "ai_subject"}, {"op": "subtract", "kind": "brush", "strokes": "masks/l1_s1.bin"}]},
     "adjust": {"exposure_ev": 0.2, "clarity": 10}}
  ],
  "crop": {"angle": -0.8, "rect": [0.02, 0.0, 0.97, 1.0]},
  "meta": {"rating": 4, "flag": "pick", "iptc": {"headline": "…", "creator": "…"}}
}
```

Rules: AI masks store the recipe (`ai_subject`) and a cached raster, so another engine can regenerate them. Every numeric slider stores its unit. `process` versions the engine so old edits render identically after updates.

### 6.5 Data model (SQLite index)

| Table | Key fields |
| --- | --- |
| `asset` | id, path, volume\_id, xxhash64, capture\_time, camera, lens, iso, shutter, aperture, focal, width, height, file\_type |
| `edit_state` | asset\_id, virtual\_copy\_id, settings\_hash, updated\_at, has\_pixels |
| `rating` | asset\_id, stars, flag, colour\_label |
| `ai_score` | asset\_id, sharpness\_eye, eyes\_open, blur, exposure, duplicate\_group, stack\_id, model\_version |
| `iptc` | asset\_id, field, value (EAV, all IPTC Core and Extension fields) |
| `keyword` / `asset_keyword` | hierarchical keywords with parent\_id and synonyms |
| `job` / `collection` / `collection_rule` | jobs, manual and smart collections |
| `face` / `face_cluster` | embeddings (on device only), bounding boxes |
| `style_profile` / `style_sample` | trained models, sample asset IDs, accept/reject feedback |
| `export_preset` / `ftp_destination` / `export_job` | export and delivery queue |
| `display_profile` | ICC data, measured date, Delta E report |

### 6.6 On-device AI models

All models run locally, are bundled or downloaded once over HTTPS with signature checks, and are never trained on user images outside the device.

| Task | Approach | Runtime target |
| --- | --- | --- |
| RAW denoise | Custom U-Net on Bayer/X-Trans data, trained on our own licensed RAW pairs | Neural Engine, under 10 s for 45 MP |
| Segmentation (subject, sky, person parts, objects) | Mobile SAM-class segmenter + specialised heads | under 1.5 s |
| Face, eyes, blink | Apple Vision / MediaPipe Face Landmarker | under 30 ms per face |
| Blur, focus, exposure scoring | Small CNN on embedded previews | under 20 ms per image |
| Inpainting (remove) | LaMa-class model, removal only | under 3 s for 1024 px region |
| Personal Style Model | Image embedding + EXIF features into gradient-boosted trees predicting each slider | Trains on device in under 5 min |
| Super-resolution 2x | Lightweight ESRGAN-class model | P1 |

Check every model's licence and training-data rights before shipping; commercial use must be allowed.

### 6.7 Repository layout

```
lumen/
  core/            # C++ engine: decode, pipeline, gpu, colour
  core-rs/         # Rust: oef, c2pa, sync, ftp, crypto
  shaders/         # Slang sources -> Metal / SPIR-V
  ml/              # training scripts, model exports, eval sets
  apps/ios/        # SwiftUI app, Xcode project
  apps/android/    # Compose app (v1.1)
  spec/oef/        # OEF JSON Schema + docs
  tests/golden/    # reference RAWs + expected renders
  docs/            # this PRD, ADRs
  CLAUDE.md        # instructions for Claude Code
```

## 7. UX and key flows

The app has five workspaces on one tab bar: Library, Cull, Edit, Retouch, Deliver. The image stays full-bleed; tools live in a collapsible right panel on iPad and a bottom sheet on iPhone.

### 7.1 Design principles

- **Image first:** controls never cover more than 30% of the canvas; one tap hides all UI.
- **No waiting:** show embedded previews instantly; full renders replace them without layout shift.
- **Precise input:** every slider accepts a typed value, a two-finger fine-drag (10x precision) and keyboard arrows.
- **Visible state:** a before/after split, a clipping toggle and a history scrubber are always one tap away.
- **Neutral colours:** UI is mid-grey (18% grey option) so it does not bias colour judgement.
- **Pro conventions:** shortcuts follow Lightroom Classic and Photo Mechanic defaults (P, X, 1 to 5, arrows) to cut switching cost.

### 7.2 Flow A: wedding, card to delivery

1. Insert card. Ingest sheet opens with previews of all files in under 1 s.
2. Choose job name, rename template, IPTC template, primary and backup destination, and "Apply style: Wedding warm".
3. Tap Import. Copy runs in the background with checksum verification; Cull opens immediately.
4. Cull: AI badges show blink, blur and stacks. Press P/X to pick or reject; arrows move; 2-up compares near-duplicates.
5. Filter to picks (for example 600 of 3,000). Style Model fills every slider; images with low confidence are flagged.
6. Review flagged images in Edit; fix and the model learns from the correction.
7. Send 20 hero portraits to Retouch: frequency separation, dodge and burn, skin AI.
8. Deliver: choose the "Client gallery 2048 px" preset with watermark; export queue runs; upload to the user's own storage or share.

### 7.3 Flow B: photojournalist, file in 5 minutes

1. Camera to iPad over USB-C; IPTC template "Match day" applied on import.
2. Cull embedded previews; star the 10 best.
3. Batch caption with code replacements (`#23` becomes the player's full name).
4. Quick edit: auto-tone, crop, straighten.
5. Send to the saved FTP destination; queue shows progress and retries on drops.

### 7.4 Flow C: first-run colour setup

1. Onboarding asks whether colour accuracy matters (yes for pros).
2. Checks system settings: True Tone, Night Shift, auto-brightness, Reduce White Point; guides the user to turn them off.
3. User plugs in a colorimeter; app shows patches and measures them; builds an ICC profile.
4. Shows a validation report (Delta E 2000) and stores the profile with its date; reminds to re-profile every 30 days.

### 7.5 Flow D: train the Personal Style Model

1. User picks 200+ finished images (from Lumen or imported from Lightroom XMP).
2. On charger, the app trains in the background with a progress notification.
3. Test view: the model's suggestion beside the user's own edit on 20 held-out images, with an accuracy score.
4. User names the profile and can apply it on import or from the Batch menu.

### 7.6 Edit workspace layout (iPad, landscape)

| Area | Content |
| --- | --- |
| Top bar | Job name, undo/redo, history, before/after, clipping, export |
| Canvas | Image, mask overlays, crop handles, loupe |
| Right panel (380 pt) | Tool groups: Light, Colour, Detail, Optics, Geometry, Layers, Effects, Metadata |
| Filmstrip (bottom) | Current selection, ratings, sync button |
| Left rail (optional) | Histogram with EXIF, presets, snapshots |

### 7.7 Empty, error and edge states

- Card removed mid-copy: pause, show which files are verified, resume on reinsert.
- Storage low: warn at 10 GB free; block import below 2 GB with a clear reason.
- Unsupported camera: open the embedded JPEG, show "RAW support coming" and log the model (with consent).
- Model files missing: features show a download button; app stays usable.
- Thermal throttling: banner explains why export slowed.

## 8. Business, roadmap and build plan

Ship iPad v1.0 in 60 weeks with a perpetual licence, then Android in v1.1; build it with Claude Code one requirement ID at a time against golden tests.

### 8.1 Pricing (proposal)

| Plan | Price | Includes |
| --- | --- | --- |
| Trial | Free, 14 days | Every feature; exports watermarked after day 14 |
| Pro licence | one-time EUR 129 | iPad + iPhone, all v1.x features, 12 months of updates |
| Update plan | EUR 49 per year, optional | New features and camera support after year 1; app keeps working if not renewed |
| Studio | EUR 99 per seat, 5+ seats | Shared style profiles, IPTC templates, invoice billing |

Camera support for new bodies is always free; never hold it behind the update plan.

### 8.2 Success metrics

| Metric | Target 6 months after launch |
| --- | --- |
| North star: jobs delivered fully on device per week | 5,000 |
| Trial to paid conversion | 12% |
| Median time from ingest to delivery (wedding, 3,000 RAW) | under 4 hours |
| Style suggestions accepted without change | 70% |
| Crash-free sessions | 99.8% |
| App Store rating | 4.6+ |

Metrics come only from opt-in, anonymous counters; no image data.

### 8.3 Roadmap

&#91;embedded content: v1.0 roadmap · 6 phases, 52 weeks\]

After v1.0: Android (v1.1, +16 weeks), tethering and HDR/panorama/focus-stack merges (v1.1), client proofing galleries and personal culling model (v1.2), macOS app on the same engine (v2.0).

The AIE and HDR-01 P0 items added in 4.15 and 4.18 extend phase 4 to weeks 25 to 38 and phase 5 to weeks 39 to 50, which moves launch to week 60. For Claude Code, run AIE-01 to AIE-08 as their own session after the phase 4 gate.

### 8.4 Risks and mitigations

| Risk | Impact | Mitigation |
| --- | --- | --- |
| RAW engine quality below Adobe/Capture One | Pros reject the app | Golden-image test set of 300 RAWs; blind comparison panel before launch |
| New camera support lag | Lost users at each camera launch | LibRaw upstream + 30-day SLA; DNG fallback |
| LGPL code on iOS | App Store or licence breach | Use CDDL option of LibRaw, Lensfun data only, ImageCaptureCore instead of libgphoto2 |
| Colorimeter access on iPadOS | CLR-02 not feasible | Validate USB-C HID access with Calibrite/Datacolor early (phase 1 spike); fallback: profile via a desktop helper and import ICC |
| AI model size and speed | Slow, hot device | Quantise to INT8/FP16; tile processing; charger-only training |
| Training data rights | Legal exposure | Use only licensed or self-shot RAW pairs; document every dataset |
| Solo-founder scope | Missed dates | Strict P0 scope; Claude Code for boilerplate and tests; cut P1 items first |
| Apple ships similar features | Reduced differentiation | Compete on field workflow, open format and colour, not on generic edits |

### 8.5 Building it with Claude Code

Work phase by phase. Each Claude Code session takes one module's requirement IDs, writes tests first, and stops when tests pass on device.

The full step-by-step prompts for every phase, from empty repo to App Store, are in the Execution Playbook tab. The steps below are the short version.

**Step 1 — put this PRD in the repo.** Export this doc as Markdown to `docs/PRD.md`.

**Step 2 — create `CLAUDE.md` at the repo root:**

```markdown
# Lumen Pro — instructions for Claude Code

## Source of truth
- Requirements: docs/PRD.md. Every change cites requirement IDs (e.g. CUL-01) in code comments, tests and commit messages.
- Never implement P1/P2 items unless asked.

## Architecture rules
- Core engine in core/ (C++20) and core-rs/ (Rust). UI never calls third-party libraries directly; only through the C ABI in core/include/lumen.h.
- Originals are read-only. All edits go to OEF sidecars (spec/oef/schema.json). Writes are atomic.
- No network calls outside core-rs/net and only for FTP, sync and licensing.
- All AI runs on device through ml/runtime wrappers.

## Quality gates
- Unit tests for every public function; golden render tests in tests/golden must stay within Delta E 2000 < 1.0.
- Performance tests for NFR-P1..P10 on device; fail the build on regressions over 10%.
- Run: make test (core), cargo test (core-rs), xcodebuild test (apps/ios).

## Style
- Swift: Swift 6 strict concurrency, SwiftUI, no force unwraps.
- C++: clang-format, no exceptions across the C ABI, RAII.
- Rust: clippy clean, no unsafe outside ffi modules.

## Workflow
- Plan first, list the requirement IDs you will touch, then write tests, then code.
- Keep pull requests under 600 changed lines.
```

**Step 3 — run one session per milestone.** Example prompts:

1. *Foundation:* "Read docs/PRD.md sections 6.2, 6.4 and 6.7. Scaffold the repo layout, CMake + Cargo workspaces, an Xcode project, CI on GitHub Actions, and the OEF JSON Schema with validation tests. Requirement IDs: AUT-03, NFR-R2."
2. *Engine:* "Implement RAW-01, RAW-03, RAW-05, RAW-09 and the pipeline order in 6.3 as GPU nodes. Add golden tests for 20 sample RAWs."
3. *Ingest and cull:* "Implement ING-01 to ING-09 and CUL-01 to CUL-06 with the performance targets NFR-P1 and NFR-P5."
4. *Edit and retouch:* "Implement ADJ-01 to ADJ-11, LOC-01 to LOC-08, RET-01 to RET-05 and RET-07, with Apple Pencil pressure."
5. *AI, colour, metadata:* "Implement BAT-01 to BAT-06, CLR-01 to CLR-06, META-01 to META-06, EXP-01 to EXP-06, AUT-01, AUT-02, AUT-04, AUT-05."
6. *Hardening:* "Profile every NFR target on iPad Pro M4, fix regressions, add crash reporting opt-in (NFR-S2), and prepare App Store metadata."

**Step 4 — definition of done per requirement:**

- [ ] Tests reference the requirement ID and pass on simulator and a real iPad
- [ ] Performance target met where one exists
- [ ] OEF round-trip test passes (write, reload, identical render)
- [ ] Accessibility labels added
- [ ] Strings localised

### 8.6 Open questions

- Final product name and trademark check for "Lumen Pro".
- Which colorimeters can talk to iPadOS over USB-C without an MFi agreement.
- Source of licensed RAW training pairs for the denoise model.
- Whether to offer an optional paid cloud relay for FTP from iPhone on weak networks.

### 8.7 Sources (research behind this PRD)

- [Adobe Community — Lightroom for iPad missing features](https://community.adobe.com/questions-680/what-is-happening-with-meaningful-updates-for-lightroom-for-ipad-908054)
- [Adobe Community — 6 things to ditch Lightroom Classic](https://community.adobe.com/questions-680/6-things-that-would-greatly-improve-my-experience-and-help-me-finally-ditch-lightroom-classic-908105)
- [SLR Lounge — Lightroom iPad pro workflow review](https://www.slrlounge.com/lightroom-cc-mobile-for-ipad-review-can-it-fit-into-a-pro-workflow/)
- [Apple Discussions — colour consistency across Apple devices](https://discussions.apple.com/thread/256309515)
- [Adobe Community — colours on iPad](https://community.adobe.com/t5/color-management-discussions/colors-look-different-on-ipad/m-p/11761561)
- [Adobe Community — IPTC in Lightroom mobile](https://community.adobe.com:443/t5/lightroom-ecosystem-cloud-based-ideas/p-iptc-information-in-info-panel/idc-p/13985648)
- [TalkPhotography — IPTC on iPad Pro](https://www.talkphotography.co.uk/threads/iptc-and-metadata-on-ipad-pro.692743/)
- [Capture One — wireless tethering on iPad](https://support.captureone.com/hc/en-us/community/posts/14386569441437-Speed-up-wireless-tethering-by-auto-mapping-files-between-iPAD-and-Desktop-version)
- [Adobe Community — XMP between editors](https://community.adobe.com/questions-675/importing-a-raw-file-into-lightroom-classic-along-with-its-xmp-file-969480)
- [Adobe Community — AI batch editing by personal style](<https://community.adobe.com/t5/idea-lightroom-classic/p:-(ai)-batch-edting-based-upon-a-personal-style/idi-p/14335934>)
- [Imagen — AI batch editor requirements](https://imagen-ai.com/ai-photo-editing-tools/ai-batch-photo-editor.md)
- [Fstoppers — why photographers are leaving Adobe](https://fstoppers.com/software/real-reason-photographers-are-leaving-adobe-901527)
- [Bloomberg Law — Adobe terms of use](https://news.bloomberglaw.com/bgov-labor/adobe-responds-to-ai-fears-with-plans-for-updated-legal-terms)
- [TalkPhotography — retouching on iPad](https://talkphotography.co.uk/threads/some-advice-needed-on-retouching-on-an-ipad.762861)
- [Adobe Community — focus stacking for iPad](https://community.adobe.com/feature-requests-713/focus-stacking-for-ipad-654867)
- [C2PA Viewer — what is C2PA](https://c2paviewer.com/articles/what-is-c2pa)
- [Luminous Landscape — Snapseed reconsidered](https://luminous-landscape.com/snapseed-reconsidered-a-mobile-editing-tool-with-nik-dna/)
