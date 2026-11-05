#include "golden/compare.h"

#include <algorithm>
#include <cmath>
#include <vector>

namespace lumen::golden {

namespace {

// Perceptually ordered, colour-blind-safe ramp (PRD 5.6): black, blue, teal,
// yellow, white at ΔE 0, 1, 2, 3.5, 5+.
void HeatColour(double de, uint8_t out[3]) {
  struct Stop {
    double de;
    double r, g, b;
  };
  static const Stop kStops[] = {
      {0.0, 0, 0, 0},      {1.0, 30, 60, 200},   {2.0, 20, 170, 160},
      {3.5, 250, 220, 40}, {5.0, 255, 255, 255},
  };
  const Stop* lo = &kStops[0];
  const Stop* hi = &kStops[4];
  for (int i = 0; i < 4; ++i) {
    if (de <= kStops[i + 1].de) {
      lo = &kStops[i];
      hi = &kStops[i + 1];
      break;
    }
  }
  const double t = std::clamp((de - lo->de) / (hi->de - lo->de), 0.0, 1.0);
  out[0] = static_cast<uint8_t>(std::lround(lo->r + t * (hi->r - lo->r)));
  out[1] = static_cast<uint8_t>(std::lround(lo->g + t * (hi->g - lo->g)));
  out[2] = static_cast<uint8_t>(std::lround(lo->b + t * (hi->b - lo->b)));
}

}  // namespace

CompareResult Compare(const RgbImage& actual, const RgbImage& expected, color::Encoding encoding,
                      const std::string& heatmap_path, std::string* error) {
  CompareResult result;
  if (actual.width != expected.width || actual.height != expected.height) {
    if (error) {
      *error = "size mismatch: actual " + std::to_string(actual.width) + "x" +
               std::to_string(actual.height) + ", expected " + std::to_string(expected.width) +
               "x" + std::to_string(expected.height);
    }
    return result;
  }
  result.same_size = true;
  const size_t n = size_t{actual.width} * actual.height;
  std::vector<double> de(n);
  double sum = 0.0;
  for (size_t i = 0; i < n; ++i) {
    const float* a = &actual.rgb[i * 3];
    const float* e = &expected.rgb[i * 3];
    de[i] = color::Ciede2000(color::RgbToLab(a[0], a[1], a[2], encoding),
                             color::RgbToLab(e[0], e[1], e[2], encoding));
    sum += de[i];
  }
  result.mean = sum / static_cast<double>(n);
  result.max = *std::max_element(de.begin(), de.end());

  if (!heatmap_path.empty()) {
    std::vector<uint8_t> png(n * 3);
    for (size_t i = 0; i < n; ++i) HeatColour(de[i], &png[i * 3]);
    if (!WritePng8(heatmap_path, actual.width, actual.height, png, error)) return result;
  }

  // 99th percentile (nearest-rank).
  const size_t rank = static_cast<size_t>(std::ceil(0.99 * static_cast<double>(n)));
  std::nth_element(de.begin(), de.begin() + static_cast<std::ptrdiff_t>(rank - 1), de.end());
  result.p99 = de[rank - 1];
  return result;
}

}  // namespace lumen::golden
