// Minimal test harness shared by core tests (ADR-004). GoogleTest replaces it
// once that dependency is approved.
#ifndef LUMEN_TESTS_TEST_HARNESS_H
#define LUMEN_TESTS_TEST_HARNESS_H

#include <cstdio>
#include <functional>
#include <vector>

namespace lumen::test {

inline int g_failures = 0;

struct Test {
  const char* name;
  std::function<void()> fn;
};

inline int RunAll(const std::vector<Test>& tests) {
  int failed = 0;
  for (const auto& t : tests) {
    const int before = g_failures;
    t.fn();
    const bool ok = g_failures == before;
    if (!ok) ++failed;
    std::printf("[%s] %s\n", ok ? "PASS" : "FAIL", t.name);
  }
  std::printf("%zu tests, %d failed\n", tests.size(), failed);
  return failed == 0 ? 0 : 1;
}

}  // namespace lumen::test

#define CHECK(cond)                                                                  \
  do {                                                                               \
    if (!(cond)) {                                                                   \
      std::fprintf(stderr, "  CHECK failed %s:%d: %s\n", __FILE__, __LINE__, #cond); \
      ++lumen::test::g_failures;                                                     \
      return;                                                                        \
    }                                                                                \
  } while (0)

#endif  // LUMEN_TESTS_TEST_HARNESS_H
