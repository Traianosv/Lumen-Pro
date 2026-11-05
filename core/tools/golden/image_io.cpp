#include "golden/image_io.h"

#include <algorithm>
#include <array>
#include <cmath>
#include <fstream>
#include <iterator>
#include <map>

namespace lumen::golden {

namespace {

// --- TIFF (TIFF 6.0 baseline, https://www.itu.int/itudoc/itu-t/com16/tiff-fx/docs/tiff6.pdf)

constexpr uint16_t kTagWidth = 256;
constexpr uint16_t kTagHeight = 257;
constexpr uint16_t kTagBitsPerSample = 258;
constexpr uint16_t kTagCompression = 259;
constexpr uint16_t kTagPhotometric = 262;
constexpr uint16_t kTagStripOffsets = 273;
constexpr uint16_t kTagSamplesPerPixel = 277;
constexpr uint16_t kTagRowsPerStrip = 278;
constexpr uint16_t kTagStripByteCounts = 279;
constexpr uint16_t kTagPlanarConfig = 284;

constexpr uint16_t kTypeShort = 3;
constexpr uint16_t kTypeLong = 4;

class Reader {
 public:
  Reader(const std::vector<uint8_t>& data, bool little) : data_(data), little_(little) {}
  bool U16(size_t off, uint16_t* v) const {
    if (off + 2 > data_.size()) return false;
    *v = little_ ? static_cast<uint16_t>(data_[off] | data_[off + 1] << 8)
                 : static_cast<uint16_t>(data_[off] << 8 | data_[off + 1]);
    return true;
  }
  bool U32(size_t off, uint32_t* v) const {
    if (off + 4 > data_.size()) return false;
    const uint8_t* p = &data_[off];
    *v = little_
             ? (uint32_t{p[0]} | uint32_t{p[1]} << 8 | uint32_t{p[2]} << 16 | uint32_t{p[3]} << 24)
             : (uint32_t{p[0]} << 24 | uint32_t{p[1]} << 16 | uint32_t{p[2]} << 8 | uint32_t{p[3]});
    return true;
  }

 private:
  const std::vector<uint8_t>& data_;
  bool little_;
};

bool Fail(std::string* error, const std::string& message) {
  if (error) *error = message;
  return false;
}

bool ReadFile(const std::string& path, std::vector<uint8_t>* out, std::string* error) {
  std::ifstream f(path, std::ios::binary);
  if (!f) return Fail(error, path + ": cannot open");
  out->assign(std::istreambuf_iterator<char>(f), std::istreambuf_iterator<char>());
  return true;
}

bool WriteFile(const std::string& path, const std::vector<uint8_t>& bytes, std::string* error) {
  std::ofstream f(path, std::ios::binary | std::ios::trunc);
  if (!f) return Fail(error, path + ": cannot open for writing");
  f.write(reinterpret_cast<const char*>(bytes.data()), static_cast<std::streamsize>(bytes.size()));
  if (!f) return Fail(error, path + ": write failed");
  return true;
}

void PutU16(std::vector<uint8_t>* b, uint16_t v) {
  b->push_back(static_cast<uint8_t>(v));
  b->push_back(static_cast<uint8_t>(v >> 8));
}

void PutU32(std::vector<uint8_t>* b, uint32_t v) {
  for (int i = 0; i < 4; ++i) b->push_back(static_cast<uint8_t>(v >> (8 * i)));
}

void PutU32Be(std::vector<uint8_t>* b, uint32_t v) {
  for (int i = 3; i >= 0; --i) b->push_back(static_cast<uint8_t>(v >> (8 * i)));
}

// --- PNG (https://www.w3.org/TR/png/), zlib (RFC 1950), deflate stored blocks (RFC 1951)

uint32_t Crc32(const uint8_t* data, size_t n, uint32_t crc = 0) {
  static const std::array<uint32_t, 256> table = [] {
    std::array<uint32_t, 256> t{};
    for (uint32_t i = 0; i < 256; ++i) {
      uint32_t c = i;
      for (int k = 0; k < 8; ++k) c = (c & 1) ? 0xEDB88320u ^ (c >> 1) : c >> 1;
      t[i] = c;
    }
    return t;
  }();
  crc = ~crc;
  for (size_t i = 0; i < n; ++i) crc = table[(crc ^ data[i]) & 0xFF] ^ (crc >> 8);
  return ~crc;
}

uint32_t Adler32(const std::vector<uint8_t>& data) {
  uint32_t a = 1, b = 0;
  for (uint8_t v : data) {
    a = (a + v) % 65521;
    b = (b + a) % 65521;
  }
  return b << 16 | a;
}

void PutChunk(std::vector<uint8_t>* out, const char type[4], const std::vector<uint8_t>& body) {
  PutU32Be(out, static_cast<uint32_t>(body.size()));
  std::vector<uint8_t> crc_input(type, type + 4);
  crc_input.insert(crc_input.end(), body.begin(), body.end());
  out->insert(out->end(), crc_input.begin(), crc_input.end());
  PutU32Be(out, Crc32(crc_input.data(), crc_input.size()));
}

}  // namespace

bool ReadTiff(const std::string& path, RgbImage* image, std::string* error) {
  std::vector<uint8_t> data;
  if (!ReadFile(path, &data, error)) return false;
  if (data.size() < 8) return Fail(error, path + ": not a TIFF file");
  bool little;
  if (data[0] == 'I' && data[1] == 'I') {
    little = true;
  } else if (data[0] == 'M' && data[1] == 'M') {
    little = false;
  } else {
    return Fail(error, path + ": not a TIFF file");
  }
  Reader r(data, little);
  uint16_t magic = 0;
  uint32_t ifd = 0;
  if (!r.U16(2, &magic) || magic != 42 || !r.U32(4, &ifd)) {
    return Fail(error, path + ": not a classic TIFF (BigTIFF is not supported)");
  }
  uint16_t count = 0;
  if (!r.U16(ifd, &count)) return Fail(error, path + ": truncated IFD");

  std::map<uint16_t, std::vector<uint32_t>> tags;
  for (uint16_t i = 0; i < count; ++i) {
    const size_t e = ifd + 2 + size_t{i} * 12;
    uint16_t tag = 0, type = 0;
    uint32_t n = 0;
    if (!r.U16(e, &tag) || !r.U16(e + 2, &type) || !r.U32(e + 4, &n)) {
      return Fail(error, path + ": truncated IFD entry");
    }
    if (type != kTypeShort && type != kTypeLong) continue;
    const size_t size = type == kTypeShort ? 2 : 4;
    if (n > (1u << 24)) return Fail(error, path + ": implausible tag count");
    size_t off = e + 8;
    if (n * size > 4) {
      uint32_t ptr = 0;
      if (!r.U32(e + 8, &ptr)) return Fail(error, path + ": truncated IFD entry");
      off = ptr;
    }
    std::vector<uint32_t> values(n);
    for (uint32_t k = 0; k < n; ++k) {
      if (type == kTypeShort) {
        uint16_t v = 0;
        if (!r.U16(off + k * 2, &v)) return Fail(error, path + ": tag data out of range");
        values[k] = v;
      } else if (!r.U32(off + k * 4, &values[k])) {
        return Fail(error, path + ": tag data out of range");
      }
    }
    tags[tag] = std::move(values);
  }
  auto first = [&](uint16_t tag, uint32_t fallback) {
    auto it = tags.find(tag);
    return it == tags.end() || it->second.empty() ? fallback : it->second[0];
  };
  const uint32_t width = first(kTagWidth, 0);
  const uint32_t height = first(kTagHeight, 0);
  const uint32_t spp = first(kTagSamplesPerPixel, 1);
  const uint32_t bits = first(kTagBitsPerSample, 1);
  const uint32_t compression = first(kTagCompression, 1);
  const uint32_t photometric = first(kTagPhotometric, 0);
  const uint32_t planar = first(kTagPlanarConfig, 1);
  const uint32_t rows_per_strip = first(kTagRowsPerStrip, height);

  if (compression != 1) {
    return Fail(error, path + ": compressed TIFF (compression " + std::to_string(compression) +
                           "); export the reference uncompressed");
  }
  if (width == 0 || height == 0 || width > 65535 || height > 65535) {
    return Fail(error, path + ": invalid dimensions");
  }
  if (photometric != 2 || (spp != 3 && spp != 4) || planar != 1) {
    return Fail(error, path + ": only chunky RGB or RGBA TIFFs are supported");
  }
  if (bits != 8 && bits != 16) return Fail(error, path + ": only 8 or 16 bits per sample");
  const auto& offsets = tags[kTagStripOffsets];
  const auto& counts = tags[kTagStripByteCounts];
  if (offsets.empty() || offsets.size() != counts.size() || rows_per_strip == 0) {
    return Fail(error, path + ": missing or inconsistent strips");
  }

  const size_t bytes_per_sample = bits / 8;
  const size_t row_bytes = size_t{width} * spp * bytes_per_sample;
  image->width = width;
  image->height = height;
  image->rgb.assign(size_t{width} * height * 3, 0.f);
  const float scale = bits == 8 ? 1.f / 255.f : 1.f / 65535.f;
  for (uint32_t y = 0; y < height; ++y) {
    const size_t strip = y / rows_per_strip;
    if (strip >= offsets.size()) return Fail(error, path + ": strip index out of range");
    const size_t row_in_strip = y % rows_per_strip;
    const size_t start = size_t{offsets[strip]} + row_in_strip * row_bytes;
    if (start + row_bytes > data.size() || (row_in_strip + 1) * row_bytes > counts[strip]) {
      return Fail(error, path + ": pixel data out of range");
    }
    for (uint32_t x = 0; x < width; ++x) {
      for (uint32_t c = 0; c < 3; ++c) {
        const size_t off = start + (size_t{x} * spp + c) * bytes_per_sample;
        uint32_t v = data[off];
        if (bits == 16) {
          uint16_t v16 = 0;
          r.U16(off, &v16);
          v = v16;
        }
        image->At(x, y)[c] = static_cast<float>(v) * scale;
      }
    }
  }
  return true;
}

bool WriteTiff16(const std::string& path, const RgbImage& image, std::string* error) {
  if (image.width == 0 || image.height == 0 ||
      image.rgb.size() != size_t{image.width} * image.height * 3) {
    return Fail(error, path + ": invalid image");
  }
  constexpr uint16_t kEntries = 10;
  const uint32_t ifd_offset = 8;
  const uint32_t ifd_size = 2 + kEntries * 12 + 4;
  const uint32_t bps_offset = ifd_offset + ifd_size;  // 3 SHORTs (6 bytes)
  const uint32_t pixel_offset = bps_offset + 6;
  const uint32_t pixel_bytes = image.width * image.height * 3 * 2;

  std::vector<uint8_t> b;
  b.reserve(pixel_offset + pixel_bytes);
  b.insert(b.end(), {'I', 'I', 42, 0});
  PutU32(&b, ifd_offset);
  PutU16(&b, kEntries);
  auto entry = [&](uint16_t tag, uint16_t type, uint32_t count, uint32_t value) {
    PutU16(&b, tag);
    PutU16(&b, type);
    PutU32(&b, count);
    if (type == kTypeShort && count == 1) {
      PutU16(&b, static_cast<uint16_t>(value));
      PutU16(&b, 0);
    } else {
      PutU32(&b, value);
    }
  };
  // Tags in ascending order, as TIFF requires.
  entry(kTagWidth, kTypeLong, 1, image.width);
  entry(kTagHeight, kTypeLong, 1, image.height);
  entry(kTagBitsPerSample, kTypeShort, 3, bps_offset);
  entry(kTagCompression, kTypeShort, 1, 1);
  entry(kTagPhotometric, kTypeShort, 1, 2);
  entry(kTagStripOffsets, kTypeLong, 1, pixel_offset);
  entry(kTagSamplesPerPixel, kTypeShort, 1, 3);
  entry(kTagRowsPerStrip, kTypeLong, 1, image.height);
  entry(kTagStripByteCounts, kTypeLong, 1, pixel_bytes);
  entry(kTagPlanarConfig, kTypeShort, 1, 1);
  PutU32(&b, 0);  // no next IFD
  for (int i = 0; i < 3; ++i) PutU16(&b, 16);
  for (float v : image.rgb) {
    const float clamped = std::clamp(v, 0.f, 1.f);
    PutU16(&b, static_cast<uint16_t>(std::lround(clamped * 65535.f)));
  }
  return WriteFile(path, b, error);
}

bool WritePng8(const std::string& path, uint32_t width, uint32_t height,
               const std::vector<uint8_t>& rgb, std::string* error) {
  if (width == 0 || height == 0 || rgb.size() != size_t{width} * height * 3) {
    return Fail(error, path + ": invalid image");
  }
  std::vector<uint8_t> raw;  // filter byte 0 + row
  raw.reserve(size_t{height} * (width * 3 + 1));
  for (uint32_t y = 0; y < height; ++y) {
    raw.push_back(0);
    const auto row = rgb.begin() + static_cast<std::ptrdiff_t>(size_t{y} * width * 3);
    raw.insert(raw.end(), row, row + width * 3);
  }
  std::vector<uint8_t> z = {0x78, 0x01};  // zlib header: deflate, 32K window, no dict
  for (size_t pos = 0; pos < raw.size() || raw.empty();) {
    const size_t n = std::min<size_t>(65535, raw.size() - pos);
    const bool last = pos + n == raw.size();
    z.push_back(last ? 1 : 0);  // BFINAL, BTYPE=00 (stored)
    z.push_back(static_cast<uint8_t>(n));
    z.push_back(static_cast<uint8_t>(n >> 8));
    z.push_back(static_cast<uint8_t>(~n));
    z.push_back(static_cast<uint8_t>(~n >> 8));
    z.insert(z.end(), raw.begin() + static_cast<std::ptrdiff_t>(pos),
             raw.begin() + static_cast<std::ptrdiff_t>(pos + n));
    pos += n;
    if (last) break;
  }
  PutU32Be(&z, Adler32(raw));

  std::vector<uint8_t> out = {0x89, 'P', 'N', 'G', '\r', '\n', 0x1A, '\n'};
  std::vector<uint8_t> ihdr;
  PutU32Be(&ihdr, width);
  PutU32Be(&ihdr, height);
  ihdr.insert(ihdr.end(), {8, 2, 0, 0, 0});  // 8-bit, truecolour, deflate, adaptive, no interlace
  PutChunk(&out, "IHDR", ihdr);
  PutChunk(&out, "IDAT", z);
  PutChunk(&out, "IEND", {});
  return WriteFile(path, out, error);
}

}  // namespace lumen::golden
