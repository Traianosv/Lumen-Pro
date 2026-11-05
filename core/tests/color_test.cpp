// CIEDE2000 and colour conversion tests (playbook 1.3, CLR-03 groundwork).
#include "color/color.h"

#include <cmath>
#include <cstdio>

#include "test_harness.h"

using lumen::color::Ciede2000;
using lumen::color::Encoding;
using lumen::color::Lab;
using lumen::color::RgbToLab;

namespace {

struct Pair {
  Lab lab1;
  Lab lab2;
  double expected;
};

// All 34 pairs of the supplementary test data in Sharma, Wu, Dalal (2005),
// Table 1. http://www2.ece.rochester.edu/~gsharma/ciede2000/
const Pair kSharma[] = {
    {{50.0000, 2.6772, -79.7751}, {50.0000, 0.0000, -82.7485}, 2.0425},
    {{50.0000, 3.1571, -77.2803}, {50.0000, 0.0000, -82.7485}, 2.8615},
    {{50.0000, 2.8361, -74.0200}, {50.0000, 0.0000, -82.7485}, 3.4412},
    {{50.0000, -1.3802, -84.2814}, {50.0000, 0.0000, -82.7485}, 1.0000},
    {{50.0000, -1.1848, -84.8006}, {50.0000, 0.0000, -82.7485}, 1.0000},
    {{50.0000, -0.9009, -85.5211}, {50.0000, 0.0000, -82.7485}, 1.0000},
    {{50.0000, 0.0000, 0.0000}, {50.0000, -1.0000, 2.0000}, 2.3669},
    {{50.0000, -1.0000, 2.0000}, {50.0000, 0.0000, 0.0000}, 2.3669},
    {{50.0000, 2.4900, -0.0010}, {50.0000, -2.4900, 0.0009}, 7.1792},
    {{50.0000, 2.4900, -0.0010}, {50.0000, -2.4900, 0.0010}, 7.1792},
    {{50.0000, 2.4900, -0.0010}, {50.0000, -2.4900, 0.0011}, 7.2195},
    {{50.0000, 2.4900, -0.0010}, {50.0000, -2.4900, 0.0012}, 7.2195},
    {{50.0000, -0.0010, 2.4900}, {50.0000, 0.0009, -2.4900}, 4.8045},
    {{50.0000, -0.0010, 2.4900}, {50.0000, 0.0010, -2.4900}, 4.8045},
    {{50.0000, -0.0010, 2.4900}, {50.0000, 0.0011, -2.4900}, 4.7461},
    {{50.0000, 2.5000, 0.0000}, {50.0000, 0.0000, -2.5000}, 4.3065},
    {{50.0000, 2.5000, 0.0000}, {73.0000, 25.0000, -18.0000}, 27.1492},
    {{50.0000, 2.5000, 0.0000}, {61.0000, -5.0000, 29.0000}, 22.8977},
    {{50.0000, 2.5000, 0.0000}, {56.0000, -27.0000, -3.0000}, 31.9030},
    {{50.0000, 2.5000, 0.0000}, {58.0000, 24.0000, 15.0000}, 19.4535},
    {{50.0000, 2.5000, 0.0000}, {50.0000, 3.1736, 0.5854}, 1.0000},
    {{50.0000, 2.5000, 0.0000}, {50.0000, 3.2972, 0.0000}, 1.0000},
    {{50.0000, 2.5000, 0.0000}, {50.0000, 1.8634, 0.5757}, 1.0000},
    {{50.0000, 2.5000, 0.0000}, {50.0000, 3.2592, 0.3350}, 1.0000},
    {{60.2574, -34.0099, 36.2677}, {60.4626, -34.1751, 39.4387}, 1.2644},
    {{63.0109, -31.0961, -5.8663}, {62.8187, -29.7946, -4.0864}, 1.2630},
    {{61.2901, 3.7196, -5.3901}, {61.4292, 2.2480, -4.9620}, 1.8731},
    {{35.0831, -44.1164, 3.7933}, {35.0232, -40.0716, 1.5901}, 1.8645},
    {{22.7233, 20.0904, -46.6940}, {23.0331, 14.9730, -42.5619}, 2.0373},
    {{36.4612, 47.8580, 18.3852}, {36.2715, 50.5065, 21.2231}, 1.4146},
    {{90.8027, -2.0831, 1.4410}, {91.1528, -1.6435, 0.0447}, 1.4441},
    {{90.9257, -0.5406, -0.9208}, {88.6381, -0.8985, -0.7239}, 1.5381},
    {{6.7747, -0.2908, -2.4247}, {5.8714, -0.0985, -2.2286}, 0.6377},
    {{2.0776, 0.0795, -1.1350}, {0.9033, -0.0636, -0.5514}, 0.9082},
};

void Ciede2000MatchesSharmaTable() {
  int i = 0;
  for (const auto& p : kSharma) {
    ++i;
    const double got = Ciede2000(p.lab1, p.lab2);
    if (std::fabs(got - p.expected) > 1e-4) {
      std::fprintf(stderr, "  pair %d: got %.4f, expected %.4f\n", i, got, p.expected);
    }
    CHECK(std::fabs(got - p.expected) <= 1e-4);
    // ΔE2000 is symmetric.
    CHECK(std::fabs(Ciede2000(p.lab2, p.lab1) - got) <= 1e-9);
  }
}

void Ciede2000IdenticalIsZero() {
  const Lab lab{42.0, 13.0, -7.5};
  CHECK(Ciede2000(lab, lab) == 0.0);
}

void SrgbWhiteIsLab100() {
  const Lab white = RgbToLab(1.0, 1.0, 1.0, Encoding::kSrgb);
  CHECK(std::fabs(white.L - 100.0) < 1e-3);
  CHECK(std::fabs(white.a) < 1e-2 && std::fabs(white.b) < 1e-2);
  const Lab black = RgbToLab(0.0, 0.0, 0.0, Encoding::kSrgb);
  CHECK(std::fabs(black.L) < 1e-9);
}

void LinearWhiteIsNeutralInBothSpaces() {
  // Both working spaces share the D65 white, so (1,1,1) is neutral.
  for (Encoding e : {Encoding::kLinearSrgb, Encoding::kLinearRec2020}) {
    const Lab w = RgbToLab(1.0, 1.0, 1.0, e);
    CHECK(std::fabs(w.L - 100.0) < 1e-2);
    CHECK(std::fabs(w.a) < 0.05 && std::fabs(w.b) < 0.05);
  }
}

void SrgbTransferRoundTrip() {
  for (int i = 0; i <= 1000; ++i) {
    const double v = i / 1000.0;
    CHECK(std::fabs(lumen::color::LinearToSrgb(lumen::color::SrgbToLinear(v)) - v) < 1e-9);
  }
  // Middle grey: sRGB 0.5 is about 21.4% linear.
  CHECK(std::fabs(lumen::color::SrgbToLinear(0.5) - 0.21404) < 1e-4);
}

}  // namespace

int main() {
  return lumen::test::RunAll({
      {"color_ciede2000_matches_sharma_table", Ciede2000MatchesSharmaTable},
      {"color_ciede2000_identical_is_zero", Ciede2000IdenticalIsZero},
      {"color_srgb_white_is_lab_100", SrgbWhiteIsLab100},
      {"color_linear_white_is_neutral", LinearWhiteIsNeutralInBothSpaces},
      {"color_srgb_transfer_round_trip", SrgbTransferRoundTrip},
  });
}
