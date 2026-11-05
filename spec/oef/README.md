# Open Edit Format (OEF) 1.0

OEF stores non-destructive photo edits next to the original file, in a documented JSON format any app can read and write. The machine-readable definition is [`schema.json`](schema.json) (JSON Schema draft 2020-12). This document explains every field.

Licence: this specification and the schema are published under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). You may implement OEF in any software, commercial or not, with attribution.

## 1. Package layout

For an original `IMG_0001.CR3`, the edits live in a folder named after the file stem, in the same folder:

```
IMG_0001.CR3
IMG_0001.lumen/
  edit.json            current settings of the master edit (required)
  history.jsonl        append-only list of every edit step
  copies/<id>/edit.json  virtual copies, one folder each
  masks/               rasterised masks (16-bit PNG) and brush strokes; regenerable
  pixels/              pixel-layer tiles (lossless WebP)
  luts/                .cube files used by LUT layers
  preview.jpg          2560 px rendered preview
  c2pa.json            pending C2PA actions
```

Rules for writers:

1. **Never modify the original.** All changes go into the package.
2. **Write atomically.** Write to a temporary file in the same folder, fsync it, rename it over the target, then fsync the folder. Readers must never see a half-written `edit.json`.
3. **Validate before writing.** A document that fails `schema.json` must not be written.
4. **Preserve what you do not understand.** Keep `extensions` entries from other apps exactly as read.

Readers must reject an `oef_version` whose MAJOR number is higher than the one they support, and should not rewrite a file whose MINOR number is higher than theirs (they would drop fields they do not know).

## 2. Units

Every numeric field declares its unit in the schema with an `x-unit` annotation. Units used in 1.0:

| `x-unit` | Meaning |
| --- | --- |
| `kelvin` | Colour temperature in K |
| `EV (stops)` | Exposure value; +1 doubles linear light |
| `degrees` | Angle, positive is counter-clockwise |
| `slider (-100..100)` | Unitless perceptual slider; 0 is neutral |
| `slider (-150..150)` | Unitless tint slider; 0 is neutral |
| `fraction` | 0..1 (e.g. opacity) |
| `normalised` | 0..1 of the image width or height |
| `normalised input` / `normalised output` | 0..1 curve axes in the working-space encoding |
| `stars`, `count`, `none` | Integers with no physical unit |

Sliders are perceptual, so two engines may render the same value slightly differently. `engine.process` lets an engine reproduce its own old renders exactly.

## 3. `edit.json`

Example (the PRD reference document):

```json
{
  "oef_version": "1.0",
  "asset": {"id": "0b7e1c2d-3e4f-4a5b-8c6d-7e8f9a0b1c2d", "source": "IMG_0001.CR3", "xxhash64": "9f1c2b3a4d5e6f70"},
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
  "meta": {"rating": 4, "flag": "pick", "iptc": {"headline": "First dance", "creator": "Traianos Vasileiou"}}
}
```

### 3.1 Top level

| Field | Required | Type | Meaning |
| --- | --- | --- | --- |
| `oef_version` | yes | string `MAJOR.MINOR` | Format version. This document is `1.0`. |
| `asset` | yes | object | Which original this edit belongs to (3.2). |
| `engine` | yes | object | Which engine wrote it (3.3). |
| `copy` | no | object | Present only in `copies/<id>/edit.json` (3.4). |
| `global` | yes | object | Whole-image adjustments (3.5). May be `{}`. |
| `layers` | no | array, max 256 | Adjustment, pixel and LUT layers, bottom to top (3.6). |
| `crop` | no | object | Straighten and crop (3.8). |
| `meta` | no | object | Rating, flag, label, keywords, IPTC (3.9). |
| `snapshots` | no | array | Named states (3.10). |
| `extensions` | no | object | Vendor data keyed by reverse-DNS name, e.g. `com.example.app`. Preserve unknown keys. |

No other top-level fields are allowed; put app-specific data in `extensions`.

### 3.2 `asset`

| Field | Type | Meaning |
| --- | --- | --- |
| `id` | UUID string, lower-case | Stable id of the asset; survives renames. |
| `source` | file name | Original's file name, relative to the package's parent folder. No `/` or `\`. |
| `xxhash64` | 16 hex digits | XXH64 (seed 0) of the original's bytes; detects a swapped or changed original. |

### 3.3 `engine`

| Field | Type | Meaning |
| --- | --- | --- |
| `name` | string | Engine that wrote the file, e.g. `lumen`. |
| `version` | semver string | Engine version. |
| `process` | integer ≥ 1 | Render process version. An engine keeps rendering old edits with their original process so they look identical after updates. |

### 3.4 `copy` (virtual copies)

| Field | Type | Meaning |
| --- | --- | --- |
| `id` | `[A-Za-z0-9_-]{1,64}` | Must equal the folder name under `copies/`. |
| `name` | string | User-visible name, e.g. "B/W". |

### 3.5 `global`

| Field | Unit | Range | Meaning |
| --- | --- | --- | --- |
| `wb.temp_k` | kelvin | 2000..50000 | White balance temperature. |
| `wb.tint` | slider | -150..150 | Green (-) to magenta (+). |
| `tone.exposure_ev` | EV | -10..10 | Exposure. |
| `tone.contrast` | slider | -100..100 | Contrast. |
| `tone.highlights` | slider | -100..100 | Highlight recovery (-) or boost (+). |
| `tone.shadows` | slider | -100..100 | Shadow lift (+) or crush (-). |
| `tone.whites` | slider | -100..100 | White point. |
| `tone.blacks` | slider | -100..100 | Black point. |
| `curve.luma` / `red` / `green` / `blue` | normalised | 0..1 | Curve control points `[x, y]`, 2 to 32 points, x strictly increasing. |

A missing field means neutral (no change). Later 1.x versions add colour, detail and effect groups.

### 3.6 `layers[]`

| Field | Type | Meaning |
| --- | --- | --- |
| `id` | `[A-Za-z0-9_-]{1,64}` | Unique within the edit. |
| `type` | `adjust` \| `pixel` \| `lut` | Adjustment layer, pixel layer (heal, clone, retouch) or 3D LUT. |
| `name` | string | User-visible name. |
| `opacity` | fraction 0..1 | Layer opacity; default 1. |
| `blend` | `normal`, `multiply`, `screen`, `overlay`, `soft_light`, `color`, `luminosity` | Blend mode; default `normal`. |
| `visible` | boolean | Default true. |
| `mask` | object | Where the layer applies (3.7). No mask = whole image. |
| `adjust` | object | For `adjust` layers: `exposure_ev` (EV, -10..10) and sliders -100..100: `contrast`, `highlights`, `shadows`, `whites`, `blacks`, `texture`, `clarity`, `dehaze`, `saturation`, `temp_shift`, `tint_shift`. |
| `pixels` | `pixels/...` path | For `pixel` layers: folder of lossless WebP tiles. |
| `lut` | `luts/*.cube` path | For `lut` layers: the LUT file. |

### 3.7 `mask`

A mask is an ordered recipe. Start from empty, apply each op in order:

| Field | Values | Meaning |
| --- | --- | --- |
| `op` | `add`, `subtract`, `intersect`, `invert` | How this component combines with the mask so far. |
| `kind` | `ai_subject`, `ai_sky`, `ai_background`, `ai_people`, `ai_person_part`, `ai_object`, `brush`, `linear`, `radial`, `luminance_range`, `color_range`, `depth_range`, `all` | What the component selects. |
| `strokes` | `masks/...` path | Brush stroke data for `brush`. |
| `cache` | `masks/*.png` path | 16-bit PNG raster of this component, as last rendered. |
| `params` | object | Kind-specific parameters (gradient endpoints, range limits, `part` for person parts). |

AI components store the recipe (`ai_subject`), not only pixels, so another engine can regenerate them with its own model. The `cache` raster lets an engine without that model still render the mask.

### 3.8 `crop`

| Field | Unit | Meaning |
| --- | --- | --- |
| `angle` | degrees, -45..45 | Straighten angle, applied before the crop. |
| `rect` | normalised `[left, top, right, bottom]` | Crop after rotation; right > left, bottom > top. |
| `aspect` | `free`, `original` or `W:H` | Locked aspect ratio, for the UI. |

### 3.9 `meta`

| Field | Values | Meaning |
| --- | --- | --- |
| `rating` | 0..5 | Stars. |
| `flag` | `none`, `pick`, `reject` | Cull flag. |
| `color_label` | `none`, `red`, `orange`, `yellow`, `green`, `blue`, `purple` | Colour label. |
| `keywords` | array of strings | Flat keyword list; hierarchy uses `|`, e.g. `Places|Greece|Athens`. |
| `iptc` | object | IPTC Core and Extension fields keyed by IPTC property id (`headline`, `creator`, `city`, …). Values are strings or arrays of strings. |

### 3.10 `snapshots[]`

| Field | Meaning |
| --- | --- |
| `name` | User-visible name. |
| `created` | RFC 3339 timestamp. |
| `global`, `layers`, `crop` | Full copy of those sections at the time of the snapshot. |

## 4. `history.jsonl`

One JSON object per line, appended and fsynced after each step. Never rewrite earlier lines.

| Field | Required | Meaning |
| --- | --- | --- |
| `seq` | yes | 1, 2, 3, … in order. |
| `time` | yes | RFC 3339 timestamp. |
| `op` | yes | `set`, `remove`, `add_layer`, `remove_layer`, `snapshot`, `reset`, `paste`, `ai`. |
| `path` | yes | JSON Pointer (RFC 6901) into `edit.json`, e.g. `/global/tone/exposure_ev`. |
| `value` | no | New value. |
| `prev` | no | Previous value, so steps can be undone. |
| `label` | no | User-visible label, e.g. "Exposure". |
| `ai` | no | True if the step was AI-assisted (carried into C2PA). |

If the last line is incomplete (no trailing newline) because of a crash, readers drop it. Any other unreadable line is an error.

## 5. Changes

| Version | Date | Change |
| --- | --- | --- |
| 1.0 | 2026-11-05 | First version. |
