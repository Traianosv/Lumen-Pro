// Renders a golden-test input through the public C ABI, the same path the
// app uses (PRD 6.1).
#ifndef LUMEN_GOLDEN_RENDER_H
#define LUMEN_GOLDEN_RENDER_H

#include <string>

#include "golden/image_io.h"

namespace lumen::golden {

// Renders `input` with the OEF settings file at `settings_path`.
// The engine pipeline is still the identity transform, so the settings are
// only checked to exist; they take effect once playbook steps 2.2-2.6 land.
bool Render(const RgbImage& input, const std::string& settings_path, RgbImage* output,
            std::string* error);

// Deterministic 256 x 128 test chart: a 16-bit grey ramp on top, 16 colour
// patches below (sRGB-encoded). Used as the placeholder golden case until
// real RAW files and reference exports are supplied.
RgbImage MakeSyntheticChart();

}  // namespace lumen::golden

#endif  // LUMEN_GOLDEN_RENDER_H
