import 'package:flutter/material.dart';

class ChessColors {
  static const background = Color(0xFF262421);
  static const panel = Color(0xFF302E2B);
  static const card = Color(0xFF211F1C);
  static const border = Color(0xFF3D3A36);
  static const green = Color(0xFF81B64C);
  static const greenDark = Color(0xFF5D8A33);
  static const textPrimary = Color(0xFFF3F3F3);
  static const textMuted = Color(0xFF989795);
  static const danger = Color(0xFFE05252);
  static const warning = Color(0xFFF0C15C);
}

class BoardThemePreset {
  const BoardThemePreset({
    required this.id,
    required this.name,
    required this.lightSquare,
    required this.darkSquare,
    required this.highlight,
  });

  final String id;
  final String name;
  final Color lightSquare;
  final Color darkSquare;
  final Color highlight;

  static const presets = [
    BoardThemePreset(
      id: 'green',
      name: 'Classic Green',
      lightSquare: Color(0xFFEEEED2),
      darkSquare: Color(0xFF769656),
      highlight: Color(0xFFF6F669),
    ),
    BoardThemePreset(
      id: 'wood',
      name: 'Tournament Wood',
      lightSquare: Color(0xFFF0D9B5),
      darkSquare: Color(0xFFB58863),
      highlight: Color(0xFFCDD26A),
    ),
    BoardThemePreset(
      id: 'blue',
      name: 'Ice Blue',
      lightSquare: Color(0xFFDEE3E6),
      darkSquare: Color(0xFF8CA2AD),
      highlight: Color(0xFF7EC8E3),
    ),
  ];
}

ThemeData buildChessTheme() {
  return ThemeData.dark().copyWith(
    scaffoldBackgroundColor: ChessColors.background,
    colorScheme: const ColorScheme.dark(
      primary: ChessColors.green,
      surface: ChessColors.panel,
      error: ChessColors.danger,
    ),
    cardColor: ChessColors.panel,
    appBarTheme: const AppBarTheme(
      backgroundColor: ChessColors.card,
      foregroundColor: ChessColors.textPrimary,
      elevation: 0,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: ChessColors.green,
        foregroundColor: Colors.black,
        textStyle: const TextStyle(fontWeight: FontWeight.bold),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ChessColors.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: ChessColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: ChessColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: ChessColors.green),
      ),
    ),
  );
}

