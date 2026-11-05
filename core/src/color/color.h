// Colour conversions and CIEDE2000 colour difference. Used by the golden-test
// harness (playbook 1.3) and later by the display validation report (CLR-03).
#ifndef LUMEN_COLOR_COLOR_H
#define LUMEN_COLOR_COLOR_H

namespace lumen::color {

struct Lab {
  double L;
  double a;
  double b;
};

struct Xyz {
  double X;
  double Y;
  double Z;
};

// How the RGB values of an image are encoded.
enum class Encoding {
  kSrgb,           // IEC 61966-2-1 transfer function, sRGB/Rec.709 primaries, D65.
  kLinearSrgb,     // sRGB primaries, linear light.
  kLinearRec2020,  // Rec.2020 primaries, linear light (the engine working space, PRD 6.3).
};

// IEC 61966-2-1 transfer functions, input and output 0..1.
double SrgbToLinear(double v);
double LinearToSrgb(double v);

// RGB in the given encoding to CIE XYZ (D65, Y of white = 1).
Xyz RgbToXyz(double r, double g, double b, Encoding encoding);

// CIE XYZ to CIELAB relative to the D65 white point.
Lab XyzToLab(const Xyz& xyz);

inline Lab RgbToLab(double r, double g, double b, Encoding encoding) {
  return XyzToLab(RgbToXyz(r, g, b, encoding));
}

// CIEDE2000 colour difference (kL = kC = kH = 1).
// Reference: Sharma, Wu, Dalal, "The CIEDE2000 Color-Difference Formula:
// Implementation Notes, Supplementary Test Data, and Mathematical
// Observations", Color Res. Appl. 30(1), 2005.
// http://www2.ece.rochester.edu/~gsharma/ciede2000/
double Ciede2000(const Lab& lab1, const Lab& lab2);

}  // namespace lumen::color

#endif  // LUMEN_COLOR_COLOR_H
