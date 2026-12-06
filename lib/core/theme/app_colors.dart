import 'package:flutter/material.dart';

/// PERFORMX Design System Color Palette
/// Primary Theme: Dark Productivity Dashboard
abstract class AppColors {
  // Backgrounds
  static const Color background = Color(0xFF0B1020); // Deep navy
  static const Color cardBackground = Color(0xFF151D30); // Card container
  static const Color cardSecondary = Color(0xFF1E293B); // Elevated card element

  // Primary & Accents
  static const Color primary = Color(0xFF7467F0); // Indigo accent
  static const Color primaryLight = Color(0xFF9085F3);
  static const Color primaryDark = Color(0xFF5A4CD4);

  // Status Colors
  static const Color success = Color(0xFF10B981); // Emerald green
  static const Color warning = Color(0xFFF59E0B); // Amber warning
  static const Color danger = Color(0xFFEF4444); // Coral danger
  static const Color info = Color(0xFF3B82F6); // Blue info

  // Text Colors
  static const Color textPrimary = Color(0xFFF8FAFC); // Main header/title text
  static const Color textSecondary = Color(0xFF94A3B8); // Subtitle/body text
  static const Color textMuted = Color(0xFF64748B); // Captions and disabled text

  // Dividers & Borders
  static const Color border = Color(0xFF2A354D);
  static const Color borderSubtle = Color(0xFF1E293B);

  // Feature Accents
  static const Color focusPurple = Color(0xFF8B5CF6);
  static const Color goalsCyan = Color(0xFF06B6D4);
  static const Color attendanceOrange = Color(0xFFF97316);
  static const Color analyticsPink = Color(0xFFEC4899);
}
