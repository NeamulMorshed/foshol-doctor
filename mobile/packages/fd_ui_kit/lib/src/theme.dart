import 'package:flutter/material.dart';

// Large type and big touch targets for first-time smartphone users.
ThemeData fasolTheme() {
  final base = ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E7D32)),
    visualDensity: VisualDensity.comfortable,
  );
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 20),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 18),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontSize: 24),
    ),
  );
}
