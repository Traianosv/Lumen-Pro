// Image files for the golden-test harness (playbook 1.3). No third-party
// dependencies: uncompressed baseline TIFF (8/16-bit RGB) for inputs and
// reference renders, and PNG (8-bit RGB, stored deflate) for diff heat maps.
#ifndef LUMEN_GOLDEN_IMAGE_IO_H
#define LUMEN_GOLDEN_IMAGE_IO_H

#include <cstdint>
#include <string>
#include <vector>

namespace lumen::golden {

// Interleaved RGB, values normalised to 0..1.
struct RgbImage {
  uint32_t width = 0;
  uint32_t height = 0;
  std::vector<float> rgb;  // width * height * 3

  float* At(uint32_t x, uint32_t y) { return &rgb[(static_cast<size_t>(y) * width + x) * 3]; }
  const float* At(uint32_t x, uint32_t y) const {
    return &rgb[(static_cast<size_t>(y) * width + x) * 3];
  }
};

// Reads an uncompressed baseline TIFF: 8 or 16 bits per sample, 3 or 4
// samples per pixel (alpha ignored), chunky planar configuration, any strip
// layout, either byte order. Returns false and sets *error otherwise; for a
// compressed file the message says to export uncompressed.
bool ReadTiff(const std::string& path, RgbImage* image, std::string* error);

// Writes a little-endian uncompressed 16-bit RGB TIFF.
bool WriteTiff16(const std::string& path, const RgbImage& image, std::string* error);

// Writes an 8-bit RGB PNG (zlib stored blocks, no compression).
bool WritePng8(const std::string& path, uint32_t width, uint32_t height,
               const std::vector<uint8_t>& rgb, std::string* error);

}  // namespace lumen::golden

#endif  // LUMEN_GOLDEN_IMAGE_IO_H
