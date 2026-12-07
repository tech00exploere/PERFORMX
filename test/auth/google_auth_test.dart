import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:performax/core/theme/app_theme.dart';
import 'package:performax/features/auth/providers/auth_provider.dart';
import 'package:performax/features/auth/screens/auth_screen.dart';

void main() {
  group('Google Auth Unit & Widget Tests', () {
    test('AuthUser model handles Google Auth JSON', () {
      final user = AuthUser.fromJson({
        'id': '101',
        'name': 'Google Achiever',
        'email': 'google@example.com',
      });

      expect(user.id, equals('101'));
      expect(user.name, equals('Google Achiever'));
      expect(user.email, equals('google@example.com'));
    });

    testWidgets('AuthScreen renders Continue with Google button',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const AuthScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('SIGN IN'), findsOneWidget);
    });
  });
}
