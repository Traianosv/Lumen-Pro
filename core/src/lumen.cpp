// C ABI implementation (PRD 6.1, ADR-001). Every exported function catches all
// exceptions so none cross the C boundary.
#include "lumen.h"

#include <algorithm>
#include <atomic>
#include <cstring>
#include <exception>
#include <new>
#include <string>
#include <vector>

#include "lumen_version.h"

struct lumen_engine {
  std::atomic<uint64_t> live_objects{0};
};

struct lumen_image {
  lumen_engine *engine;
  uint32_t width;
  uint32_t height;
  uint32_t channels;
  std::vector<float> pixels;
};

struct lumen_render_job {
  lumen_engine *engine;
  const lumen_image *source;
};

namespace {

thread_local std::string g_last_error;

lumen_status Fail(lumen_status status, const char *message) {
  g_last_error = message;
  return status;
}

lumen_status Ok() {
  g_last_error.clear();
  return LUMEN_OK;
}

// Runs fn, mapping C++ exceptions to status codes.
template <typename Fn> lumen_status Guard(Fn &&fn) noexcept {
  try {
    return fn();
  } catch (const std::bad_alloc &) {
    return Fail(LUMEN_E_OUT_OF_MEMORY, "out of memory");
  } catch (const std::exception &e) {
    g_last_error = e.what();
    return LUMEN_E_INTERNAL;
  } catch (...) {
    return Fail(LUMEN_E_INTERNAL, "unknown internal error");
  }
}

constexpr uint32_t kMaxDimension = 65535;

} // namespace

extern "C" {

const char *lumen_version(void) { return LUMEN_VERSION_STRING; }

int32_t lumen_abi_version(void) { return LUMEN_ABI_VERSION; }

const char *lumen_last_error(void) { return g_last_error.c_str(); }

lumen_status lumen_engine_create(lumen_engine **out) {
  return Guard([&] {
    if (out == nullptr)
      return Fail(LUMEN_E_INVALID_ARGUMENT, "out is NULL");
    *out = new lumen_engine();
    return Ok();
  });
}

lumen_status lumen_engine_destroy(lumen_engine *engine) {
  return Guard([&] {
    if (engine == nullptr)
      return Ok();
    if (engine->live_objects.load() != 0) {
      return Fail(LUMEN_E_INVALID_STATE,
                  "engine still owns live images or render jobs");
    }
    delete engine;
    return Ok();
  });
}

lumen_status lumen_engine_live_objects(const lumen_engine *engine,
                                       uint64_t *out) {
  return Guard([&] {
    if (engine == nullptr || out == nullptr) {
      return Fail(LUMEN_E_INVALID_ARGUMENT, "engine or out is NULL");
    }
    *out = engine->live_objects.load();
    return Ok();
  });
}

lumen_status lumen_image_create(lumen_engine *engine, uint32_t width,
                                uint32_t height, uint32_t channels,
                                lumen_image **out) {
  return Guard([&] {
    if (engine == nullptr || out == nullptr) {
      return Fail(LUMEN_E_INVALID_ARGUMENT, "engine or out is NULL");
    }
    if (width == 0 || height == 0 || width > kMaxDimension ||
        height > kMaxDimension) {
      return Fail(LUMEN_E_INVALID_ARGUMENT,
                  "width and height must be 1..65535");
    }
    if (channels != 1 && channels != 3 && channels != 4) {
      return Fail(LUMEN_E_INVALID_ARGUMENT, "channels must be 1, 3 or 4");
    }
    const size_t count = static_cast<size_t>(width) * height * channels;
    auto *image = new lumen_image{engine, width, height, channels,
                                  std::vector<float>(count, 0.f)};
    engine->live_objects.fetch_add(1);
    *out = image;
    return Ok();
  });
}

lumen_status lumen_image_destroy(lumen_image *image) {
  return Guard([&] {
    if (image == nullptr)
      return Ok();
    image->engine->live_objects.fetch_sub(1);
    delete image;
    return Ok();
  });
}

lumen_status lumen_image_info(const lumen_image *image, uint32_t *width,
                              uint32_t *height, uint32_t *channels) {
  return Guard([&] {
    if (image == nullptr)
      return Fail(LUMEN_E_INVALID_ARGUMENT, "image is NULL");
    if (width)
      *width = image->width;
    if (height)
      *height = image->height;
    if (channels)
      *channels = image->channels;
    return Ok();
  });
}

lumen_status lumen_image_pixels(lumen_image *image, float **out) {
  return Guard([&] {
    if (image == nullptr || out == nullptr) {
      return Fail(LUMEN_E_INVALID_ARGUMENT, "image or out is NULL");
    }
    *out = image->pixels.data();
    return Ok();
  });
}

lumen_status lumen_render_job_create(lumen_engine *engine,
                                     const lumen_image *source,
                                     lumen_render_job **out) {
  return Guard([&] {
    if (engine == nullptr || source == nullptr || out == nullptr) {
      return Fail(LUMEN_E_INVALID_ARGUMENT, "engine, source or out is NULL");
    }
    if (source->engine != engine) {
      return Fail(LUMEN_E_INVALID_ARGUMENT,
                  "source belongs to a different engine");
    }
    *out = new lumen_render_job{engine, source};
    engine->live_objects.fetch_add(1);
    return Ok();
  });
}

lumen_status lumen_render_job_run(lumen_render_job *job, lumen_image *dest) {
  return Guard([&] {
    if (job == nullptr || dest == nullptr) {
      return Fail(LUMEN_E_INVALID_ARGUMENT, "job or dest is NULL");
    }
    const lumen_image *src = job->source;
    if (dest->width != src->width || dest->height != src->height ||
        dest->channels != src->channels) {
      return Fail(LUMEN_E_INVALID_ARGUMENT,
                  "dest dimensions differ from source");
    }
    // Identity pipeline until the PRD 6.3 stages are implemented
    // (playbook 2.2).
    std::copy(src->pixels.begin(), src->pixels.end(), dest->pixels.begin());
    return Ok();
  });
}

lumen_status lumen_render_job_destroy(lumen_render_job *job) {
  return Guard([&] {
    if (job == nullptr)
      return Ok();
    job->engine->live_objects.fetch_sub(1);
    delete job;
    return Ok();
  });
}

} // extern "C"
