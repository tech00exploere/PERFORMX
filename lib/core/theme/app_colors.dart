import 'package:flutter/material.dart';

/// PERFORMX Design System Color Tokens
/// Quiet Luxury, Warm Charcoal & Human Productivity Theme
abstract class AppColors {
  // Base & Surface Backgrounds (Warm Dark Mode)
  static const Color background = Color(0xFF0F1115); // Deep Warm Charcoal
  static const Color cardBackground = Color(0xFF181B20); // Elevated Slate Card
  static const Color cardSecondary = Color(0xFF22262F); // Elevated Surface Level 2
  static const Color cardHover = Color(0xFF2A2F3A);

  // Hairline & Dividers
  static const Color border = Color(0xFF2A2F3A); // 1px subtle hairline border
  static const Color borderSubtle = Color(0xFF1F232B);

  // Accent Palette (Warm Amber & Muted Sage)
  static const Color primary = Color(0xFFF59E0B); // Warm Gold / Amber Accent
  static const Color primaryLight = Color(0xFFFBBF24);
  static const Color accentSage = Color(0xFF10B981); // Muted Sage Green
  static const Color accentIris = Color(0xFF8B5CF6); // Soft Lavender Iris (AI)
  static const Color accentCyan = Color(0xFF06B6D4);

  // Compatibility Color Aliases
  static const Color success = Color(0xFF10B981); // Muted Sage
  static const Color warning = Color(0xFFF59E0B); // Warm Gold
  static const Color danger = Color(0xFFEF4444); // Coral Danger
  static const Color goalsCyan = Color(0xFF06B6D4);
  static const Color focusPurple = Color(0xFF8B5CF6);
  static const Color attendanceOrange = Color(0xFFF97316);

  // Text Hierarchy (Human & High Contrast Soft Text)
  static const Color textPrimary = Color(0xFFF3F4F6); // Off-White
  static const Color textSecondary = Color(0xFF9CA3AF); // Soft Neutral Gray
  static const Color textMuted = Color(0xFF6B7280); // Muted Subtitle
  static const Color textOnPrimary = Color(0xFF0F1115);

  // Light Mode Tokens (Clean Editorial Aesthetic)
  static const Color lightBackground = Color(0xFFF9FAFB);
  static const Color lightCardBackground = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE5E7EB);
  static const Color lightTextPrimary = Color(0xFF111827);
  static const Color lightTextSecondary = Color(0xFF4B5563);
}
