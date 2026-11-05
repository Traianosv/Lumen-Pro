// Tests for the C ABI (PRD 6.1, playbook 1.2): creation, destruction, error
// paths and concurrent use from 8 threads. Run under ASan and TSan via
// `make core-asan` and `make core-tsan`.
//
// Minimal self-contained harness; GoogleTest (PRD 6.2) replaces it once the
// dependency is approved and pinned.
#include <atomic>
#include <cstdio>
#include <cstring>
#include <functional>
#include <string>
#include <thread>
#include <vector>

#include "lumen.h"

namespace {

int g_failures = 0;

#define CHECK(cond)                                                            \
  do {                                                                         \
    if (!(cond)) {                                                             \
      std::fprintf(stderr, "  CHECK failed %s:%d: %s\n", __FILE__, __LINE__,   \
                   #cond);                                                     \
      ++g_failures;                                                            \
      return;                                                                  \
    }                                                                          \
  } while (0)

struct Test {
  const char *name;
  std::function<void()> fn;
};

void AbiVersionString() {
  CHECK(std::strcmp(lumen_version(), "0.1.0") == 0);
  CHECK(lumen_abi_version() == LUMEN_ABI_VERSION);
}

void EngineCreateDestroy() {
  lumen_engine *engine = nullptr;
  CHECK(lumen_engine_create(&engine) == LUMEN_OK);
  CHECK(engine != nullptr);
  CHECK(std::strcmp(lumen_last_error(), "") == 0);
  CHECK(lumen_engine_destroy(engine) == LUMEN_OK);
  CHECK(lumen_engine_destroy(nullptr) == LUMEN_OK);
}

void NullArgumentsFailCleanly() {
  CHECK(lumen_engine_create(nullptr) == LUMEN_E_INVALID_ARGUMENT);
  CHECK(std::strlen(lumen_last_error()) > 0);
  lumen_image *image = nullptr;
  CHECK(lumen_image_create(nullptr, 1, 1, 4, &image) ==
        LUMEN_E_INVALID_ARGUMENT);
  CHECK(lumen_image_info(nullptr, nullptr, nullptr, nullptr) ==
        LUMEN_E_INVALID_ARGUMENT);
  CHECK(lumen_render_job_run(nullptr, nullptr) == LUMEN_E_INVALID_ARGUMENT);
}

void ImageValidatesDimensions() {
  lumen_engine *engine = nullptr;
  CHECK(lumen_engine_create(&engine) == LUMEN_OK);
  lumen_image *image = nullptr;
  CHECK(lumen_image_create(engine, 0, 10, 4, &image) ==
        LUMEN_E_INVALID_ARGUMENT);
  CHECK(lumen_image_create(engine, 10, 70000, 4, &image) ==
        LUMEN_E_INVALID_ARGUMENT);
  CHECK(lumen_image_create(engine, 10, 10, 2, &image) ==
        LUMEN_E_INVALID_ARGUMENT);
  CHECK(lumen_image_create(engine, 16, 8, 3, &image) == LUMEN_OK);
  uint32_t w = 0, h = 0, c = 0;
  CHECK(lumen_image_info(image, &w, &h, &c) == LUMEN_OK);
  CHECK(w == 16 && h == 8 && c == 3);
  CHECK(lumen_image_destroy(image) == LUMEN_OK);
  CHECK(lumen_engine_destroy(engine) == LUMEN_OK);
}

void EngineRefusesDestroyWithLiveObjects() {
  lumen_engine *engine = nullptr;
  CHECK(lumen_engine_create(&engine) == LUMEN_OK);
  lumen_image *image = nullptr;
  CHECK(lumen_image_create(engine, 4, 4, 4, &image) == LUMEN_OK);
  CHECK(lumen_engine_destroy(engine) == LUMEN_E_INVALID_STATE);
  uint64_t live = 0;
  CHECK(lumen_engine_live_objects(engine, &live) == LUMEN_OK);
  CHECK(live == 1);
  CHECK(lumen_image_destroy(image) == LUMEN_OK);
  CHECK(lumen_engine_destroy(engine) == LUMEN_OK);
}

void RenderJobIdentity() {
  lumen_engine *engine = nullptr;
  CHECK(lumen_engine_create(&engine) == LUMEN_OK);
  lumen_image *src = nullptr, *dst = nullptr, *wrong = nullptr;
  CHECK(lumen_image_create(engine, 8, 8, 4, &src) == LUMEN_OK);
  CHECK(lumen_image_create(engine, 8, 8, 4, &dst) == LUMEN_OK);
  CHECK(lumen_image_create(engine, 4, 8, 4, &wrong) == LUMEN_OK);
  float *px = nullptr;
  CHECK(lumen_image_pixels(src, &px) == LUMEN_OK);
  for (int i = 0; i < 8 * 8 * 4; ++i)
    px[i] = static_cast<float>(i) / 256.f;
  lumen_render_job *job = nullptr;
  CHECK(lumen_render_job_create(engine, src, &job) == LUMEN_OK);
  CHECK(lumen_render_job_run(job, wrong) == LUMEN_E_INVALID_ARGUMENT);
  CHECK(lumen_render_job_run(job, dst) == LUMEN_OK);
  float *out = nullptr;
  CHECK(lumen_image_pixels(dst, &out) == LUMEN_OK);
  CHECK(std::memcmp(px, out, 8 * 8 * 4 * sizeof(float)) == 0);
  CHECK(lumen_render_job_destroy(job) == LUMEN_OK);
  lumen_image_destroy(src);
  lumen_image_destroy(dst);
  lumen_image_destroy(wrong);
  CHECK(lumen_engine_destroy(engine) == LUMEN_OK);
}

void JobRejectsForeignImage() {
  lumen_engine *a = nullptr, *b = nullptr;
  CHECK(lumen_engine_create(&a) == LUMEN_OK);
  CHECK(lumen_engine_create(&b) == LUMEN_OK);
  lumen_image *img = nullptr;
  CHECK(lumen_image_create(a, 2, 2, 1, &img) == LUMEN_OK);
  lumen_render_job *job = nullptr;
  CHECK(lumen_render_job_create(b, img, &job) == LUMEN_E_INVALID_ARGUMENT);
  lumen_image_destroy(img);
  lumen_engine_destroy(a);
  lumen_engine_destroy(b);
}

void LastErrorIsThreadLocal() {
  CHECK(lumen_engine_create(nullptr) == LUMEN_E_INVALID_ARGUMENT);
  std::string other;
  std::thread t([&] { other = lumen_last_error(); });
  t.join();
  CHECK(other.empty());
  CHECK(std::strlen(lumen_last_error()) > 0);
}

void ConcurrentUseFrom8Threads() {
  lumen_engine *engine = nullptr;
  CHECK(lumen_engine_create(&engine) == LUMEN_OK);
  std::atomic<int> errors{0};
  std::vector<std::thread> threads;
  for (int t = 0; t < 8; ++t) {
    threads.emplace_back([&, t] {
      for (int i = 0; i < 200; ++i) {
        lumen_image *src = nullptr, *dst = nullptr;
        lumen_render_job *job = nullptr;
        if (lumen_image_create(engine, 32, 16, 4, &src) != LUMEN_OK)
          ++errors;
        if (lumen_image_create(engine, 32, 16, 4, &dst) != LUMEN_OK)
          ++errors;
        float *px = nullptr;
        lumen_image_pixels(src, &px);
        px[0] = static_cast<float>(t * 1000 + i);
        if (lumen_render_job_create(engine, src, &job) != LUMEN_OK)
          ++errors;
        if (lumen_render_job_run(job, dst) != LUMEN_OK)
          ++errors;
        float *out = nullptr;
        lumen_image_pixels(dst, &out);
        if (out[0] != px[0])
          ++errors;
        lumen_render_job_destroy(job);
        lumen_image_destroy(src);
        lumen_image_destroy(dst);
      }
    });
  }
  for (auto &th : threads)
    th.join();
  CHECK(errors.load() == 0);
  uint64_t live = 1;
  CHECK(lumen_engine_live_objects(engine, &live) == LUMEN_OK);
  CHECK(live == 0);
  CHECK(lumen_engine_destroy(engine) == LUMEN_OK);
}

} // namespace

int main() {
  const std::vector<Test> tests = {
      {"abi_version_string", AbiVersionString},
      {"abi_engine_create_destroy", EngineCreateDestroy},
      {"abi_null_arguments_fail_cleanly", NullArgumentsFailCleanly},
      {"abi_image_validates_dimensions", ImageValidatesDimensions},
      {"abi_engine_refuses_destroy_with_live_objects",
       EngineRefusesDestroyWithLiveObjects},
      {"abi_render_job_identity", RenderJobIdentity},
      {"abi_job_rejects_foreign_image", JobRejectsForeignImage},
      {"abi_last_error_is_thread_local", LastErrorIsThreadLocal},
      {"abi_concurrent_use_from_8_threads", ConcurrentUseFrom8Threads},
  };
  int failed_tests = 0;
  for (const auto &t : tests) {
    const int before = g_failures;
    t.fn();
    const bool ok = g_failures == before;
    if (!ok)
      ++failed_tests;
    std::printf("[%s] %s\n", ok ? "PASS" : "FAIL", t.name);
  }
  std::printf("%zu tests, %d failed\n", tests.size(), failed_tests);
  return failed_tests == 0 ? 0 : 1;
}
