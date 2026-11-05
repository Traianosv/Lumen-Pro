# Golden-image tests

Every case renders an input through the engine's C API and compares it with a reference image using CIEDE2000. A case passes when the **mean ΔE2000 is below 1.0** (CLAUDE.md quality gate). The run also reports the 99th percentile and maximum.

```bash
make golden                     # run every case in manifest.txt
make golden-update CONFIRM=1    # overwrite expected/ with the current renders
```

On failure the runner writes, in `out/` (not committed):

- `<case>.actual.tiff`: what the engine rendered
- `<case>.diff.png`: per-pixel ΔE heat map: black = 0, blue = 1, teal = 2, yellow = 3.5, white = 5 or more

CI uploads `out/` as the `golden-diffs` artifact when this step fails.

## Supplying real cases (playbook 0.1 and 1.3)

1. Put the RAW files you own the rights to in `raw/`. They are git-ignored; keep your own backup.
2. For each RAW, export a reference from the editor you trust (e.g. Lightroom Classic) with:
   - Format: **TIFF, 16 bits per component, no compression** (LZW or ZIP is refused with a clear message)
   - Colour space: **sRGB**
   - Size: full resolution, no resize; output sharpening **off**; no watermark
   - Develop settings: the ones described by the settings file in `settings/` (start with `neutral.json` = camera defaults)
3. Save it as `expected/<raw file stem>__<settings stem>.tiff`, e.g. `expected/canon_r5_portrait__neutral.tiff`.
4. Add a line to `manifest.txt`: `raw/canon_r5_portrait.CR3 settings/neutral.json srgb`.

Until RAW decoding lands (playbook step 2.1), RAW cases are reported as **SKIP**, never as passing.

## Rules

- Never run `make golden-update` to make a failing test pass without looking at the new renders and the heat map first.
- Settings files are OEF edit documents (`spec/oef/schema.json`); a Rust test validates every file in `settings/`.
- `synthetic/chart.tiff` is a placeholder case that proves the harness end to end. Keep it: it catches pipeline changes that should be neutral.
