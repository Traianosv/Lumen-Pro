// CIEDE2000 image comparison for golden tests (playbook 1.3).
#ifndef LUMEN_GOLDEN_COMPARE_H
#define LUMEN_GOLDEN_COMPARE_H

#include <string>

#include "color/color.h"
#include "golden/image_io.h"

namespace lumen::golden {

// Gate from CLAUDE.md: golden renders must stay within average ΔE2000 < 1.0.
constexpr double kMaxMeanDeltaE = 1.0;

struct CompareResult {
  bool same_size = false;
  double mean = 0.0;
  double p99 = 0.0;
  double max = 0.0;
  bool Passed() const { return same_size && mean < kMaxMeanDeltaE; }
};

// Per-pixel ΔE2000 between two images in the same encoding. If heatmap_path
// is non-empty, writes a PNG where each pixel's colour shows its ΔE
// (0 = black, ramp through blue, teal, yellow; >= 5 = white).
CompareResult Compare(const RgbImage& actual, const RgbImage& expected, color::Encoding encoding,
                      const std::string& heatmap_path, std::string* error);

}  // namespace lumen::golden

#endif  // LUMEN_GOLDEN_COMPARE_H
