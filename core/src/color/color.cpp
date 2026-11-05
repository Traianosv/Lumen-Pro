#include "color/color.h"

#include <cmath>

namespace lumen::color {

namespace {

constexpr double kPi = 3.14159265358979323846;

double Deg(double rad) { return rad * 180.0 / kPi; }
double Rad(double deg) { return deg * kPi / 180.0; }

// D65 reference white (CIE 1931 2°), Y = 1.
constexpr double kWhiteX = 0.95047;
constexpr double kWhiteY = 1.0;
constexpr double kWhiteZ = 1.08883;

// Linear RGB -> XYZ (D65). sRGB matrix from IEC 61966-2-1; Rec.2020 matrix
// from ITU-R BT.2020 primaries and D65 white.
constexpr double kSrgbToXyz[3][3] = {
    {0.4124564, 0.3575761, 0.1804375},
    {0.2126729, 0.7151522, 0.0721750},
    {0.0193339, 0.1191920, 0.9503041},
};
constexpr double kRec2020ToXyz[3][3] = {
    {0.6369580, 0.1446169, 0.1688810},
    {0.2627002, 0.6779981, 0.0593017},
    {0.0000000, 0.0280727, 1.0609851},
};

Xyz Apply(const double m[3][3], double r, double g, double b) {
  return {m[0][0] * r + m[0][1] * g + m[0][2] * b, m[1][0] * r + m[1][1] * g + m[1][2] * b,
          m[2][0] * r + m[2][1] * g + m[2][2] * b};
}

double LabF(double t) {
  constexpr double kDelta = 6.0 / 29.0;
  return t > kDelta * kDelta * kDelta ? std::cbrt(t) : t / (3.0 * kDelta * kDelta) + 4.0 / 29.0;
}

}  // namespace

double SrgbToLinear(double v) {
  return v <= 0.04045 ? v / 12.92 : std::pow((v + 0.055) / 1.055, 2.4);
}

double LinearToSrgb(double v) {
  return v <= 0.0031308 ? v * 12.92 : 1.055 * std::pow(v, 1.0 / 2.4) - 0.055;
}

Xyz RgbToXyz(double r, double g, double b, Encoding encoding) {
  switch (encoding) {
    case Encoding::kSrgb:
      return Apply(kSrgbToXyz, SrgbToLinear(r), SrgbToLinear(g), SrgbToLinear(b));
    case Encoding::kLinearSrgb:
      return Apply(kSrgbToXyz, r, g, b);
    case Encoding::kLinearRec2020:
      return Apply(kRec2020ToXyz, r, g, b);
  }
  return {0, 0, 0};
}

Lab XyzToLab(const Xyz& xyz) {
  const double fx = LabF(xyz.X / kWhiteX);
  const double fy = LabF(xyz.Y / kWhiteY);
  const double fz = LabF(xyz.Z / kWhiteZ);
  return {116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz)};
}

double Ciede2000(const Lab& lab1, const Lab& lab2) {
  // Step 1: C'i, h'i (Sharma et al. 2005, eqs. 2-7).
  const double c1 = std::hypot(lab1.a, lab1.b);
  const double c2 = std::hypot(lab2.a, lab2.b);
  const double c_bar = (c1 + c2) / 2.0;
  const double c_bar7 = std::pow(c_bar, 7.0);
  const double g = 0.5 * (1.0 - std::sqrt(c_bar7 / (c_bar7 + std::pow(25.0, 7.0))));
  const double a1p = (1.0 + g) * lab1.a;
  const double a2p = (1.0 + g) * lab2.a;
  const double c1p = std::hypot(a1p, lab1.b);
  const double c2p = std::hypot(a2p, lab2.b);
  auto hue = [](double b, double ap) {
    if (b == 0.0 && ap == 0.0) return 0.0;
    double h = Deg(std::atan2(b, ap));
    return h < 0.0 ? h + 360.0 : h;
  };
  const double h1p = hue(lab1.b, a1p);
  const double h2p = hue(lab2.b, a2p);

  // Step 2: ΔL', ΔC', ΔH' (eqs. 8-11).
  const double dLp = lab2.L - lab1.L;
  const double dCp = c2p - c1p;
  double dhp = 0.0;
  if (c1p * c2p != 0.0) {
    dhp = h2p - h1p;
    if (dhp > 180.0) dhp -= 360.0;
    if (dhp < -180.0) dhp += 360.0;
  }
  const double dHp = 2.0 * std::sqrt(c1p * c2p) * std::sin(Rad(dhp / 2.0));

  // Step 3: weighting functions (eqs. 12-22).
  const double l_bar_p = (lab1.L + lab2.L) / 2.0;
  const double c_bar_p = (c1p + c2p) / 2.0;
  double h_bar_p = h1p + h2p;
  if (c1p * c2p != 0.0) {
    if (std::fabs(h1p - h2p) <= 180.0) {
      h_bar_p = (h1p + h2p) / 2.0;
    } else if (h1p + h2p < 360.0) {
      h_bar_p = (h1p + h2p + 360.0) / 2.0;
    } else {
      h_bar_p = (h1p + h2p - 360.0) / 2.0;
    }
  }
  const double t = 1.0 - 0.17 * std::cos(Rad(h_bar_p - 30.0)) +
                   0.24 * std::cos(Rad(2.0 * h_bar_p)) + 0.32 * std::cos(Rad(3.0 * h_bar_p + 6.0)) -
                   0.20 * std::cos(Rad(4.0 * h_bar_p - 63.0));
  const double d_theta = 30.0 * std::exp(-std::pow((h_bar_p - 275.0) / 25.0, 2.0));
  const double c_bar_p7 = std::pow(c_bar_p, 7.0);
  const double r_c = 2.0 * std::sqrt(c_bar_p7 / (c_bar_p7 + std::pow(25.0, 7.0)));
  const double l50 = (l_bar_p - 50.0) * (l_bar_p - 50.0);
  const double s_l = 1.0 + 0.015 * l50 / std::sqrt(20.0 + l50);
  const double s_c = 1.0 + 0.045 * c_bar_p;
  const double s_h = 1.0 + 0.015 * c_bar_p * t;
  const double r_t = -std::sin(Rad(2.0 * d_theta)) * r_c;

  const double tl = dLp / s_l;
  const double tc = dCp / s_c;
  const double th = dHp / s_h;
  return std::sqrt(tl * tl + tc * tc + th * th + r_t * tc * th);
}

}  // namespace lumen::color
