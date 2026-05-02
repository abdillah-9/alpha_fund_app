import 'package:flutter/material.dart';

class AppTheme {
  // Colors extracted from your logo
  static const Color primaryPurple = Color(
    0xFF292265,
  ); // Deep purple background
  static const Color darkPurple = Color.fromARGB(255, 20, 16, 50);

  // transparent purple background
  static const Color transparentPurple = Color.fromARGB(177, 41, 34, 101);

  static const LinearGradient blueDiagonalGradient = LinearGradient(
    begin: Alignment(-1.0, 1.0), // Bottom-left corner
    end: Alignment(1.0, -1.0), // Top-right corner
    colors: [
      Color.fromARGB(255, 5, 83, 162), // Dark blue
      Color.fromARGB(255, 140, 192, 226), // Very light blue/white
      Color.fromARGB(255, 56, 151, 229), // Medium blue
    ],
    stops: [0.0, 0.6, 1.0],
  );

  static const LinearGradient marketInsightGradient = LinearGradient(
    begin: Alignment(-1.0, 1.0), // Bottom-left corner
    end: Alignment(1.0, -1.0), // Top-right corner
    colors: [
      Color.fromARGB(255, 5, 83, 162), // Dark blue
      Color.fromARGB(255, 140, 192, 226), // Very light blue/white
      Color.fromARGB(255, 56, 151, 229), // Medium blue
    ],
    stops: [0.0, 0.6, 1.0],
  );

  static const Color accentRed = Color(
    0xFFEF221A,
  ); // 👈 CHANGED TO PURE RED #EF221A
  static const Color darkGreen = Color.fromARGB(
    255,
    23,
    91,
    45,
  ); // Greenish button color
  static const Color lightGreen = Color.fromARGB(
    255,
    106,
    219,
    142,
  ); // Greenish button background
  static const Color textWhite = Color(0xFFFFFFFF); // White text
  static const Color textLight = Color(0xFFE0E0E0); // Light gray/white
  static const Color inputBackground = Color(0xFFFFFFFF); // White input fields
  static const Color inputBorder = Color(0xFFE0E0E0); // Light gray border
  static const Color hintText = Color(0xFF999999); // Hint text color

  static const TextStyle headingStyle = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w600,
    color: textWhite,
  );

  static const TextStyle subheadingStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: textLight,
  );

  static const TextStyle labelStyle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: textLight,
    letterSpacing: 0.5,
  );
}
