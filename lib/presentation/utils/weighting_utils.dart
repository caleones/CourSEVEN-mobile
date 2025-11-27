import 'package:flutter/material.dart';

class WeightingUtils {
  static double parse(String input) {
    final normalized = input.trim().replaceAll(',', '.');
    final value = double.tryParse(normalized) ?? 0;
    return double.parse(value.toStringAsFixed(2));
  }

  static String format(double value) {
    final normalized = double.parse(value.toStringAsFixed(2));
    if (normalized % 1 == 0) return normalized.toStringAsFixed(0);
    return normalized.toString();
  }

  static double sumControllers(Map<String, TextEditingController> controllers) {
    var sum = 0.0;
    for (final c in controllers.values) {
      sum += parse(c.text);
    }
    return double.parse(sum.toStringAsFixed(2));
  }

  static bool hasValidSum(
    Map<String, TextEditingController> controllers, {
    double target = 100,
    double tolerance = 0.01,
  }) {
    return (sumControllers(controllers) - target).abs() <= tolerance;
  }
}
