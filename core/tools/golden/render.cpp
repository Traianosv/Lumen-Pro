#include "golden/render.h"

#include <filesystem>

#include "lumen.h"

namespace lumen::golden {

namespace {

bool Check(lumen_status status, const char* what, std::string* error) {
  if (status == LUMEN_OK) return true;
  if (error) *error = std::string(what) + ": " + lumen_last_error();
  return false;
}

}  // namespace

bool Render(const RgbImage& input, const std::string& settings_path, RgbImage* output,
            std::string* error) {
  if (!std::filesystem::is_regular_file(settings_path)) {
    if (error) *error = settings_path + ": settings file not found";
    return false;
  }
  lumen_engine* engine = nullptr;
  if (!Check(lumen_engine_create(&engine), "engine", error)) return false;
  lumen_image* src = nullptr;
  lumen_image* dst = nullptr;
  lumen_render_job* job = nullptr;
  bool ok = Check(lumen_image_create(engine, input.width, input.height, 3, &src), "image", error) &&
            Check(lumen_image_create(engine, input.width, input.height, 3, &dst), "image", error);
  if (ok) {
    float* px = nullptr;
    ok = Check(lumen_image_pixels(src, &px), "pixels", error);
    if (ok) std::copy(input.rgb.begin(), input.rgb.end(), px);
  }
  ok = ok && Check(lumen_render_job_create(engine, src, &job), "render job", error) &&
       Check(lumen_render_job_run(job, dst), "render", error);
  if (ok) {
    float* px = nullptr;
    ok = Check(lumen_image_pixels(dst, &px), "pixels", error);
    if (ok) {
      output->width = input.width;
      output->height = input.height;
      output->rgb.assign(px, px + input.rgb.size());
    }
  }
  lumen_render_job_destroy(job);
  lumen_image_destroy(src);
  lumen_image_destroy(dst);
  lumen_engine_destroy(engine);
  return ok;
}

RgbImage MakeSyntheticChart() {
  RgbImage img;
  img.width = 256;
  img.height = 128;
  img.rgb.assign(size_t{img.width} * img.height * 3, 0.f);
  // Top half: neutral ramp 0..1.
  for (uint32_t y = 0; y < 64; ++y) {
    for (uint32_t x = 0; x < img.width; ++x) {
      const float v = static_cast<float>(x) / static_cast<float>(img.width - 1);
      float* p = img.At(x, y);
      p[0] = p[1] = p[2] = v;
    }
  }
  // Bottom half: 8 x 2 patches of 32 x 32 px.
  static const float kPatches[16][3] = {
      {0.45f, 0.32f, 0.27f}, {0.76f, 0.58f, 0.51f}, {0.37f, 0.48f, 0.61f}, {0.35f, 0.42f, 0.26f},
      {0.51f, 0.50f, 0.69f}, {0.40f, 0.74f, 0.67f}, {0.84f, 0.48f, 0.17f}, {0.29f, 0.36f, 0.65f},
      {0.76f, 0.33f, 0.38f}, {0.36f, 0.24f, 0.42f}, {0.62f, 0.73f, 0.25f}, {0.88f, 0.64f, 0.18f},
      {0.18f, 0.24f, 0.58f}, {0.27f, 0.58f, 0.29f}, {0.69f, 0.20f, 0.23f}, {0.93f, 0.78f, 0.12f},
  };
  for (uint32_t y = 64; y < 128; ++y) {
    for (uint32_t x = 0; x < img.width; ++x) {
      const int patch = static_cast<int>((y - 64) / 32 * 8 + x / 32);
      float* p = img.At(x, y);
      for (int c = 0; c < 3; ++c) p[c] = kPatches[patch][c];
    }
  }
  return img;
}

}  // namespace lumen::golden
