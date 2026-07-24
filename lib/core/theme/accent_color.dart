import 'package:flutter/material.dart';

/// Accent seed colors the user can pick. Index is what gets persisted.
enum AccentColor {
  green('Green', Color(0xFF1ED760)),
  purple('Purple', Color(0xFFA55EEA)),
  blue('Blue', Color(0xFF4C9AFF)),
  red('Red', Color(0xFFF2555A)),
  orange('Orange', Color(0xFFFF7A45)),
  teal('Teal', Color(0xFF1DE9B6));

  const AccentColor(this.label, this.seed);
  final String label;
  final Color seed;

  static AccentColor fromIndex(int i) =>
      (i >= 0 && i < values.length) ? values[i] : AccentColor.green;
}
