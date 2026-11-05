// Golden-image test runner (playbook 1.3).
//
//   lumen_golden run <golden-dir>              compare every manifest case
//   lumen_golden update <golden-dir> --confirm overwrite expected/ with renders
//   lumen_golden make-synthetic <out.tiff>     write the placeholder chart
//
// <golden-dir>/manifest.txt lists one case per line:
//   <input path> <settings path> <encoding>
// paths relative to <golden-dir>; encoding is srgb, linear-srgb or
// linear-rec2020. The reference for a case is
//   expected/<input stem>__<settings stem>.tiff
// Failures write out/<case>.actual.tiff and out/<case>.diff.png (ΔE heat map).
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <set>
#include <sstream>
#include <string>
#include <vector>

#include "golden/compare.h"
#include "golden/image_io.h"
#include "golden/render.h"

namespace fs = std::filesystem;
using namespace lumen::golden;
using lumen::color::Encoding;

namespace {

struct Case {
  std::string input;
  std::string settings;
  Encoding encoding;
  std::string name;
};

bool ParseEncoding(const std::string& s, Encoding* e) {
  if (s == "srgb")
    *e = Encoding::kSrgb;
  else if (s == "linear-srgb")
    *e = Encoding::kLinearSrgb;
  else if (s == "linear-rec2020")
    *e = Encoding::kLinearRec2020;
  else
    return false;
  return true;
}

bool LoadManifest(const fs::path& dir, std::vector<Case>* cases) {
  std::ifstream f(dir / "manifest.txt");
  if (!f) {
    std::fprintf(stderr, "error: %s/manifest.txt not found\n", dir.c_str());
    return false;
  }
  std::string line;
  int n = 0;
  while (std::getline(f, line)) {
    ++n;
    if (line.empty() || line[0] == '#') continue;
    std::istringstream in(line);
    Case c;
    std::string enc;
    if (!(in >> c.input >> c.settings >> enc) || !ParseEncoding(enc, &c.encoding)) {
      std::fprintf(stderr,
                   "error: manifest.txt line %d: expected '<input> <settings> "
                   "<srgb|linear-srgb|linear-rec2020>'\n",
                   n);
      return false;
    }
    c.name = fs::path(c.input).stem().string() + "__" + fs::path(c.settings).stem().string();
    cases->push_back(c);
  }
  return true;
}

bool IsTiff(const fs::path& p) {
  const std::string ext = p.extension().string();
  return ext == ".tif" || ext == ".tiff" || ext == ".TIF" || ext == ".TIFF";
}

int Run(const fs::path& dir, bool update) {
  std::vector<Case> cases;
  if (!LoadManifest(dir, &cases)) return 2;
  fs::create_directories(dir / "out");
  int passed = 0, failed = 0, skipped = 0;
  std::printf("%-40s %8s %8s %8s  %s\n", "case", "mean dE", "p99 dE", "max dE", "result");
  for (const auto& c : cases) {
    const fs::path input = dir / c.input;
    if (!IsTiff(input)) {
      // RAW decode lands in playbook step 2.1 (RAW-01).
      std::printf("%-40s %8s %8s %8s  SKIP (RAW decode not implemented yet)\n", c.name.c_str(), "-",
                  "-", "-");
      ++skipped;
      continue;
    }
    std::string error;
    RgbImage in, actual, expected;
    if (!ReadTiff(input.string(), &in, &error) ||
        !Render(in, (dir / c.settings).string(), &actual, &error)) {
      std::printf("%-40s %8s %8s %8s  FAIL %s\n", c.name.c_str(), "-", "-", "-", error.c_str());
      ++failed;
      continue;
    }
    const fs::path expected_path = dir / "expected" / (c.name + ".tiff");
    if (update) {
      fs::create_directories(expected_path.parent_path());
      if (!WriteTiff16(expected_path.string(), actual, &error)) {
        std::printf("%-40s  FAIL %s\n", c.name.c_str(), error.c_str());
        ++failed;
      } else {
        std::printf("%-40s  UPDATED %s\n", c.name.c_str(), expected_path.c_str());
        ++passed;
      }
      continue;
    }
    if (!ReadTiff(expected_path.string(), &expected, &error)) {
      std::printf("%-40s %8s %8s %8s  FAIL no reference (%s)\n", c.name.c_str(), "-", "-", "-",
                  error.c_str());
      ++failed;
      continue;
    }
    const fs::path heatmap = dir / "out" / (c.name + ".diff.png");
    CompareResult r = Compare(actual, expected, c.encoding, heatmap.string(), &error);
    if (r.Passed()) {
      fs::remove(heatmap);
      std::printf("%-40s %8.4f %8.4f %8.4f  PASS\n", c.name.c_str(), r.mean, r.p99, r.max);
      ++passed;
    } else {
      WriteTiff16((dir / "out" / (c.name + ".actual.tiff")).string(), actual, &error);
      std::printf("%-40s %8.4f %8.4f %8.4f  FAIL %s\n", c.name.c_str(), r.mean, r.p99, r.max,
                  r.same_size ? ("see " + heatmap.string()).c_str() : error.c_str());
      ++failed;
    }
  }
  std::printf("\n%d passed, %d failed, %d skipped (gate: mean dE2000 < %.1f)\n", passed, failed,
              skipped, kMaxMeanDeltaE);
  return failed == 0 ? 0 : 1;
}

int Usage() {
  std::fprintf(stderr,
               "usage: lumen_golden run <golden-dir>\n"
               "       lumen_golden update <golden-dir> --confirm\n"
               "       lumen_golden make-synthetic <out.tiff>\n");
  return 2;
}

}  // namespace

int main(int argc, char** argv) {
  if (argc < 3) return Usage();
  const std::string cmd = argv[1];
  if (cmd == "run") return Run(argv[2], false);
  if (cmd == "update") {
    if (argc < 4 || std::string(argv[3]) != "--confirm") {
      std::fprintf(stderr, "refusing to overwrite references without --confirm\n");
      return 2;
    }
    return Run(argv[2], true);
  }
  if (cmd == "make-synthetic") {
    std::string error;
    if (!WriteTiff16(argv[2], MakeSyntheticChart(), &error)) {
      std::fprintf(stderr, "%s\n", error.c_str());
      return 1;
    }
    std::printf("wrote %s\n", argv[2]);
    return 0;
  }
  return Usage();
}
