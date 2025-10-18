import 'dart:math';
import 'package:flutter/material.dart';

class FuzzyLogic {
  static double _triangular(double value, double a, double b, double c) {
    if (value <= a || value >= c) return 0.0;
    if (value < b) return (value - a) / (b - a);
    return (c - value) / (c - b);
  }

  static double _trapezoidLow(double value, double start, double end) {
    if (value <= start) return 1.0;
    if (value >= end) return 0.0;
    return (end - value) / (end - start);
  }

  static double _trapezoidHigh(double value, double start, double end) {
    if (value <= start) return 0.0;
    if (value >= end) return 1.0;
    return (value - start) / (end - start);
  }

  static Map<String, double> _fuzzifyTekanan(double pressure) {
    double rendah = _trapezoidLow(pressure, 0, 500);
    double sedang = _triangular(pressure, 400, 750, 1100);
    double tinggi = _trapezoidHigh(pressure, 1000, 1200);
    return {'Rendah': rendah, 'Sedang': sedang, 'Tinggi': tinggi};
  }

  static Map<String, double> _fuzzifyKemiringan(double tilt) {
    double datar = _trapezoidLow(tilt, 0, 20);
    double miring = _triangular(tilt, 10, 25, 35);
    double sangatMiring = _trapezoidHigh(tilt, 30, 90);
    return {'Datar': datar, 'Miring': miring, 'Sangat Miring': sangatMiring};
  }

  static double _defuzzify(
    double tidakTerpasangMu,
    double longgarMu,
    double terpasangMu,
  ) {
    double num = 0, den = 0;
    for (double x = 0; x <= 100; x += 0.1) {
      double muTidak = min(tidakTerpasangMu, max(0.0, min(1.0, (50 - x) / 50)));
      double muLonggar = min(
        longgarMu,
        max(0.0, min((x - 25) / 25, (75 - x) / 25)),
      );
      double muTerpasang = min(terpasangMu, max(0.0, min(1.0, (x - 50) / 50)));
      double mu = max(muTidak, max(muLonggar, muTerpasang));
      num += x * mu;
      den += mu;
    }
    return (den == 0) ? 0 : num / den;
  }

  static String getHelmetStatus(String pressureStr, String tiltStr) {
    final double pressure = double.tryParse(pressureStr) ?? 0.0;
    final double tilt = (double.tryParse(tiltStr) ?? 0.0).abs();

    final tekananMu = _fuzzifyTekanan(pressure);
    final kemiringanMu = _fuzzifyKemiringan(tilt);

    double rule1 = min(tekananMu['Rendah']!, kemiringanMu['Datar']!);
    double rule2 = min(tekananMu['Rendah']!, kemiringanMu['Miring']!);
    double rule3 = min(tekananMu['Rendah']!, kemiringanMu['Sangat Miring']!);
    double rule4 = min(tekananMu['Sedang']!, kemiringanMu['Datar']!);
    double rule5 = min(tekananMu['Sedang']!, kemiringanMu['Miring']!);
    double rule6 = min(tekananMu['Sedang']!, kemiringanMu['Sangat Miring']!);
    double rule7 = min(tekananMu['Tinggi']!, kemiringanMu['Datar']!);
    double rule8 = min(tekananMu['Tinggi']!, kemiringanMu['Miring']!);
    double rule9 = min(tekananMu['Tinggi']!, kemiringanMu['Sangat Miring']!);

    double tidakTerpasang = max(
      rule1,
      max(rule2, max(rule3, max(rule6, rule9))),
    );
    double longgar = max(rule4, rule5);
    double terpasang = max(rule7, rule8);

    double penggunaan = _defuzzify(tidakTerpasang, longgar, terpasang);

    if (penggunaan > 75) {
      return "Terpasang";
    } else if (penggunaan > 25) {
      return "Terpasang Longgar";
    } else {
      return "Tidak Terpasang";
    }
  }

  static Color getStatusColor(String status) {
    switch (status) {
      case "Terpasang":
        return Colors.green;
      case "Terpasang Longgar":
        return Colors.orange;
      case "Tidak Terpasang":
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}
