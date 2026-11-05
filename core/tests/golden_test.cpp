// Golden harness self-tests (playbook 1.3): image IO, comparison, gate.
#include <unistd.h>

#include <cmath>
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <iterator>
#include <string>

#include "golden/compare.h"
#include "golden/image_io.h"
#include "golden/render.h"
#include "test_harness.h"

namespace fs = std::filesystem;
using namespace lumen::golden;
using lumen::color::Encoding;

namespace {

fs::path TempDir() {
  static const fs::path dir = [] {
    fs::path d = fs::temp_directory_path() / ("lumen_golden_test_" + std::to_string(::getpid()));
    fs::create_directories(d);
    return d;
  }();
  return dir;
}

std::vector<uint8_t> Bytes(const fs::path& p) {
  std::ifstream f(p, std::ios::binary);
  return {std::istreambuf_iterator<char>(f), std::istreambuf_iterator<char>()};
}

void TiffRoundTripIsExactTo16Bit() {
  const RgbImage chart = MakeSyntheticChart();
  const fs::path p = TempDir() / "chart.tiff";
  std::string error;
  CHECK(WriteTiff16(p.string(), chart, &error));
  RgbImage back;
  CHECK(ReadTiff(p.string(), &back, &error));
  CHECK(back.width == chart.width && back.height == chart.height);
  double worst = 0;
  for (size_t i = 0; i < chart.rgb.size(); ++i) {
    worst = std::max(worst, std::fabs(double(back.rgb[i]) - chart.rgb[i]));
  }
  CHECK(worst <= 0.5 / 65535.0 + 1e-7);
}

void TiffRejectsCompressedAndGarbage() {
  std::string error;
  RgbImage img;
  const fs::path garbage = TempDir() / "garbage.tiff";
  std::ofstream(garbage) << "not a tiff";
  CHECK(!ReadTiff(garbage.string(), &img, &error));
  CHECK(!error.empty());

  // Valid TIFF with the Compression tag patched to 5 (LZW).
  const fs::path p = TempDir() / "lzw.tiff";
  CHECK(WriteTiff16(p.string(), MakeSyntheticChart(), &error));
  auto b = Bytes(p);
  // Entry 4 (Compression) starts at 8 + 2 + 3*12; value at +8.
  b[8 + 2 + 3 * 12 + 8] = 5;
  std::ofstream(p, std::ios::binary)
      .write(reinterpret_cast<const char*>(b.data()), static_cast<std::streamsize>(b.size()));
  CHECK(!ReadTiff(p.string(), &img, &error));
  CHECK(error.find("uncompressed") != std::string::npos);

  // Truncated file.
  b.resize(b.size() / 2);
  b[8 + 2 + 3 * 12 + 8] = 1;
  std::ofstream(p, std::ios::binary)
      .write(reinterpret_cast<const char*>(b.data()), static_cast<std::streamsize>(b.size()));
  CHECK(!ReadTiff(p.string(), &img, &error));
}

void PngHasValidSignatureAndChunks() {
  const fs::path p = TempDir() / "heat.png";
  std::vector<uint8_t> rgb(300 * 200 * 3, 128);  // > 64 KiB raw: several stored blocks
  std::string error;
  CHECK(WritePng8(p.string(), 300, 200, rgb, &error));
  const auto b = Bytes(p);
  const uint8_t sig[8] = {0x89, 'P', 'N', 'G', '\r', '\n', 0x1A, '\n'};
  CHECK(b.size() > 300 * 200 * 3);
  CHECK(std::equal(sig, sig + 8, b.begin()));
  CHECK(std::string(b.begin() + 12, b.begin() + 16) == "IHDR");
  CHECK(std::string(b.end() - 8, b.end() - 4) == "IEND");
  // IEND CRC is the fixed value AE 42 60 82.
  CHECK(b[b.size() - 4] == 0xAE && b[b.size() - 3] == 0x42 && b[b.size() - 2] == 0x60 &&
        b[b.size() - 1] == 0x82);
}

void CompareIdenticalIsZeroAndPasses() {
  const RgbImage chart = MakeSyntheticChart();
  std::string error;
  const CompareResult r = Compare(chart, chart, Encoding::kSrgb, "", &error);
  CHECK(r.same_size && r.mean == 0.0 && r.p99 == 0.0 && r.max == 0.0);
  CHECK(r.Passed());
}

void CompareDetectsShiftAndWritesHeatmap() {
  const RgbImage expected = MakeSyntheticChart();
  RgbImage actual = expected;
  for (float& v : actual.rgb) v = std::min(1.f, v * 1.15f);  // ~+0.2 EV, clearly visible
  const fs::path heat = TempDir() / "shift.diff.png";
  std::string error;
  const CompareResult r = Compare(actual, expected, Encoding::kSrgb, heat.string(), &error);
  CHECK(r.same_size);
  CHECK(r.mean >= kMaxMeanDeltaE);
  CHECK(!r.Passed());
  CHECK(r.p99 >= r.mean && r.max >= r.p99);
  CHECK(fs::exists(heat));
}

void CompareSmallNoiseStaysUnderGate() {
  const RgbImage expected = MakeSyntheticChart();
  RgbImage actual = expected;
  // One 16-bit code value of difference everywhere: far below visibility.
  for (size_t i = 0; i < actual.rgb.size(); ++i) {
    actual.rgb[i] = std::min(1.f, actual.rgb[i] + 1.f / 65535.f);
  }
  std::string error;
  const CompareResult r = Compare(actual, expected, Encoding::kSrgb, "", &error);
  CHECK(r.Passed());
  CHECK(r.mean < 0.05);
}

void CompareRejectsSizeMismatch() {
  RgbImage a = MakeSyntheticChart();
  RgbImage b = a;
  b.width = 128;
  b.rgb.resize(size_t{b.width} * b.height * 3);
  std::string error;
  const CompareResult r = Compare(a, b, Encoding::kSrgb, "", &error);
  CHECK(!r.same_size && !r.Passed());
  CHECK(error.find("size mismatch") != std::string::npos);
}

void RenderIdentityThroughAbi() {
  const RgbImage chart = MakeSyntheticChart();
  const fs::path settings = TempDir() / "neutral.json";
  std::ofstream(settings) << "{}";
  RgbImage out;
  std::string error;
  CHECK(Render(chart, settings.string(), &out, &error));
  CHECK(out.rgb == chart.rgb);
  CHECK(!Render(chart, (TempDir() / "missing.json").string(), &out, &error));
}

}  // namespace

int main() {
  const int rc = lumen::test::RunAll({
      {"golden_tiff_round_trip_exact_to_16_bit", TiffRoundTripIsExactTo16Bit},
      {"golden_tiff_rejects_compressed_and_garbage", TiffRejectsCompressedAndGarbage},
      {"golden_png_valid_signature_and_chunks", PngHasValidSignatureAndChunks},
      {"golden_compare_identical_is_zero", CompareIdenticalIsZeroAndPasses},
      {"golden_compare_detects_shift_and_writes_heatmap", CompareDetectsShiftAndWritesHeatmap},
      {"golden_compare_small_noise_under_gate", CompareSmallNoiseStaysUnderGate},
      {"golden_compare_rejects_size_mismatch", CompareRejectsSizeMismatch},
      {"golden_render_identity_through_abi", RenderIdentityThroughAbi},
  });
  fs::remove_all(TempDir());
  return rc;
}
