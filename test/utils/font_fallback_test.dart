import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:performax/core/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Font Fallback and Theme Unit Tests', () {
    test('GoogleFonts runtime fetching is enabled', () {
      expect(GoogleFonts.config.allowRuntimeFetching, isTrue);
    });

    test('AppTheme includes Noto and Emoji font family fallbacks', () {
      final theme = AppTheme.darkTheme;
      expect(AppTheme.glyphFallback, contains('Noto Sans Symbols'));
      expect(AppTheme.glyphFallback, contains('Noto Color Emoji'));
      expect(
        theme.textTheme.bodyMedium?.fontFamilyFallback,
        contains('Noto Color Emoji'),
      );
      expect(
        theme.textTheme.displayLarge?.fontFamilyFallback,
        contains('Noto Sans Symbols'),
      );
    });
  });
}
