// Performance harness (playbook 1.3, NFR-P targets). Times named engine
// operations through the C ABI and prints JSON:
//   {"machine": "...", "results": {"<op>": <best-of-30 ms>, ...}}
// scripts/perf_compare.py compares it with tests/perf/baselines.json.
//
// This runs the engine on the host (Mac or CI runner). On-device NFR-P
// numbers come from XCTest metrics in the iPadOS test target once a device
// is available; these host numbers catch engine regressions early.
#include <algorithm>
#include <chrono>
#include <cstdio>
#include <functional>
#include <string>
#include <vector>

#include "lumen.h"

namespace {

// Best of N: the minimum is the least noisy estimate of the true cost, which
// matters with a 10% regression gate.
constexpr int kRuns = 30;

// 2560 px long edge, 3:2 — the interactive preview size (S4, NFR-P3).
constexpr uint32_t kPreviewW = 2560;
constexpr uint32_t kPreviewH = 1707;

double BestMs(const std::function<void()>& fn) {
  std::vector<double> ms;
  fn();  // warm-up
  for (int i = 0; i < kRuns; ++i) {
    const auto t0 = std::chrono::steady_clock::now();
    fn();
    const auto t1 = std::chrono::steady_clock::now();
    ms.push_back(std::chrono::duration<double, std::milli>(t1 - t0).count());
  }
  return *std::min_element(ms.begin(), ms.end());
}

void Require(lumen_status s) {
  if (s != LUMEN_OK) {
    std::fprintf(stderr, "engine error: %s\n", lumen_last_error());
    std::exit(1);
  }
}

}  // namespace

int main(int argc, char** argv) {
  const std::string machine = argc > 1 ? argv[1] : "unknown";
  lumen_engine* engine = nullptr;
  Require(lumen_engine_create(&engine));

  const double create_ms = BestMs([&] {
    lumen_image* img = nullptr;
    Require(lumen_image_create(engine, kPreviewW, kPreviewH, 4, &img));
    lumen_image_destroy(img);
  });

  lumen_image *src = nullptr, *dst = nullptr;
  Require(lumen_image_create(engine, kPreviewW, kPreviewH, 4, &src));
  Require(lumen_image_create(engine, kPreviewW, kPreviewH, 4, &dst));
  lumen_render_job* job = nullptr;
  Require(lumen_render_job_create(engine, src, &job));
  const double render_ms = BestMs([&] { Require(lumen_render_job_run(job, dst)); });
  lumen_render_job_destroy(job);
  lumen_image_destroy(src);
  lumen_image_destroy(dst);
  lumen_engine_destroy(engine);

  std::printf(
      "{\"machine\": \"%s\", \"results\": {\"image_create_2560\": %.3f, "
      "\"render_preview_2560\": %.3f}}\n",
      machine.c_str(), create_ms, render_ms);
  return 0;
}
